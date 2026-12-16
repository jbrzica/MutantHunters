--!strict
--[[
	ResearchService
	===============
	Every second, for every player:
	  1. Finished research -> capsule CONSUMED + new mutant added (one atomic step, see ResearchLogic)
	  2. Idle scientists start on the oldest STORED capsule
	  3. Lab bench labels and the storage counter are updated

	All times are server times (os.time()). Research timers pause while the player is offline when
	ScientistConfig.PauseResearchWhileOffline is true.

	Also handles scientist upgrades and hiring (coins only, validated on the server).
	Upgrading a scientist affects the NEXT capsule they research, not the one in progress.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local RarityConfig = require(Shared.Config.RarityConfig)
local SpeciesConfig = require(Shared.Config.SpeciesConfig)
local BiomeConfig = require(Shared.Config.BiomeConfig)
local ScientistConfig = require(Shared.Config.ScientistConfig)
local MutantConfig = require(Shared.Config.MutantConfig)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local LabConfig = require(Shared.Config.LabConfig)
local ResearchLogic = require(Shared.Logic.ResearchLogic)
local LabLogic = require(Shared.Logic.LabLogic)
local MutantLogic = require(Shared.Logic.MutantLogic)
local EconomyMath = require(Shared.Logic.EconomyMath)
local WeightedRandom = require(Shared.Logic.WeightedRandom)
local Validate = require(Shared.Util.Validate)
local Format = require(Shared.Util.Format)

local PlayerDataService = require(script.Parent.PlayerDataService)
local RemoteService = require(script.Parent.RemoteService)
local MapService = require(script.Parent.MapService)
local ZoneService = require(script.Parent.ZoneService)
local EconomyService = require(script.Parent.EconomyService)
local ProgressionService = require(script.Parent.ProgressionService)
local BaseService = require(script.Parent.BaseService)
local MutantService = require(script.Parent.MutantService)

local ResearchService = {}

local rng = Random.new()
local function random01(): number
	return rng:NextNumber()
end

local researchConfigs = { Rarity = RarityConfig, Biome = BiomeConfig, Scientist = ScientistConfig }
local mutantConfigs = { Rarity = RarityConfig, Biome = BiomeConfig, Mutant = MutantConfig, Species = SpeciesConfig }

local function count(map: { [any]: any }): number
	local n = 0
	for _ in map do
		n += 1
	end
	return n
end

local function sortedScientists(data: any): { any }
	local list: { any } = {}
	for _, s in data.Scientists do
		table.insert(list, s)
	end
	table.sort(list, function(a: any, b: any): boolean
		if a.HiredAt == b.HiredAt then
			return a.Id < b.Id
		end
		return a.HiredAt < b.HiredAt
	end)
	return list
end

local function updateLabLabels(player: Player, data: any, now: number)
	local refs = BaseService:GetLabRefs(player)
	if not refs then
		return
	end
	refs.StorageLabel.Text =
		string.format("Storage %d/%d", count(data.StoredCapsules), LabLogic.getLimits(data, LabConfig).CapsuleStorage)
	local campus = refs.Model:HasTag("MH_ResearchLab")
	if campus then
		refs.Model:SetAttribute("UpgradeLevel", LabLogic.getLevel(data, LabConfig))
	end
	local busy = ResearchLogic.getBusyScientists(data)
	local scientists = sortedScientists(data)
	for i, label in refs.BenchLabels do
		local scientist = scientists[i]
		local capsuleId = if scientist then busy[scientist.Id] else nil
		local capsule = if capsuleId then data.StoredCapsules[capsuleId] else nil
		if campus then
			-- Expose just the visual state, never capsule IDs or the player's inventory.
			local bench = refs.Benches[i]
			bench:SetAttribute(
				"ResearchPhase",
				if not scientist
					then "Offline"
					elseif not capsule then "Idle"
					elseif capsule.Blocked then "Ready"
					elseif not capsule.FinishAt then "Paused"
					else "Active"
			)
			bench:SetAttribute("SampleRarity", if capsule then capsule.Rarity else nil)
		end
		if not scientist then
			label.Text = "Empty bench\n(hire scientists in the hub)"
		else
			local header = string.format("%s Scientist Lv.%d", scientist.Rarity, scientist.Level)
			if capsule then
				local status
				if capsule.Blocked == "MutantsFull" then
					status = "DONE - mutant collection full!"
				elseif capsule.FinishAt then
					status = Format.time(capsule.FinishAt - now) .. " left"
				else
					status = "paused"
				end
				label.Text = string.format("%s\nResearching %s capsule\n%s", header, capsule.Rarity, status)
			else
				label.Text = header .. "\nIdle - deposit capsules"
			end
		end
	end
end

local function process(player: Player)
	local data = PlayerDataService:GetData(player)
	if not data then
		return
	end
	local now = os.time()

	local completions = ResearchLogic.completeFinished(data, now, EconomyConfig.MaxMutants, function(capsule, scientist)
		local luck = if scientist then ResearchLogic.getScientistStats(scientist, ScientistConfig).Luck else 1
		local mutant = MutantLogic.roll(capsule, luck, random01, mutantConfigs, PlayerDataService:MakeId(), now)
		local slot = MutantLogic.findFreeSlot(data.Mutants, EconomyConfig.LabMutantSlots)
		if slot then
			mutant.Placed = true
			mutant.Slot = slot
		end
		return mutant
	end)
	local started = ResearchLogic.assignIdle(data, now, researchConfigs)

	for _, completion in completions do
		local mutant = completion.Mutant
		-- Collection index (keyed by species id since v4).
		local indexKey = mutant.SpeciesId or mutant.Species
		data.Collection.Index[indexKey] = (data.Collection.Index[indexKey] or 0) + 1
		local efficiency = if completion.Scientist
			then ResearchLogic.getScientistStats(completion.Scientist, ScientistConfig).Efficiency
			else 1
		local rarityInfo = RarityConfig.Rarities[mutant.Rarity] or RarityConfig.Rarities.Common
		local income = MutantLogic.getIncome(mutant, MutantConfig)
		data.Stats.ResearchCompleted = (data.Stats.ResearchCompleted or 0) + 1
		ProgressionService:AddXp(player, rarityInfo.ResearchXp * efficiency, "Research")
		EconomyService:AddCoins(
			player,
			income * ScientistConfig.CompletionBonusIncomeSeconds * efficiency,
			"ResearchBonus"
		)
		local mutationText = if mutant.Mutation == "Normal" then "" else (mutant.Mutation .. " ")
		local where = if mutant.Placed then "placed in your lab" else "stored (pedestals full)"
		RemoteService:Notify(
			player,
			string.format(
				"Research complete: %s%s %s (+%s/min), %s!",
				mutationText,
				rarityInfo.DisplayName,
				mutant.Species,
				Format.abbreviate(income * 60),
				where
			),
			"Success"
		)
	end

	if #completions > 0 then
		MutantService:RefreshDisplay(player)
	end
	if #completions > 0 or #started > 0 then
		PlayerDataService:MarkDirty(player)
	end
	updateLabLabels(player, data, now)
end

local function requireSafeZone(player: Player): boolean
	if not ZoneService:IsInSafeZone(player) then
		RemoteService:Notify(player, "Manage scientists from the hub or your lab.", "Warning")
		return false
	end
	return true
end

function ResearchService:Start()
	PlayerDataService.PlayerReady:Connect(function(_player: Player, data: any)
		if ScientistConfig.PauseResearchWhileOffline then
			ResearchLogic.resumeAll(data, os.time())
		end
	end)
	PlayerDataService.PlayerLeaving:Connect(function(_player: Player, data: any)
		if ScientistConfig.PauseResearchWhileOffline then
			ResearchLogic.pauseAll(data, os.time())
		end
	end)
	BaseService.LabReleased:Connect(function(_player: Player, index: number)
		local refs = MapService:GetLab(index)
		if refs then
			refs.StorageLabel.Text = "Storage 0/" .. EconomyConfig.MaxStoredCapsules
			for _, label in refs.BenchLabels do
				label.Text = "Empty bench"
			end
		end
	end)

	RemoteService:OnEvent("UpgradeScientist", function(player: Player, scientistId: any)
		local data = PlayerDataService:GetData(player)
		if not data or not Validate.id(scientistId) or not requireSafeZone(player) then
			return
		end
		local scientist = data.Scientists[scientistId]
		if not scientist then
			RemoteService:Reject(player, "UpgradeScientist", "not owned")
			return
		end
		local cost = EconomyMath.scientistUpgradeCost(scientist.Rarity, scientist.Level, ScientistConfig)
		if not cost then
			RemoteService:Notify(player, "This scientist is already max level.", "Info")
			return
		end
		if not EconomyService:TrySpend(player, cost, "UpgradeScientist") then
			RemoteService:Notify(player, "Not enough coins (" .. Format.abbreviate(cost) .. " needed).", "Error")
			return
		end
		scientist.Level += 1
		PlayerDataService:MarkDirty(player)
		RemoteService:Notify(
			player,
			string.format("%s scientist upgraded to level %d!", scientist.Rarity, scientist.Level),
			"Success"
		)
	end)

	RemoteService:OnEvent("HireScientist", function(player: Player)
		local data = PlayerDataService:GetData(player)
		if not data or not requireSafeZone(player) then
			return
		end
		local cost = EconomyMath.hireCost(count(data.Scientists), ScientistConfig)
		if not cost then
			RemoteService:Notify(player, "You have the maximum number of scientists.", "Info")
			return
		end
		if not EconomyService:TrySpend(player, cost, "HireScientist") then
			RemoteService:Notify(player, "Not enough coins (" .. Format.abbreviate(cost) .. " needed).", "Error")
			return
		end
		local weights = {}
		for rarity, info in ScientistConfig.Rarities do
			weights[rarity] = info.HireWeight
		end
		local rarity = WeightedRandom.pick(RarityConfig.Order, weights, random01()) or "Common"
		local id = PlayerDataService:MakeId()
		data.Scientists[id] = { Id = id, Rarity = rarity, Level = 1, HiredAt = os.time() }
		PlayerDataService:MarkDirty(player)
		RemoteService:Notify(player, "Hired a " .. rarity .. " scientist!", "Success")
	end)

	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in PlayerDataService:GetReadyPlayers() do
				process(player)
			end
		end
	end)
end

return ResearchService
