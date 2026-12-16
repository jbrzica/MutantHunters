--[[ Prints balance tables from the config files. Run from the project root: luau tools/balance_report.luau ]]
local R = require("../src/shared/Config/RarityConfig")
local M = require("../src/shared/Config/MutantConfig")
local P = require("../src/shared/Logic/ProgressionMath")
local PC = require("../src/shared/Config/ProgressionConfig")
local W = require("../src/shared/Logic/WeightedRandom")
local S = require("../src/shared/Config/ScientistConfig")
local E = require("../src/shared/Logic/EconomyMath")
local weights = {}
for _, id in R.Order do
	weights[id] = R.Rarities[id].Weight
end
for _, luck in { 1, 2.5, 3 } do
	local w = W.applyLuck(R.Order, weights, luck, R.LuckExponentPerStep)
	local p = W.probabilities(R.Order, w)
	local line = "luck " .. luck .. ": "
	for _, id in R.Order do
		line ..= string.format("%s %.3f%%  ", id, p[id] * 100)
	end
	print(line)
end
local mw = {}
for _, id in M.MutationOrder do
	mw[id] = M.Mutations[id].Weight
end
local mp = W.probabilities(M.MutationOrder, mw)
local ev = 0
for _, id in M.MutationOrder do
	ev += mp[id] * M.Mutations[id].IncomeMultiplier
end
print("expected mutation multiplier", ev)
for _, id in R.Order do
	local r = R.Rarities[id]
	print(id, r.BaseIncome, r.ResearchSeconds, r.ResearchXp)
end
-- v0.2: 40 levels in 4 tier bands
for _, band in PC.Bands do
	local bandXp = 0
	for l = band.FromLevel, band.ToLevel do
		if l < PC.MaxLevel then
			bandXp += P.xpToNext(l, PC)
		end
	end
	print(
		string.format(
			"tier %d levels %d-%d: first %d xp, last %d xp, band total %d xp (%.1f h at %d xp/h)",
			band.Tier,
			band.FromLevel,
			band.ToLevel,
			P.xpToNext(band.FromLevel, PC),
			P.xpToNext(math.min(band.ToLevel, PC.MaxLevel - 1), PC),
			bandXp,
			bandXp / band.EstimatedXpPerHour,
			band.EstimatedXpPerHour
		)
	)
end
print("total xp to reach level", PC.MaxLevel, P.totalXpToReach(PC.MaxLevel, PC))
-- v0.2: backpacks and the overlap rule
local EQ = require("../src/shared/Config/EquipmentConfig")
local EP = require("../src/shared/Logic/EquipmentProgression")
for _, id in EQ.BackpackOrder do
	local b = EQ.Backpacks[id]
	print(
		string.format(
			"backpack %-16s T%d %-8s cap %2d  cost %12d  level %2d  boss %s",
			id,
			b.Tier,
			b.Grade,
			b.Capacity,
			b.Cost,
			b.Requirements.MinLevel,
			tostring(b.Requirements.BossKey)
		)
	)
end
local violations = EP.checkOverlap(EP.backpackEntries(EQ))
local CC = require("../src/shared/Config/CombatConfig")
for _, list in
	{ EQ.Catalog.Scientists, EP.weaponEntries(CC, "Melee"), EP.weaponEntries(CC, "Ranged"), EP.armorEntries(CC) }
do
	for _, v in EP.checkOverlap(list) do
		table.insert(violations, v)
	end
end
print("overlap rule violations:", #violations)
for _, v in violations do
	print("  " .. v)
end
for l = 1, 5 do
	print("sci upgrade Common lvl", l, E.scientistUpgradeCost("Common", l, S))
end
for c = 1, 3 do
	print("hire cost with", c, E.hireCost(c, S))
end

-- v0.3: region loot tables and a rough rewards-per-hour model (ZONE_BALANCE.md)
local LT = require("../src/shared/Config/LootTables")
local WC = require("../src/shared/Config/WorldConfig")
local WL = require("../src/shared/Logic/WorldLogic")
local income = {}
for _, id in R.Order do
	income[id] = R.Rarities[id].BaseIncome
end
print("\n== Capsule tables: expected mutant base income per capsule (coins/s) ==")
for _, source in { "WorldCapsule", "EnemyDrop", "Guardian" } do
	for _, region in WC.RegionOrder do
		print(string.format("%-13s %s  %.2f", source, region, WL.expectedValue(LT[source][region], income)))
	end
end
for _, source in { "MiniBoss", "Boss", "Quest", "QuestParkour", "Hidden", "Event" } do
	print(string.format("%-13s    %.2f", source, WL.expectedValue(LT[source], income)))
end
print("\n== Rewards per hour (world capsules; provisional trip times, 16-player competition) ==")
print("region  capacity  trip(s)  found  death%  capsules/h  income-added/h (coins/s per hour)")
local trips = { A = 90, B = 130, C = 170 }
local found = { A = 2, B = 2, C = 2 }
local deaths = { A = 0.05, B = 0.12, C = 0.2 }
for _, region in WC.RegionOrder do
	for _, capacity in { 1, 3 } do
		local capsules, value = WL.rewardsPerHour({
			TripSeconds = trips[region],
			Capacity = capacity,
			FoundPerTrip = found[region] + capacity - 1,
			DeathChance = deaths[region],
			LossOnDeath = 1 / capacity, -- "OneRandom": one carried capsule lost per death
			ValuePerCapsule = WL.expectedValue(LT.WorldCapsule[region], income),
		})
		print(
			string.format(
				"%s       %d         %d      %d      %d     %.1f        %.1f",
				region,
				capacity,
				trips[region],
				math.min(capacity, found[region] + capacity - 1),
				deaths[region] * 100,
				capsules,
				value
			)
		)
	end
end
print("\n== Region scaling ==")
for _, region in WC.RegionOrder do
	local s = WC.RegionScaling[region]
	print(
		string.format(
			"%s HP x%.2f  dmg x%.2f  XP x%.2f  density x%.2f  loot x%.2f",
			region,
			s.Health,
			s.Damage,
			s.Xp,
			s.Density,
			s.Loot
		)
	)
end
