--!strict
--[[
	SnapshotBuilder
	===============
	Turns a player's saved data into the "snapshot" sent to their client for the UI.
	It adds calculated values (income, costs, scientist stats) so the client never has to do
	game math itself. See Shared/Types.luau for the shape.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local Types = require(Shared.Types)
local RarityConfig = require(Shared.Config.RarityConfig)
local MutantConfig = require(Shared.Config.MutantConfig)
local ScientistConfig = require(Shared.Config.ScientistConfig)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local EquipmentConfig = require(Shared.Config.EquipmentConfig)
local EnchantmentConfig = require(Shared.Config.EnchantmentConfig)
local BiomeConfig = require(Shared.Config.BiomeConfig)
local LabConfig = require(Shared.Config.LabConfig)
local QuestConfig = require(Shared.Config.QuestConfig)
local EggConfig = require(Shared.Config.EggConfig)
local QuestLogic = require(Shared.Logic.QuestLogic)
local MutantLogic = require(Shared.Logic.MutantLogic)
local ResearchLogic = require(Shared.Logic.ResearchLogic)
local EconomyMath = require(Shared.Logic.EconomyMath)
local ProgressionMath = require(Shared.Logic.ProgressionMath)
local BackpackLogic = require(Shared.Logic.BackpackLogic)
local EnchantLogic = require(Shared.Logic.EnchantLogic)
local LabLogic = require(Shared.Logic.LabLogic)
local CarrierLogic = require(Shared.Logic.CarrierLogic)
local TeamLogic = require(Shared.Logic.TeamLogic)
local MutantGrowth = require(Shared.Logic.MutantGrowth)
local SpeciesConfig = require(Shared.Config.SpeciesConfig)
local MaterialConfig = require(Shared.Config.MaterialConfig)
local CreatureFactory = require(Shared.Art.CreatureFactory)

local Loadout = require(script.Parent.Parent.Util.Loadout)

local SnapshotBuilder = {}

-- The quest journal: active quests, clues and eggs. Hidden/secret rewards never appear here.
local function buildJournal(data: any): Types.JournalView
	local quests: { Types.QuestView } = {}
	for questId, active in data.Quests.Active do
		local def = QuestConfig.Quests[questId]
		if def then
			local giver = if def.Giver then QuestConfig.Npcs[def.Giver] else nil
			table.insert(quests, {
				Id = questId,
				Name = def.Name,
				Summary = def.Summary,
				GiverName = if giver then giver.Name else nil,
				Ready = QuestLogic.isComplete(def, active),
				Lines = QuestLogic.objectiveLines(def, active),
			})
		end
	end
	table.sort(quests, function(a: Types.QuestView, b: Types.QuestView): boolean
		return a.Id < b.Id
	end)
	local completed: { string } = {}
	for questId in data.Quests.Claimed do
		local def = QuestConfig.Quests[questId]
		if def then -- ClaimKeys of hidden rewards are not quests: skipped on purpose
			table.insert(completed, def.Name)
		end
	end
	table.sort(completed)
	local clues: { string } = {}
	for clueId in data.Story.Clues do
		if QuestConfig.Clues[clueId] then
			table.insert(clues, QuestConfig.Clues[clueId])
		end
	end
	table.sort(clues)
	local chapters: { string } = {}
	for chapterId in data.Story.Chapters do
		local chapter = QuestConfig.Chapters[chapterId]
		if chapter then
			table.insert(chapters, string.format("%d. %s", chapter.Order, chapter.Name))
		end
	end
	table.sort(chapters)
	local titles: { string } = {}
	for title in data.Story.Titles do
		table.insert(titles, title)
	end
	table.sort(titles)
	local eggs: { Types.EggView } = {}
	for id, egg in data.Collection.Eggs do
		local def = EggConfig.Eggs[egg.Type]
		if def then
			table.insert(eggs, { Id = id, Type = egg.Type, Name = def.DisplayName, Family = def.Family })
		end
	end
	table.sort(eggs, function(a: Types.EggView, b: Types.EggView): boolean
		return a.Id < b.Id
	end)
	local species = 0
	for _ in data.Collection.Index do
		species += 1
	end
	return {
		Quests = quests,
		Completed = completed,
		Clues = clues,
		Chapters = chapters,
		Titles = titles,
		Eggs = eggs,
		MaxEggs = EggConfig.MaxStoredEggs,
		SpeciesHatched = species,
	}
end

-- "Lv 8 + 3 Adaptation Gel + 1.5K coins" for the next evolution (nil when fully evolved).
local function evolveInfo(mutant: any, data: any, tierMultiplier: number): (string?, boolean)
	local growth = MutantConfig.Growth
	local req = MutantGrowth.nextEvolution(mutant, growth)
	if not req then
		return nil, false
	end
	local ok, _, cost = MutantGrowth.canEvolve(mutant, data.Materials, data.Coins, growth, tierMultiplier)
	local material = MaterialConfig.Materials[req.Material]
	return string.format(
		"Lv %d + %d %s + %d coins",
		req.Level,
		req.Amount,
		if material then material.DisplayName else req.Material,
		cost
	),
		ok
end

-- Collection index: every catalog species, discovered or not (silhouette + no name until found).
local function buildIndex(data: any): { Types.IndexEntry }
	local list: { Types.IndexEntry } = {}
	for _, speciesId in SpeciesConfig.IndexOrder do
		local info = SpeciesConfig.Species[speciesId]
		local count = data.Collection.Index[speciesId] or 0
		local found = count > 0
		table.insert(list, {
			SpeciesId = speciesId,
			Discovered = found,
			Name = if found then info.Name else nil,
			Role = if found then info.Role else nil,
			HomeTier = info.HomeTier,
			Origin = info.Origin,
			Count = count,
		})
	end
	return list
end

local function rarityIndex(rarity: string): number
	local info = RarityConfig.Rarities[rarity]
	return if info then info.Index else 0
end

function SnapshotBuilder.build(data: any): Types.Snapshot
	local busy = ResearchLogic.getBusyScientists(data)

	local scientists: { Types.ScientistView } = {}
	local scientistCount = 0
	for _, scientist in data.Scientists do
		scientistCount += 1
		local stats = ResearchLogic.getScientistStats(scientist, ScientistConfig)
		table.insert(scientists, {
			Id = scientist.Id,
			Rarity = scientist.Rarity,
			Level = scientist.Level,
			Speed = stats.Speed,
			Luck = stats.Luck,
			Efficiency = stats.Efficiency,
			UpgradeCost = EconomyMath.scientistUpgradeCost(scientist.Rarity, scientist.Level, ScientistConfig),
			ResearchingCapsuleId = busy[scientist.Id],
		})
	end
	table.sort(scientists, function(a: Types.ScientistView, b: Types.ScientistView): boolean
		return a.Id < b.Id
	end)

	local mutants: { Types.MutantView } = {}
	local growth = MutantConfig.Growth
	for _, mutant in data.Mutants do
		local species = SpeciesConfig.Species[mutant.SpeciesId]
		local tierInfo = BiomeConfig.Tiers[mutant.Tier]
		local tierMultiplier = if tierInfo then tierInfo.ValueMultiplier else 1
		local level = mutant.Level or 1
		local evolveText, evolveReady = evolveInfo(mutant, data, tierMultiplier)
		local xpToNext = MutantGrowth.xpToNext(level, growth)
		table.insert(mutants, {
			SpeciesId = mutant.SpeciesId,
			StageName = if species
				then CreatureFactory.stageName(mutant.SpeciesId, mutant.Stage or 1)
				else mutant.Species,
			Role = if species then species.Role else "Attacker",
			Origin = mutant.Origin or (if species then species.Origin else "Standard"),
			Level = level,
			Xp = mutant.Xp or 0,
			XpToNext = if xpToNext == math.huge then 0 else xpToNext,
			Stage = mutant.Stage or 1,
			Favorite = mutant.Favorite == true,
			InTeam = TeamLogic.isInTeam(data, mutant.Id),
			TrainCost = if level < growth.MaxLevel then MutantGrowth.trainCost(mutant, growth, tierMultiplier) else nil,
			EvolveText = evolveText,
			EvolveReady = evolveReady,
			Id = mutant.Id,
			Species = mutant.Species,
			Rarity = mutant.Rarity,
			Tier = mutant.Tier,
			Mutation = mutant.Mutation,
			Income = MutantLogic.getIncome(mutant, MutantConfig),
			Placed = mutant.Placed,
			Slot = mutant.Slot,
			SellValue = MutantLogic.getSellValue(mutant, MutantConfig, EconomyConfig.MutantSellIncomeSeconds),
			Family = mutant.Family,
		})
	end
	-- Placed first, then highest income
	table.sort(mutants, function(a: Types.MutantView, b: Types.MutantView): boolean
		if a.Placed ~= b.Placed then
			return a.Placed
		end
		if a.Income ~= b.Income then
			return a.Income > b.Income
		end
		return a.Id < b.Id
	end)

	local capsules: { Types.CapsuleView } = {}
	for _, capsule in data.StoredCapsules do
		table.insert(capsules, {
			Id = capsule.Id,
			Rarity = capsule.Rarity,
			Tier = capsule.Tier,
			State = capsule.State,
			ScientistId = capsule.ScientistId,
			FinishAt = capsule.FinishAt,
			RemainingSeconds = capsule.RemainingSeconds,
			Blocked = capsule.Blocked,
		})
	end
	table.sort(capsules, function(a: Types.CapsuleView, b: Types.CapsuleView): boolean
		if a.State ~= b.State then
			return a.State == "RESEARCHING"
		end
		if rarityIndex(a.Rarity) ~= rarityIndex(b.Rarity) then
			return rarityIndex(a.Rarity) > rarityIndex(b.Rarity)
		end
		return a.Id < b.Id
	end)

	-- v0.2: backpacks (all of them, so the UI can show what is locked and why)
	local equippedBackpack = Loadout.equippedBackpack(data)
	local backpacks: { Types.BackpackView } = {}
	for _, backpackId in EquipmentConfig.BackpackOrder do
		local info = EquipmentConfig.Backpacks[backpackId]
		local canBuy, reason = BackpackLogic.canBuy(data, backpackId, EquipmentConfig)
		local appliedIds = {}
		for _, item in EnchantLogic.appliedTo(data, backpackId) do
			table.insert(appliedIds, item.Id)
		end
		table.insert(backpacks, {
			Id = backpackId,
			DisplayName = info.DisplayName,
			Tier = info.Tier,
			Grade = info.Grade,
			Capacity = info.Capacity,
			EnchantSlots = info.EnchantSlots,
			Cost = info.Cost,
			MinLevel = info.Requirements.MinLevel,
			BossKey = info.Requirements.BossKey,
			Owned = BackpackLogic.owns(data, backpackId),
			Equipped = backpackId == equippedBackpack,
			BuyBlock = if canBuy then nil else reason,
			AppliedEnchantments = appliedIds,
		})
	end

	local enchantments: { Types.EnchantmentView } = {}
	for _, item in data.Enchantments do
		table.insert(enchantments, {
			Id = item.Id,
			Type = item.Type,
			Level = item.Level,
			Name = EnchantLogic.displayName(item.Type, item.Level, EnchantmentConfig),
			Effect = EnchantLogic.effectText(item.Type, item.Level, EnchantmentConfig),
			AppliedTo = item.AppliedTo,
		})
	end
	-- Applied first, then highest level, then name
	table.sort(enchantments, function(a: Types.EnchantmentView, b: Types.EnchantmentView): boolean
		if (a.AppliedTo ~= nil) ~= (b.AppliedTo ~= nil) then
			return a.AppliedTo ~= nil
		end
		if a.Level ~= b.Level then
			return a.Level > b.Level
		end
		if a.Name ~= b.Name then
			return a.Name < b.Name
		end
		return a.Id < b.Id
	end)

	local tiers: { Types.TierView } = {}
	for tier, info in BiomeConfig.Tiers do
		table.insert(tiers, {
			Tier = tier,
			Name = info.Name,
			MinLevel = info.MinLevel,
			RequiredBossKey = info.RequiredBossKey,
			LevelMet = data.Level >= info.MinLevel,
			BossMet = info.RequiredBossKey == nil or data.DefeatedBosses[info.RequiredBossKey] == true,
			Implemented = info.Implemented,
		})
	end
	table.sort(tiers, function(a: Types.TierView, b: Types.TierView): boolean
		return a.Tier < b.Tier
	end)

	local bonuses = Loadout.bonuses(data)

	local equippedCarrier = CarrierLogic.getEquippedId(data, EquipmentConfig)
	local carriers: { Types.CarrierView } = {}
	for _, carrierId in EquipmentConfig.CarrierOrder do
		local info = EquipmentConfig.Carriers[carrierId]
		local canBuy, reason = CarrierLogic.canBuy(data, carrierId, EquipmentConfig)
		table.insert(carriers, {
			Id = carrierId,
			DisplayName = info.DisplayName,
			Tier = info.Tier,
			Capacity = info.Capacity,
			Cost = info.Cost,
			MinLevel = info.Requirements.MinLevel,
			BossKey = info.Requirements.BossKey,
			Owned = CarrierLogic.owns(data, carrierId),
			Equipped = carrierId == equippedCarrier,
			BuyBlock = if canBuy then nil else reason,
		})
	end

	return {
		Coins = data.Coins,
		Level = data.Level,
		Xp = data.Xp,
		XpToNext = ProgressionMath.xpToNext(data.Level, ProgressionConfig),
		IncomePerSecond = MutantLogic.getTotalIncome(data.Mutants, MutantConfig) * (1 + bonuses.MutantIncome),
		MutantSlots = EconomyConfig.LabMutantSlots,
		MaxStoredCapsules = LabLogic.getLimits(data, LabConfig).CapsuleStorage,
		MaxMutants = EconomyConfig.MaxMutants,
		Scientists = scientists,
		Mutants = mutants,
		StoredCapsules = capsules,
		EquippedArmor = data.Equipment.EquippedArmor,
		OwnedArmor = table.clone(data.Equipment.OwnedArmor),
		WeaponLevels = table.clone(data.Equipment.WeaponLevels),
		EquippedMelee = data.Equipment.EquippedMelee,
		EquippedRanged = data.Equipment.EquippedRanged,
		Consumables = table.clone(data.Inventory.Consumables),
		Loot = table.clone(data.Inventory.Loot),
		DefeatedBosses = table.clone(data.DefeatedBosses),
		HireCost = EconomyMath.hireCost(scientistCount, ScientistConfig),
		Rating = math.floor(Loadout.rating(data) + 0.5),
		Tier = ProgressionMath.tierForLevel(data.Level, ProgressionConfig),
		MaxLevel = ProgressionConfig.MaxLevel,
		Tiers = tiers,
		EquippedBackpack = equippedBackpack,
		CarryCapacity = Loadout.capacity(data),
		Backpacks = backpacks,
		Enchantments = enchantments,
		MaxEnchantments = EnchantmentConfig.MaxOwned,
		ActiveBonuses = EnchantLogic.describeBonuses(bonuses, EnchantmentConfig),
		Journal = buildJournal(data),
		Team = table.clone(data.Team),
		TeamCapacity = Loadout.teamCapacity(data),
		EquippedCarrier = equippedCarrier,
		Carriers = carriers,
		Materials = table.clone(data.Materials),
		OfflineIncomeCapSeconds = EconomyConfig.OfflineIncomeCapSeconds,
		Index = buildIndex(data),
		Settings = table.clone(data.Settings),
		Tutorial = table.clone(data.Tutorial),
		Boosts = table.clone(data.Purchases.Boosts),
		SnapshotTime = os.time(),
		Passes = table.clone(data.Purchases.Passes),
	}
end

return SnapshotBuilder
