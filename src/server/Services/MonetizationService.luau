--!strict
--[[
	MonetizationService
	===================
	Developer products (boosts) and game passes from MonetizationConfig.

	**Disabled until real ids exist.** Every Id in MonetizationConfig is nil, so today:
	  * BuyProduct / BuyPass only answer "Not available yet." No purchase prompt is shown.
	  * ProcessReceipt never grants anything (no product matches), it answers NotProcessedYet.
	  * No game pass ownership is checked.
	Filling in an Id (after creating the product in the Creator Dashboard, see STUDIO_SETUP.md) is
	the only change needed to turn an item on.

	Receipt processing (Roblox's ProcessReceipt callback):
	  1. find the player and their loaded data; otherwise NotProcessedYet (Roblox retries later)
	  2. find the configured product for receipt.ProductId; otherwise NotProcessedYet
	  3. already granted (data.Purchases.Receipts[PurchaseId])? -> make sure it is saved -> Granted
	  4. grant + record the receipt in the same data, with no yield in between (MonetizationLogic)
	  5. save now; PurchaseGranted only after the save succeeded, else NotProcessedYet
	A crash before the save means the saved data has no receipt and nothing granted, so Roblox's
	retry grants it once. A crash after the save means the retry sees the receipt: no double grant.

	Development: DevMockPurchase grants a product with a "MOCK-" receipt, only in Studio AND only
	while PlayerDataService uses the in-memory mock store, so it can never reach real saves or a
	live server. Every mock purchase is labeled "[TEST]".
]]

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MonetizationConfig = require(Shared.Config.MonetizationConfig)
local MonetizationLogic = require(Shared.Logic.MonetizationLogic)

local PlayerDataService = require(script.Parent.PlayerDataService)
local RemoteService = require(script.Parent.RemoteService)

local MonetizationService = {}

local pendingSave: { [string]: boolean } = {} -- purchase ids granted in memory but not yet saved

-- Studio + in-memory data only (never a live server, never real saves).
function MonetizationService:DevToolsAllowed(): boolean
	return RunService:IsStudio() and PlayerDataService:IsUsingMockStore()
end

local function setPassAttribute(player: Player, key: string, owned: boolean)
	local pass = MonetizationConfig.Passes[key]
	if pass then
		player:SetAttribute("Perk_" .. pass.Perk, if owned then true else nil)
	end
end

local function processReceipt(receipt: any): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	local data = player and PlayerDataService:GetData(player)
	if not player or not data then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local key = MonetizationLogic.productByRobloxId(MonetizationConfig.Products, receipt.ProductId)
	if not key then
		warn("[MonetizationService] receipt for an unknown product id " .. tostring(receipt.ProductId))
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local purchaseId = tostring(receipt.PurchaseId)
	if MonetizationLogic.alreadyGranted(data.Purchases, purchaseId) then
		if pendingSave[purchaseId] then
			if not PlayerDataService:SaveNow(player) then
				return Enum.ProductPurchaseDecision.NotProcessedYet
			end
			pendingSave[purchaseId] = nil
		end
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	local product = MonetizationConfig.Products[key]
	-- grant and record together (no yield between)
	MonetizationLogic.grant(data.Purchases, product, purchaseId, os.time(), MonetizationConfig.MaxBoostSeconds)
	MonetizationLogic.prune(data.Purchases, os.time(), MonetizationConfig.ReceiptKeepSeconds)
	pendingSave[purchaseId] = true
	PlayerDataService:MarkDirty(player)
	-- now persist; only then tell Roblox the purchase is done
	if not PlayerDataService:SaveNow(player) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	pendingSave[purchaseId] = nil
	RemoteService:Notify(player, product.DisplayName .. " is active. Thank you!", "Success")
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

local function refreshPasses(player: Player)
	for key, pass in MonetizationConfig.Passes do
		if MonetizationLogic.isConfigured(pass) then
			local ok, owned = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, pass.Id :: number)
			end)
			local data = PlayerDataService:GetData(player)
			if ok and data then
				data.Purchases.Passes[key] = owned == true
				setPassAttribute(player, key, owned == true)
				PlayerDataService:MarkDirty(player)
			end
		end
	end
end

function MonetizationService:Init() end

function MonetizationService:Start()
	MarketplaceService.ProcessReceipt = processReceipt

	PlayerDataService.PlayerReady:Connect(function(player: Player, _data: any)
		if MonetizationConfig.Enabled then
			task.spawn(refreshPasses, player)
		end
	end)

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(
		function(player: Player, passId: number, wasPurchased: boolean)
			if not wasPurchased then
				return
			end
			for key, pass in MonetizationConfig.Passes do
				if MonetizationLogic.isConfigured(pass) and pass.Id == passId then
					local data = PlayerDataService:GetData(player)
					if data then
						data.Purchases.Passes[key] = true
						setPassAttribute(player, key, true)
						PlayerDataService:MarkDirty(player)
						RemoteService:Notify(player, pass.DisplayName .. " unlocked. Thank you!", "Success")
					end
				end
			end
		end
	)

	RemoteService:OnEvent("BuyProduct", function(player: Player, key: any)
		local data = PlayerDataService:GetData(player)
		if not data or type(key) ~= "string" then
			return
		end
		local product = MonetizationConfig.Products[key]
		if not product then
			return
		end
		if not MonetizationConfig.Enabled or not MonetizationLogic.isConfigured(product) then
			RemoteService:Notify(player, "Not available yet.", "Info")
			return
		end
		if
			not MonetizationLogic.canExtend(
				data.Purchases,
				product.Boost,
				product.Seconds,
				os.time(),
				MonetizationConfig.MaxBoostSeconds
			)
		then
			RemoteService:Notify(player, "That boost is already at its maximum time.", "Warning")
			return
		end
		MarketplaceService:PromptProductPurchase(player, product.Id :: number)
	end)

	RemoteService:OnEvent("BuyPass", function(player: Player, key: any)
		local data = PlayerDataService:GetData(player)
		if not data or type(key) ~= "string" then
			return
		end
		local pass = MonetizationConfig.Passes[key]
		if not pass then
			return
		end
		if not MonetizationConfig.Enabled or not MonetizationLogic.isConfigured(pass) then
			RemoteService:Notify(player, "Not available yet.", "Info")
			return
		end
		if data.Purchases.Passes[key] then
			RemoteService:Notify(player, "You already own " .. pass.DisplayName .. ".", "Info")
			return
		end
		MarketplaceService:PromptGamePassPurchase(player, pass.Id :: number)
	end)

	RemoteService:OnEvent("DevMockPurchase", function(player: Player, key: any)
		if not MonetizationService:DevToolsAllowed() then
			RemoteService:Reject(player, "DevMockPurchase", "dev tools are Studio + mock store only")
			return
		end
		local data = PlayerDataService:GetData(player)
		local product = type(key) == "string" and MonetizationConfig.Products[key] or nil
		if not data or not product then
			return
		end
		local purchaseId = "MOCK-" .. PlayerDataService:MakeId()
		MonetizationLogic.grant(data.Purchases, product, purchaseId, os.time(), MonetizationConfig.MaxBoostSeconds)
		PlayerDataService:MarkDirty(player)
		RemoteService:Notify(
			player,
			"[TEST] Mock purchase: " .. product.DisplayName .. " (not real, not saved)",
			"Info"
		)
	end)
end

return MonetizationService
