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
local tot = 0
for l = 1, 20 do
	tot += P.xpToNext(l, PC)
	if l % 5 == 0 or l < 4 then
		print("lvl", l, "xpToNext", P.xpToNext(l, PC), "cum", tot)
	end
end
for l = 1, 5 do
	print("sci upgrade Common lvl", l, E.scientistUpgradeCost("Common", l, S))
end
for c = 1, 3 do
	print("hire cost with", c, E.hireCost(c, S))
end
