--!strict
--[[
	TeamLogic (pure logic)
	======================
	The BACKPACK LOADOUT: which owned mutants are in the PvE combat team.

	Saved data (DataSchema v4): data.Team = { mutantId, mutantId, ... }  (ordered, max 10)
	The equipped backpack's Capacity is the number of team slots (BackpackLogic.getCapacity).

	Rules (all checked on the server, the client only sends a list of ids):
	  * every id must be an owned mutant, at most once (copies of a species are fine: they are
	    different mutants with different ids)
	  * no more ids than team slots
	  * a mutant assigned to a lab income station (Placed) cannot also be in the team, so it can
	    never produce passive income and fight at the same time
	  * the team can only change in a safe zone (lab / hub) and never while in combat
	  * capacity going down (smaller backpack) moves the extra mutants back to storage, never deletes
]]

local TeamLogic = {}

export type Context = { InCombat: boolean, InSafeZone: boolean }

TeamLogic.MaxSlots = 10 -- data model limit (the top backpack has 10)

-- "Team" | "Lab" | "Storage" | "Unknown"
function TeamLogic.assignment(data: any, mutantId: string): string
	local mutant = data.Mutants[mutantId]
	if not mutant then
		return "Unknown"
	end
	if mutant.Placed then
		return "Lab"
	end
	for _, id in data.Team do
		if id == mutantId then
			return "Team"
		end
	end
	return "Storage"
end

function TeamLogic.isInTeam(data: any, mutantId: string): boolean
	return TeamLogic.assignment(data, mutantId) == "Team"
end

--[[
	Validates a whole new team. ids = list sent by the client (untrusted).
	Returns (true, "Ok", cleanList) or (false, reason).
	Reasons: "BadList" | "TooMany" | "Duplicate" | "NotOwned" | "InLab" | "InCombat" | "NotSafeZone"
]]
function TeamLogic.validate(data: any, ids: any, capacity: number, context: Context): (boolean, string, { string }?)
	if type(ids) ~= "table" then
		return false, "BadList", nil
	end
	if context.InCombat then
		return false, "InCombat", nil
	end
	if not context.InSafeZone then
		return false, "NotSafeZone", nil
	end
	local count = 0
	for key in ids do
		count += 1
		if type(key) ~= "number" or key < 1 or key % 1 ~= 0 or key > TeamLogic.MaxSlots then
			return false, "BadList", nil
		end
	end
	if count ~= #ids then
		return false, "BadList", nil -- holes in the array
	end
	if count > capacity or count > TeamLogic.MaxSlots then
		return false, "TooMany", nil
	end
	local seen: { [string]: boolean } = {}
	local clean: { string } = {}
	for _, id in ids do
		if type(id) ~= "string" then
			return false, "BadList", nil
		end
		if seen[id] then
			return false, "Duplicate", nil
		end
		seen[id] = true
		local mutant = data.Mutants[id]
		if not mutant then
			return false, "NotOwned", nil
		end
		if mutant.Placed then
			return false, "InLab", nil
		end
		table.insert(clean, id)
	end
	return true, "Ok", clean
end

-- Validate + apply in one step (no yield possible in between).
function TeamLogic.setTeam(data: any, ids: any, capacity: number, context: Context): (boolean, string)
	local ok, reason, clean = TeamLogic.validate(data, ids, capacity, context)
	if not ok or not clean then
		return false, reason
	end
	data.Team = clean
	return true, "Ok"
end

-- Removes one mutant from the team (used before placing it in the lab, selling it...).
function TeamLogic.remove(data: any, mutantId: string): boolean
	for i, id in data.Team do
		if id == mutantId then
			table.remove(data.Team, i)
			return true
		end
	end
	return false
end

--[[
	Load-time repair: drops unknown ids, duplicates, lab-placed mutants and anything above capacity
	(those mutants simply stay in storage). Returns the number of fixes.
]]
function TeamLogic.repair(data: any, capacity: number): number
	local fixes = 0
	if type(data.Team) ~= "table" then
		data.Team = {}
		return 1
	end
	local clean: { string } = {}
	local seen: { [string]: boolean } = {}
	-- ipairs order is the player's order; non-array keys are junk
	local raw = data.Team
	local count = 0
	for _ in raw do
		count += 1
	end
	if count ~= #raw then
		fixes += 1
	end
	for _, rawId in ipairs(raw) do
		local id: string = if type(rawId) == "string" then rawId else ""
		local mutant = data.Mutants[id]
		if not mutant or seen[id] or mutant.Placed or #clean >= math.min(capacity, TeamLogic.MaxSlots) then
			fixes += 1
		else
			seen[id] = true
			table.insert(clean, id)
		end
	end
	data.Team = clean
	return fixes
end

return TeamLogic
