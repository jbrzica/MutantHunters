--!strict
--[[
	CapsuleLossPolicy (pure logic)
	==============================
	Decides WHICH carried (unsecured) capsules drop when a player dies.

	PROVISIONAL: the developers have not decided the final rule. The active policy is set in
	PvPConfig.DeathCapsuleLoss. Supported policies:
	  "OneRandom"  - one randomly chosen capsule (temporary default)
	  "Percentage" - Percent of the carried capsules, rounded by Rounding ("Up" | "Down" | "Nearest"),
	                 at least MinimumDrop (if anything is carried), never more than all of them
	  "All"        - every carried capsule

	Only carried capsules can ever be lost. Backpacks, weapons, armor, enchantments, mutants, coins,
	scientists and progression are never touched by this module.
]]

export type PolicyConfig = {
	Policy: string,
	Percent: number?,
	Rounding: string?,
	MinimumDrop: number?,
	-- Deaths with no damage from an enemy or player in the last RecentDamageSeconds (character
	-- reset, self-kill exploits) use this policy instead. Stops "reset = free trip home".
	UnattributedDeathPolicy: string?,
	RecentDamageSeconds: number?,
}

local CapsuleLossPolicy = {}

CapsuleLossPolicy.Policies = { "OneRandom", "Percentage", "All" }

-- How many of `carriedCount` capsules drop under this policy.
function CapsuleLossPolicy.countToDrop(carriedCount: number, policy: PolicyConfig): number
	if carriedCount <= 0 then
		return 0
	end
	local kind = policy.Policy
	if kind == "All" then
		return carriedCount
	elseif kind == "Percentage" then
		local percent = math.clamp(tonumber(policy.Percent) or 0, 0, 1)
		local raw = carriedCount * percent
		local count
		if policy.Rounding == "Down" then
			count = math.floor(raw + 1e-9)
		elseif policy.Rounding == "Nearest" then
			count = math.floor(raw + 0.5)
		else -- "Up" (default)
			count = math.ceil(raw - 1e-9)
		end
		count = math.max(count, math.max(0, math.floor(policy.MinimumDrop or 0)))
		return math.clamp(count, 0, carriedCount)
	end
	-- "OneRandom" and any unknown value fall back to the safe v0.1 behaviour: one capsule.
	return 1
end

--[[
	Picks the capsule ids to drop. `rng` returns numbers in [0, 1). Picks are random and never repeat.
	Returns a new list; `carriedIds` is not modified.
]]
function CapsuleLossPolicy.select(carriedIds: { string }, policy: PolicyConfig, rng: () -> number): { string }
	local count = CapsuleLossPolicy.countToDrop(#carriedIds, policy)
	local pool = table.clone(carriedIds)
	local chosen: { string } = {}
	for _ = 1, count do
		local index = math.clamp(math.floor(rng() * #pool) + 1, 1, #pool)
		table.insert(chosen, table.remove(pool, index) :: string)
	end
	return chosen
end

--[[
	The policy to use for one death. `secondsSinceDamage` = time since the player last took damage
	from an enemy or a player (math.huge if never). A death without recent damage (reset button,
	exploit that kills your own character) uses UnattributedDeathPolicy when it is set.
]]
function CapsuleLossPolicy.forDeath(policy: PolicyConfig, secondsSinceDamage: number): PolicyConfig
	local fallback = policy.UnattributedDeathPolicy
	local window = policy.RecentDamageSeconds or 0
	if fallback and window > 0 and secondsSinceDamage > window then
		local copy = table.clone(policy)
		copy.Policy = fallback
		return copy
	end
	return policy
end

return CapsuleLossPolicy
