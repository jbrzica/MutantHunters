--!strict
--[[
	MutantService
	=============
	  - Shows each player's PLACED (lab-assigned) mutants on the pedestals in their lab, using the
	    procedural creature models (ModelFactory.createMutant -> shared/Art/CreatureFactory).
	  - Pays passive income every EconomyConfig.IncomeTickSeconds, calculated on the SERVER from
	    saved mutant data (the client never says how much it earned). Only lab-assigned mutants earn;
	    a mutant in the combat team (backpack) cannot be placed, so nothing earns twice.
	  - Offline income: when the player's data is ready, pays for the time since data.Lab.LastIncomeAt,
	    capped at EconomyConfig.OfflineIncomeCapSeconds (EconomyMath.offlineIncome).
	  - Remotes: PlaceMutant, SellMutant, FavoriteMutant, TrainMutant, EvolveMutant.
	    Selling is refused for team and favourite mutants (protection against accidental loss).
	    Training and evolution happen in safe zones; costs come from MutantConfig.Growth.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local EconomyConfig = require(Shared.Config.EconomyConfig)
local MutantConfig = require(Shared.Config.MutantConfig)
local RarityConfig = require(Shared.Config.RarityConfig)
local MutantLogic = require(Shared.Logic.MutantLogic)
local MutantGrowth = require(Shared.Logic.MutantGrowth)
local TeamLogic = require(Shared.Logic.TeamLogic)
local SpeciesConfig = require(Shared.Config.SpeciesConfig)
local BiomeConfig = require(Shared.Config.BiomeConfig)
local CreatureFactory = require(Shared.Art.CreatureFactory)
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
				if refs.Model:HasTag("MH_ResearchLab") then
					-- Limit labels to close inspection. A full room otherwise stacks eight names over the glass.
					local label = model:FindFirstChildWhichIsA("BillboardGui", true)
					if label then
						label.MaxDistance = 13
						label.Size = UDim2.fromOffset(118, 32)
					end
				end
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

local function displayName(mutant: any): string
	if type(mutant.SpeciesId) == "string" and SpeciesConfig.Species[mutant.SpeciesId] then
		return CreatureFactory.stageName(mutant.SpeciesId, mutant.Stage or 1)
	end
	return tostring(mutant.Species)
end

local function tierMultiplier(mutant: any): number
	local tier = BiomeConfig.Tiers[mutant.Tier]
	return if tier then tier.ValueMultiplier else 1
end

-- Income per second from lab mutants, including the Investor enchantment.
local function labIncome(data: any): number
	return MutantLogic.getTotalIncome(data.Mutants, MutantConfig) * (1 + Loadout.bonuses(data).MutantIncome)
end

local function payOfflineIncome(player: Player)
	local data = PlayerDataService:GetData(player)
	if not data then
		return
	end
	local coins, seconds = EconomyMath.offlineIncome(labIncome(data), data.Lab.LastIncomeAt, os.time(), EconomyConfig)
	data.Lab.LastIncomeAt = os.time() -- paid (or nothing to pay): never pay the same time twice
	PlayerDataService:MarkDirty(player)
	if coins > 0 then
		EconomyService:AddCoins(player, coins, "OfflineIncome")
		RemoteService:Notify(
			player,
			string.format(
				"Your lab earned %s coins while you were away (%s, max %s).",
				Format.abbreviate(coins),
				Format.time(seconds),
				Format.time(EconomyConfig.OfflineIncomeCapSeconds)
			),
			"Success"
		)
	end
end

-- Looks up a mutant the player owns, or rejects. Returns the data and mutant.
local function ownedMutant(player: Player, mutantId: any, action: string): (any?, any?)
	local data = PlayerDataService:GetData(player)
	if not data or not Validate.id(mutantId) then
		RemoteService:Reject(player, action, "bad arguments")
		return nil, nil
	end
	local mutant = data.Mutants[mutantId]
	if not mutant then
		RemoteService:Reject(player, action, "not owned")
		return nil, nil
	end
	return data, mutant
end

local EVOLVE_MESSAGES: { [string]: string } = {
	MaxStage = "This mutant is fully evolved.",
	Level = "Reach the required level first.",
	Materials = "You need more catalysts.",
	Coins = "Not enough coins.",
}

function MutantService:Start()
	-- Offline income is paid as soon as the data is ready (before the income loop overwrites
	-- LastIncomeAt with the current time).
	PlayerDataService.PlayerReady:Connect(function(player: Player)
		payOfflineIncome(player)
	end)
	BaseService.LabAssigned:Connect(function(player: Player)
		incomeRemainder[player] = 0
		MutantService:RefreshDisplay(player)
	end)
	BaseService.LabReleased:Connect(function(player: Player)
		clearDisplays(player)
		incomeRemainder[player] = nil
	end)
	-- The team changed (EquipmentService): nothing to show here, but a placed mutant can never be
	-- in the team (TeamLogic refuses it), so the lab display stays correct.

	RemoteService:OnEvent("PlaceMutant", function(player: Player, mutantId: any, place: any)
		local data = PlayerDataService:GetData(player)
		if not data or not Validate.id(mutantId) or not Validate.boolean(place) then
			RemoteService:Reject(player, "PlaceMutant", "bad arguments")
			return
		end
		if place and TeamLogic.isInTeam(data, mutantId) then
			RemoteService:Notify(player, "Remove it from your team first.", "Warning")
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
		local data, mutant = ownedMutant(player, mutantId, "SellMutant")
		if not data or not mutant then
			return
		end
		if not ZoneService:IsInSafeZone(player) then
			RemoteService:Notify(player, "You can only sell mutants in the hub or your lab.", "Warning")
			return
		end
		if TeamLogic.isInTeam(data, mutantId) then
			RemoteService:Notify(player, "Remove it from your team before selling.", "Warning")
			return
		end
		if mutant.Favorite then
			RemoteService:Notify(player, "Unfavourite this mutant before selling it.", "Warning")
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
				displayName(mutant),
				Format.abbreviate(value)
			),
			"Success"
		)
	end)

	RemoteService:OnEvent("FavoriteMutant", function(player: Player, mutantId: any, favorite: any)
		local data, mutant = ownedMutant(player, mutantId, "FavoriteMutant")
		if not data or not mutant or not Validate.boolean(favorite) then
			return
		end
		mutant.Favorite = favorite
		PlayerDataService:MarkDirty(player)
	end)

	RemoteService:OnEvent("TrainMutant", function(player: Player, mutantId: any)
		local data, mutant = ownedMutant(player, mutantId, "TrainMutant")
		if not data or not mutant then
			return
		end
		local growth = MutantConfig.Growth
		if not ZoneService:IsInSafeZone(player) then
			RemoteService:Notify(player, "Train mutants in the hub or your lab.", "Warning")
			return
		end
		if (mutant.Level or 1) >= growth.MaxLevel then
			RemoteService:Notify(player, "Already at max level.", "Info")
			return
		end
		local cost = MutantGrowth.trainCost(mutant, growth, tierMultiplier(mutant))
		-- Spend and grant without yielding (no double training for one payment).
		if not EconomyService:TrySpend(player, cost, "TrainMutant") then
			RemoteService:Notify(player, "Not enough coins.", "Warning")
			return
		end
		local gained = MutantGrowth.addXp(mutant, growth.TrainXp, growth)
		PlayerDataService:MarkDirty(player)
		if mutant.Placed then
			MutantService:RefreshDisplay(player) -- label shows the level
		end
		RemoteService:Notify(
			player,
			if gained > 0
				then string.format("%s reached level %d!", displayName(mutant), mutant.Level)
				else string.format("%s trained (+%d XP).", displayName(mutant), growth.TrainXp),
			"Success"
		)
	end)

	RemoteService:OnEvent("EvolveMutant", function(player: Player, mutantId: any)
		local data, mutant = ownedMutant(player, mutantId, "EvolveMutant")
		if not data or not mutant then
			return
		end
		if not ZoneService:IsInSafeZone(player) then
			RemoteService:Notify(player, "Evolve mutants in the hub or your lab.", "Warning")
			return
		end
		local growth = MutantConfig.Growth
		local ok, reason, cost = MutantGrowth.canEvolve(
			mutant,
			data.Materials,
			EconomyService:GetCoins(player),
			growth,
			tierMultiplier(mutant)
		)
		if not ok then
			RemoteService:Notify(player, EVOLVE_MESSAGES[reason] or reason, "Warning")
			return
		end
		-- Pay, then take catalysts and raise the stage: all without yielding.
		if not EconomyService:TrySpend(player, cost, "EvolveMutant") then
			RemoteService:Notify(player, "Not enough coins.", "Warning")
			return
		end
		local before = displayName(mutant)
		MutantGrowth.consumeEvolution(data.Materials, mutant, growth)
		PlayerDataService:MarkDirty(player)
		-- Rebuild the pedestal model so the evolution is visible.
		local models = displays[player]
		local old = models and models[mutantId]
		if models and old then
			old:Destroy()
			models[mutantId] = nil
		end
		MutantService:RefreshDisplay(player)
		RemoteService:Notify(player, string.format("%s evolved into %s!", before, displayName(mutant)), "Success")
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
			local wallClock = os.time()
			for _, player in PlayerDataService:GetReadyPlayers() do
				local data = PlayerDataService:GetData(player)
				if data then
					-- Online time is never paid again as offline time.
					data.Lab.LastIncomeAt = wallClock
					if BaseService:GetLabIndex(player) then
						local income = labIncome(data)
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
		end
	end)
end

return MutantService
