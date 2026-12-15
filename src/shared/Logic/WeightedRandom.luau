--!strict
--[[
	WeightedRandom (pure logic)
	===========================
	Picks a random entry where each entry has a weight. Higher weight = more likely.

	PURE MODULE RULES (apply to every file in Shared/Logic):
	  - No Roblox APIs (no Instance, Vector3, game, workspace...).
	  - No require() calls. Configuration is passed in as arguments.
	  - Randomness is passed in as a number r in [0, 1) or as a function that returns one.
	This lets the automated tests in /tests run these files outside Roblox Studio.

	Example:
	  local id = WeightedRandom.pick({"Common", "Rare"}, {Common = 90, Rare = 10}, 0.95) --> "Rare"
]]

local WeightedRandom = {}

--[[
	Applies luck to a list of weights. Entry at position i (1-based, in `order`) is multiplied by
	luck ^ ((i - 1) * exponentPerStep). Returns a NEW table; the input is not modified.
]]
function WeightedRandom.applyLuck(
	order: { string },
	weights: { [string]: number },
	luck: number,
	exponentPerStep: number
): { [string]: number }
	local result: { [string]: number } = {}
	local safeLuck = if luck ~= luck or luck < 1 then 1 else luck -- NaN or < 1 -> no luck
	for index, id in order do
		local base = weights[id] or 0
		result[id] = base * (safeLuck ^ ((index - 1) * exponentPerStep))
	end
	return result
end

-- Returns the probability (0..1) of each id. Useful for UI and tests.
function WeightedRandom.probabilities(order: { string }, weights: { [string]: number }): { [string]: number }
	local total = 0
	for _, id in order do
		total += math.max(0, weights[id] or 0)
	end
	local result: { [string]: number } = {}
	for _, id in order do
		result[id] = if total > 0 then math.max(0, weights[id] or 0) / total else 0
	end
	return result
end

--[[
	Picks an id. `r` must be a number in [0, 1). Entries with weight <= 0 are never picked.
	Returns nil only if every weight is 0.
]]
function WeightedRandom.pick(order: { string }, weights: { [string]: number }, r: number): string?
	local total = 0
	for _, id in order do
		total += math.max(0, weights[id] or 0)
	end
	if total <= 0 then
		return nil
	end
	local target = math.clamp(r, 0, 0.9999999999) * total
	local running = 0
	local lastValid: string? = nil
	for _, id in order do
		local w = math.max(0, weights[id] or 0)
		if w > 0 then
			running += w
			lastValid = id
			if target < running then
				return id
			end
		end
	end
	return lastValid -- floating point safety net
end

-- Picks a random element from an array. `r` in [0, 1).
function WeightedRandom.pickFromArray<T>(array: { T }, r: number): T?
	local count = #array
	if count == 0 then
		return nil
	end
	local index = math.floor(math.clamp(r, 0, 0.9999999999) * count) + 1
	return array[index]
end

return WeightedRandom
