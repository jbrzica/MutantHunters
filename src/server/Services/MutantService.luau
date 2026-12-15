--!strict
--[[
	MutantService
	=============
	  - Shows each player's PLACED mutants on the pedestals in their lab (placeholder models).
	  - Pays passive income every EconomyConfig.IncomeTickSeconds, calculated on the SERVER from
	    saved mutant data (the client never says how much it earned).
	  - Handles "place / store" and "sell" requests.
	No offline income: income is only paid while the player is in the server.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local EconomyConfig = require(Shared.Config.EconomyConfig)
local MutantConfig = require(Shared.Config.MutantConfig)
local RarityConfig = require(Shared.Config.RarityConfig)
local MutantLogic = require(Shared.Logic.MutantLogic)
local EconomyMath = require(Shared.Logic.EconomyMath)
local Validate = require(Shared.Util.Validate)
local Format = require(Shared.Util.Format)

local Loadout = require(script.Parent.Parent.Util.Loadout)
local PlayerDataService = require(script.Parent.PlayerDataService)
local RemoteService = require(script.Parent.RemoteService)
local ZoneService = require(script.Parent.ZoneService)
local EconomyService = require(script.Parent.EconomyService)
local BaseService = require(script.Parent.BaseService)
local ModelFactory = require(script.Parent.Parent.World.ModelFactory)

local MutantService = {}

local displays: { [Player]: { [string]: Model? } } = {}
local incomeRemainder: { [Player]: number } = {}

local function clearDisplays(player: Player)
	local models = displays[player]
	if models then
		for _, model in models do
			if model then
				model:Destroy()
			end
		end
	end
	displays[player] = nil
end

local function placeModelOnPedestal(model: Model, pedestal: BasePart, facing: Vector3)
	local primary = model.PrimaryPart
	if not primary then
		return
	end
	-- Lift the model so its lowest point sits on top of the pedestal.
	local boxCFrame, boxSize = model:GetBoundingBox()
	local bottomOffset = primary.Position.Y - (boxCFrame.Position.Y - boxSize.Y / 2)
	local top = pedestal.Position + Vector3.new(0, pedestal.Size.X / 2, 0) -- disc: X is its thickness
	local position = top + Vector3.new(0, bottomOffset + 0.05, 0)
	model:PivotTo(CFrame.lookAt(position, position + facing)) -- look out of the lab door
end

-- Rebuilds the player's lab display to match their data (adds new, removes old).
function MutantService:RefreshDisplay(player: Player)
	local data = PlayerDataService:GetData(player)
	local refs = BaseService:GetLabRefs(player)
	if not data or not refs then
		clearDisplays(player)
		return
	end
	local models = displays[player] or {}
	displays[player] = models
	-- Remove models that are no longer placed (or moved slot)
	for mutantId, model in models do
		local mutant = data.Mutants[mutantId]
		if model and (not mutant or not mutant.Placed or model:GetAttribute("Slot") ~= mutant.Slot) then
			model:Destroy()
			models[mutantId] = nil
		end
	end
	-- Add models for placed mutants that don't have one
	for mutantId, mutant in data.Mutants do
		if mutant.Placed and mutant.Slot and not models[mutantId] then
			local pedestal = refs.Pedestals[mutant.Slot]
			if pedestal then
				local model = ModelFactory.createMutant(mutant)
				model:SetAttribute("Slot", mutant.Slot)
				placeModelOnPedestal(model, pedestal, refs.Facing)
				model.Parent = refs.Model
				models[mutantId] = model
			end
		end
	end
end

local function rarityName(rarity: string): string
	local info = RarityConfig.Rarities[rarity]
	return if info then info.DisplayName else rarity
end

function MutantService:Start()
	BaseService.LabAssigned:Connect(function(player: Player)
		incomeRemainder[player] = 0
		MutantService:RefreshDisplay(player)
	end)
	BaseService.LabReleased:Connect(function(player: Player)
		clearDisplays(player)
		incomeRemainder[player] = nil
	end)

	RemoteService:OnEvent("PlaceMutant", function(player: Player, mutantId: any, place: any)
		local data = PlayerDataService:GetData(player)
		if not data or not Validate.id(mutantId) or not Validate.boolean(place) then
			RemoteService:Reject(player, "PlaceMutant", "bad arguments")
			return
		end
		local ok, result
		if place then
			ok, result = MutantLogic.place(data.Mutants, mutantId, EconomyConfig.LabMutantSlots)
		else
			ok, result = MutantLogic.unplace(data.Mutants, mutantId)
		end
		if not ok then
			if result == "NoFreeSlot" then
				RemoteService:Notify(player, "All lab pedestals are full. Store or sell a mutant first.", "Warning")
			end
			RemoteService:Reject(player, "PlaceMutant", tostring(result))
			return
		end
		MutantService:RefreshDisplay(player)
		PlayerDataService:MarkDirty(player)
	end)

	RemoteService:OnEvent("SellMutant", function(player: Player, mutantId: any)
		local data = PlayerDataService:GetData(player)
		if not data or not Validate.id(mutantId) then
			return
		end
		if not ZoneService:IsInSafeZone(player) then
			RemoteService:Notify(player, "You can only sell mutants in the hub or your lab.", "Warning")
			return
		end
		local mutant = data.Mutants[mutantId]
		if not mutant then
			RemoteService:Reject(player, "SellMutant", "not owned")
			return
		end
		-- Remove first, then pay (no yield in between, so it can't be sold twice).
		local value = MutantLogic.getSellValue(mutant, MutantConfig, EconomyConfig.MutantSellIncomeSeconds)
		data.Mutants[mutantId] = nil
		EconomyService:AddCoins(player, value, "SellMutant")
		MutantService:RefreshDisplay(player)
		PlayerDataService:MarkDirty(player)
		RemoteService:Notify(
			player,
			string.format(
				"Sold %s %s for %s coins.",
				rarityName(mutant.Rarity),
				mutant.Species,
				Format.abbreviate(value)
			),
			"Success"
		)
	end)

	-- Passive income loop
	task.spawn(function()
		local tick = EconomyConfig.IncomeTickSeconds
		local last = os.clock()
		while true do
			task.wait(tick)
			local now = os.clock()
			local dt = math.min(now - last, tick * 3) -- cap so a server hiccup can't pay a huge lump
			last = now
			for _, player in PlayerDataService:GetReadyPlayers() do
				local data = PlayerDataService:GetData(player)
				if data and BaseService:GetLabIndex(player) then
					-- Investor enchantment: +X% passive income
					local income = MutantLogic.getTotalIncome(data.Mutants, MutantConfig)
						* (1 + Loadout.bonuses(data).MutantIncome)
					if income > 0 then
						local whole, remainder = EconomyMath.accumulate(incomeRemainder[player] or 0, income, dt)
						incomeRemainder[player] = remainder
						if whole > 0 then
							EconomyService:AddCoins(player, whole, "PassiveIncome")
						end
					end
				end
			end
		end
	end)
end

return MutantService
