--!strict
--[[
	WorldLogic (pure logic)
	=======================
	Rules for the interconnected world that don't need Roblox:
	  - building the ordered zone list (hub, cave gates, cave layers, arenas, reserved areas, regions)
	  - finding the zone/region at a position
	  - region scaling of enemies (applied exactly ONCE)
	  - world-graph access checks (every route, alternative or not, needs the destination tier)
	  - loot table validation and expected rewards per hour
	  - guarded capsule eligibility, pushing a player out of a locked zone

	No Roblox APIs and no require(): configs are passed in as arguments. Positions are {x, y, z} arrays.
]]

export type Vec = { number }
export type Zone = {
	Name: string,
	Min: Vec,
	Max: Vec,
	Safe: boolean,
	Tier: number?,
	Region: string?,
	CaveLayer: number?,
	Reserved: boolean?,
	StoryGate: string?,
	ReturnPosition: Vec?,
	GateMessage: string?,
	Id: string?,
}

local WorldLogic = {}

function WorldLogic.contains(box: { Min: Vec, Max: Vec }, x: number, y: number, z: number): boolean
	return x >= box.Min[1]
		and x <= box.Max[1]
		and y >= box.Min[2]
		and y <= box.Max[2]
		and z >= box.Min[3]
		and z <= box.Max[3]
end

local function overlaps(a: { Min: Vec, Max: Vec }, b: { Min: Vec, Max: Vec }): boolean
	for axis = 1, 3 do
		if a.Min[axis] >= b.Max[axis] or a.Max[axis] <= b.Min[axis] then
			return false
		end
	end
	return true
end
WorldLogic.overlaps = overlaps

--[[
	The world's zones in PRIORITY order (first match wins). Labs are NOT included (ZoneService puts
	them first because their position comes from the lab plot markers).
	  1 hub (safe)   2 story-gated cave areas   3 cave layers   4 boss arenas
	  5 extra connection zones   6 reserved areas   7 tier regions, deep (C) before inner (B) before outer (A)
]]
function WorldLogic.buildZones(hubZone: any, world: any, cave: any): { Zone }
	local zones: { Zone } = {}
	table.insert(zones, hubZone)
	for _, area in cave.GatedAreas do
		local layer = cave.Layers[area.Layer]
		table.insert(zones, {
			Name = area.Id,
			Min = area.Zone.Min,
			Max = area.Zone.Max,
			Safe = false,
			Tier = 1,
			Region = layer.Region,
			CaveLayer = area.Layer,
			StoryGate = area.StoryGate,
			ReturnPosition = area.ReturnPosition,
			GateMessage = area.GateMessage,
		})
	end
	for _, layer in cave.Layers do
		table.insert(zones, {
			Name = "Cave" .. layer.Layer,
			Min = layer.Zone.Min,
			Max = layer.Zone.Max,
			Safe = false,
			Tier = 1, -- the cave is Tier 1 content: optional, never a gate to other tiers
			Region = layer.Region,
			CaveLayer = layer.Layer,
			StoryGate = layer.StoryGate,
			ReturnPosition = layer.ReturnPosition,
			GateMessage = layer.GateMessage,
		})
	end
	for _, arena in world.BossArenas do
		local c, r = arena.Center, arena.Radius
		table.insert(zones, {
			Name = arena.BossId .. "Arena",
			Min = { c[1] - r, c[2] - 20, c[3] - r },
			Max = { c[1] + r, c[2] + 120, c[3] + r },
			Safe = false,
			Tier = arena.Tier,
			Region = arena.Region,
		})
	end
	for _, extra in world.ExtraZones do
		table.insert(zones, {
			Name = extra.Name,
			Min = extra.Min,
			Max = extra.Max,
			Safe = false,
			Tier = extra.Tier,
			Region = extra.Region,
		})
	end
	for _, reserved in world.ReservedAreas do
		table.insert(zones, {
			Name = reserved.Id,
			Min = reserved.Min,
			Max = reserved.Max,
			Safe = false,
			Reserved = true,
		})
	end
	for regionIndex = #world.RegionOrder, 1, -1 do
		local region = world.RegionOrder[regionIndex]
		for tier = 1, 4 do
			local tierInfo = world.Tiers[tier]
			if tierInfo then
				for i, box in tierInfo.Regions[region] or {} do
					table.insert(zones, {
						Name = string.format("Tier%d%s%s", tier, region, if i > 1 then tostring(i) else ""),
						Min = box.Min,
						Max = box.Max,
						Safe = false,
						Tier = tier,
						Region = region,
					})
				end
			end
		end
	end
	return zones
end

function WorldLogic.findZone(zones: { Zone }, position: Vec): Zone?
	for _, zone in zones do
		if WorldLogic.contains(zone, position[1], position[2], position[3]) then
			return zone
		end
	end
	return nil
end

-- The region scaling row for a region id ("A" when unknown).
function WorldLogic.regionScaling(region: string?, world: any): { [string]: number }
	return world.RegionScaling[region or "A"] or world.RegionScaling.A
end

--[[
	Returns a COPY of an enemy's stats scaled for a region. Applied once when the enemy spawns.
	  - Enemies with RegionScaling = false (guardians, mini-bosses, bosses) are returned unchanged.
	  - A table that is already scaled (has ScaledForRegion) is returned unchanged: no double scaling.
	Tier difficulty is NOT a multiplier here: each tier uses stronger enemy types.
]]
function WorldLogic.scaleEnemy(info: any, region: string?, world: any): any
	local copy = table.clone(info)
	if info.ScaledForRegion or info.RegionScaling == false then
		copy.ScaledForRegion = info.ScaledForRegion or "None"
		return copy
	end
	local s = WorldLogic.regionScaling(region, world)
	copy.MaxHealth = math.floor(info.MaxHealth * s.Health + 0.5)
	copy.Damage = math.floor(info.Damage * s.Damage * 10 + 0.5) / 10
	-- Charge and shot damage scale like melee damage (Stage E behaviours)
	if info.ChargeDamage then
		copy.ChargeDamage = math.floor(info.ChargeDamage * s.Damage * 10 + 0.5) / 10
	end
	if info.ShotDamage then
		copy.ShotDamage = math.floor(info.ShotDamage * s.Damage * 10 + 0.5) / 10
	end
	copy.Xp = math.floor(info.Xp * s.Xp + 0.5)
	copy.Coins = math.floor(info.Coins * s.Loot + 0.5)
	copy.AggroRange = info.AggroRange * s.Aggro
	copy.WalkSpeed = info.WalkSpeed * s.Speed
	copy.RespawnSeconds = info.RespawnSeconds * s.Respawn
	copy.ScaledForRegion = region or "A"
	return copy
end

-- How many enemies of a group to spawn in a region (base count * density, at least 1).
function WorldLogic.spawnCount(baseCount: number, region: string?, world: any): number
	return math.max(1, math.floor(baseCount * WorldLogic.regionScaling(region, world).Density + 0.5))
end

--[[
	Checks a weights table: every rarity in `order` present and > 0, nothing extra, total = 100.
	Returns (ok, total, problem).
]]
function WorldLogic.validateWeights(weights: { [string]: number }, order: { string }): (boolean, number, string?)
	local total = 0
	local known = {}
	for _, id in order do
		known[id] = true
		local w = weights[id]
		if type(w) ~= "number" or w <= 0 then
			return false, total, "missing or zero: " .. id
		end
		total += w
	end
	for id in weights do
		if not known[id] then
			return false, total, "unknown rarity: " .. tostring(id)
		end
	end
	if math.abs(total - 100) > 1e-6 then
		return false, total, string.format("total is %.4f, not 100", total)
	end
	return true, total, nil
end

-- Expected value of one roll: sum(weight% * value[rarity]).
function WorldLogic.expectedValue(weights: { [string]: number }, values: { [string]: number }): number
	local total, sum = 0, 0
	for id, w in weights do
		total += w
		sum += w * (values[id] or 0)
	end
	return if total > 0 then sum / total else 0
end

--[[
	Rough capsules/hour and value/hour model for one player farming a region (ZONE_BALANCE.md):
	  params = {
	    TripSeconds      walk out + search + walk back
	    Capacity         backpack slots (capsules carried per trip)
	    FoundPerTrip     capsules actually found per trip (spawn competition with other players)
	    DeathChance      chance a trip ends in death (PvP or NPC)
	    LossOnDeath      fraction of carried capsules lost when dying (death-loss policy)
	    ValuePerCapsule  expected value of one capsule
	  }
]]
function WorldLogic.rewardsPerHour(params: any): (number, number)
	local trips = 3600 / math.max(1, params.TripSeconds)
	local carried = math.min(params.Capacity, params.FoundPerTrip)
	local kept = carried * (1 - params.DeathChance * params.LossOnDeath)
	local capsules = trips * kept
	return capsules, capsules * params.ValuePerCapsule
end

--[[
	Same rule as ProgressionMath.canEnterTier (kept here so this module needs no require):
	destination tier needs its MinLevel and the previous tier's boss. Premium/gear never skip it.
]]
function WorldLogic.tierAccess(
	tier: number,
	level: number,
	bosses: { [string]: boolean },
	biome: any
): (boolean, string)
	local info = biome.Tiers[tier]
	if not info then
		return false, "UnknownTier"
	end
	if not info.Implemented then
		return false, "NotImplemented"
	end
	if level < info.MinLevel then
		return false, "Level"
	end
	if info.RequiredBossKey and not bosses[info.RequiredBossKey] then
		return false, "Boss"
	end
	return true, "Ok"
end

--[[
	May a player use a world-graph connection? EVERY kind (Open, Gate, AltGate, Cave) checks the
	DESTINATION: a route never grants more than walking in through the main gate would.
	"Hub" and "Cave" destinations are open to everyone (the cave is Tier 1 content).
]]
function WorldLogic.canUseConnection(
	connection: any,
	level: number,
	bosses: { [string]: boolean },
	biome: any
): (boolean, string)
	if connection.Future then
		return false, "Future"
	end
	local destination = connection.To
	if destination == "Hub" or destination == "Cave" then
		return true, "Ok"
	end
	if type(destination) ~= "number" then
		return false, "UnknownDestination"
	end
	return WorldLogic.tierAccess(destination, level, bosses, biome)
end

-- Readable message for an access refusal.
function WorldLogic.accessMessage(reason: string, tier: number?, biome: any): string
	local info = if tier then biome.Tiers[tier] else nil
	local name = if info then info.Name else "this area"
	if reason == "Level" and info then
		return string.format("%s needs level %d.", name, info.MinLevel)
	elseif reason == "Boss" and info then
		return string.format("%s needs the previous tier's boss defeated.", name)
	elseif reason == "NotImplemented" or reason == "Future" then
		return string.format("%s is not open yet (future update).", name)
	end
	return "This area is locked."
end

--[[
	The closest point just OUTSIDE a zone box (horizontally), `margin` studs past its edge.
	Used to push a player back out of a zone they may not enter, without teleporting them far
	(so it can't be used as a free trip home with capsules).
]]
function WorldLogic.pushOutside(box: { Min: Vec, Max: Vec }, position: Vec, margin: number): Vec
	local x, y, z = position[1], position[2], position[3]
	-- distance to each of the four side faces, and the point just past that face
	local distances =
		{ math.abs(x - box.Min[1]), math.abs(box.Max[1] - x), math.abs(z - box.Min[3]), math.abs(box.Max[3] - z) }
	local points = {
		{ box.Min[1] - margin, y, z },
		{ box.Max[1] + margin, y, z },
		{ x, y, box.Min[3] - margin },
		{ x, y, box.Max[3] + margin },
	}
	local best = 1
	for i = 2, 4 do
		if distances[i] < distances[best] then
			best = i
		end
	end
	return points[best]
end

-- Is the position inside any reserved area?
function WorldLogic.reservedAreaAt(reserved: { any }, position: Vec): string?
	for _, area in reserved do
		if WorldLogic.contains(area, position[1], position[2], position[3]) then
			return area.Id
		end
	end
	return nil
end

--[[
	Guarded capsule: right after the guardian dies, ONLY the players who fought it (dealt at least the
	eligible share of its health) may pick the capsule up. After the reservation ends anyone may.
	reservation = { Until = time, Eligible = { [userId] = true } } or nil (not guarded).
]]
function WorldLogic.canPickupGuarded(reservation: any, userId: number, now: number): boolean
	if not reservation then
		return true
	end
	if now >= reservation.Until then
		return true
	end
	return reservation.Eligible[userId] == true
end

-- Players eligible for a guarded capsule: damage >= fraction * max health. damage = { [userId] = amount }.
function WorldLogic.guardEligible(
	damage: { [number]: number },
	maxHealth: number,
	fraction: number
): { [number]: boolean }
	local eligible: { [number]: boolean } = {}
	local threshold = maxHealth * fraction
	for userId, amount in damage do
		if amount >= threshold then
			eligible[userId] = true
		end
	end
	return eligible
end

-- Cave helpers -------------------------------------------------------------------------------------

function WorldLogic.findRoom(cave: any, roomId: string): any?
	for _, room in cave.Rooms do
		if room.Id == roomId then
			return room
		end
	end
	return nil
end

-- Absolute position of an offset from a room's floor center.
function WorldLogic.roomPoint(room: any, offset: Vec?): Vec
	local o = offset or { 0, 0, 0 }
	return { room.Center[1] + o[1], room.Center[2] + o[2], room.Center[3] + o[3] }
end

-- Where a placement (Room + Offset, or Surface) is in the world.
--[[
	Phase of a timed hazard at time `now` (seconds, any clock shared by the whole server):
	  "Pool" hazards are always "On".
	  "Pulse" hazards: the cycle is Period long; the last Active seconds are "On", the Warning seconds
	  before that are "Warn", the rest is "Off". Offset shifts the cycle so hazards don't sync up.
]]
function WorldLogic.hazardPhase(hazard: any, now: number): string
	if hazard.Kind ~= "Pulse" then
		return "On"
	end
	local period = math.max(1, hazard.Period or 8)
	local active = math.clamp(hazard.Active or 2, 0, period)
	local warning = math.clamp(hazard.Warning or 1.5, 0, period - active)
	local t = (now + (hazard.Offset or 0)) % period
	if t >= period - active then
		return "On"
	elseif t >= period - active - warning then
		return "Warn"
	end
	return "Off"
end

-- Is a position inside a hazard box (on the ground, up to 6 studs above it)?
function WorldLogic.inHazard(hazard: any, p: Vec): boolean
	local min, max = hazard.Min, hazard.Max
	return p[1] >= min[1]
		and p[1] <= max[1]
		and p[3] >= min[3]
		and p[3] <= max[3]
		and p[2] >= min[2] - 2
		and p[2] <= min[2] + 8
end

function WorldLogic.placementPoint(cave: any, placement: any): Vec?
	if placement.Surface then
		return placement.Surface
	end
	local room = WorldLogic.findRoom(cave, placement.Room)
	if not room then
		return nil
	end
	return WorldLogic.roomPoint(room, placement.Offset)
end

return WorldLogic
