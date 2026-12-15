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
local CombatConfig = require(Shared.Config.CombatConfig)
local MutantLogic = require(Shared.Logic.MutantLogic)
local ResearchLogic = require(Shared.Logic.ResearchLogic)
local EconomyMath = require(Shared.Logic.EconomyMath)
local ProgressionMath = require(Shared.Logic.ProgressionMath)
local CombatMath = require(Shared.Logic.CombatMath)

local SnapshotBuilder = {}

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
	for _, mutant in data.Mutants do
		table.insert(mutants, {
			Id = mutant.Id,
			Species = mutant.Species,
			Rarity = mutant.Rarity,
			Tier = mutant.Tier,
			Mutation = mutant.Mutation,
			Income = MutantLogic.getIncome(mutant, MutantConfig),
			Placed = mutant.Placed,
			Slot = mutant.Slot,
			SellValue = MutantLogic.getSellValue(mutant, MutantConfig, EconomyConfig.MutantSellIncomeSeconds),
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

	return {
		Coins = data.Coins,
		Level = data.Level,
		Xp = data.Xp,
		XpToNext = ProgressionMath.xpToNext(data.Level, ProgressionConfig),
		IncomePerSecond = MutantLogic.getTotalIncome(data.Mutants, MutantConfig),
		MutantSlots = EconomyConfig.LabMutantSlots,
		MaxStoredCapsules = EconomyConfig.MaxStoredCapsules,
		MaxMutants = EconomyConfig.MaxMutants,
		Scientists = scientists,
		Mutants = mutants,
		StoredCapsules = capsules,
		EquippedArmor = data.Equipment.EquippedArmor,
		OwnedArmor = table.clone(data.Equipment.OwnedArmor),
		WeaponLevels = table.clone(data.Equipment.WeaponLevels),
		Consumables = table.clone(data.Inventory.Consumables),
		Loot = table.clone(data.Inventory.Loot),
		DefeatedBosses = table.clone(data.DefeatedBosses),
		HireCost = EconomyMath.hireCost(scientistCount, ScientistConfig),
		Rating = math.floor(CombatMath.ratingFromLoadout(data.Level, data.Equipment, CombatConfig) + 0.5),
	}
end

return SnapshotBuilder
