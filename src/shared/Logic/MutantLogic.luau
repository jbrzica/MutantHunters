--!strict
--[[
	MutantLogic (pure logic)
	========================
	Creating mutants from capsules, lab slot placement, income and sell values.

	`configs` is a table: { Rarity = RarityConfig, Biome = BiomeConfig, Mutant = MutantConfig }
]]

export type Mutant = {
	Id: string,
	Species: string,
	Rarity: string,
	Tier: number,
	Mutation: string,
	BaseIncome: number, -- rarity base income * tier multiplier (mutation multiplier applied when paid)
	Placed: boolean,
	Slot: number?,
	CreatedAt: number,
}

export type Configs = { Rarity: any, Biome: any, Mutant: any }

local MutantLogic = {}

-- Weighted pick that only depends on its arguments (copy of WeightedRandom.pick, kept local so
-- this pure module needs no require()).
local function pickWeighted(order: { string }, weights: { [string]: number }, r: number): string
	local total = 0
	for _, id in order do
		total += math.max(0, weights[id] or 0)
	end
	local target = math.clamp(r, 0, 0.9999999999) * total
	local running = 0
	local last = order[1]
	for _, id in order do
		local w = math.max(0, weights[id] or 0)
		if w > 0 then
			running += w
			last = id
			if target < running then
				return id
			end
		end
	end
	return last
end

-- Mutation weights after scientist luck is applied.
function MutantLogic.getMutationWeights(luck: number, mutantConfig: any): { [string]: number }
	local weights: { [string]: number } = {}
	local safeLuck = if luck ~= luck or luck < 1 then 1 else luck
	for _, id in mutantConfig.MutationOrder do
		local info = mutantConfig.Mutations[id]
		weights[id] = info.Weight * (safeLuck ^ ((info.Index - 1) * mutantConfig.LuckExponentPerStep))
	end
	return weights
end

function MutantLogic.getSpeciesList(tier: number, rarity: string, mutantConfig: any): { any }
	local tierSpecies = mutantConfig.Species[tier] or mutantConfig.Species[1]
	local list = tierSpecies[rarity] or mutantConfig.Species[1][rarity]
	return list or {}
end

--[[
	Rolls a new mutant for a capsule. `rng` returns numbers in [0, 1).
	The capsule's rarity becomes the mutant's rarity. Species and mutation are random.
]]
function MutantLogic.roll(
	capsule: { Rarity: string, Tier: number },
	luck: number,
	rng: () -> number,
	configs: Configs,
	id: string,
	now: number
): Mutant
	local speciesList = MutantLogic.getSpeciesList(capsule.Tier, capsule.Rarity, configs.Mutant)
	local speciesIndex = math.floor(math.clamp(rng(), 0, 0.9999999999) * math.max(1, #speciesList)) + 1
	local species = speciesList[speciesIndex]
	local mutation =
		pickWeighted(configs.Mutant.MutationOrder, MutantLogic.getMutationWeights(luck, configs.Mutant), rng())
	local rarityInfo = configs.Rarity.Rarities[capsule.Rarity] or configs.Rarity.Rarities.Common
	local tierInfo = configs.Biome.Tiers[capsule.Tier] or configs.Biome.Tiers[1]
	return {
		Id = id,
		Species = if species then species.Name else "Unknown Mutant",
		Rarity = capsule.Rarity,
		Tier = capsule.Tier,
		Mutation = mutation,
		BaseIncome = rarityInfo.BaseIncome * tierInfo.ValueMultiplier,
		Placed = false,
		Slot = nil,
		CreatedAt = now,
	}
end

-- Coins per second this mutant earns while placed.
function MutantLogic.getIncome(mutant: Mutant, mutantConfig: any): number
	local mutation = mutantConfig.Mutations[mutant.Mutation]
	local multiplier = if mutation then mutation.IncomeMultiplier else 1
	return mutant.BaseIncome * multiplier
end

-- Total coins per second from all PLACED mutants.
function MutantLogic.getTotalIncome(mutants: { [string]: Mutant }, mutantConfig: any): number
	local total = 0
	for _, mutant in mutants do
		if mutant.Placed then
			total += MutantLogic.getIncome(mutant, mutantConfig)
		end
	end
	return total
end

function MutantLogic.getSellValue(mutant: Mutant, mutantConfig: any, sellIncomeSeconds: number): number
	return math.floor(MutantLogic.getIncome(mutant, mutantConfig) * sellIncomeSeconds)
end

-- Lowest free display slot (1..slotCount) or nil if all are taken.
function MutantLogic.findFreeSlot(mutants: { [string]: Mutant }, slotCount: number): number?
	local used: { [number]: boolean } = {}
	for _, mutant in mutants do
		if mutant.Placed and mutant.Slot then
			used[mutant.Slot] = true
		end
	end
	for slot = 1, slotCount do
		if not used[slot] then
			return slot
		end
	end
	return nil
end

function MutantLogic.countPlaced(mutants: { [string]: Mutant }): number
	local count = 0
	for _, mutant in mutants do
		if mutant.Placed then
			count += 1
		end
	end
	return count
end

-- Places a mutant in the lab. Returns (true, slot) or (false, reason).
function MutantLogic.place(
	mutants: { [string]: Mutant },
	mutantId: string,
	slotCount: number
): (boolean, string | number)
	local mutant = mutants[mutantId]
	if not mutant then
		return false, "NoSuchMutant"
	end
	if mutant.Placed then
		return false, "AlreadyPlaced"
	end
	local slot = MutantLogic.findFreeSlot(mutants, slotCount)
	if not slot then
		return false, "NoFreeSlot"
	end
	mutant.Placed = true
	mutant.Slot = slot
	return true, slot
end

function MutantLogic.unplace(mutants: { [string]: Mutant }, mutantId: string): (boolean, string)
	local mutant = mutants[mutantId]
	if not mutant then
		return false, "NoSuchMutant"
	end
	if not mutant.Placed then
		return false, "NotPlaced"
	end
	mutant.Placed = false
	mutant.Slot = nil
	return true, "Ok"
end

--[[
	Fixes slot problems in loaded data: duplicate slots, slots outside 1..slotCount, placed without slot.
	Mutants that cannot get a slot are unplaced (never deleted). Returns the number of fixes.
]]
function MutantLogic.repairSlots(mutants: { [string]: Mutant }, slotCount: number): number
	local fixes = 0
	local list: { Mutant } = {}
	for _, mutant in mutants do
		if mutant.Placed then
			table.insert(list, mutant)
		end
	end
	table.sort(list, function(a: Mutant, b: Mutant): boolean
		return a.Id < b.Id
	end)
	local used: { [number]: boolean } = {}
	local needSlot: { Mutant } = {}
	for _, mutant in list do
		local slot = mutant.Slot
		if slot == nil or slot < 1 or slot > slotCount or slot % 1 ~= 0 or used[slot] then
			table.insert(needSlot, mutant)
		else
			used[slot] = true
		end
	end
	for _, mutant in needSlot do
		fixes += 1
		local free: number? = nil
		for slot = 1, slotCount do
			if not used[slot] then
				free = slot
				break
			end
		end
		if free then
			used[free] = true
			mutant.Slot = free
		else
			mutant.Placed = false
			mutant.Slot = nil
		end
	end
	return fixes
end

return MutantLogic
