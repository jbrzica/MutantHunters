--!strict
-- Decide which two laboratory interiors to draw without flicker at the boundary between plots.
-- Each generated lab has a unique numeric index and each tagged model occurs once per scan.
local LabVisibility = {}
export type Candidate = { id: number, distance: number, shown: boolean }
local function score(c: Candidate): number
	return c.distance - (if c.shown then 3 else 0)
end

function LabVisibility.nearest(candidates: { Candidate }): { number }
	local valid: { Candidate } = {}
	for _, c in candidates do
		-- An existing lab is retained further out than the distance at which it first appears.
		if c.distance >= 0 and c.distance < (if c.shown then 56 else 46) then
			table.insert(valid, c)
		end
	end
	table.sort(valid, function(a: Candidate, b: Candidate): boolean
		local da, db = score(a), score(b)
		if da ~= db then
			return da < db
		end
		-- A new candidate must be at least three studs closer to displace an existing one.
		if a.shown ~= b.shown then
			return not a.shown
		end
		return a.id < b.id
	end)
	local result: { number } = {}
	for i = 1, math.min(2, #valid) do
		table.insert(result, valid[i].id)
	end
	return result
end
return LabVisibility
