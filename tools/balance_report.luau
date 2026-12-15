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
for _, list in EQ.Catalog do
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
