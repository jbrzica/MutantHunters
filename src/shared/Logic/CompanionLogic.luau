--!strict
--[[
	CompanionLogic (pure)
	=====================
	What a player's mutant team adds in PvE, and where each creature stands in the formation.
	No Roblox APIs: tested with the plain luau CLI (tests/Companion.spec.luau).

	summarize(mutants, configs) -> Summary
	  mutants  = the team's mutant records (in team order)
	  configs  = { Companion, Species, Growth, Rarity, Biome }
	formationOffset(index, count, radius) -> (x, z)  local offset behind the hunter (-Z is forward)
]]

local CompanionLogic = {}

export type Member = { Id: string, SpeciesId: string, Role: string, Power: number, Weight: number }
export type Summary = {
	Count: number,
	Dps: number, -- team damage per second (already includes boost and diversity)
	Guard: number, -- 0..GuardCap
	HealPerSecond: number, -- fraction of max health, 0..HealCap
	Boost: number, -- 0..BoostCap (also applies to the hunter's own hits)
	Range: number, -- target range in studs
	Roles: { [string]: number },
	DistinctRoles: number,
	Members: { Member },
}

local function rarityIndex(rarity: string, rarityConfig: any): number
	local info = rarityConfig.Rarities[rarity]
	return if info then info.Index else 1
end

-- Raw power of one mutant (before diminishing returns).
function CompanionLogic.power(mutant: any, configs: any): number
	local cfg = configs.Companion
	local growth = configs.Growth
	local level = math.clamp(tonumber(mutant.Level) or 1, 1, growth.MaxLevel)
	local stage = math.clamp(tonumber(mutant.Stage) or 1, 1, 3)
	local growthMultiplier = (1 + growth.PowerPerLevel * (level - 1)) * growth.StagePower[stage]
	local tier = math.clamp(math.floor(tonumber(mutant.Tier) or 1), 1, #cfg.TierPower)
	local rarity = 1 + (rarityIndex(mutant.Rarity, configs.Rarity) - 1) * cfg.RarityStep
	return cfg.BasePower * rarity * cfg.TierPower[tier] * growthMultiplier
end

function CompanionLogic.summarize(mutants: { any }, configs: any): Summary
	local cfg = configs.Companion
	local members: { Member } = {}
	for _, mutant in mutants do
		local species = configs.Species.Species[mutant.SpeciesId]
		if species then
			table.insert(members, {
				Id = mutant.Id,
				SpeciesId = mutant.SpeciesId,
				Role = species.Role,
				Power = CompanionLogic.power(mutant, configs),
				Weight = 0,
			})
		end
	end
	-- Strongest first; ties by id so the result never depends on table order.
	table.sort(members, function(a: Member, b: Member): boolean
		if a.Power ~= b.Power then
			return a.Power > b.Power
		end
		return a.Id < b.Id
	end)

	local dps, guard, heal, boost, range = 0, 0, 0, 0, 0
	local roles: { [string]: number } = {}
	local distinct = 0
	for k, member in members do
		local w = cfg.Diminish ^ (k - 1)
		member.Weight = w
		if not roles[member.Role] then
			distinct += 1
		end
		roles[member.Role] = (roles[member.Role] or 0) + 1
		dps += member.Power * w * (cfg.RoleDamage[member.Role] or 0)
		if member.Role == "Tank" then
			guard += cfg.TankGuard * w
		elseif member.Role == "Healer" then
			heal += cfg.HealerHeal * w
		elseif member.Role == "Support" then
			boost += cfg.SupportBoost * w
		elseif member.Role == "Scout" then
			range += cfg.ScoutRange * w
		end
	end
	guard = math.min(guard, cfg.GuardCap)
	heal = math.min(heal, cfg.HealCap)
	boost = math.min(boost, cfg.BoostCap)
	range = math.min(range, cfg.ScoutRangeCap)
	local diversity = 1 + math.min(cfg.DiversityBonus * math.max(0, distinct - 1), cfg.DiversityCap)
	return {
		Count = #members,
		Dps = dps * (1 + boost) * diversity,
		Guard = guard,
		HealPerSecond = heal,
		Boost = boost,
		Range = cfg.BaseRange + range,
		Roles = roles,
		DistinctRoles = distinct,
		Members = members,
	}
end

--[[
	Formation: an arc behind the hunter, wider rows for big teams. Deterministic, so every client
	places the same creature in the same spot. Returns local (x, z); +z is behind the hunter.
]]
function CompanionLogic.formationOffset(index: number, count: number, radius: number): (number, number)
	local perRow = 5
	local rowIndex = math.floor((index - 1) / perRow)
	local inRow = math.min(perRow, count - rowIndex * perRow)
	local slot = (index - 1) % perRow
	local spread = math.rad(100) -- degrees of arc per row
	local angle = if inRow <= 1 then 0 else -spread / 2 + spread * slot / (inRow - 1)
	local r = radius + rowIndex * 3.5
	return math.sin(angle) * r, math.cos(angle) * r
end

return CompanionLogic
