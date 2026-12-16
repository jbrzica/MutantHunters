--!strict
--[[
	MutantGrowth (pure logic)
	=========================
	Mutant levels, XP, training and evolution (stages 1..3), and the growth multipliers used for
	lab income and PvE companion power. `growth` = MutantConfig.Growth.

	Every function either only reads, or checks everything first and then changes the mutant in one
	step (no partial changes), so services can call it right after validation without yielding.
]]

local MutantGrowth = {}

-- XP needed to go from `level` to level + 1 (math.huge at max level).
function MutantGrowth.xpToNext(level: number, growth: any): number
	if level >= growth.MaxLevel then
		return math.huge
	end
	return math.floor(growth.XpBase * math.max(1, level) ^ growth.XpExponent)
end

-- Total XP from level 1 to `level` (used by tests and the balance report).
function MutantGrowth.totalXpTo(level: number, growth: any): number
	local total = 0
	for l = 1, math.min(level, growth.MaxLevel) - 1 do
		total += MutantGrowth.xpToNext(l, growth)
	end
	return total
end

--[[
	Adds XP and levels the mutant up (several levels at once if needed). XP above max level is
	discarded. Returns the number of levels gained. Negative / NaN amounts are ignored.
]]
function MutantGrowth.addXp(mutant: any, amount: number, growth: any): number
	if type(amount) ~= "number" or amount ~= amount or amount <= 0 then
		return 0
	end
	local level = mutant.Level or 1
	if level >= growth.MaxLevel then
		mutant.Xp = 0
		return 0
	end
	local xp = (mutant.Xp or 0) + math.floor(amount)
	local gained = 0
	while level < growth.MaxLevel do
		local need = MutantGrowth.xpToNext(level, growth)
		if xp < need then
			break
		end
		xp -= need
		level += 1
		gained += 1
	end
	if level >= growth.MaxLevel then
		xp = 0
	end
	mutant.Level = level
	mutant.Xp = xp
	return gained
end

-- Coins for one training session (scales with tier value and level).
function MutantGrowth.trainCost(mutant: any, growth: any, tierMultiplier: number): number
	return math.floor(growth.TrainCoins * tierMultiplier * (1 + (mutant.Level or 1) / 5))
end

-- Requirements of the NEXT evolution, or nil when already stage 3.
function MutantGrowth.nextEvolution(mutant: any, growth: any): any?
	return growth.Evolution[(mutant.Stage or 1) + 1]
end

--[[
	Can this mutant evolve now? materials = data.Materials. Returns (ok, reason, coinCost).
	Reasons: "MaxStage" | "Level" | "Materials" | "Coins" | "Ok"
]]
function MutantGrowth.canEvolve(
	mutant: any,
	materials: { [string]: number },
	coins: number,
	growth: any,
	tierMultiplier: number
): (boolean, string, number)
	local req = MutantGrowth.nextEvolution(mutant, growth)
	if not req then
		return false, "MaxStage", 0
	end
	local cost = math.floor(req.Coins * tierMultiplier)
	if (mutant.Level or 1) < req.Level then
		return false, "Level", cost
	end
	if (materials[req.Material] or 0) < req.Amount then
		return false, "Materials", cost
	end
	if coins < cost then
		return false, "Coins", cost
	end
	return true, "Ok", cost
end

--[[
	Takes the catalysts and raises the stage. Call ONLY after canEvolve said ok and the coins were
	paid (the server pays through EconomyService:TrySpend, the only place that changes coins).
]]
function MutantGrowth.consumeEvolution(materials: { [string]: number }, mutant: any, growth: any)
	local req = MutantGrowth.nextEvolution(mutant, growth) :: any
	materials[req.Material] -= req.Amount
	if materials[req.Material] <= 0 then
		materials[req.Material] = nil
	end
	mutant.Stage = (mutant.Stage or 1) + 1
end

-- Whole evolution on plain data (pays coins too). Used by tests/tools; the server uses the two steps.
function MutantGrowth.evolve(data: any, mutant: any, growth: any, tierMultiplier: number): (boolean, string)
	local ok, reason, cost = MutantGrowth.canEvolve(mutant, data.Materials, data.Coins, growth, tierMultiplier)
	if not ok then
		return false, reason
	end
	data.Coins -= cost
	MutantGrowth.consumeEvolution(data.Materials, mutant, growth)
	return true, "Ok"
end

-- Lab income multiplier from level + stage.
function MutantGrowth.incomeMultiplier(mutant: any, growth: any): number
	local level = math.clamp(mutant.Level or 1, 1, growth.MaxLevel)
	local stage = math.clamp(mutant.Stage or 1, 1, 3)
	return (1 + growth.IncomePerLevel * (level - 1)) * growth.StageIncome[stage]
end

-- PvE companion power multiplier from level + stage.
function MutantGrowth.powerMultiplier(mutant: any, growth: any): number
	local level = math.clamp(mutant.Level or 1, 1, growth.MaxLevel)
	local stage = math.clamp(mutant.Stage or 1, 1, 3)
	return (1 + growth.PowerPerLevel * (level - 1)) * growth.StagePower[stage]
end

return MutantGrowth
