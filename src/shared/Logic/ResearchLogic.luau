--!strict
--[[
	ResearchLogic (pure logic)
	==========================
	Handles capsules AFTER they are deposited in a laboratory:

	  STORED ──(idle scientist picks it up)──▶ RESEARCHING ──(timer done)──▶ CONSUMED (+ new mutant)

	Everything works on the plain saved-data table, so tests can run it without Roblox.
	All timestamps are server time in seconds (os.time() on the server). The client never sends times.

	`configs` is a table: { Rarity = RarityConfig, Biome = BiomeConfig, Scientist = ScientistConfig }
]]

export type Scientist = { Id: string, Rarity: string, Level: number, HiredAt: number }

export type StoredCapsule = {
	Id: string,
	Rarity: string,
	Tier: number,
	State: string, -- "STORED" or "RESEARCHING"
	StoredAt: number,
	ScientistId: string?,
	StartedAt: number?,
	FinishAt: number?, -- absolute server time when research completes
	RemainingSeconds: number?, -- set instead of FinishAt while research is paused (player offline)
	Blocked: string?, -- reason research could not complete (e.g. "MutantsFull")
}

export type ScientistStats = { Speed: number, Luck: number, Efficiency: number }

export type Configs = { Rarity: any, Biome: any, Scientist: any }

export type Completion = { Capsule: StoredCapsule, Scientist: Scientist?, Mutant: any }

local ResearchLogic = {}

local function sortedValues<T>(map: { [string]: T }, less: (T, T) -> boolean): { T }
	local list: { T } = {}
	for _, value in map do
		table.insert(list, value)
	end
	table.sort(list, less)
	return list
end

local function byStoredAt(a: StoredCapsule, b: StoredCapsule): boolean
	if a.StoredAt == b.StoredAt then
		return a.Id < b.Id
	end
	return a.StoredAt < b.StoredAt
end

local function byHiredAt(a: Scientist, b: Scientist): boolean
	if a.HiredAt == b.HiredAt then
		return a.Id < b.Id
	end
	return a.HiredAt < b.HiredAt
end

function ResearchLogic.getScientistStats(scientist: Scientist, scientistConfig: any): ScientistStats
	local base = scientistConfig.Rarities[scientist.Rarity] or scientistConfig.Rarities.Common
	local bonusLevels = math.max(0, (scientist.Level or 1) - 1)
	return {
		Speed = base.Speed * (1 + bonusLevels * scientistConfig.SpeedPerLevel),
		Luck = base.Luck * (1 + bonusLevels * scientistConfig.LuckPerLevel),
		Efficiency = base.Efficiency * (1 + bonusLevels * scientistConfig.EfficiencyPerLevel),
	}
end

-- Research time in seconds for this capsule with this scientist (always at least 1 second).
function ResearchLogic.getDuration(capsuleRarity: string, tier: number, scientist: Scientist, configs: Configs): number
	local rarityInfo = configs.Rarity.Rarities[capsuleRarity] or configs.Rarity.Rarities.Common
	local tierInfo = configs.Biome.Tiers[tier] or configs.Biome.Tiers[1]
	local stats = ResearchLogic.getScientistStats(scientist, configs.Scientist)
	local seconds = rarityInfo.ResearchSeconds * tierInfo.ResearchTimeMultiplier / stats.Speed
	seconds *= configs.Scientist.ResearchTimeScale
	return math.max(1, math.floor(seconds + 0.5))
end

-- Map of scientistId -> capsuleId for scientists that are currently researching.
function ResearchLogic.getBusyScientists(data: any): { [string]: string }
	local busy: { [string]: string } = {}
	for id, capsule in data.StoredCapsules do
		if capsule.State == "RESEARCHING" and capsule.ScientistId then
			busy[capsule.ScientistId] = id
		end
	end
	return busy
end

--[[
	Gives every idle scientist the oldest STORED capsule. Returns the ids of capsules that started.
	Paused capsules (RemainingSeconds set) are never started here.
]]
function ResearchLogic.assignIdle(data: any, now: number, configs: Configs): { string }
	local started: { string } = {}
	local busy = ResearchLogic.getBusyScientists(data)
	local waiting: { StoredCapsule } = {}
	for _, capsule in sortedValues(data.StoredCapsules, byStoredAt) do
		if capsule.State == "STORED" then
			table.insert(waiting, capsule)
		end
	end
	if #waiting == 0 then
		return started
	end
	local nextIndex = 1
	for _, scientist in sortedValues(data.Scientists, byHiredAt) do
		if not busy[scientist.Id] then
			local capsule = waiting[nextIndex]
			if not capsule then
				break
			end
			nextIndex += 1
			capsule.State = "RESEARCHING"
			capsule.ScientistId = scientist.Id
			capsule.StartedAt = now
			capsule.FinishAt = now + ResearchLogic.getDuration(capsule.Rarity, capsule.Tier, scientist, configs)
			capsule.RemainingSeconds = nil
			capsule.Blocked = nil
			busy[scientist.Id] = capsule.Id
			table.insert(started, capsule.Id)
		end
	end
	return started
end

--[[
	Completes every RESEARCHING capsule whose timer has finished.

	`createMutant(capsule, scientist)` must return a new mutant table with a unique `Id`.
	For each finished capsule, in ONE synchronous step:
	  1. the capsule is marked CONSUMED and removed from StoredCapsules
	  2. the mutant is added to data.Mutants
	Because both changes happen to the same table before anything can yield or save, a reward can
	never be given twice and a capsule can never be researched twice.

	If the player already owns `maxMutants`, the capsule waits (Blocked = "MutantsFull").
]]
function ResearchLogic.completeFinished(
	data: any,
	now: number,
	maxMutants: number,
	createMutant: (StoredCapsule, Scientist?) -> any
): { Completion }
	local completions: { Completion } = {}
	local mutantCount = 0
	for _ in data.Mutants do
		mutantCount += 1
	end
	for _, capsule in sortedValues(data.StoredCapsules, byStoredAt) do
		if capsule.State == "RESEARCHING" and capsule.FinishAt ~= nil and now >= capsule.FinishAt then
			if mutantCount >= maxMutants then
				capsule.Blocked = "MutantsFull"
			else
				local scientist = if capsule.ScientistId then data.Scientists[capsule.ScientistId] else nil
				local mutant = createMutant(capsule, scientist)
				assert(
					type(mutant) == "table" and type(mutant.Id) == "string",
					"createMutant must return a mutant with an Id"
				)
				assert(data.Mutants[mutant.Id] == nil, "duplicate mutant id")
				capsule.State = "CONSUMED"
				data.StoredCapsules[capsule.Id] = nil
				data.Mutants[mutant.Id] = mutant
				mutantCount += 1
				table.insert(completions, { Capsule = capsule, Scientist = scientist, Mutant = mutant })
			end
		end
	end
	return completions
end

-- Freezes all running timers (used when the player leaves, if PauseResearchWhileOffline).
function ResearchLogic.pauseAll(data: any, now: number)
	for _, capsule in data.StoredCapsules do
		if capsule.State == "RESEARCHING" and capsule.FinishAt then
			capsule.RemainingSeconds = math.max(0, capsule.FinishAt - now)
			capsule.FinishAt = nil
		end
	end
end

-- Restarts paused timers (used when the player joins).
function ResearchLogic.resumeAll(data: any, now: number)
	for _, capsule in data.StoredCapsules do
		if capsule.State == "RESEARCHING" and capsule.RemainingSeconds then
			capsule.FinishAt = now + capsule.RemainingSeconds
			capsule.RemainingSeconds = nil
		end
	end
end

--[[
	Fixes impossible situations in loaded data (e.g. a scientist was removed, two capsules claim the
	same scientist, an unknown/CONSUMED state). Returns the number of fixes. Safe to call on every load.
	Note: this is the only place a RESEARCHING capsule may go back to STORED - it repairs bad data,
	it is not a normal gameplay transition.
]]
function ResearchLogic.repair(data: any): number
	local fixes = 0
	local claimed: { [string]: boolean } = {}
	for _, capsule in sortedValues(data.StoredCapsules, byStoredAt) do
		if capsule.State ~= "STORED" and capsule.State ~= "RESEARCHING" then
			-- CONSUMED or unknown: the reward was already given (or the data is corrupt).
			-- Delete it. Reviving it would let the same capsule be researched twice.
			data.StoredCapsules[capsule.Id] = nil
			fixes += 1
		elseif capsule.State == "RESEARCHING" then
			local sid = capsule.ScientistId
			local valid = sid ~= nil and data.Scientists[sid] ~= nil and not claimed[sid]
			if valid and (capsule.FinishAt == nil and capsule.RemainingSeconds == nil) then
				valid = false
			end
			if valid then
				claimed[sid :: string] = true
			else
				capsule.State = "STORED"
				capsule.ScientistId = nil
				capsule.StartedAt = nil
				capsule.FinishAt = nil
				capsule.RemainingSeconds = nil
				fixes += 1
			end
		end
	end
	return fixes
end

return ResearchLogic
