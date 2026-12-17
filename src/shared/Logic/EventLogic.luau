--!strict
--[[
	EventLogic (pure)
	=================
	Rules for server events, without Roblox APIs, so they can be tested with the plain luau CLI.
	EventService owns the timers and the world objects; this module decides:
	  * how long to wait before the next event (nextGap)
	  * which event and which tier (pickEvent, chooseTier)
	  * which phase an event instance is in (phaseOf)
	  * who qualifies and that each player is rewarded at most once (addProgress, qualifies, claim)
	  * how big the reward is (reward)

	`rng` arguments are functions returning a number in [0, 1).
]]

local EventLogic = {}

export type Instance = {
	Serial: number,
	EventId: string,
	Tier: number,
	AnnounceAt: number,
	StartsAt: number,
	EndsAt: number,
	Duration: number, -- scheduled length, independent of an early finish
	StayGoal: number?, -- effective seconds for timed events only
	Progress: { [number]: { [string]: number } }, -- userId -> key -> amount
	Claimed: { [number]: boolean }, -- userId -> rewarded
}

-- Seconds to wait before announcing the next event. Studio runs use `scale` (< 1) to test faster.
function EventLogic.nextGap(schedule: any, rng: () -> number, scale: number?): number
	local s = scale or 1
	local gap = schedule.MinGap + (schedule.MaxGap - schedule.MinGap) * rng()
	return math.max(1, gap * s)
end

--[[
	Weighted pick among `candidates` (event ids). Never repeats `lastId` when another candidate exists.
	Returns nil when there is no candidate.
]]
function EventLogic.pickEvent(
	events: { [string]: any },
	candidates: { string },
	lastId: string?,
	rng: () -> number
): string?
	local pool: { string } = {}
	for _, id in candidates do
		if events[id] and (events[id].Weight or 0) > 0 and (id ~= lastId or #candidates == 1) then
			table.insert(pool, id)
		end
	end
	if #pool == 0 then
		return nil
	end
	table.sort(pool) -- deterministic order for a given rng
	local total = 0
	for _, id in pool do
		total += events[id].Weight
	end
	local roll = rng() * total
	for _, id in pool do
		roll -= events[id].Weight
		if roll < 0 then
			return id
		end
	end
	return pool[#pool]
end

--[[
	Picks the tier for an event. `counts[t]` = how many players on the server may enter tier t.
	Tiers below minTier or with nobody able to enter are skipped. The pick is weighted by those
	counts, so an event usually lands where most players can take part. nil = no eligible tier.
]]
function EventLogic.chooseTier(counts: { [number]: number }, minTier: number, rng: () -> number): number?
	local tiers: { number } = {}
	local total = 0
	for tier, count in counts do
		if tier >= minTier and count > 0 then
			table.insert(tiers, tier)
			total += count
		end
	end
	if #tiers == 0 then
		return nil
	end
	table.sort(tiers)
	local roll = rng() * total
	for _, tier in tiers do
		roll -= counts[tier]
		if roll < 0 then
			return tier
		end
	end
	return tiers[#tiers]
end

-- Ids that can run when the best reachable tier is `maxTier` (MinTier check).
function EventLogic.candidates(events: { [string]: any }, order: { string }, maxTier: number): { string }
	local list: { string } = {}
	for _, id in order do
		local def = events[id]
		if def and (def.MinTier or 1) <= maxTier then
			table.insert(list, id)
		end
	end
	return list
end

function EventLogic.newInstance(
	serial: number,
	eventId: string,
	def: any,
	tier: number,
	now: number,
	announceSeconds: number,
	scheduleScale: number?
): Instance
	local duration = def.Duration
	if scheduleScale and scheduleScale < 1 then
		-- Leave time to travel in Studio, even when the scheduler runs at 10% speed.
		duration = math.min(duration, math.max(30, duration * scheduleScale * 3))
	end
	local stay = def.Participation and def.Participation.StaySeconds
	return {
		Serial = serial,
		EventId = eventId,
		Tier = tier,
		AnnounceAt = now,
		StartsAt = now + announceSeconds,
		EndsAt = now + announceSeconds + duration,
		Duration = duration,
		StayGoal = if stay then math.ceil(stay * duration / def.Duration) else nil,
		Progress = {},
		Claimed = {},
	}
end

-- Use absolute wave times so work done during one wave does not delay the rest.
function EventLogic.waveAt(instance: Instance, wave: number, count: number): number
	return instance.StartsAt + (wave - 1) * instance.Duration / count
end

-- A cave can share a tier with the open world above it.
function EventLogic.onSurface(zone: any, tier: number): boolean
	return zone ~= nil and not zone.Safe and zone.Tier == tier and (zone.CaveLayer or 0) == 0
end

-- "Announce" before StartsAt, "Active" until EndsAt, then "Over".
function EventLogic.phaseOf(instance: Instance, now: number): string
	if now < instance.StartsAt then
		return "Announce"
	elseif now < instance.EndsAt then
		return "Active"
	end
	return "Over"
end

-- Records participation. Only counts while the event is Active.
function EventLogic.addProgress(instance: Instance, userId: number, key: string, amount: number, now: number): boolean
	if EventLogic.phaseOf(instance, now) ~= "Active" or amount <= 0 then
		return false
	end
	local progress = instance.Progress[userId]
	if not progress then
		progress = {}
		instance.Progress[userId] = progress
	end
	progress[key] = (progress[key] or 0) + amount
	return true
end

-- True when the player met every participation requirement of the event.
function EventLogic.qualifies(def: any, instance: Instance, userId: number): boolean
	local progress = instance.Progress[userId]
	if not progress then
		return false
	end
	for key, needed in def.Participation do
		local threshold = if key == "StaySeconds" then instance.StayGoal or needed else needed
		if (progress[key] or 0) < threshold then
			return false
		end
	end
	return true
end

--[[
	Marks the reward as claimed. Returns true exactly once per player per event instance, and only
	if the player qualifies. The caller grants the reward right after, with no yield in between.
]]
function EventLogic.claim(def: any, instance: Instance, userId: number): boolean
	if instance.Claimed[userId] or not EventLogic.qualifies(def, instance, userId) then
		return false
	end
	instance.Claimed[userId] = true
	return true
end

-- Reward for a tier: coins and XP scaled by the tier value multiplier, whole numbers.
function EventLogic.reward(def: any, valueMultiplier: number): { Coins: number, Xp: number, Material: number }
	local r = def.Reward
	return {
		Coins = math.floor(r.Coins * valueMultiplier + 0.5),
		Xp = math.floor(r.Xp * valueMultiplier + 0.5),
		Material = r.Material or 0,
	}
end

-- Seconds left in the current phase (0 when over).
function EventLogic.remaining(instance: Instance, now: number): number
	local phase = EventLogic.phaseOf(instance, now)
	if phase == "Announce" then
		return instance.StartsAt - now
	elseif phase == "Active" then
		return instance.EndsAt - now
	end
	return 0
end

return EventLogic
