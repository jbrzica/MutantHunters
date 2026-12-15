--!strict
--[[
	MapLayout
	=========
	Positions and sizes for the greybox (placeholder) map. MapBuilder builds the map from these numbers
	when the server starts, so you can move things by editing this file.

	Coordinates are {X, Y, Z} in studs. Y = 0 is the top of the ground.
	Zones are boxes: a player is "in" a zone if their position is between Min and Max on every axis.
	Zones are checked in priority order (laboratories first, then ZoneOrder).
]]

export type Vec = { number }
export type ZoneBox = { Name: string, Min: Vec, Max: Vec, Safe: boolean, Tier: number? }

local MapLayout = {}

MapLayout.Hub = {
	Center = { 0, 0, 0 },
	Size = { 300, 300 }, -- X, Z
	SpawnPosition = { 0, 0, 0 },
	ShopPosition = { -60, 0, -45 },
	ScientistStallPosition = { -60, 0, 45 },
	SellStationPosition = { 60, 0, -45 },
	InfoBoardPosition = { 60, 0, 45 },
}

MapLayout.Lab = {
	Count = 12,
	Size = 36, -- square, studs
	WallHeight = 14,
	DoorWidth = 10,
	Spacing = 44, -- distance between lab centers along a row
	FirstX = -110, -- X of the first lab in each row
	RowZ = 125, -- north row at -RowZ, south row at +RowZ
	PerRow = 6,
}

-- Returns the center position and door direction (+1 = door faces +Z, -1 = faces -Z) of lab i.
function MapLayout.GetLabPlacement(index: number): (Vec, number)
	local lab = MapLayout.Lab
	local row = if index <= lab.PerRow then -1 else 1
	local column = (index - 1) % lab.PerRow
	local x = lab.FirstX + column * lab.Spacing
	local z = row * lab.RowZ
	return { x, 0, z }, -row -- doors face the hub center
end

MapLayout.Tier1 = {
	GroundCenter = { 440, 0, 0 },
	GroundSize = { 520, 500 }, -- X, Z
	GatePosition = { 150, 0, 0 },
	TreeCount = 70,
	TreeSeed = 1234, -- change for a different (but still fixed) tree layout
	ParkourBase = { 300, 0, -190 },
	BossArenaCenter = { 600, 0, 140 },
	BossArenaRadius = 42,
	-- Natural capsule spawn points. Luck > 1 = rarer capsules (parkour rewards).
	CapsuleSpawns = {
		{ Position = { 210, 0, -60 }, Luck = 1 },
		{ Position = { 230, 0, 70 }, Luck = 1 },
		{ Position = { 260, 0, 160 }, Luck = 1 },
		{ Position = { 270, 0, -120 }, Luck = 1 },
		{ Position = { 320, 0, 20 }, Luck = 1 },
		{ Position = { 340, 0, 210 }, Luck = 1 },
		{ Position = { 360, 0, -60 }, Luck = 1 },
		{ Position = { 390, 0, 110 }, Luck = 1 },
		{ Position = { 420, 0, -230 }, Luck = 1 },
		{ Position = { 440, 0, 0 }, Luck = 1 },
		{ Position = { 470, 0, 190 }, Luck = 1 },
		{ Position = { 480, 0, -110 }, Luck = 1 },
		{ Position = { 520, 0, 60 }, Luck = 1 },
		{ Position = { 540, 0, -200 }, Luck = 1 },
		{ Position = { 560, 0, -40 }, Luck = 1 },
		{ Position = { 600, 0, -130 }, Luck = 1 },
		{ Position = { 640, 0, 20 }, Luck = 1 },
		{ Position = { 660, 0, -220 }, Luck = 1 },
		{ Position = { 680, 0, 230 }, Luck = 1 },
		{ Position = { 500, 0, 230 }, Luck = 1 },
		-- Top of the parkour tower (filled in by MapBuilder with the real height)
		{ Position = { 300, 0, -190 }, Luck = 2.5, Parkour = true },
	} :: { { Position: Vec, Luck: number, Parkour: boolean? } },
	EnemySpawns = {
		{ 250, 0, 20 },
		{ 300, 0, 140 },
		{ 330, 0, -90 },
		{ 410, 0, 60 },
		{ 450, 0, -160 },
		{ 500, 0, 120 },
		{ 560, 0, -90 },
		{ 640, 0, -60 },
	},
}

-- Locked gates for tiers that are not built yet (decoration + information sign)
MapLayout.LockedGates = {
	{ Tier = 2, Position = { -150, 0, -60 } },
	{ Tier = 3, Position = { -150, 0, 0 } },
	{ Tier = 4, Position = { -150, 0, 60 } },
}

-- Zones checked after laboratories, in this order (first match wins).
MapLayout.ZoneOrder = {
	{ Name = "Hub", Min = { -150, -30, -150 }, Max = { 150, 250, 150 }, Safe = true },
	{ Name = "Tier1Boss", Min = { 555, -60, 95 }, Max = { 645, 300, 185 }, Safe = false, Tier = 1 },
	{ Name = "Tier1", Min = { 150, -60, -260 }, Max = { 710, 300, 260 }, Safe = false, Tier = 1 },
} :: { ZoneBox }

-- The zone name used when a player is in none of the zones above.
MapLayout.WildernessZone = { Name = "Wilderness", Min = { 0, 0, 0 }, Max = { 0, 0, 0 }, Safe = false } :: ZoneBox

-- Builds the zone box for lab i (the inside of its walls).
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

return MapLayout
