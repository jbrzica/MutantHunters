--!strict
--[[
	MapLayout
	=========
	The SAFE HUB: server capacity, the 16 laboratory plots and the hub stations.
	The rest of the world (Tier 1 regions, cave, future tiers, reserved areas) is in WorldConfig.

	Coordinates are {X, Y, Z} in studs. Y = 0 is the top of the ground.
	Map directions used in every doc: -Z = NORTH ("up" on the developer sketch), +X = EAST ("right").

	This module is pure data (no Roblox APIs, no require) so the plain `luau` test runner can load it.
]]

export type Vec = { number }
export type ZoneBox = {
	Name: string,
	Min: Vec,
	Max: Vec,
	Safe: boolean,
	Tier: number?,
	Region: string?, -- "A" (outer) | "B" (inner) | "C" (deep), nil outside tiers
	CaveLayer: number?, -- 1..4 inside the cave network
	Reserved: boolean?, -- one of the four reserved future-content areas
	Id: string?,
}

local MapLayout = {}

--[[
	SERVER CAPACITY: the ONE number to change for a different server size.
	Every lab loop, spawn budget and test reads it. Source code does NOT change the real Roblox limit:
	also set Creator Dashboard > your experience > Places > (place) > Settings > "Max players" to the
	same number (see WORLD_DESIGN.md "Server capacity").
]]
MapLayout.MaxPlayers = 16

MapLayout.Hub = {
	Center = { 0, 0, 0 },
	Size = { 300, 300 }, -- X, Z
	WallHeight = 12,
	ExitWidth = 28, -- one exit in the middle of EVERY side (4 separate routes into Tier 1)
	SpawnPosition = { 0, 0, 0 },
	-- Stations are grouped: gear on the west side of the plaza, economy on the east side.
	Stations = {
		{
			Id = "WeaponShop",
			Title = "WEAPONS & ARMOR",
			Position = { -50, 0, -28 },
			Panel = "Shop",
			Color = { 200, 120, 40 },
		},
		{
			Id = "BackpackShop",
			Title = "BACKPACKS",
			Position = { -50, 0, 0 },
			Panel = "Gear",
			Color = { 90, 160, 220 },
		},
		{
			Id = "EnchantStation",
			Title = "ENCHANTMENTS",
			Position = { -50, 0, 28 },
			Panel = "Gear",
			Color = { 170, 90, 230 },
		},
		{
			Id = "ScientistStation",
			Title = "SCIENTISTS",
			Position = { 50, 0, -28 },
			Panel = "Scientists",
			Color = { 80, 200, 220 },
		},
		{ Id = "SellStation", Title = "SELL STATION", Position = { 50, 0, 0 }, Panel = nil, Color = { 230, 200, 50 } },
		{
			Id = "Leaderboards",
			Title = "LEADERBOARDS",
			Position = { 50, 0, 28 },
			Panel = nil,
			Color = { 120, 120, 140 },
		},
		-- Reserved for future updates (built as empty plots with a sign, no gameplay yet)
		{
			Id = "QuestCenter",
			Title = "QUEST CENTER (SOON)",
			Position = { -34, 0, -72 },
			Panel = nil,
			Color = { 90, 90, 100 },
		},
		{
			Id = "MutantIndex",
			Title = "MUTANT INDEX (SOON)",
			Position = { 34, 0, 72 },
			Panel = nil,
			Color = { 90, 90, 100 },
		},
	} :: { { Id: string, Title: string, Position: Vec, Panel: string?, Color: { number } } },
}

-- 16 private laboratories around the hub perimeter: 4 per side, doors facing the plaza.
MapLayout.Lab = {
	Count = MapLayout.MaxPlayers,
	PlotSize = 40, -- the plot (expansion space); the building itself is Size x Size
	Size = 36,
	WallHeight = 14,
	DoorWidth = 10,
	Inset = 125, -- distance from the hub center to the lab centers
	SideOffsets = { -88, -40, 40, 88 }, -- positions along each side (the gap in the middle is the exit)
}

-- The four sides in order: north (-Z), east (+X), south (+Z), west (-X).
-- Yaw turns the lab so its local +Z axis (the door side) points at the hub center.
local SIDES = {
	{ Axis = "X", Fixed = -1, Yaw = 0 }, -- north row: door faces +Z
	{ Axis = "Z", Fixed = 1, Yaw = -math.pi / 2 }, -- east row: door faces -X
	{ Axis = "X", Fixed = 1, Yaw = math.pi }, -- south row: door faces -Z
	{ Axis = "Z", Fixed = -1, Yaw = math.pi / 2 }, -- west row: door faces +X
}

-- Returns the center of lab i and its yaw (radians around Y). Labs 1-4 north, 5-8 east, 9-12 south, 13-16 west.
function MapLayout.GetLabPlacement(index: number): (Vec, number)
	local lab = MapLayout.Lab
	local perSide = #lab.SideOffsets
	local side = SIDES[math.floor((index - 1) / perSide) % #SIDES + 1]
	local offset = lab.SideOffsets[(index - 1) % perSide + 1]
	if side.Axis == "X" then
		return { offset, 0, side.Fixed * lab.Inset }, side.Yaw
	end
	return { side.Fixed * lab.Inset, 0, offset }, side.Yaw
end

-- The zone box of lab i (inside its walls). Labs are square and turned by multiples of 90 degrees,
-- so the box stays axis-aligned.
function MapLayout.GetLabZone(index: number): ZoneBox
	local center = MapLayout.GetLabPlacement(index)
	local half = MapLayout.Lab.Size / 2 - 0.5
	return {
		Name = "Lab" .. index,
		Min = { center[1] - half, -5, center[3] - half },
		Max = { center[1] + half, 60, center[3] + half },
		Safe = true,
	}
end

-- The hub zone (safe). Checked after the labs.
MapLayout.HubZone = { Name = "Hub", Min = { -150, -20, -150 }, Max = { 150, 250, 150 }, Safe = true } :: ZoneBox

-- The zone name used when a player is in none of the zones (outside the playable world).
MapLayout.WildernessZone = { Name = "Wilderness", Min = { 0, 0, 0 }, Max = { 0, 0, 0 }, Safe = false } :: ZoneBox

return MapLayout
