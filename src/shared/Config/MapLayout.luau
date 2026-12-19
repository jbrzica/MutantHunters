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
	ExitWidth = 28, -- three forest arches, plus the south radio trail
	SpawnPosition = { 0, 0, 42 },
	-- Stations are grouped: gear on the west side of the plaza, economy on the east side.
	Stations = {
		{
			Id = "WeaponShop",
			Title = "GEAR",
			Position = { -27, 0, 22 },
			Panel = "Shop",
			Color = { 200, 120, 40 },
		},
		{
			Id = "BackpackShop",
			Title = "BACKPACKS",
			Position = { -55, 0, 13 },
			Panel = "Gear",
			Color = { 90, 160, 220 },
		},
		{
			Id = "EnchantStation",
			Title = "ENCHANTMENTS",
			Position = { -81, 0, -34 },
			Panel = "Gear",
			Color = { 170, 90, 230 },
		},
		{
			Id = "ScientistStation",
			Title = "SCIENTISTS",
			Position = { 69, 0, -19 },
			Panel = "Scientists",
			Color = { 80, 200, 220 },
		},
		{ Id = "SellStation", Title = "SELL STATION", Position = { 55, 0, 21 }, Panel = nil, Color = { 230, 200, 50 } },
	} :: { { Id: string, Title: string, Position: Vec, Panel: string?, Color: { number } } },
}

-- The campus steps down into a central pedestrian valley. Plots remain cardinal so the
-- existing authoritative lab access boxes still match their walls exactly.
MapLayout.Lab = {
	Count = MapLayout.MaxPlayers,
	PlotSize = 40,
	Size = 36,
	WallHeight = 14,
	DoorWidth = 10,
}
-- X, terrace elevation, Z, quarter turns. Grouped by approach rather than by a square grid.
local plots = {
	{ -43, 4, -45, 0 },
	{ -122, 8, 57, 2 },
	{ -65, 0, 49, 1 },
	{ -75, 4, -102, 0 },
	{ -121, 17, -84, 0 },
	{ -37, 9, -126, 0 },
	{ 57, 8, -122, 0 },
	{ 112, 10, -97, -1 },
	{ 104, 0, -46, -1 },
	{ 90, 6, 43, -1 },
	{ 122, 11, 83, -1 },
	{ 56, 0, 110, 2 },
	{ -114, 6, 96, 1 },
	{ -57, 8, 125, 2 },
	{ -45, 7, 178, 1 },
	{ 63, 3, 174, -1 },
}
function MapLayout.GetLabPlacement(index: number): (Vec, number)
	local row = plots[index]
	return { row[1], row[2], row[3] }, row[4] * math.pi / 2
end

-- The zone box of lab i (inside its walls). Labs are square and turned by multiples of 90 degrees,
-- so the box stays axis-aligned.
function MapLayout.GetLabZone(index: number): ZoneBox
	local center = MapLayout.GetLabPlacement(index)
	local half = MapLayout.Lab.Size / 2 - 0.5
	return {
		Name = "Lab" .. index,
		Min = { center[1] - half, center[2] - 5, center[3] - half },
		Max = { center[1] + half, center[2] + 60, center[3] + half },
		Safe = true,
	}
end

-- The hub zone (safe). Checked after the labs.
MapLayout.HubZone = { Name = "Hub", Min = { -150, -20, -150 }, Max = { 150, 250, 300 }, Safe = true } :: ZoneBox

-- The zone name used when a player is in none of the zones (outside the playable world).
MapLayout.WildernessZone = { Name = "Wilderness", Min = { 0, 0, 0 }, Max = { 0, 0, 0 }, Safe = false } :: ZoneBox

-- Reserve the east wall for the research benches and the aisle in front of them.
function MapLayout.PedestalX(column: number, columns: number, campus: boolean): number
	local xMin, span = if campus then -12.5 else -14, if campus then 20.4 else 28
	return xMin + column * span / math.max(1, columns - 1)
end

return MapLayout
