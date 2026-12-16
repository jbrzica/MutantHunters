--!strict
--[[
	EconomyService
	==============
	The ONLY place that changes a player's coins.

	  EconomyService:AddCoins(player, amount, reason)  -> boolean
	  EconomyService:TrySpend(player, amount, reason)  -> boolean (false = not enough coins)

	Coins reach the client through the player attribute "Coins" (and leaderstats), NOT the full data
	snapshot, so passive income every second doesn't resend the whole snapshot. (The coin value is
	still in saved data and is saved normally.)

	Both functions finish without yielding, so "check balance then subtract" can never be split by
	another request (no double-spending). Amounts always come from server-side config/formulas,
	never from the client.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local EconomyConfig = require(Shared.Config.EconomyConfig)
local MonetizationConfig = require(Shared.Config.MonetizationConfig)
local MonetizationLogic = require(Shared.Logic.MonetizationLogic)
local Validate = require(Shared.Util.Validate)

local PlayerDataService = require(script.Parent.PlayerDataService)
local Leaderstats = require(script.Parent.Parent.Util.Leaderstats)

local EconomyService = {}

local function refresh(player: Player, coins: number)
	Leaderstats.set(player, "Coins", coins)
	player:SetAttribute("Coins", coins)
end

function EconomyService:Start()
	PlayerDataService.PlayerReady:Connect(function(player: Player, data: any)
		refresh(player, data.Coins)
	end)
end

function EconomyService:GetCoins(player: Player): number
	local data = PlayerDataService:GetData(player)
	return if data then data.Coins else 0
end

function EconomyService:AddCoins(player: Player, amount: number, reason: string): boolean
	local data = PlayerDataService:GetData(player)
	if not data or not Validate.finiteNumber(amount) or amount < 0 then
		return false
	end
	-- paid coin boost (MonetizationConfig): only PvE earnings, never selling or lab income
	-- ("Quest:QT2_x" -> "Quest")
	if MonetizationConfig.BoostedCoinReasons[string.match(reason, "^[^:]+") or reason] then
		amount *= MonetizationLogic.multiplier(data.Purchases, MonetizationConfig.Products, "Coins", os.time())
	end
	local whole = math.floor(amount)
	if whole == 0 then
		return true
	end
	data.Coins = math.min(EconomyConfig.MaxCoins, data.Coins + whole)
	refresh(player, data.Coins)
	return true
end

function EconomyService:TrySpend(player: Player, amount: number, _reason: string): boolean
	local data = PlayerDataService:GetData(player)
	if not data or not Validate.finiteNumber(amount) or amount < 0 then
		return false
	end
	local cost = math.ceil(amount)
	if data.Coins < cost then
		return false
	end
	data.Coins -= cost
	refresh(player, data.Coins)
	return true
end

return EconomyService
