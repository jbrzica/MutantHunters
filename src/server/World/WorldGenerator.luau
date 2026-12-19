--!strict
--[[
	WorldGenerator
	==============
	Builds the code-GENERATED greybox world (MapMode "Generated" / "Auto" without an authored world):

	  Workspace.World  (attribute MH_Generated = true: owned by code, rebuilt every server start)
	    SafeHub          floor, walls with 4 exits + sight-blocking baffles, spawn, stations, 16 lab plots
	    Biomes.Tier1     regions A/B/C, deep plateau with cliffs and ramps, river + bridge, waterfall,
	                     radio tower, trees/mushrooms/crystals, paths, arenas, spawn markers
	    Biomes.Tier2..4  built by World/TierWorld (Stage E): wasteland, ridge, crystal canyons, summit
	    CaveNetwork      4 layers carved out of rock terrain, landmarks, lights, markers, courses
	    ReservedExpansionAreas  ground + invisible markers ONLY
	    Connections      gate markers

	Terrain is ONLY written when the place's terrain is empty (Terrain:CountCells() == 0), so terrain a
	developer sculpted in Studio is never overwritten. Everything is plain Parts/Terrain, no asset ids.
	All gameplay positions come from MapLayout / WorldConfig / CaveConfig and become MARKERS
	(World/Markers.luau); MapBuilder then reads the markers exactly like in an authored world.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local MapLayout = require(Shared.Config.MapLayout)
local WorldConfig = require(Shared.Config.WorldConfig)
local CaveConfig = require(Shared.Config.CaveConfig)
local BiomeConfig = require(Shared.Config.BiomeConfig)
local WorldLogic = require(Shared.Logic.WorldLogic)
local CombatConfig = require(Shared.Config.CombatConfig)

local Flora = require(script.Parent.CampusFlora)
local Kit = require(script.Parent.HubKit)
local FrontierArt = require(script.Parent.FrontierArt)
local Build = require(script.Parent.Build)
local Markers = require(script.Parent.Markers)
local Highlands = require(script.Parent.Highlands)
local Districts = require(script.Parent.AlpineDistricts)
local Valley = require(script.Parent.MountainValley)
local TierWorld = require(script.Parent.TierWorld)

local Tags = Markers.Tags
local WorldGenerator = {}

local SURFACE_BOTTOM = -20 -- surface ground terrain goes from here up to y = 0
local WALL_HEIGHT = 70 -- boundary mountains around the playable world

local rng = Random.new(20260)
local terrain = workspace.Terrain
local writeTerrain = false
local avoid: { Vector3 } = {} -- points decorations must keep away from
local clearAreas: { { Center: Vector3, Radius: number } } = {} -- larger areas kept free (arenas, courses)

local function folder(name: string, parent: Instance): Folder
	local existing = parent:FindFirstChild(name)
	if existing and existing:IsA("Folder") then
		return existing
	end
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

local function v(a: { number }): Vector3
	return Vector3.new(a[1], a[2], a[3])
end

-- Fills an axis-aligned box with terrain, in chunks (very large single fills are slow).
local function fillBox(min: Vector3, max: Vector3, material: Enum.Material)
	if not writeTerrain then
		return
	end
	local step = 128
	local x = min.X
	while x < max.X do
		local x2 = math.min(x + step, max.X)
		local z = min.Z
		while z < max.Z do
			local z2 = math.min(z + step, max.Z)
			local size = Vector3.new(x2 - x, max.Y - min.Y, z2 - z)
			terrain:FillBlock(CFrame.new((x + x2) / 2, (min.Y + max.Y) / 2, (z + z2) / 2), size, material)
			z = z2
		end
		x = x2
	end
end

local function fillOriented(cf: CFrame, size: Vector3, material: Enum.Material)
	if writeTerrain then
		terrain:FillBlock(cf, size, material)
	end
end

local function fillBall(center: Vector3, radius: number, material: Enum.Material)
	if writeTerrain then
		terrain:FillBall(center, radius, material)
	end
end

local function nearAvoid(p: Vector3, radius: number): boolean
	for _, a in avoid do
		if (Vector3.new(a.X - p.X, 0, a.Z - p.Z)).Magnitude < radius then
			return true
		end
	end
	for _, area in clearAreas do
		if (Vector3.new(area.Center.X - p.X, 0, area.Center.Z - p.Z)).Magnitude < area.Radius then
			return true
		end
	end
	return false
end

local function keepClear(center: Vector3, radius: number)
	table.insert(clearAreas, { Center = center, Radius = radius })
end

-- Is (x, z) inside a box (x/z only)?
local function inBoxXZ(box: any, x: number, z: number): boolean
	return x >= box.Min[1] and x <= box.Max[1] and z >= box.Min[3] and z <= box.Max[3]
end

-- Inside a Tier 3 canyon trench?
local function inCanyon(x: number, z: number, margin: number): boolean
	for _, canyon in WorldConfig.Canyons do
		if
			math.abs(x - canyon.X) <= canyon.Width / 2 + margin
			and z >= canyon.Min - margin
			and z <= canyon.Max + margin
		then
			return true
		end
	end
	return false
end

-- Inside (or close to) a hazard box?
local function nearHazard(x: number, z: number, margin: number): boolean
	for _, h in WorldConfig.Hazards do
		if x >= h.Min[1] - margin and x <= h.Max[1] + margin and z >= h.Min[3] - margin and z <= h.Max[3] + margin then
			return true
		end
	end
	return false
end

--[[
	Surface height of the generated world at (x, z): canyon floors, the ridge, then each tier's region
	surface (WorldConfig.Tiers[t].Surface; deeper regions are checked first, like the zones).
]]
local function groundY(x: number, z: number): number
	if inCanyon(x, z, 0) then
		return WorldConfig.Canyons[1].Floor
	end
	local ridge = WorldConfig.ExtraZones[1]
	if inBoxXZ(ridge, x, z) then
		return WorldConfig.Tiers[2].Surface.A
			+ (420 + x) / 840 * (WorldConfig.Tiers[3].Surface.A - WorldConfig.Tiers[2].Surface.A)
	end
	for regionIndex = #WorldConfig.RegionOrder, 1, -1 do
		local region = WorldConfig.RegionOrder[regionIndex]
		for tier = 1, 4 do
			local info = WorldConfig.Tiers[tier]
			for _, box in info.Regions[region] or {} do
				if inBoxXZ(box, x, z) then
					return info.Surface[region]
				end
			end
		end
	end
	return 0
end

---------------------------------------------------------------------------------------------------
-- SAFE HUB
---------------------------------------------------------------------------------------------------

local function buildStall(parent: Instance, position: Vector3, title: string, color: Color3, stationId: string)
	local model = Instance.new("Model")
	model.Name = stationId
	model.Parent = parent
	local facing = CFrame.lookAt(position, position + Vector3.new(position.X, 0, position.Z - 48))
	local counter = Build.part({
		Name = "Counter",
		Size = Vector3.new(14, 4, 4),
		CFrame = facing * CFrame.new(0, 2, 0),
		Color = color,
		Material = Enum.Material.Metal,
		Parent = model,
	})
	counter:SetAttribute("StationId", stationId)
	game:GetService("CollectionService"):AddTag(counter, Tags.Station)
	Kit.kiosk(model, facing, title, color)
end

local function buildHub(world: Instance)
	local hubFolder = folder("SafeHub", world)
	local layout = MapLayout.Hub
	local size, half = layout.Size, layout.Size[1] / 2
	Build.part({
		Name = "Plaza",
		Size = Vector3.new(size[1], 1, size[2]),
		Position = Vector3.new(0, -0.3, 0),
		Color = Color3.fromRGB(110, 115, 120),
		Material = Enum.Material.Concrete,
		Parent = hubFolder,
	})
	-- Walls: one exit in the middle of every side, and a baffle wall just inside each exit so nobody
	-- outside has a straight line of sight (ranged shots) deep into the hub.
	local walls = folder("Walls", hubFolder)
	local h, exitHalf = layout.WallHeight, layout.ExitWidth / 2
	local segment = half - exitHalf
	for _, side in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
		local nx, nz = side[1], side[2]
		if nz == 1 then
			continue
		end
		for _, sign in { -1, 1 } do
			local along = sign * (exitHalf + segment / 2)
			local pos = Vector3.new(
				nx * half + (if nx == 0 then along else 0),
				h / 2,
				nz * half + (if nz == 0 then along else 0)
			)
			local sz = if nx == 0 then Vector3.new(segment, h, 2) else Vector3.new(2, h, segment)
			Build.part({ Name = "Wall", Size = sz, Position = pos, Color = Color3.fromRGB(70, 75, 85), Parent = walls })
		end
		local baffleDepth = 55 -- in front of the labs, so the lane between labs stays open
		local baffle = Vector3.new(nx * (half - baffleDepth), h / 2, nz * (half - baffleDepth))
		Build.part({
			Name = "ExitBaffle",
			Size = if nx == 0
				then Vector3.new(layout.ExitWidth + 12, h, 2)
				else Vector3.new(2, h, layout.ExitWidth + 12),
			Position = baffle,
			Color = Color3.fromRGB(85, 90, 100),
			Parent = walls,
		})
		-- Safe boundary line + signs
		Build.part({
			Name = "SafeLine",
			Size = if nx == 0 then Vector3.new(layout.ExitWidth, 0.2, 1.5) else Vector3.new(1.5, 0.2, layout.ExitWidth),
			Position = Vector3.new(nx * half, 0.3, nz * half),
			Color = Color3.fromRGB(80, 255, 140),
			Material = Enum.Material.Neon,
			CanCollide = false,
			Parent = walls,
		})
		local outward = Vector3.new(nx, 0, nz)
		Build.sign(
			"DangerSign",
			Vector3.new(nx * (half + 6), 9, nz * (half + 6)) + Vector3.new(nz, 0, nx) * (exitHalf + 4),
			outward,
			Vector2.new(14, 4),
			"SAFE HUB\nNo PvP inside",
			walls,
			Color3.fromRGB(120, 255, 150)
		)
		Build.sign(
			"ForestSign",
			Vector3.new(nx * (half - 4), 9, nz * (half - 4)) + Vector3.new(nz, 0, nx) * (exitHalf + 4),
			-outward,
			Vector2.new(16, 4),
			"TIER 1 - CONTAMINATED FOREST\nOuter Forest  Lv 1-3  DANGER",
			walls,
			Color3.fromRGB(255, 200, 90)
		)
	end

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "HubSpawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(12, 0.2, 12)
	spawn.Position = v(layout.SpawnPosition) + Vector3.new(0, 0.1, 0)
	spawn.Color = Color3.fromRGB(80, 200, 255)
	spawn.Material = Enum.Material.Metal
	spawn.Transparency = 1
	spawn.Duration = 0 -- no forcefield: safety comes from the safe zone
	spawn.Neutral = true
	spawn.Parent = hubFolder
	game:GetService("CollectionService"):AddTag(spawn, Tags.HubSpawn)

	Kit.plaza(hubFolder)
	Kit.gardens(hubFolder)
	local shops = folder("Shops", hubFolder)
	for _, station in layout.Stations do
		buildStall(shops, v(station.Position), station.Title, Build.rgb(station.Color), station.Id)
	end

	local plots = folder("BasePlots", hubFolder)
	for i = 1, MapLayout.Lab.Count do
		local center, yaw = MapLayout.GetLabPlacement(i)
		Markers.create(
			Tags.LabPlot,
			"LabPlot" .. i,
			CFrame.new(v(center) - Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, yaw + math.pi, 0), -- top = floor, Front face = door side
			Vector3.new(MapLayout.Lab.PlotSize, 1, MapLayout.Lab.PlotSize),
			{ LabIndex = i },
			plots
		)
	end
	table.insert(avoid, Vector3.new(0, 0, 0))
end

---------------------------------------------------------------------------------------------------
-- TIER 1 SURFACE
---------------------------------------------------------------------------------------------------

local REGION_MATERIAL = {
	A = Enum.Material.Grass,
	B = Enum.Material.LeafyGrass,
	C = Enum.Material.Grass,
}

local function buildTier1Terrain()
	local t1 = WorldConfig.Tiers[1]
	for region, boxes in t1.Regions do
		for _, box in boxes do
			local top = if region == "C" then WorldConfig.DeepPlateauHeight else 0
			fillBox(
				Vector3.new(box.Min[1], SURFACE_BOTTOM, box.Min[3]),
				Vector3.new(box.Max[1], top, box.Max[3]),
				REGION_MATERIAL[region]
			)
		end
	end
	-- Ramps from the Inner forest up the cliff to the Deep plateau (west trail, central route, east trail)
	local rise, run = WorldConfig.DeepPlateauHeight, 60
	local angle = math.atan(rise / run)
	for _, x in { -330, 0, 360 } do
		local length = math.sqrt(rise * rise + run * run) + 6
		local cf = CFrame.new(x, rise / 2 - 3, -460 + run / 2) * CFrame.Angles(angle, 0, 0)
		fillOriented(cf, Vector3.new(24, 6, length), Enum.Material.Ground)
		keepClear(Vector3.new(x, 0, -430), 35)
	end
	-- The waterline turns both sides of the campus into coves.
	local b = t1.Bounds
	for _, s in { -1, 1 } do
		local x = if s < 0 then -452 else 420
		fillBox(Vector3.new(x, SURFACE_BOTTOM, -660), Vector3.new(x + 32, 66, 100), Enum.Material.Rock)
		for j = 0, 15 do
			local z = -624 + j * 45
			if math.abs(z + 540) > 49 or s > 0 then
				fillBall(
					Vector3.new(442 * s, 48 + 12 * math.cos(j * 2.7), z),
					22 + 9 * math.sin(1.7 * j),
					Enum.Material.Rock
				)
			end
		end
	end
	-- Low gorge lip keeps the viaduct visible from the valley floor.
	fillBox(Vector3.new(-420, SURFACE_BOTTOM, -630), Vector3.new(420, 20, -620), Enum.Material.Rock)
	-- A walkable forest track in the same terrain as the forest floor. Breaks at the bridge.
	for z = -360, -160, 16 do
		local offset = math.sin(z / 31) * 2
		fillBox(Vector3.new(-6 + offset, -5, z - 8), Vector3.new(6 + offset, 0, z + 8), Enum.Material.Ground)
	end
	-- Contaminated river across the Inner forest (north band), crossed by the central bridge and two fords
	fillBox(Vector3.new(b.Min[1], -6, -392), Vector3.new(b.Max[1], 0, -372), Enum.Material.Air)
	fillBox(Vector3.new(b.Min[1], -6, -392), Vector3.new(b.Max[1], -1.5, -372), Enum.Material.Water)
	for _, x in { -330, 360 } do
		fillBox(Vector3.new(x - 10, -6, -392), Vector3.new(x + 10, -1, -372), Enum.Material.Rock) -- shallow ford
	end
	-- Waterfall pool (west cliff)
	fillBox(Vector3.new(-404, -4, -114), Vector3.new(-386, 0, -86), Enum.Material.Air)
	fillBox(Vector3.new(-404, -4, -114), Vector3.new(-386, -1, -86), Enum.Material.Water)
end

local function buildTier1Features(t1Folder: Instance)
	local decorations = folder("Decorations", t1Folder)
	local paths = folder("Paths", t1Folder)
	-- Central bridge over the river (short, exposed route)
	Build.part({
		Name = "CentralBridge",
		Size = Vector3.new(14, 1.2, 36),
		Position = Vector3.new(0, 0.2, -382),
		Color = Color3.fromRGB(110, 90, 60),
		Material = Enum.Material.WoodPlanks,
		Parent = paths,
	})
	Flora.trail(paths)
	-- Path markings for the extraction routes
	for _, route in WorldConfig.ExtractionRoutes do
		local points = route.Waypoints
		for i = 2, #points do
			local a, b2 = v(points[i - 1]), v(points[i])
			a = Vector3.new(a.X, groundY(a.X, a.Z) + 0.15, a.Z)
			b2 = Vector3.new(b2.X, groundY(b2.X, b2.Z) + 0.15, b2.Z)
			local length = (b2 - a).Magnitude
			Build.part({
				Name = route.Id,
				Size = Vector3.new(if route.Kind == "Short" then 8 else 10, 0.3, length),
				CFrame = CFrame.lookAt((a + b2) / 2, b2),
				Color = if route.Kind == "Short" then Color3.fromRGB(150, 120, 90) else Color3.fromRGB(120, 110, 80),
				Material = Enum.Material.Pebble,
				CanCollide = false,
				CanQuery = false,
				Parent = paths,
			})
			table.insert(avoid, (a + b2) / 2)
		end
	end
	-- Cover along the long west trail (rocks), so it is the "safer" route
	for i = 1, 14 do
		local p = Vector3.new(-360 + rng:NextNumber(-25, 25), 0, -320 + i * 22)
		fillBall(p, rng:NextNumber(4, 7), Enum.Material.Rock)
		keepClear(p, 8)
	end
	-- Region signs (recommended levels)
	local function regionSign(position: Vector3, facing: Vector3, region: string)
		local range = WorldConfig.RecommendedLevels[1][region]
		local axis = facing:Cross(Vector3.yAxis)
		for _, s in { -1, 1 } do
			Build.part({
				Name = "TrailSignPost",
				Size = Vector3.new(0.7, 7.7, 0.7),
				Position = position + axis * s * 6 - Vector3.new(0, 4.2, 0) - facing * 0.34,
				Color = Color3.fromRGB(66, 78, 87),
				Material = Enum.Material.Metal,
				CanCollide = false,
				CanQuery = false,
				CanTouch = false,
				Parent = decorations,
			})
		end
		Build.sign(
			"RegionSign" .. region,
			position,
			facing,
			Vector2.new(16, 4),
			string.format(
				"%s FOREST\nRecommended Lv %d-%d",
				string.upper(WorldConfig.RegionNames[region]),
				range[1],
				range[2]
			),
			decorations,
			if region == "C" then Color3.fromRGB(255, 90, 90) else Color3.fromRGB(255, 220, 120)
		)
	end
	regionSign(Vector3.new(14, 8, -300), Vector3.new(0, 0, 1), "B")
	regionSign(Vector3.new(-300, 8, 14), Vector3.new(1, 0, 0), "B")
	regionSign(Vector3.new(300, 8, 14), Vector3.new(-1, 0, 0), "B")
	for _, x in { -330, 0, 360 } do
		regionSign(Vector3.new(x + 16, 8, -400), Vector3.new(0, 0, 1), "C")
	end
	-- Waterfall (a see-through sheet the secret climb hides behind) + cliff ledge niche
	Build.part({
		Name = "Waterfall",
		Size = Vector3.new(1, 44, 22),
		Position = Vector3.new(-403, 22, -96),
		Color = Color3.fromRGB(120, 190, 255),
		Material = Enum.Material.Glass,
		Transparency = 0.35,
		CanCollide = false,
		CanQuery = false,
		Parent = decorations,
	})
	Flora.falls(decorations)
	-- Radio tower pillar (the Cartographer's climb goes around it)
	Build.part({
		Name = "RadioTower",
		Size = Vector3.new(4, 34, 4),
		Position = Vector3.new(-200, 17, 230),
		Color = Color3.fromRGB(150, 60, 50),
		Material = Enum.Material.Metal,
		Parent = decorations,
	})
	Build.part({
		Name = "Antenna",
		Size = Vector3.new(0.6, 18, 0.6),
		Position = Vector3.new(-200, 46, 230),
		Color = Color3.fromRGB(200, 200, 200),
		Material = Enum.Material.Metal,
		Parent = decorations,
	})
	keepClear(Vector3.new(-200, 0, 230), 24) -- radio tower climb
	keepClear(Vector3.new(-400, 0, -96), 26) -- waterfall + secret climb
	for z = -370, -150, 18 do
		keepClear(Vector3.new(0, 0, z), 13)
	end
	keepClear(Vector3.new(0, 0, -382), 22) -- central bridge
end

local function buildArena(parent: Instance, center: Vector3, radius: number, title: string, entranceAngle: number)
	local arena = Instance.new("Model")
	arena.Name = title
	arena.Parent = parent
	Build.disc(
		"ArenaFloor",
		center + Vector3.new(0, 0.15, 0),
		radius * 2,
		0.3,
		Color3.fromRGB(60, 40, 70),
		Enum.Material.Slate,
		arena
	)
	local segments = 24
	for i = 0, segments - 1 do
		local a = (i / segments) * math.pi * 2
		local diff = math.abs(math.atan2(math.sin(a - entranceAngle), math.cos(a - entranceAngle)))
		if diff > 0.45 then
			local pos = center + Vector3.new(math.cos(a) * radius, 4, math.sin(a) * radius)
			Build.part({
				Name = "ArenaWall",
				Size = Vector3.new(1.5, 8, 2 * math.pi * radius / segments + 0.6),
				CFrame = CFrame.new(pos) * CFrame.Angles(0, -a, 0),
				Color = Color3.fromRGB(50, 30, 55),
				Material = Enum.Material.Slate,
				Parent = arena,
			})
		end
	end
	local entrance = center + Vector3.new(math.cos(entranceAngle), 0, math.sin(entranceAngle)) * (radius + 4)
	Build.sign(
		"ArenaSign",
		entrance + Vector3.new(0, 10, 0),
		entrance - center,
		Vector2.new(16, 4),
		title,
		arena,
		Color3.fromRGB(255, 80, 80)
	)
end

-- Scatters `count` points inside a region's boxes (fixed seed), at least `spacing` apart and away from avoid points.
local function scatter(
	boxes: { any },
	count: number,
	seed: number,
	spacing: number,
	zones: { any },
	region: string,
	tier: number
): { Vector3 }
	local r = Random.new(seed)
	local points: { Vector3 } = {}
	local tries = 0
	while #points < count and tries < count * 60 do
		tries += 1
		local box = boxes[r:NextInteger(1, #boxes)]
		local x = r:NextNumber(box.Min[1] + 15, box.Max[1] - 15)
		local z = r:NextNumber(box.Min[3] + 15, box.Max[3] - 15)
		local y = groundY(x, z)
		local zone = WorldLogic.findZone(zones, { x, y + 3, z })
		local ok = zone ~= nil
			and zone.Region == region
			and zone.Tier == tier
			and not zone.CaveLayer
			and not nearAvoid(Vector3.new(x, y, z), 14)
			and not inCanyon(x, z, 6)
			and not nearHazard(x, z, 6)
		if tier == 1 then
			-- keep clear of the river and the deep cliff edge
			ok = ok and math.abs(x) < 385 and not (z > -398 and z < -366) and not (z > -470 and z < -450)
		elseif tier == 2 or tier == 3 then
			ok = ok and math.abs(x) > 464
		elseif tier == 4 then
			-- keep clear of the terrace cliff edges and their ramps
			ok = ok and not (z > -962 and z < -938) and not (z > -1112 and z < -1088)
		end
		if ok then
			for _, p in points do
				if (Vector3.new(p.X - x, 0, p.Z - z)).Magnitude < spacing then
					ok = false
					break
				end
			end
		end
		if ok then
			table.insert(points, Vector3.new(x, y, z))
		end
	end
	return points
end

-- Arena entrances face the way players arrive: T1 south (hub), T2 west (gate), T3 east (ridge), T4 south.
local ARENA_ENTRANCE = { [1] = math.pi / 2, [2] = math.pi, [3] = 0, [4] = math.pi / 2 } :: { [number]: number }

-- Keeps the gameplay spots of Tiers 2-4 free BEFORE their scenery is placed.
local function reserveGameplaySpots()
	for _, arena in WorldConfig.BossArenas do
		keepClear(v(arena.Center), arena.Radius + 10)
	end
	for _, guard in WorldConfig.Guardians do
		keepClear(v(guard.Position), 16)
	end
	for _, list in { WorldConfig.SurfaceNpcs, WorldConfig.SurfaceObjects, WorldConfig.HiddenCapsuleSites } do
		for _, item in list do
			keepClear(v(item.Position), 8)
		end
	end
	for _, h in WorldConfig.Hazards do
		keepClear(Vector3.new((h.Min[1] + h.Max[1]) / 2, h.Min[2], (h.Min[3] + h.Max[3]) / 2), 10)
	end
	for _, connection in WorldConfig.Connections do
		keepClear(v(connection.Position), 22)
	end
end

-- Spawn points, guardians, arenas, NPCs and objects of every tier (all as markers).
local function buildGameplay(biomes: Instance, zones: { any })
	local function tierFolder(tier: number, name: string): Folder
		return folder(name, folder("Tier" .. tier, biomes))
	end
	for _, arena in WorldConfig.BossArenas do
		local c = v(arena.Center)
		local arenaFolder = tierFolder(arena.Tier, "BossArenas")
		local boss = CombatConfig.Bosses[arena.BossId]
		local title = string.upper(if boss then boss.DisplayName else arena.BossId)
		buildArena(arenaFolder, c, arena.Radius, title, ARENA_ENTRANCE[arena.Tier] or math.pi / 2)
		keepClear(c, arena.Radius + 10)
		Markers.create(
			Tags.BossArena,
			arena.BossId,
			CFrame.new(c),
			Vector3.new(4, 1, 4),
			{ BossId = arena.BossId, Tier = arena.Tier, Region = arena.Region },
			arenaFolder
		)
		table.insert(avoid, c)
	end
	for _, guard in WorldConfig.Guardians do
		local p = v(guard.Position)
		local guardianFolder = tierFolder(guard.Tier, "GuardianMarkers")
		Markers.create(Tags.Guardian, guard.GuardId, CFrame.new(p), Vector3.new(4, 1, 4), {
			GuardId = guard.GuardId,
			EnemyId = guard.EnemyId,
			Tier = guard.Tier,
			Region = guard.Region,
		}, guardianFolder)
		Build.disc(
			"GuardianPlinth",
			p + Vector3.new(0, 0.2, 0),
			14,
			0.4,
			Color3.fromRGB(70, 140, 200),
			Enum.Material.Slate,
			guardianFolder
		)
		keepClear(p, 16)
	end
	local index = 0
	for _, site in WorldConfig.HiddenCapsuleSites do
		index += 1
		Markers.create(
			Tags.CapsuleSpawn,
			"HiddenCapsule" .. index,
			CFrame.new(v(site.Position)),
			Vector3.new(4, 1, 4),
			{
				Tier = site.Tier,
				Region = site.Region,
				Luck = site.Luck,
			},
			tierFolder(site.Tier, "CapsuleSpawnPoints")
		)
		table.insert(avoid, v(site.Position))
	end
	for _, setup in WorldConfig.CapsuleRegions do
		local boxes = WorldConfig.Tiers[setup.Tier].Regions[setup.Region]
		local capsuleFolder = tierFolder(setup.Tier, "CapsuleSpawnPoints")
		for _, p in scatter(boxes, setup.Points, setup.Seed, 24, zones, setup.Region, setup.Tier) do
			index += 1
			Markers.create(Tags.CapsuleSpawn, "CapsuleSpawn" .. index, CFrame.new(p), Vector3.new(4, 1, 4), {
				Tier = setup.Tier,
				Region = setup.Region,
				Luck = 1,
			}, capsuleFolder)
			table.insert(avoid, p)
		end
	end
	for groupIndex, group in ipairs(WorldConfig.EnemyGroups) do
		local count = WorldLogic.spawnCount(group.Count, group.Region, WorldConfig)
		local points = scatter({ group.Area }, count, 900 + groupIndex, 30, zones, group.Region, group.Tier)
		local enemyFolder = tierFolder(group.Tier, "EnemySpawnPoints")
		for i, p in points do
			Markers.create(
				Tags.EnemySpawn,
				group.EnemyId .. groupIndex .. "_" .. i,
				CFrame.new(p),
				Vector3.new(3, 1, 3),
				{
					EnemyId = group.EnemyId,
					Tier = group.Tier,
					Region = group.Region,
				},
				enemyFolder
			)
			table.insert(avoid, p)
		end
	end
	for _, npc in WorldConfig.SurfaceNpcs do
		local p = v(npc.Position)
		local zone = WorldLogic.findZone(zones, { p.X, p.Y + 3, p.Z })
		local npcFolder = tierFolder(if zone and zone.Tier then zone.Tier else 2, "QuestNpcs")
		Markers.create(Tags.Npc, npc.NpcId, CFrame.new(p), Vector3.new(2, 1, 2), { NpcId = npc.NpcId }, npcFolder)
		-- a small field tent so the NPC reads as a camp from a distance
		Build.part({
			Name = "CampTent",
			Size = Vector3.new(10, 0.6, 8),
			Position = p + Vector3.new(0, 7, 6),
			Color = Color3.fromRGB(70, 150, 150),
			Material = Enum.Material.Fabric,
			CanCollide = false,
			Parent = npcFolder,
		})
		for _, dx in { -4.6, 4.6 } do
			Build.part({
				Name = "TentPole",
				Size = Vector3.new(0.5, 7, 0.5),
				Position = p + Vector3.new(dx, 3.5, 9.5),
				Color = Color3.fromRGB(60, 60, 60),
				Material = Enum.Material.Metal,
				Parent = npcFolder,
			})
		end
	end
	for _, object in WorldConfig.SurfaceObjects do
		local p = v(object.Position)
		local zone = WorldLogic.findZone(zones, { p.X, p.Y + 3, p.Z })
		Markers.create(
			Tags.QuestObject,
			object.ObjectId,
			CFrame.new(p),
			Vector3.new(2, 1, 2),
			{ ObjectId = object.ObjectId },
			tierFolder(if zone and zone.Tier then zone.Tier else 2, "QuestObjects")
		)
	end
end

local function buildVegetation(t1Folder: Instance)
	local trees = folder("Vegetation", t1Folder)
	local b = WorldConfig.Tiers[1].Bounds
	local placed, tries = 0, 0
	local hub = MapLayout.HubZone
	while placed < 261 and tries < 4000 do
		tries += 1
		local x = rng:NextNumber(b.Min[1] + 12, b.Max[1] - 12)
		local z = rng:NextNumber(b.Min[3] + 12, b.Max[3] - 12)
		local inHub = x > hub.Min[1] - 12 and x < hub.Max[1] + 12 and z > hub.Min[3] - 12 and z < hub.Max[3] + 12
		local inRiver = z > -400 and z < -364
		local nearCliff = z > -476 and z < -444
		local p = Vector3.new(x, groundY(x, z), z)
		if math.abs(x) < 392 and z < 32 and not inHub and not inRiver and not nearCliff and not nearAvoid(p, 12) then
			placed += 1
			local region = if z < -460 then "C" elseif z < -300 or math.abs(x) > 300 then "B" else "A"
			if region == "B" and rng:NextNumber() < 0.35 then
				-- giant glowing mushroom (Inner forest landmark)
				local stem = rng:NextNumber(8, 14)
				Build.part({
					Name = "MushroomStem",
					Shape = Enum.PartType.Cylinder,
					Size = Vector3.new(stem, 2.5, 2.5),
					CFrame = CFrame.new(p + Vector3.new(0, stem / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
					Color = Color3.fromRGB(230, 220, 200),
					Material = Enum.Material.SmoothPlastic,
					Parent = trees,
				})
				Flora.mushroom(trees, CFrame.new(p + Vector3.new(0, stem, 0)), placed)
			elseif region == "C" and rng:NextNumber() < 0.4 then
				-- radioactive crystal (Deep forest landmark)
				local hgt = rng:NextNumber(6, 14)
				Build.part({
					Name = "Crystal",
					Size = Vector3.new(3, hgt, 3),
					CFrame = CFrame.new(p + Vector3.new(0, hgt / 2 - 1, 0)) * CFrame.Angles(
						math.rad(rng:NextNumber(-15, 15)),
						rng:NextNumber(0, 6),
						math.rad(rng:NextNumber(-15, 15))
					),
					Color = if rng:NextNumber() < 0.5
						then Color3.fromRGB(140, 255, 80)
						else Color3.fromRGB(190, 90, 255),
					Material = Enum.Material.Neon,
					Parent = trees,
				})
			else
				local height = rng:NextNumber(19, 38)
				-- Vary the canopy in groves, keeping sightlines to the upper tiers along the trail.
				local grove = math.sin(x / 54) * math.cos(z / 61)
				local clearing = math.abs(x) < 58 or math.abs(z + 382) < 50
				if region ~= "C" then
					height *= if clearing then 0.63 else 1.08 + 0.27 * grove
				end
				local width = rng:NextNumber(1.6, 2.6)
				Build.part({
					Name = "Trunk",
					Shape = Enum.PartType.Cylinder,
					Size = Vector3.new(height, width, width),
					CFrame = CFrame.new(p + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
					Color = if region == "C" then Color3.fromRGB(60, 50, 50) else Color3.fromRGB(80, 60, 45),
					Material = Enum.Material.Wood,
					Parent = trees,
				})
				if region ~= "C" then
					local canopy = rng:NextNumber(23, 38) * (if clearing then 0.72 else 1)
					local hue = rng:NextNumber(0.18, 0.31)
					local brightness = rng:NextNumber(0.48, 0.76)
					-- Keep every trunk, collider and RNG draw. Vary only the canopy.
					-- The central clearing widens into a fan towards the mill and river.
					local corridor = math.clamp(1 - math.abs(x) / (68 + math.max(0, -z - 170) * 0.43), 0, 1)
					local glade = math.clamp(1 - math.abs(z + 351) / 95, 0, 1)
					local opening = math.max(corridor, glade)
					if placed % 5 == 1 and not clearing then
						Flora.fir(trees, CFrame.new(p), height * (1.46 - 0.31 * opening))
					else
						local tint = if placed % 23 == 0
							then Color3.fromRGB(211, 120, 67)
							else Color3.fromHSV(
								math.clamp(hue + 0.038 * grove, 0.17, 0.29),
								0.70,
								brightness + 0.04
							)
						local top = CFrame.new(p + Vector3.new(0, height, 0))
						-- Follow the approaches to the foundry and the crystal valley.
						-- Reuse the grove noise so no spawn or tree draw shifts.
						local edge = math.clamp((math.abs(x) - 235 + grove * 45) / 162, 0, 1)
						local autumn = if x < 0 then Color3.fromRGB(191, 119, 51) else Color3.fromRGB(65, 118, 123)
						tint = tint:Lerp(autumn, edge * 0.72)
						local spread = canopy * (0.94 - 0.34 * opening + 0.08 * grove)
						Flora.crown(trees, top, spread, tint, placed % 4 == 0 and opening < 0.65)
						if placed % 3 == 0 and opening < 0.38 then
							Flora.crown(
								trees,
								top * CFrame.new(5, -height * 0.26, 3),
								spread * 0.56,
								tint:Lerp(Color3.fromRGB(49, 113, 61), 0.4),
								false
							)
						end
					end
				else
					Flora.fir(trees, CFrame.new(p), height * 1.4)
				end
				if placed % 2 == 0 then
					Flora.tuft(trees, CFrame.new(p + Vector3.new(2, 1.85, 1)), 2.8, placed, placed % 4 == 0)
				end
			end
			table.insert(avoid, p)
		end
	end
end

---------------------------------------------------------------------------------------------------
-- FUTURE TIERS (landmarks only), CONNECTIONS, RESERVED AREAS
---------------------------------------------------------------------------------------------------

-- Gate geometry per connection: the direction you walk INTO the destination, and the opening width.
local GATE_SHAPES = {
	T1_T2_Gate = { Into = Vector3.new(-1, 0, 0), Width = 32 },
	T2_T3_Ridge = { Into = Vector3.new(1, 0, 0), Width = 52 },
	T3_T4_Path = { Into = Vector3.new(0, 0, -1), Width = 40 },
} :: { [string]: { Into: Vector3, Width: number } }

-- A checkpoint gate: frame, a see-through field (the ZONE check is the real lock, see
-- ProgressionService) and a sign with the real requirements on the side you arrive from.
local function buildGate(parent: Instance, connection: any, info: any)
	local shape = GATE_SHAPES[connection.Id]
	if not shape then
		return
	end
	local p = v(connection.Position)
	local into = shape.Into
	local across = Vector3.new(-into.Z, 0, into.X)
	local w = shape.Width
	FrontierArt.gate(parent, CFrame.lookAt(p, p + into), w, connection.To)
	for _, side in { -1, 1 } do
		Build.part({
			Name = "GatePillar",
			Size = Vector3.new(4, 30, 4),
			CFrame = CFrame.lookAt(
				p + across * side * (w / 2 + 2) + Vector3.new(0, 15, 0),
				p + across * side * (w / 2 + 2) + Vector3.new(0, 15, 0) + into
			),
			Color = Color3.fromRGB(60, 60, 70),
			Material = Enum.Material.DiamondPlate,
			Parent = parent,
		})
	end
	Build.part({
		Name = "GateBeam",
		Size = Vector3.new(w + 8, 4, 4),
		CFrame = CFrame.lookAt(p + Vector3.new(0, 30, 0), p + Vector3.new(0, 30, 0) + into),
		Color = Color3.fromRGB(60, 60, 70),
		Material = Enum.Material.DiamondPlate,
		Parent = parent,
	})
	local open = info.Implemented and not connection.Future
	Build.part({
		Name = "GateField",
		Size = Vector3.new(w, 26, 1),
		CFrame = CFrame.lookAt(p + Vector3.new(0, 13, 0), p + Vector3.new(0, 13, 0) + into),
		Color = if open then Color3.fromRGB(80, 220, 200) else Color3.fromRGB(255, 60, 60),
		Material = Enum.Material.ForceField,
		Transparency = 0.4,
		CanCollide = not open, -- a closed route is physically shut; an open one is checked by zone
		Parent = parent,
	})
	local previous = BiomeConfig.Tiers[connection.To - 1]
	local boss = previous and previous.BossKey and CombatConfig.Bosses[previous.BossKey]
	Build.sign(
		"GateSign",
		p + Vector3.new(0, 36, 0) - into * 3,
		-into,
		Vector2.new(24, 6),
		string.format(
			"%s\nLevel %d + defeat %s\n%s",
			string.upper(info.Name),
			info.MinLevel,
			if boss then boss.DisplayName else "the previous boss",
			if open then "" else "(closed)"
		),
		parent,
		if open then Color3.fromRGB(120, 230, 210) else Color3.fromRGB(255, 120, 120)
	)
end

local function buildConnections(world: Instance)
	local connections = folder("Connections", world)
	for _, connection in WorldConfig.Connections do
		local p = v(connection.Position)
		Markers.create(
			Tags.Gate,
			connection.Id,
			CFrame.new(p),
			Vector3.new(6, 1, 6),
			{ ConnectionId = connection.Id },
			connections
		)
		local destination = connection.To
		if type(destination) == "number" and connection.From ~= "Cave" and connection.Kind == "Gate" then
			buildGate(connections, connection, BiomeConfig.Tiers[destination])
		end
	end
end

local function buildReserved(world: Instance)
	local reserved = folder("ReservedExpansionAreas", world)
	for _, area in WorldConfig.ReservedAreas do
		local min, max = v(area.Min), v(area.Max)

		Markers.create(
			Tags.Reserved,
			area.Id,
			CFrame.new((min.X + max.X) / 2, 2, (min.Z + max.Z) / 2),
			Vector3.new(max.X - min.X, 4, max.Z - min.Z),
			{ ReservedId = area.Id, Description = area.Description },
			reserved
		)
	end
end

---------------------------------------------------------------------------------------------------
-- CAVE NETWORK
---------------------------------------------------------------------------------------------------

local LANDMARK_LIGHT = {
	BlueMushrooms = Color3.fromRGB(80, 150, 255),
	DeadLights = Color3.fromRGB(40, 40, 50),
	Terminals = Color3.fromRGB(120, 255, 200),
	BrokenContainment = Color3.fromRGB(200, 255, 255),
	GlowingNests = Color3.fromRGB(190, 110, 255),
	HangingRoots = Color3.fromRGB(255, 190, 120),
	CandleCell = Color3.fromRGB(255, 200, 120),
	Cradle = Color3.fromRGB(200, 120, 255),
	Relays = Color3.fromRGB(255, 230, 120),
}

local function roomFloor(room: any): number
	return room.EntryFloor or room.Center[2]
end

local function carveTunnel(a: Vector3, b: Vector3, width: number, height: number, material: Enum.Material)
	local up = Vector3.new(0, height / 2, 0)
	local mid = (a + b) / 2 + up
	local length = (b - a).Magnitude
	if length < 1 then
		return
	end
	fillOriented(CFrame.lookAt(mid, mid + (b - a)), Vector3.new(width, height, length + width), material)
end

local function buildCaveDecor(parent: Instance, room: any)
	local c = v(room.Center)
	local floor = roomFloor(room)
	local base = Vector3.new(c.X, floor, c.Z)
	local light = Build.part({
		Name = "CaveLight",
		Size = Vector3.new(1, 1, 1),
		Position = Vector3.new(c.X, room.Center[2] + room.Size[2] - 3, c.Z),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	local pointLight = Instance.new("PointLight")
	pointLight.Range = math.min(60, math.max(room.Size[1], room.Size[3]) + 10)
	pointLight.Brightness = if room.Landmark == "DeadLights" then 0.3 else 1.4
	pointLight.Color = LANDMARK_LIGHT[room.Landmark or ""] or Color3.fromRGB(170, 230, 170)
	pointLight.Parent = light
	local landmark = room.Landmark
	if landmark == "BlueMushrooms" or (room.Layer == 1 and not landmark) then
		local color = if landmark == "BlueMushrooms"
			then Color3.fromRGB(70, 140, 255)
			else Color3.fromRGB(110, 255, 110)
		for i = 1, 5 do
			local p = base
				+ Vector3.new(
					rng:NextNumber(-room.Size[1] / 3, room.Size[1] / 3),
					0,
					rng:NextNumber(-room.Size[3] / 3, room.Size[3] / 3)
				)
			Build.part({
				Name = "Mushroom",
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(4, 2, 4),
				Position = p + Vector3.new(0, 2.5 + (i % 2), 0),
				Color = color,
				Material = Enum.Material.Neon,
				CanCollide = false,
				CanQuery = false,
				Parent = parent,
			})
		end
	elseif landmark == "OldBridge" then
		Build.part({
			Name = "OldBridge",
			Size = Vector3.new(room.Size[1], 1.5, 10),
			Position = base + Vector3.new(0, 32, 0),
			Color = Color3.fromRGB(100, 80, 60),
			Material = Enum.Material.WoodPlanks,
			Parent = parent,
		})
	elseif landmark == "BrokenContainment" or room.Id == "L2_SpecimenVault" then
		for i = -1, 1 do
			Build.part({
				Name = "BrokenTube",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(10, 6, 6),
				CFrame = CFrame.new(base + Vector3.new(i * 9, 5, -room.Size[3] / 2 + 5))
					* CFrame.Angles(0, 0, math.rad(90)),
				Color = Color3.fromRGB(180, 240, 255),
				Material = Enum.Material.Glass,
				Transparency = 0.5,
				Parent = parent,
			})
		end
	elseif landmark == "HangingRoots" then
		for i = -5, 5 do
			Build.part({
				Name = "Root",
				Size = Vector3.new(0.4, 12, 0.4),
				Position = base + Vector3.new(i * 1.2, 14, room.Size[3] / 2 - 1),
				Color = Color3.fromRGB(90, 60, 40),
				Material = Enum.Material.Wood,
				CanCollide = false,
				CanQuery = false,
				Parent = parent,
			})
		end
	elseif landmark == "GlowingNests" then
		for _ = 1, 4 do
			Build.disc(
				"Nest",
				base + Vector3.new(rng:NextNumber(-14, 14), 0.3, rng:NextNumber(-12, 12)),
				6,
				0.6,
				Color3.fromRGB(190, 110, 255),
				Enum.Material.Neon,
				parent
			)
		end
	elseif landmark == "ScratchedArrows" then
		Build.sign(
			"Arrows",
			base + Vector3.new(0, 6, room.Size[3] / 2 - 1),
			Vector3.new(0, 0, -1),
			Vector2.new(10, 3),
			"<-  <-  ?  ->",
			parent
		)
	elseif landmark == "TheCrossing" then
		Build.sign(
			"Signpost",
			base + Vector3.new(0, 7, 0),
			Vector3.new(0, 0, 1),
			Vector2.new(12, 4),
			"THE CROSSING\nDeeper: west",
			parent
		)
	elseif landmark == "Collapse" then
		-- ledges at both ends of the pit at the entry floor, plus a side ramp out of the pit
		for _, side in { -1, 1 } do
			Build.part({
				Name = "Ledge",
				Size = Vector3.new(room.Size[1], 2, 12),
				Position = Vector3.new(c.X, floor - 1, c.Z + side * (room.Size[3] / 2 - 6)),
				Color = Color3.fromRGB(80, 75, 70),
				Material = Enum.Material.Slate,
				Parent = parent,
			})
		end
		local rampLength = 60
		Build.part({
			Name = "PitRamp",
			Size = Vector3.new(6, 1, rampLength),
			CFrame = CFrame.new(c.X + room.Size[1] / 2 - 4, c.Y + 12, c.Z - 20)
				* CFrame.Angles(math.atan(25 / rampLength), 0, 0),
			Color = Color3.fromRGB(80, 75, 70),
			Material = Enum.Material.Slate,
			Parent = parent,
		})
	elseif landmark == "CandleCell" then
		for _ = 1, 6 do
			Build.part({
				Name = "Candle",
				Size = Vector3.new(0.6, 1.5, 0.6),
				Position = base + Vector3.new(rng:NextNumber(-8, 8), 0.75, rng:NextNumber(-8, 8)),
				Color = Color3.fromRGB(255, 220, 140),
				Material = Enum.Material.Neon,
				CanCollide = false,
				Parent = parent,
			})
		end
	elseif landmark == "Archive" then
		for i = -1, 1 do
			Build.part({
				Name = "Shelf",
				Size = Vector3.new(8, 8, 2),
				Position = base + Vector3.new(i * 9, 4, -room.Size[3] / 2 + 2),
				Color = Color3.fromRGB(90, 70, 50),
				Material = Enum.Material.Wood,
				Parent = parent,
			})
		end
	elseif landmark == "ResearchCamp" or landmark == "CollapsedCrates" then
		for _ = 1, 4 do
			Build.part({
				Name = "Crate",
				Size = Vector3.new(4, 4, 4),
				CFrame = CFrame.new(base + Vector3.new(rng:NextNumber(-10, 10), 2, rng:NextNumber(-10, 10)))
					* CFrame.Angles(0, rng:NextNumber(0, 3), 0),
				Color = Color3.fromRGB(130, 100, 60),
				Material = Enum.Material.WoodPlanks,
				Parent = parent,
			})
		end
	elseif landmark == "DrippingStone" then
		for _ = 1, 5 do
			Build.part({
				Name = "Stalactite",
				Size = Vector3.new(2, 6, 2),
				Position = base + Vector3.new(rng:NextNumber(-10, 10), room.Size[2] - 3, rng:NextNumber(-10, 10)),
				Color = Color3.fromRGB(90, 90, 100),
				Material = Enum.Material.Rock,
				CanCollide = false,
				Parent = parent,
			})
		end
	end
end

local function buildCave(world: Instance)
	local cave = folder("CaveNetwork", world)
	local layers = folder("CaveLayers", cave)
	local deadEnds = folder("DeadEnds", cave)
	local entrances = folder("Entrances", cave)
	local npcFolder = folder("NPCMarkers", cave)
	local questFolder = folder("QuestMarkers", cave)
	local courseFolder = folder("ParkourCourses", cave)
	local shortcutFolder = folder("ShortcutMarkers", cave)
	local spawnFolder = folder("SpawnMarkers", cave)
	local arenaFolder = folder("BossArena", cave)
	local secretFolder = folder("SecretPassages", cave)

	local shell = 12
	-- 1) rock shells around every room and tunnel (so the cave has walls even under empty space)
	for _, room in CaveConfig.Rooms do
		local size = v(room.Size)
		fillOriented(
			CFrame.new(room.Center[1], room.Center[2] + size.Y / 2, room.Center[3]),
			size + Vector3.new(shell * 2, shell * 2, shell * 2),
			Enum.Material.Rock
		)
	end
	local function tunnelEnds(tunnel): (Vector3, Vector3)
		local a = WorldLogic.findRoom(CaveConfig, tunnel[1])
		local b = WorldLogic.findRoom(CaveConfig, tunnel[2])
		return Vector3.new(a.Center[1], roomFloor(a), a.Center[3]), Vector3.new(b.Center[1], roomFloor(b), b.Center[3])
	end
	for _, tunnel in CaveConfig.Tunnels do
		local a, b = tunnelEnds(tunnel)
		carveTunnel(
			a - Vector3.new(0, shell, 0),
			b - Vector3.new(0, shell, 0),
			CaveConfig.TunnelWidth + shell * 2,
			CaveConfig.TunnelHeight + shell * 2,
			Enum.Material.Rock
		)
	end
	for _, entrance in CaveConfig.Entrances do
		local room = WorldLogic.findRoom(CaveConfig, entrance.Room)
		local a, b = v(entrance.Surface), Vector3.new(room.Center[1], roomFloor(room), room.Center[3])
		carveTunnel(
			a - Vector3.new(0, shell, 0),
			b - Vector3.new(0, shell, 0),
			CaveConfig.TunnelWidth + shell * 2,
			CaveConfig.TunnelHeight + shell,
			Enum.Material.Rock
		)
	end
	-- 2) carve the air
	for _, room in CaveConfig.Rooms do
		local size = v(room.Size)
		fillOriented(CFrame.new(room.Center[1], room.Center[2] + size.Y / 2, room.Center[3]), size, Enum.Material.Air)
	end
	for _, tunnel in CaveConfig.Tunnels do
		local a, b = tunnelEnds(tunnel)
		carveTunnel(a, b, CaveConfig.TunnelWidth, CaveConfig.TunnelHeight, Enum.Material.Air)
	end
	for _, entrance in CaveConfig.Entrances do
		local room = WorldLogic.findRoom(CaveConfig, entrance.Room)
		local a, b = v(entrance.Surface), Vector3.new(room.Center[1], roomFloor(room), room.Center[3])
		carveTunnel(a, b, CaveConfig.TunnelWidth, CaveConfig.TunnelHeight, Enum.Material.Air)
		local mouth = Instance.new("Model")
		mouth.Name = entrance.Id
		mouth.Parent = entrances
		if not entrance.Hidden then
			-- a visible, recognizable entrance: two pillars and a warning sign
			for _, side in { -1, 1 } do
				Build.part({
					Name = "Pillar",
					Size = Vector3.new(3, 16, 3),
					Position = a + Vector3.new(side * 10, 8, 0),
					Color = Color3.fromRGB(90, 85, 80),
					Material = Enum.Material.Slate,
					Parent = mouth,
				})
			end
			Build.sign(
				"CaveSign",
				a + Vector3.new(0, 18, 0),
				Vector3.new(0, 0, -1),
				Vector2.new(16, 4),
				"FORGOTTEN ENTRANCE\nOptional. Dangerous.",
				mouth,
				Color3.fromRGB(200, 200, 255)
			)
		end
		keepClear(a, 22)
		keepClear(a + (b - a).Unit * 40, 22)
	end

	-- 3) decor, lights, sealed doors
	for _, room in CaveConfig.Rooms do
		local parent = folder("Layer" .. room.Layer, layers)
		if room.Kind == "DeadEnd" then
			parent = deadEnds
		end
		local model = Instance.new("Model")
		model.Name = room.Id
		model:SetAttribute("CaveLayer", room.Layer)
		model.Parent = parent
		buildCaveDecor(model, room)
	end
	for _, door in CaveConfig.SealedDoors do
		local room = WorldLogic.findRoom(CaveConfig, door.Room)
		local base = Vector3.new(room.Center[1], room.Center[2], room.Center[3])
		Build.part({
			Name = door.Id,
			Size = Vector3.new(room.Size[1] - 2, room.Size[2] - 2, 2),
			Position = base + Vector3.new(0, room.Size[2] / 2, -room.Size[3] / 2 + 2),
			Color = Color3.fromRGB(70, 75, 80),
			Material = Enum.Material.DiamondPlate,
			Parent = deadEnds,
		})
		Build.sign(
			door.Id .. "Sign",
			base + Vector3.new(0, 8, -room.Size[3] / 2 + 3.5),
			Vector3.new(0, 0, 1),
			Vector2.new(14, 4),
			door.Text,
			deadEnds
		)
	end
	-- Sanctum door visual (the zone gate does the real check, server-side)
	local sentinel = WorldLogic.findRoom(CaveConfig, "L3_SentinelArena")
	local ante = WorldLogic.findRoom(CaveConfig, "L4_Antechamber")
	if sentinel and ante then
		local from = Vector3.new(sentinel.Center[1], sentinel.Center[2], sentinel.Center[3])
		local to = Vector3.new(ante.Center[1], ante.Center[2], ante.Center[3])
		local doorPos = from + (to - from).Unit * (sentinel.Size[1] / 2 + 2)
		Build.part({
			Name = "SanctumDoor",
			Size = Vector3.new(CaveConfig.TunnelWidth, CaveConfig.TunnelHeight, 1),
			CFrame = CFrame.lookAt(
				doorPos + Vector3.new(0, CaveConfig.TunnelHeight / 2, 0),
				doorPos + Vector3.new(0, CaveConfig.TunnelHeight / 2, 0) + (to - from)
			),
			Color = Color3.fromRGB(170, 110, 255),
			Material = Enum.Material.ForceField,
			Transparency = 0.4,
			CanCollide = false,
			CanQuery = false,
			Parent = arenaFolder,
		})
	end

	-- 4) markers
	for _, placement in CaveConfig.NpcPlacements do
		local p = v(WorldLogic.placementPoint(CaveConfig, placement) :: any)
		Markers.create(
			Tags.Npc,
			placement.NpcId,
			CFrame.new(p),
			Vector3.new(2, 1, 2),
			{ NpcId = placement.NpcId },
			npcFolder
		)
	end
	for _, placement in CaveConfig.ObjectPlacements do
		local p = v(WorldLogic.placementPoint(CaveConfig, placement) :: any)
		Markers.create(
			Tags.QuestObject,
			placement.ObjectId,
			CFrame.new(p),
			Vector3.new(2, 1, 2),
			{ ObjectId = placement.ObjectId },
			questFolder
		)
	end
	for _, placement in CaveConfig.LandmarkPlacements do
		local p = v(WorldLogic.placementPoint(CaveConfig, placement) :: any)
		Markers.create(
			Tags.Landmark,
			placement.LandmarkId,
			CFrame.new(p),
			Vector3.new(2, 1, 2),
			{ LandmarkId = placement.LandmarkId, Radius = placement.Radius },
			questFolder
		)
	end
	for _, landmark in CaveConfig.SurfaceLandmarks do
		Markers.create(
			Tags.Landmark,
			landmark.LandmarkId,
			CFrame.new(v(landmark.Position)),
			Vector3.new(2, 1, 2),
			{ LandmarkId = landmark.LandmarkId, Radius = landmark.Radius },
			questFolder
		)
	end
	local function buildCourse(course: any, points: { Vector3 }, parent: Instance)
		local model = Instance.new("Model")
		model.Name = course.CourseId
		model.Parent = parent
		for i, p in points do
			Build.part({
				Name = "Platform" .. i,
				Size = Vector3.new(course.Platform[1], 1, course.Platform[2]),
				Position = p - Vector3.new(0, 0.5, 0),
				Color = if course.Secret
					then Color3.fromRGB(95, 95, 100)
					else Color3.fromHSV(0.12 + i * 0.03, 0.5, 0.8),
				Material = Enum.Material.Slate,
				Parent = model,
			})
			-- the touch pad sits on top of the platform
			local pad = Markers.create(
				Tags.Checkpoint,
				"Checkpoint" .. i,
				CFrame.new(p + Vector3.new(0, 1.5, 0)),
				Vector3.new(course.Platform[1] - 1, 3, course.Platform[2] - 1),
				{ CourseId = course.CourseId, Index = i },
				model
			)
			if not course.Secret then
				Build.part({
					Name = "PadGlow",
					Size = Vector3.new(2, 0.2, 2),
					Position = p + Vector3.new(0, 0.1, 0),
					Color = if i == #points then Color3.fromRGB(255, 220, 80) else Color3.fromRGB(120, 220, 255),
					Material = Enum.Material.Neon,
					CanCollide = false,
					CanQuery = false,
					Parent = model,
				})
			end
			pad.Name = "Checkpoint" .. i
		end
	end
	for _, course in CaveConfig.Courses do
		local room = WorldLogic.findRoom(CaveConfig, course.Room)
		local points = {}
		for _, cp in course.Checkpoints do
			table.insert(points, v(WorldLogic.roomPoint(room, cp)))
		end
		buildCourse(course, points, if course.Secret then secretFolder else courseFolder)
	end
	for _, course in CaveConfig.SurfaceCourses do
		local points = {}
		for _, cp in course.Checkpoints do
			table.insert(points, v(cp))
		end
		buildCourse(course, points, if course.Secret then secretFolder else courseFolder)
	end
	for _, shortcut in CaveConfig.Shortcuts do
		for _, endName in { "A", "B" } do
			local p = v(WorldLogic.placementPoint(CaveConfig, shortcut["End" .. endName]) :: any)
			Markers.create(
				Tags.Shortcut,
				shortcut.ShortcutId .. endName,
				CFrame.new(p),
				Vector3.new(4, 1, 4),
				{ ShortcutId = shortcut.ShortcutId, End = endName },
				shortcutFolder
			)
			Build.disc(
				"ShortcutPad",
				p + Vector3.new(0, 0.2, 0),
				7,
				0.4,
				Color3.fromRGB(255, 200, 80),
				Enum.Material.DiamondPlate,
				shortcutFolder
			)
			table.insert(avoid, p)
		end
	end
	for _, s in CaveConfig.EnemySpawns do
		local room = WorldLogic.findRoom(CaveConfig, s.Room)
		local layer = CaveConfig.Layers[room.Layer]
		for i = 1, s.Count do
			local p = v(WorldLogic.roomPoint(room, { (i - 1) * 6 - 3, 0, ((i % 2) * 2 - 1) * 5 }))
			Markers.create(
				Tags.EnemySpawn,
				s.EnemyId .. i,
				CFrame.new(p),
				Vector3.new(3, 1, 3),
				{ EnemyId = s.EnemyId, Tier = 1, Region = layer.Region },
				spawnFolder
			)
		end
	end
	for _, g in CaveConfig.Guardians do
		local room = WorldLogic.findRoom(CaveConfig, g.Room)
		Markers.create(
			Tags.Guardian,
			g.GuardId,
			CFrame.new(v(WorldLogic.roomPoint(room))),
			Vector3.new(4, 1, 4),
			{ GuardId = g.GuardId, EnemyId = g.EnemyId, Tier = 1, Region = CaveConfig.Layers[room.Layer].Region },
			spawnFolder
		)
	end
	for _, a in CaveConfig.BossArenas do
		local room = WorldLogic.findRoom(CaveConfig, a.Room)
		Markers.create(
			Tags.BossArena,
			a.BossId,
			CFrame.new(v(WorldLogic.roomPoint(room))),
			Vector3.new(4, 1, 4),
			{ BossId = a.BossId, Tier = 1, Region = CaveConfig.Layers[room.Layer].Region },
			arenaFolder
		)
	end
	for i, s in CaveConfig.CapsuleSpawns do
		local room = WorldLogic.findRoom(CaveConfig, s.Room)
		Markers.create(
			Tags.CapsuleSpawn,
			"CaveCapsule" .. i,
			CFrame.new(v(WorldLogic.roomPoint(room, s.Offset))),
			Vector3.new(4, 1, 4),
			{ Tier = 1, Region = CaveConfig.Layers[room.Layer].Region, Luck = 1, Cave = true },
			spawnFolder
		)
	end
end

---------------------------------------------------------------------------------------------------

-- Builds Workspace.World. Returns it. `terrainAllowed` = the place's terrain was empty.
function WorldGenerator.generate(terrainAllowed: boolean): Model
	writeTerrain = terrainAllowed
	if writeTerrain then
		if not terrain:FindFirstChildOfClass("Clouds") then
			local clouds = Instance.new("Clouds")
			clouds.Name = "Valley clouds"
			clouds.Cover = 0.48
			clouds.Density = 0.58
			clouds.Color = Color3.fromRGB(255, 244, 238)
			clouds.Parent = terrain
		end
		terrain.WaterColor = Color3.fromRGB(27, 128, 150)
		terrain.WaterTransparency = 0.36
		terrain.WaterWaveSize = 0.13
		terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(101, 151, 66))
		terrain:SetMaterialColor(Enum.Material.LeafyGrass, Color3.fromRGB(78, 133, 64))
		terrain:SetMaterialColor(Enum.Material.Slate, Color3.fromRGB(99, 80, 129))
		terrain:SetMaterialColor(Enum.Material.Basalt, Color3.fromRGB(97, 76, 119))
		terrain:SetMaterialColor(Enum.Material.Snow, Color3.fromRGB(149, 173, 202))
		terrain:SetMaterialColor(Enum.Material.Sandstone, Color3.fromRGB(148, 88, 59))
	end
	local sun = game:GetService("Lighting")
	sun.GlobalShadows = true
	sun.ShadowSoftness = 0.39
	sun.OutdoorAmbient = Color3.fromRGB(152, 157, 184)
	sun.Ambient = Color3.fromRGB(116, 113, 139)
	sun.EnvironmentDiffuseScale = 0.42
	sun.EnvironmentSpecularScale = 0.3
	sun.Brightness = 2.86
	sun.ClockTime = 15.32
	sun.GeographicLatitude = 28
	sun.ExposureCompensation = 0.095

	avoid = {}
	clearAreas = {}
	local world = Instance.new("Model")
	world.Name = "World"
	world:SetAttribute("MH_Generated", true)
	world.Parent = workspace
	buildHub(world)
	local biomes = folder("Biomes", world)
	local t1 = folder("Tier1", biomes)
	local zones = WorldLogic.buildZones(MapLayout.HubZone, WorldConfig, CaveConfig)
	fillBox(Vector3.new(-956, -20, 44), Vector3.new(956, -9, 890), Enum.Material.Sand)
	fillBox(Vector3.new(-956, -9, 44), Vector3.new(956, -3, 890), Enum.Material.Water)
	buildTier1Terrain()
	-- Replace grass only on newly generated terrain, below the paved district.
	fillBox(Vector3.new(-148, -8, -148), Vector3.new(148, 4, 212), Enum.Material.Air)
	fillBox(Vector3.new(-150, -16, 206), Vector3.new(150, 0, 300), Enum.Material.LeafyGrass)
	buildCave(world) -- before scatter: cave entrances and courses are avoid points
	buildTier1Features(t1)
	Valley.build(t1, writeTerrain)
	Valley.bluffs(t1, fillBall)

	keepClear(Vector3.new(132, 0, -398), 24)
	keepClear(Vector3.new(154, 0, -382), 18)
	keepClear(Vector3.new(-380, 16, -540), 60)
	reserveGameplaySpots() -- before the Tier 2-4 scenery, so props never land on arenas or NPCs
	TierWorld.build({
		fillBox = fillBox,
		fillBall = fillBall,
		fillOriented = fillOriented,
		folder = folder,
		keepClear = keepClear,
		addAvoid = function(p: Vector3)
			table.insert(avoid, p)
		end,
		nearAvoid = nearAvoid,
		rng = rng,
		surfaceBottom = SURFACE_BOTTOM,
		wallHeight = WALL_HEIGHT,
	}, biomes)

	buildGameplay(biomes, zones)
	Districts.build(biomes, fillBall, nearAvoid, terrainAllowed)
	if writeTerrain then
		Highlands.terrain(terrain)
		Highlands.dress(biomes)
	end
	buildVegetation(t1)
	buildConnections(world)
	buildReserved(world)
	return world
end

return WorldGenerator
