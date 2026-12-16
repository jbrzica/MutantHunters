--!strict
--[[
	MutantLogic (pure logic)
	========================
	Creating mutants from capsules, lab slot placement, income and sell values.

	`configs` is a table: { Rarity = RarityConfig, Biome = BiomeConfig, Mutant = MutantConfig,
	                        Species = SpeciesConfig }

	v4 identity (kept SEPARATE on purpose): SpeciesId, Rarity, Tier, Origin ("Standard"/"Exiled"),
	Stage (1..3), Level (1..20), Mutation, unique Id. "Placed" = assigned to a lab income station.
	A mutant is in exactly one place: Storage, Lab (Placed) or Team (data.Team, see TeamLogic).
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
	-- v4
	SpeciesId: string?,
	Level: number?,
	Xp: number?,
	Stage: number?,
	Favorite: boolean?,
	Origin: string?,
	Production: number?, -- species production trait copied at creation (bounded 0.8..1.4)
}

export type Configs = { Rarity: any, Biome: any, Mutant: any, Species: any? }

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
	local speciesConfig = configs.Species
	local pool = if speciesConfig then (speciesConfig.TierPools[capsule.Tier] or speciesConfig.TierPools[1]) else {}
	local speciesIndex = math.floor(math.clamp(rng(), 0, 0.9999999999) * math.max(1, #pool)) + 1
	local speciesId = pool[speciesIndex]
	local species = if speciesId and speciesConfig then speciesConfig.Species[speciesId] else nil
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
		SpeciesId = speciesId,
		Level = 1,
		Xp = 0,
		Stage = 1,
		Favorite = false,
		Origin = if species then species.Origin else "Standard",
		Production = if species then species.Production else 1,
	}
end

-- Species id for an old (v0.1-v0.3) species name; unknown names get a species of the same tier.
function MutantLogic.speciesIdFor(name: string?, tier: number?, speciesConfig: any): string
	if type(name) == "string" and speciesConfig.LegacyNames[name] then
		return speciesConfig.LegacyNames[name]
	end
	if type(name) == "string" then
		for id, info in speciesConfig.Species do
			if info.Name == name then
				return id
			end
		end
	end
	local pool = speciesConfig.TierPools[math.clamp(math.floor(tonumber(tier) or 1), 1, 4)]
	return pool[1]
end

-- v4 upgrade: Collection.Index was keyed by species NAME; it becomes keyed by species ID.
function MutantLogic.remapIndex(data: any, speciesConfig: any)
	local old = data.Collection and data.Collection.Index
	if type(old) ~= "table" then
		return
	end
	local new: { [string]: number } = {}
	for key, count in old do
		if type(key) == "string" and type(count) == "number" and count > 0 then
			local id = if speciesConfig.Species[key] then key else MutantLogic.speciesIdFor(key, 1, speciesConfig)
			new[id] = (new[id] or 0) + math.floor(count)
		end
	end
	data.Collection.Index = new
end

--[[
	Fills / repairs the v4 fields of one mutant (migration + every load). Never deletes anything.
	Out-of-range numbers are clamped. Returns the number of fixes.
]]
function MutantLogic.repairV4(mutant: any, speciesConfig: any, growth: any): number
	local fixes = 0
	if type(mutant.SpeciesId) ~= "string" or not speciesConfig.Species[mutant.SpeciesId] then
		mutant.LegacyName = mutant.LegacyName or mutant.Species
		mutant.SpeciesId = MutantLogic.speciesIdFor(mutant.Species, mutant.Tier, speciesConfig)
		fixes += 1
	end
	local species = speciesConfig.Species[mutant.SpeciesId]
	if mutant.Species ~= species.Name then
		mutant.Species = species.Name -- the display name always follows the species id
		fixes += 1
	end
	local function int(field: string, default: number, min: number, max: number)
		local v = mutant[field]
		if type(v) ~= "number" or v ~= v then
			mutant[field] = default
			fixes += 1
		else
			local c = math.clamp(math.floor(v), min, max)
			if c ~= v then
				mutant[field] = c
				fixes += 1
			end
		end
	end
	int("Level", 1, 1, growth.MaxLevel)
	int("Xp", 0, 0, 1e9)
	int("Stage", 1, 1, 3)
	if type(mutant.Favorite) ~= "boolean" then
		mutant.Favorite = false
		fixes += 1
	end
	if mutant.Origin ~= "Standard" and mutant.Origin ~= "Exiled" then
		mutant.Origin = species.Origin
		fixes += 1
	end
	if type(mutant.Production) ~= "number" or mutant.Production ~= mutant.Production then
		mutant.Production = species.Production
		fixes += 1
	end
	mutant.Production = math.clamp(mutant.Production, 0.8, 1.4)
	return fixes
end

--[[
	BaseIncome is derived data (rarity base income x tier value multiplier) that is also saved on the
	mutant. When the economy is retuned, the load pipeline calls this so every saved mutant follows
	the current numbers. Returns 1 if it changed the value, else 0.
]]
function MutantLogic.syncBaseIncome(mutant: any, rarityConfig: any, biomeConfig: any): number
	local rarityInfo = rarityConfig.Rarities[mutant.Rarity]
	local tierInfo = biomeConfig.Tiers[mutant.Tier]
	if not rarityInfo or not tierInfo then
		return 0
	end
	local expected = rarityInfo.BaseIncome * tierInfo.ValueMultiplier
	if mutant.BaseIncome ~= expected then
		mutant.BaseIncome = expected
		return 1
	end
	return 0
end

-- Coins per second this mutant earns while placed.
-- Includes mutation, the species production trait and level/stage growth (all bounded).
function MutantLogic.getIncome(mutant: Mutant, mutantConfig: any): number
	local mutation = mutantConfig.Mutations[mutant.Mutation]
	local multiplier = if mutation then mutation.IncomeMultiplier else 1
	local production = math.clamp(tonumber(mutant.Production) or 1, 0.8, 1.4)
	local growth = mutantConfig.Growth
	local growthMultiplier = 1
	if growth then
		local level = math.clamp(tonumber(mutant.Level) or 1, 1, growth.MaxLevel)
		local stage = math.clamp(tonumber(mutant.Stage) or 1, 1, 3)
		growthMultiplier = (1 + growth.IncomePerLevel * (level - 1)) * growth.StageIncome[stage]
	end
	return mutant.BaseIncome * multiplier * production * growthMultiplier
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
