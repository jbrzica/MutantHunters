--!strict
--[[
	BossLogic (pure)
	================
	Rules for boss and enemy attacks that can be written without Roblox, so they are unit tested:

	  - hit shapes for telegraphed attacks, all on the ground plane (x, z):
	      circle (slam), ring (burst with a safe centre), rectangle (rush, beam, lane),
	      cone (breath), sweep (full circle with safe gaps)
	  - lane layouts (vent lanes with guaranteed safe lanes)
	  - phases from health thresholds, and the attack rotation per phase
	  - co-op health scaling from the number of ACTIVE contributors (capped)
	  - who counts as an active contributor (recent damage, minimum amount)

	EnemyService draws the warning first, waits the warning time, and only then asks these functions
	who is inside. So every attack can be dodged: nothing hits at the moment it is announced.

	No Roblox APIs, no require. Angles are in radians unless a name says Deg.
]]

local BossLogic = {}

-- Inside a circle of radius r around the origin (dx, dz = offset from the centre).
function BossLogic.inCircle(dx: number, dz: number, r: number): boolean
	return dx * dx + dz * dz <= r * r
end

-- Inside a ring: further than `inner` and not further than `outer` (burst with a safe centre).
function BossLogic.inRing(dx: number, dz: number, inner: number, outer: number): boolean
	local d2 = dx * dx + dz * dz
	return d2 > inner * inner and d2 <= outer * outer
end

-- Normalises a direction. A zero vector becomes (0, -1) ("north"), so callers never divide by zero.
function BossLogic.normalize(x: number, z: number): (number, number)
	local length = math.sqrt(x * x + z * z)
	if length < 1e-6 then
		return 0, -1
	end
	return x / length, z / length
end

--[[
	Inside a rectangle that starts at the origin (ox, oz) and runs `length` studs along (dirX, dirZ),
	`width` studs wide (half on each side). Used by rush, beam and vent lanes.
]]
function BossLogic.inRect(
	px: number,
	pz: number,
	ox: number,
	oz: number,
	dirX: number,
	dirZ: number,
	length: number,
	width: number
): boolean
	local ux, uz = BossLogic.normalize(dirX, dirZ)
	local rx, rz = px - ox, pz - oz
	local along = rx * ux + rz * uz
	local side = math.abs(rx * -uz + rz * ux)
	return along >= 0 and along <= length and side <= width / 2
end

-- Inside a cone from the origin along (dirX, dirZ): within `range` and `angleDeg` total opening.
function BossLogic.inCone(
	px: number,
	pz: number,
	ox: number,
	oz: number,
	dirX: number,
	dirZ: number,
	range: number,
	angleDeg: number
): boolean
	local rx, rz = px - ox, pz - oz
	local d2 = rx * rx + rz * rz
	if d2 > range * range then
		return false
	end
	if d2 < 1e-6 then
		return true -- standing inside the boss counts as hit
	end
	local ux, uz = BossLogic.normalize(dirX, dirZ)
	local d = math.sqrt(d2)
	local cos = (rx * ux + rz * uz) / d
	return cos >= math.cos(math.rad(angleDeg / 2))
end

-- Smallest absolute difference between two angles (0..pi).
function BossLogic.angleDiff(a: number, b: number): number
	local d = (a - b) % (2 * math.pi)
	if d > math.pi then
		d = 2 * math.pi - d
	end
	return d
end

--[[
	A sweep hits everything within `radius` of the origin EXCEPT inside the safe gaps.
	gaps = list of gap centre angles (radians, math.atan2(dz, dx) convention); gapDeg = full gap width.
]]
function BossLogic.inSweep(
	px: number,
	pz: number,
	ox: number,
	oz: number,
	radius: number,
	gaps: { number },
	gapDeg: number
): boolean
	local rx, rz = px - ox, pz - oz
	if rx * rx + rz * rz > radius * radius then
		return false
	end
	local angle = math.atan2(rz, rx)
	local half = math.rad(gapDeg / 2)
	for _, gap in gaps do
		if BossLogic.angleDiff(angle, gap) <= half then
			return false
		end
	end
	return true
end

--[[
	Evenly spaced gap angles for a sweep, rotated by `offset` (radians). count >= 1.
]]
function BossLogic.sweepGaps(count: number, offset: number): { number }
	local gaps = {}
	local n = math.max(1, math.floor(count))
	for i = 0, n - 1 do
		table.insert(gaps, offset + i * (2 * math.pi / n))
	end
	return gaps
end

--[[
	Vent lanes: `count` parallel lanes of `width`, side by side, centred on 0. `safeCount` of them are
	SAFE (never all of them hot, never none safe). pick(n) must return an integer in 1..n (an RNG).
	Returns a list of { Offset = number (centre, across the lanes), Safe = boolean }.
	Safe lanes are never next to each other, so a safe lane always has a hot lane beside it to read.
]]
function BossLogic.laneLayout(count: number, width: number, safeCount: number, pick: (number) -> number): { any }
	local n = math.max(2, math.floor(count))
	local safe = math.clamp(math.floor(safeCount), 1, n - 1)
	local lanes = {}
	for i = 1, n do
		table.insert(lanes, { Offset = (i - (n + 1) / 2) * width, Safe = false })
	end
	local chosen = 0
	local tries = 0
	while chosen < safe and tries < 50 do
		tries += 1
		local i = math.clamp(pick(n), 1, n)
		local neighbourSafe = (lanes[i - 1] and lanes[i - 1].Safe) or (lanes[i + 1] and lanes[i + 1].Safe)
		if not lanes[i].Safe and not neighbourSafe then
			lanes[i].Safe = true
			chosen += 1
		end
	end
	if chosen == 0 then
		lanes[1].Safe = true -- guarantee at least one safe lane even with a strange RNG
	end
	return lanes
end

-- Signed distance across the lanes for a point: projection on the axis perpendicular to dir.
function BossLogic.laneCoordinate(px: number, pz: number, ox: number, oz: number, dirX: number, dirZ: number): number
	local ux, uz = BossLogic.normalize(dirX, dirZ)
	return (px - ox) * -uz + (pz - oz) * ux
end

--[[
	Is a point burned by the hot lanes? Lanes run along (dirX, dirZ) through the origin, `length` long
	(centred), so along-distance must be within length/2.
]]
function BossLogic.inHotLane(
	px: number,
	pz: number,
	ox: number,
	oz: number,
	dirX: number,
	dirZ: number,
	length: number,
	width: number,
	lanes: { any }
): boolean
	local ux, uz = BossLogic.normalize(dirX, dirZ)
	local along = (px - ox) * ux + (pz - oz) * uz
	if math.abs(along) > length / 2 then
		return false
	end
	local across = BossLogic.laneCoordinate(px, pz, ox, oz, dirX, dirZ)
	for _, lane in lanes do
		if not lane.Safe and math.abs(across - lane.Offset) <= width / 2 then
			return true
		end
	end
	return false
end

--[[
	Phase from health: phase 1 at full health, +1 for each threshold passed.
	thresholds are health shares in DESCENDING order, e.g. { 0.66, 0.33 } -> phases 1, 2, 3.
]]
function BossLogic.phaseFor(healthFraction: number, thresholds: { number }?): number
	local phase = 1
	for _, at in thresholds or {} do
		if healthFraction <= at then
			phase += 1
		end
	end
	return phase
end

-- The thresholds of a boss: PhaseAt list, or the older single Phase2At, or none.
function BossLogic.thresholdsOf(info: any): { number }
	if type(info.PhaseAt) == "table" then
		return info.PhaseAt
	elseif type(info.Phase2At) == "number" then
		return { info.Phase2At }
	end
	return {}
end

--[[
	The attack list of a boss. Bosses without Attacks use their single slam (older data).
]]
function BossLogic.attacksOf(info: any): { any }
	if type(info.Attacks) == "table" and #info.Attacks > 0 then
		return info.Attacks
	end
	return {
		{
			Kind = "Slam",
			Damage = info.SlamDamage or 0,
			Radius = info.SlamRadius or 10,
			Warning = info.SlamWarningSeconds or 1.5,
		},
	}
end

--[[
	Next attack in the rotation, skipping attacks whose MinPhase is above the current phase.
	lastIndex = index used last time (0 = none yet). Returns an index, or nil if none is usable.
]]
function BossLogic.nextAttackIndex(attacks: { any }, lastIndex: number, phase: number): number?
	local n = #attacks
	for step = 1, n do
		local i = ((lastIndex + step - 1) % n) + 1
		local minPhase = attacks[i].MinPhase or 1
		if phase >= minPhase then
			return i
		end
	end
	return nil
end

--[[
	Seconds between special attacks for a phase. SpecialInterval is phase 1; each later phase uses
	PhaseIntervals[phase] if given, else Phase2SlamInterval (older data), else the phase 1 value.
]]
function BossLogic.specialInterval(info: any, phase: number): number
	local base = info.SpecialInterval or info.SlamInterval or 8
	if phase <= 1 then
		return base
	end
	if type(info.PhaseIntervals) == "table" and info.PhaseIntervals[phase] then
		return info.PhaseIntervals[phase]
	end
	return info.Phase2SlamInterval or base
end

-- Damage multiplier for a phase (PhaseDamage[phase], or the older Phase2DamageMultiplier).
function BossLogic.phaseDamage(info: any, phase: number): number
	if phase <= 1 then
		return 1
	end
	if type(info.PhaseDamage) == "table" and info.PhaseDamage[phase] then
		return info.PhaseDamage[phase]
	end
	return info.Phase2DamageMultiplier or 1
end

--[[
	The next shield threshold that has been reached, or nil.
	thresholds (descending) = Shield.At; used = how many of them already triggered.
]]
function BossLogic.shieldDue(healthFraction: number, thresholds: { number }?, used: number): boolean
	local list = thresholds or {}
	local nextAt = list[used + 1]
	return nextAt ~= nil and healthFraction <= nextAt
end

--[[
	Co-op scaling. `contributors` = active contributors (see countActive). One player = x1. Every
	extra contributor adds PerExtraPlayer, counted up to MaxPlayersCounted, so the multiplier is capped
	and a crowd cannot make a boss endless. Solo players are never punished: 0 or 1 -> x1.
]]
function BossLogic.healthScale(contributors: number, cfg: any): number
	local counted = math.clamp(math.floor(contributors), 1, cfg.MaxPlayersCounted)
	return 1 + (counted - 1) * cfg.PerExtraPlayer
end

--[[
	Active contributors: dealt at least `minDamage` in total AND hit within `window` seconds of `now`.
	Someone who tags a boss once and leaves stops counting after the window, so they can't inflate
	health for others (grief through scaling).
	damage, lastHit: maps from any key (player or user id) to numbers.
]]
function BossLogic.countActive(
	damage: { [any]: number },
	lastHit: { [any]: number },
	now: number,
	window: number,
	minDamage: number
): number
	local count = 0
	for key, total in damage do
		local last = lastHit[key]
		if total >= minDamage and last and now - last <= window then
			count += 1
		end
	end
	return count
end

--[[
	New health after the scale changes, keeping the same health FRACTION (never heals, never kills).
	Returns (newMax, newHealth).
]]
function BossLogic.rescale(baseMax: number, scale: number, health: number, oldMax: number): (number, number)
	local newMax = math.max(1, math.floor(baseMax * scale + 0.5))
	local fraction = if oldMax > 0 then math.clamp(health / oldMax, 0, 1) else 1
	local newHealth = math.max(if health > 0 then 1 else 0, math.floor(newMax * fraction + 0.5))
	return newMax, newHealth
end

--[[
	Damage needed to count as a boss participant: a share of the UNSCALED health, so the bar stays
	the same for every player no matter how many joined.
]]
function BossLogic.participationThreshold(baseMax: number, fraction: number): number
	return baseMax * fraction
end

return BossLogic
