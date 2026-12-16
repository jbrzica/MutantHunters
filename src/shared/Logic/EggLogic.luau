--!strict
--[[
	EggLogic (pure logic)
	=====================
	Mystery / Exiled eggs in the player's saved collection (DataSchema v3):
	  data.Collection = {
	    Eggs  = { [eggId] = { Id, Type, ObtainedAt, Source } },   -- unopened eggs (secured on receipt)
	    Index = { [speciesName] = count },                       -- creatures ever hatched (collection book)
	  }
	Exactly-once: grant() creates ONE egg with a new unique id; open() removes that egg and adds ONE
	mutant in the same step (pure code, no yields), so an egg can't hatch twice or vanish.
	"Exiled" is the mutant's Family, never a rarity.
	No Roblox APIs and no require(): configs and randomness are passed in.
]]

local EggLogic = {}

function EggLogic.defaultCollection(): any
	return { Eggs = {}, Index = {} }
end

function EggLogic.repair(data: any, eggConfig: any): number
	local fixes = 0
	if type(data.Collection) ~= "table" then
		data.Collection = EggLogic.defaultCollection()
		fixes += 1
	end
	for _, key in { "Eggs", "Index" } do
		if type(data.Collection[key]) ~= "table" then
			data.Collection[key] = {}
			fixes += 1
		end
	end
	local cleaned = {}
	for id, egg in data.Collection.Eggs do
		if type(egg) == "table" and type(id) == "string" and eggConfig.Eggs[egg.Type] then
			egg.Id = id
			cleaned[id] = egg
		else
			fixes += 1 -- unknown egg type: dropped (it could never be opened)
		end
	end
	data.Collection.Eggs = cleaned
	return fixes
end

function EggLogic.count(data: any): number
	local n = 0
	for _ in data.Collection.Eggs do
		n += 1
	end
	return n
end

-- Adds one egg. Returns (ok, reasonOrId).
function EggLogic.grant(
	data: any,
	eggConfig: any,
	eggType: string,
	id: string,
	now: number,
	source: string
): (boolean, string)
	if not eggConfig.Eggs[eggType] then
		return false, "UnknownEgg"
	end
	if data.Collection.Eggs[id] then
		return false, "DuplicateId"
	end
	if EggLogic.count(data) >= eggConfig.MaxStoredEggs then
		return false, "Full"
	end
	data.Collection.Eggs[id] = { Id = id, Type = eggType, ObtainedAt = now, Source = source }
	return true, id
end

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

--[[
	Hatches an egg. configs = { Egg = EggConfig, Rarity = RarityConfig, Biome = BiomeConfig }.
	rollMutation(luck) returns a mutation id (the server uses MutantLogic.getMutationWeights).
	Returns (mutant, "Ok") or (nil, reason). On success the egg is removed and the mutant added.
]]
function EggLogic.open(
	data: any,
	eggId: string,
	configs: any,
	rng: () -> number,
	rollMutation: (number) -> string,
	mutantId: string,
	now: number
): (any?, string)
	local egg = data.Collection.Eggs[eggId]
	if not egg then
		return nil, "NoSuchEgg"
	end
	local def = configs.Egg.Eggs[egg.Type]
	if not def then
		return nil, "UnknownEgg"
	end
	if data.Mutants[mutantId] then
		return nil, "DuplicateId"
	end
	local rarity = pickWeighted(configs.Rarity.Order, def.Weights, rng())
	local pool = configs.Egg.Species[def.Pool] or {}
	local species = pool[math.floor(math.clamp(rng(), 0, 0.9999999999) * math.max(1, #pool)) + 1]
	local tier = configs.Egg.Tier
	local rarityInfo = configs.Rarity.Rarities[rarity]
	local tierInfo = configs.Biome.Tiers[tier]
	local mutant = {
		Id = mutantId,
		Species = if species then species.Name else "Unknown Mutant",
		Rarity = rarity,
		Tier = tier,
		Mutation = rollMutation(def.MutationLuck or 1),
		BaseIncome = rarityInfo.BaseIncome * tierInfo.ValueMultiplier,
		Placed = false,
		Slot = nil,
		CreatedAt = now,
		Family = def.Family,
		FromEgg = egg.Type,
	} :: any
	-- v4: give the hatchling a catalog species (configs.Species = SpeciesConfig). Exiled eggs hatch
	-- one of the 4 Exiled species; other eggs map their creature to the catalog by name.
	local speciesConfig = configs.Species
	if speciesConfig then
		local speciesId: string
		if def.Family == "Exiled" and #speciesConfig.ExiledPool > 0 then
			local list = speciesConfig.ExiledPool
			speciesId = list[math.floor(math.clamp(rng(), 0, 0.9999999999) * #list) + 1]
		else
			speciesId = speciesConfig.LegacyNames[mutant.Species] or speciesConfig.TierPools[tier][1]
		end
		local info = speciesConfig.Species[speciesId]
		mutant.LegacyName = mutant.Species
		mutant.SpeciesId = speciesId
		mutant.Species = info.Name
		mutant.Origin = info.Origin
		mutant.Production = info.Production
		mutant.Level = 1
		mutant.Xp = 0
		mutant.Stage = 1
		mutant.Favorite = false
	end
	-- the state change: remove the egg and add the mutant together
	data.Collection.Eggs[eggId] = nil
	data.Mutants[mutantId] = mutant
	local indexKey = mutant.SpeciesId or mutant.Species -- v4: the index is keyed by species id
	data.Collection.Index[indexKey] = (data.Collection.Index[indexKey] or 0) + 1
	return mutant, "Ok"
end

-- Finds the species info (color/scale) for any egg creature, or nil.
function EggLogic.findSpecies(eggConfig: any, name: string): any?
	for _, pool in eggConfig.Species do
		for _, species in pool do
			if species.Name == name then
				return species
			end
		end
	end
	return nil
end

return EggLogic
