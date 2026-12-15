--!strict
--[[
	MapBuilder
	==========
	Builds the whole greybox map from Shared/Config/MapLayout when the server starts:
	  - central hub (safe zone) with spawn, shop, scientist stall, sell station, info board
	  - 12 laboratories (walls, door, deposit pad, research benches, mutant pedestals, owner sign)
	  - Tier 1 "Contaminated Forest": trees, toxic pools, capsule spawns, enemy spawns,
	    a parkour tower and a boss arena
	  - locked gates for Tiers 2-4

	Everything is made of plain Parts: no paid assets, no asset IDs.
	MapService calls MapBuilder.build() once and keeps the returned references.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local MapLayout = require(Shared.Config.MapLayout)
local BiomeConfig = require(Shared.Config.BiomeConfig)
local GameConfig = require(Shared.Config.GameConfig)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local ScientistConfig = require(Shared.Config.ScientistConfig)

local Build = require(script.Parent.Build)

export type LabRefs = {
	Index: number,
	Model: Model,
	Door: BasePart,
	DoorPanel: BasePart,
	DoorPrompt: ProximityPrompt,
	DepositPad: BasePart,
	DepositPrompt: ProximityPrompt,
	StorageLabel: TextLabel,
	Benches: { BasePart },
	BenchLabels: { TextLabel },
	Pedestals: { BasePart },
	SignLabel: TextLabel,
	Spawn: BasePart,
	EntrancePosition: Vector3,
	Center: Vector3,
	Facing: number,
}

export type SpawnPoint = { Index: number, Position: Vector3, Luck: number, Tier: number }

export type MapRefs = {
	Root: Model,
	HubSpawn: SpawnLocation,
	Labs: { LabRefs },
	ShopCounter: BasePart,
	ScientistCounter: BasePart,
	SellCounter: BasePart,
	SellPrompt: ProximityPrompt,
	HubGatePosition: Vector3, -- just inside the hub at the Tier 1 gate (used to send players back)
	CapsuleSpawns: { SpawnPoint },
	EnemySpawns: { [number]: { Vector3 } }, -- per tier
	BossArenaCenters: { [number]: Vector3 }, -- per tier
}

local MapBuilder = {}

local COLORS = {
	HubFloor = Color3.fromRGB(110, 115, 120),
	HubWall = Color3.fromRGB(70, 75, 85),
	LabFloor = Color3.fromRGB(200, 205, 210),
	LabWall = Color3.fromRGB(235, 238, 240),
	DoorClosed = Color3.fromRGB(220, 60, 60),
	Forest = Color3.fromRGB(75, 100, 45),
	Toxic = Color3.fromRGB(120, 255, 60),
	Trunk = Color3.fromRGB(80, 60, 45),
	Arena = Color3.fromRGB(60, 40, 70),
}

local function folder(name: string, parent: Instance): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

---------------------------------------------------------------------------------------------------
-- HUB
---------------------------------------------------------------------------------------------------

local function buildStall(parent: Instance, position: Vector3, title: string, color: Color3): BasePart
	local model = Instance.new("Model")
	model.Name = title
	model.Parent = parent
	local counter = Build.part({
		Name = "Counter",
		Size = Vector3.new(14, 4, 4),
		Position = position + Vector3.new(0, 2, 0),
		Color = color,
		Material = Enum.Material.Metal,
		Parent = model,
	})
	for _, dx in { -6, 6 } do
		Build.part({
			Name = "Post",
			Size = Vector3.new(1, 10, 1),
			Position = position + Vector3.new(dx, 5, -3),
			Color = Color3.fromRGB(50, 50, 55),
			Parent = model,
		})
	end
	Build.part({
		Name = "Roof",
		Size = Vector3.new(16, 1, 8),
		Position = position + Vector3.new(0, 10.5, -2),
		Color = color,
		Parent = model,
	})
	Build.sign("Sign", position + Vector3.new(0, 12.5, -2), Vector3.new(0, 0, 1), Vector2.new(16, 3), title, model)
	return counter
end

local function buildHub(root: Model, refs: any)
	local hub = Instance.new("Model")
	hub.Name = "Hub"
	hub.Parent = root
	local layout = MapLayout.Hub
	local size = layout.Size
	Build.part({
		Name = "HubFloor",
		Size = Vector3.new(size[1], 2, size[2]),
		Position = Build.vec(layout.Center) - Vector3.new(0, 1, 0),
		Color = COLORS.HubFloor,
		Material = Enum.Material.Concrete,
		Parent = hub,
	})
	-- Safe zone walls (gap on the east side for the Tier 1 gate)
	local halfX, halfZ, wallH = size[1] / 2, size[2] / 2, 12
	local walls = folder("Walls", hub)
	Build.part({
		Name = "NorthWall",
		Size = Vector3.new(size[1], wallH, 2),
		Position = Vector3.new(0, wallH / 2, -halfZ),
		Color = COLORS.HubWall,
		Parent = walls,
	})
	Build.part({
		Name = "SouthWall",
		Size = Vector3.new(size[1], wallH, 2),
		Position = Vector3.new(0, wallH / 2, halfZ),
		Color = COLORS.HubWall,
		Parent = walls,
	})
	Build.part({
		Name = "WestWall",
		Size = Vector3.new(2, wallH, size[2]),
		Position = Vector3.new(-halfX, wallH / 2, 0),
		Color = COLORS.HubWall,
		Parent = walls,
	})
	local gap = 24
	local segment = (size[2] - gap) / 2
	Build.part({
		Name = "EastWallNorth",
		Size = Vector3.new(2, wallH, segment),
		Position = Vector3.new(halfX, wallH / 2, -(gap / 2 + segment / 2)),
		Color = COLORS.HubWall,
		Parent = walls,
	})
	Build.part({
		Name = "EastWallSouth",
		Size = Vector3.new(2, wallH, segment),
		Position = Vector3.new(halfX, wallH / 2, gap / 2 + segment / 2),
		Color = COLORS.HubWall,
		Parent = walls,
	})

	-- Spawn
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "HubSpawn"
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0 -- no default ForceField; we use our own protection rules
	spawn.Size = Vector3.new(12, 1, 12)
	spawn.CFrame = CFrame.new(Build.vec(layout.SpawnPosition) + Vector3.new(0, 0.5, 0))
	spawn.Color = Color3.fromRGB(90, 200, 120)
	spawn.Material = Enum.Material.Neon
	spawn.Parent = hub
	refs.HubSpawn = spawn

	-- Stations
	local stations = folder("Stations", hub)
	local shop = buildStall(stations, Build.vec(layout.ShopPosition), "EQUIPMENT SHOP", Color3.fromRGB(200, 120, 40))
	local shopPrompt = Build.prompt(shop, "Open Shop", "Equipment", 0, GameConfig.StationDistance - 4)
	shopPrompt:SetAttribute("OpensPanel", "Shop")
	refs.ShopCounter = shop

	local sci = buildStall(
		stations,
		Build.vec(layout.ScientistStallPosition),
		"SCIENTIST UPGRADES",
		Color3.fromRGB(60, 140, 220)
	)
	local sciPrompt = Build.prompt(sci, "Manage Scientists", "Scientists", 0, GameConfig.StationDistance - 4)
	sciPrompt:SetAttribute("OpensPanel", "Scientists")
	refs.ScientistCounter = sci

	local sell =
		buildStall(stations, Build.vec(layout.SellStationPosition), "SELL STATION", Color3.fromRGB(230, 200, 50))
	refs.SellPrompt = Build.prompt(sell, "Sell All Loot", "Sell Station", 0.3, GameConfig.StationDistance - 4)
	refs.SellCounter = sell

	-- Info board
	local info = Build.vec(layout.InfoBoardPosition)
	Build.sign(
		"InfoBoard",
		info + Vector3.new(0, 7, 0),
		Vector3.new(0, 0, -1),
		Vector2.new(22, 12),
		"MUTANT HUNTERS\n\n1. Go east into the Contaminated Forest\n2. Pick up a capsule and carry it home\n3. Deposit it in YOUR lab\n4. Scientists turn capsules into mutants\n5. Mutants earn coins\n\nThe hub and labs are SAFE. Outside, carriers can be attacked!",
		hub
	)

	-- Tier 1 gate (east)
	local gateX = MapLayout.Tier1.GatePosition[1]
	for _, dz in { -13, 13 } do
		Build.part({
			Name = "GatePillar",
			Size = Vector3.new(4, 20, 4),
			Position = Vector3.new(gateX, 10, dz),
			Color = Color3.fromRGB(60, 90, 40),
			Parent = hub,
		})
	end
	Build.part({
		Name = "GateBeam",
		Size = Vector3.new(4, 3, 30),
		Position = Vector3.new(gateX, 21.5, 0),
		Color = Color3.fromRGB(60, 90, 40),
		Parent = hub,
	})
	Build.sign(
		"GateSign",
		Vector3.new(gateX - 2.5, 21.5, 0),
		Vector3.new(-1, 0, 0),
		Vector2.new(26, 3),
		"TIER 1: CONTAMINATED FOREST  -  DANGER",
		hub,
		Color3.fromRGB(255, 230, 80)
	)
	refs.HubGatePosition = Vector3.new(gateX - 12, 3, 0)

	-- Locked gates for future tiers (west wall)
	for _, gate in MapLayout.LockedGates do
		local p = Build.vec(gate.Position)
		local tierInfo = BiomeConfig.Tiers[gate.Tier]
		local color = Build.rgb(tierInfo.Color)
		Build.part({
			Name = "LockedGatePillarA",
			Size = Vector3.new(3, 16, 3),
			Position = p + Vector3.new(2, 8, -9),
			Color = color,
			Parent = hub,
		})
		Build.part({
			Name = "LockedGatePillarB",
			Size = Vector3.new(3, 16, 3),
			Position = p + Vector3.new(2, 8, 9),
			Color = color,
			Parent = hub,
		})
		Build.part({
			Name = "LockedBarrier",
			Size = Vector3.new(1, 14, 15),
			Position = p + Vector3.new(2, 7, 0),
			Color = Color3.fromRGB(200, 40, 40),
			Material = Enum.Material.ForceField,
			Transparency = 0.3,
			Parent = hub,
		})
		local requirement = if tierInfo.RequiredBossKey then " + defeat the previous boss" else ""
		Build.sign(
			"LockedSign",
			p + Vector3.new(4, 17.5, 0),
			Vector3.new(1, 0, 0),
			Vector2.new(18, 4),
			string.format(
				"TIER %d: %s\nCOMING SOON\nRequires level %d%s",
				gate.Tier,
				string.upper(tierInfo.Name),
				tierInfo.MinLevel,
				requirement
			),
			hub,
			color
		)
	end
end

---------------------------------------------------------------------------------------------------
-- LABORATORIES
---------------------------------------------------------------------------------------------------

local function buildLab(parent: Instance, index: number): LabRefs
	local centerArr, facing = MapLayout.GetLabPlacement(index)
	local c = Build.vec(centerArr)
	local L = MapLayout.Lab
	local S, H, D = L.Size, L.WallHeight, L.DoorWidth
	local f = facing
	local model = Instance.new("Model")
	model.Name = "Lab_" .. index
	model:SetAttribute("LabIndex", index)
	model.Parent = parent

	local function at(x: number, y: number, z: number): Vector3
		return c + Vector3.new(x, y, z * f) -- z offsets are mirrored for south-row labs
	end

	Build.part({
		Name = "Floor",
		Size = Vector3.new(S, 0.2, S),
		Position = at(0, 0.1, 0),
		Color = COLORS.LabFloor,
		Material = Enum.Material.SmoothPlastic,
		Parent = model,
	})
	Build.part({
		Name = "BackWall",
		Size = Vector3.new(S, H, 1),
		Position = at(0, H / 2, -S / 2),
		Color = COLORS.LabWall,
		Parent = model,
	})
	Build.part({
		Name = "LeftWall",
		Size = Vector3.new(1, H, S),
		Position = at(-S / 2, H / 2, 0),
		Color = COLORS.LabWall,
		Parent = model,
	})
	Build.part({
		Name = "RightWall",
		Size = Vector3.new(1, H, S),
		Position = at(S / 2, H / 2, 0),
		Color = COLORS.LabWall,
		Parent = model,
	})
	local segment = (S - D) / 2
	Build.part({
		Name = "FrontWallLeft",
		Size = Vector3.new(segment, H, 1),
		Position = at(-(D / 2 + segment / 2), H / 2, S / 2),
		Color = COLORS.LabWall,
		Parent = model,
	})
	Build.part({
		Name = "FrontWallRight",
		Size = Vector3.new(segment, H, 1),
		Position = at(D / 2 + segment / 2, H / 2, S / 2),
		Color = COLORS.LabWall,
		Parent = model,
	})
	local doorHeight = 12
	Build.part({
		Name = "Lintel",
		Size = Vector3.new(D, H - doorHeight, 1),
		Position = at(0, doorHeight + (H - doorHeight) / 2, S / 2),
		Color = COLORS.LabWall,
		Parent = model,
	})

	local door = Build.part({
		Name = "Door",
		Size = Vector3.new(D, doorHeight, 0.6),
		Position = at(0, doorHeight / 2, S / 2),
		Color = COLORS.DoorClosed,
		Material = Enum.Material.ForceField,
		Transparency = 0.2,
		CanCollide = true,
		Parent = model,
	})
	door:SetAttribute("Open", false)
	door:SetAttribute("LabIndex", index)

	local signLabel = Build.sign(
		"OwnerSign",
		at(0, H + 1.6, S / 2 + 0.2),
		Vector3.new(0, 0, f),
		Vector2.new(S - 4, 3),
		"LAB " .. index .. " - AVAILABLE",
		model
	)

	-- Door control panel just inside the door
	local panel = Build.part({
		Name = "DoorPanel",
		Size = Vector3.new(2, 3, 0.5),
		Position = at(D / 2 + 3, 4, S / 2 - 1),
		Color = Color3.fromRGB(40, 40, 50),
		Material = Enum.Material.Metal,
		Parent = model,
	})
	local doorPrompt = Build.prompt(panel, "Open Door", "Lab Door", 0, 8)

	-- Deposit pad
	local pad = Build.disc(
		"DepositPad",
		at(-10, 0.3, S / 2 - 7),
		7,
		0.4,
		Color3.fromRGB(80, 255, 200),
		Enum.Material.Neon,
		model
	)
	local depositPrompt = Build.prompt(pad, "Deposit Capsule", "Capsule Storage", 0.3, GameConfig.DepositDistance - 2)
	local storageLabel = Build.billboard(pad, "Storage 0/" .. EconomyConfig.MaxStoredCapsules, 4, 200, 40, 60)

	-- Research benches (one per possible scientist)
	local benches, benchLabels = {}, {}
	for k = 0, ScientistConfig.MaxScientists - 1 do
		local bench = Build.part({
			Name = "ResearchBench" .. (k + 1),
			Size = Vector3.new(4, 3, 6),
			Position = at(S / 2 - 4, 1.5, -10 + k * 8),
			Color = Color3.fromRGB(90, 110, 140),
			Material = Enum.Material.Metal,
			Parent = model,
		})
		table.insert(benches, bench)
		table.insert(benchLabels, Build.billboard(bench, "Empty bench", 4.5, 220, 60, 60))
	end

	-- Mutant pedestals (two rows along the back wall)
	local pedestals = {}
	local slots = EconomyConfig.LabMutantSlots
	local perRow = math.ceil(slots / 2)
	for slot = 1, slots do
		local row = if slot <= perRow then 0 else 1
		local col = (slot - 1) % perRow
		local x = -14 + col * (28 / math.max(1, perRow - 1))
		local pedestal = Build.disc(
			"Pedestal" .. slot,
			at(x, 0.95, -S / 2 + 5 + row * 7),
			4,
			1.5,
			Color3.fromRGB(60, 60, 70),
			Enum.Material.Metal,
			model
		)
		pedestal:SetAttribute("Slot", slot)
		table.insert(pedestals, pedestal)
	end

	-- Where the owner appears when they spawn (BaseService moves them here after spawning)
	local spawn = Build.part({
		Name = "LabSpawnPad",
		Size = Vector3.new(6, 0.2, 6),
		Position = at(-2, 0.3, 4),
		Color = Color3.fromRGB(90, 200, 120),
		Material = Enum.Material.Neon,
		Transparency = 0.5,
		CanCollide = false,
		Parent = model,
	})

	return {
		Index = index,
		Model = model,
		Door = door,
		DoorPanel = panel,
		DoorPrompt = doorPrompt,
		DepositPad = pad,
		DepositPrompt = depositPrompt,
		StorageLabel = storageLabel,
		Benches = benches,
		BenchLabels = benchLabels,
		Pedestals = pedestals,
		SignLabel = signLabel,
		Spawn = spawn,
		EntrancePosition = at(0, 3, S / 2 + 7),
		Center = c,
		Facing = f,
	}
end

---------------------------------------------------------------------------------------------------
-- TIER 1: CONTAMINATED FOREST
---------------------------------------------------------------------------------------------------

local function isClear(x: number, z: number, avoid: { { number } }, radius: number): boolean
	for _, p in avoid do
		local dx, dz = x - p[1], z - p[2]
		if dx * dx + dz * dz < radius * radius then
			return false
		end
	end
	return true
end

local function buildTier1(root: Model, refs: any)
	local area = Instance.new("Model")
	area.Name = "Tier1_ContaminatedForest"
	area.Parent = root
	local layout = MapLayout.Tier1
	local gc, gs = layout.GroundCenter, layout.GroundSize
	local minX, maxX = gc[1] - gs[1] / 2, gc[1] + gs[1] / 2
	local minZ, maxZ = gc[3] - gs[2] / 2, gc[3] + gs[2] / 2

	Build.part({
		Name = "Ground",
		Size = Vector3.new(gs[1], 2, gs[2]),
		Position = Vector3.new(gc[1], -1, gc[3]),
		Color = COLORS.Forest,
		Material = Enum.Material.Grass,
		Parent = area,
	})
	-- Bridge from the hub gate to the forest
	local gateX = layout.GatePosition[1]
	Build.part({
		Name = "Bridge",
		Size = Vector3.new(minX - gateX, 2, 24),
		Position = Vector3.new((gateX + minX) / 2, -1, 0),
		Color = Color3.fromRGB(90, 80, 60),
		Material = Enum.Material.WoodPlanks,
		Parent = area,
	})

	-- Toxic barrier around the forest so players don't walk off the edge
	local barrier = folder("Barrier", area)
	local function wall(name: string, size: Vector3, pos: Vector3)
		Build.part({
			Name = name,
			Size = size,
			Position = pos,
			Color = COLORS.Toxic,
			Material = Enum.Material.ForceField,
			Transparency = 0.5,
			Parent = barrier,
		})
	end
	local bh = 30
	wall("North", Vector3.new(gs[1], bh, 2), Vector3.new(gc[1], bh / 2, minZ))
	wall("South", Vector3.new(gs[1], bh, 2), Vector3.new(gc[1], bh / 2, maxZ))
	wall("East", Vector3.new(2, bh, gs[2]), Vector3.new(maxX, bh / 2, gc[3]))
	local westSeg = (gs[2] - 24) / 2
	wall("WestNorth", Vector3.new(2, bh, westSeg), Vector3.new(minX, bh / 2, minZ + westSeg / 2))
	wall("WestSouth", Vector3.new(2, bh, westSeg), Vector3.new(minX, bh / 2, maxZ - westSeg / 2))

	-- Parkour tower: a spiral of platforms leading to a high-luck capsule spawn
	local parkour = folder("Parkour", area)
	local pb = Build.vec(layout.ParkourBase)
	local steps, radius, rise = 10, 14, 4.5
	for i = 1, steps do
		local angle = i * 0.8
		local pos = pb + Vector3.new(math.cos(angle) * radius, i * rise, math.sin(angle) * radius)
		local hue = (i / steps) * 0.3
		Build.part({
			Name = "Step" .. i,
			Size = Vector3.new(7, 1, 7),
			Position = pos,
			Color = Color3.fromHSV(0.25 + hue, 0.7, 0.9),
			Material = Enum.Material.SmoothPlastic,
			Parent = parkour,
		})
	end
	local topY = (steps + 1) * rise
	Build.part({
		Name = "Summit",
		Size = Vector3.new(12, 1, 12),
		Position = pb + Vector3.new(0, topY, 0),
		Color = Color3.fromRGB(255, 200, 60),
		Material = Enum.Material.Neon,
		Parent = parkour,
	})
	Build.part({
		Name = "Pillar",
		Size = Vector3.new(4, topY - 1, 4),
		Position = pb + Vector3.new(0, (topY - 1) / 2, 0),
		Color = Color3.fromRGB(70, 70, 60),
		Parent = parkour,
	})
	Build.sign(
		"ParkourSign",
		pb + Vector3.new(-radius - 6, 6, 0),
		Vector3.new(-1, 0, 0),
		Vector2.new(12, 4),
		"PARKOUR TOWER\nRare capsules at the top!",
		parkour,
		Color3.fromRGB(255, 220, 90)
	)

	-- Boss arena
	local arena = folder("BossArena", area)
	local ac = Build.vec(layout.BossArenaCenter)
	local ar = layout.BossArenaRadius
	Build.disc("ArenaFloor", ac + Vector3.new(0, 0.15, 0), ar * 2, 0.3, COLORS.Arena, Enum.Material.Slate, arena)
	local segments = 24
	for i = 0, segments - 1 do
		local a = (i / segments) * math.pi * 2
		if math.abs(a - math.pi) > 0.45 then -- leave an entrance facing west (toward the hub)
			local pos = ac + Vector3.new(math.cos(a) * ar, 4, math.sin(a) * ar)
			Build.part({
				Name = "ArenaWall",
				Size = Vector3.new(1.5, 8, 2 * math.pi * ar / segments + 0.6),
				CFrame = CFrame.new(pos) * CFrame.Angles(0, -a, 0),
				Color = Color3.fromRGB(50, 30, 55),
				Material = Enum.Material.Slate,
				Parent = arena,
			})
		end
	end
	Build.sign(
		"ArenaSign",
		ac + Vector3.new(-ar - 4, 10, 0),
		Vector3.new(-1, 0, 0),
		Vector2.new(16, 4),
		"BOSS ARENA\nTHE ROT KING",
		arena,
		Color3.fromRGB(255, 80, 80)
	)

	-- Capsule spawn points
	local spawnsFolder = folder("CapsuleSpawns", area)
	local avoid: { { number } } = {}
	for i, sp in layout.CapsuleSpawns do
		local pos = Build.vec(sp.Position)
		if sp.Parkour then
			pos = pb + Vector3.new(0, topY + 0.5, 0)
		end
		local marker = Build.disc(
			"CapsuleSpawn" .. i,
			pos + Vector3.new(0, 0.05, 0),
			5,
			0.1,
			Color3.fromRGB(150, 255, 150),
			Enum.Material.Neon,
			spawnsFolder
		)
		marker.Transparency = 0.6
		marker.CanCollide = false
		marker.CanQuery = false
		table.insert(refs.CapsuleSpawns, { Index = i, Position = pos, Luck = sp.Luck, Tier = 1 })
		table.insert(avoid, { pos.X, pos.Z })
	end
	local enemySpawns = {}
	for _, p in layout.EnemySpawns do
		table.insert(enemySpawns, Build.vec(p))
		table.insert(avoid, { p[1], p[3] })
	end
	refs.EnemySpawns[1] = enemySpawns
	refs.BossArenaCenters[1] = ac

	-- Trees (fixed random seed = same forest every time)
	local trees = folder("Trees", area)
	local rng = Random.new(layout.TreeSeed)
	local placed = 0
	local tries = 0
	while placed < layout.TreeCount and tries < layout.TreeCount * 20 do
		tries += 1
		local x = rng:NextNumber(minX + 10, maxX - 10)
		local z = rng:NextNumber(minZ + 10, maxZ - 10)
		local nearBridge = x < minX + 40 and math.abs(z) < 25
		local nearArena = (Vector3.new(x, 0, z) - ac).Magnitude < ar + 12
		local nearParkour = (Vector3.new(x, 0, z) - pb).Magnitude < radius + 14
		if not nearBridge and not nearArena and not nearParkour and isClear(x, z, avoid, 12) then
			placed += 1
			local height = rng:NextNumber(12, 22)
			local trunkWidth = rng:NextNumber(1.6, 2.6)
			Build.part({
				Name = "Trunk",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(height, trunkWidth, trunkWidth),
				CFrame = CFrame.new(x, height / 2, z) * CFrame.Angles(0, 0, math.rad(90)),
				Color = COLORS.Trunk,
				Material = Enum.Material.Wood,
				Parent = trees,
			})
			local canopy = rng:NextNumber(9, 15)
			Build.part({
				Name = "Canopy",
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(canopy, canopy, canopy),
				Position = Vector3.new(x, height + canopy * 0.3, z),
				Color = Color3.fromHSV(rng:NextNumber(0.2, 0.3), 0.6, rng:NextNumber(0.35, 0.55)),
				Material = Enum.Material.Grass,
				CanCollide = false,
				CanQuery = false, -- shots and raycasts pass through leaves
				Parent = trees,
			})
			table.insert(avoid, { x, z })
		end
	end

	-- Toxic pools (decoration)
	local pools = folder("ToxicPools", area)
	local poolCount = 0
	tries = 0
	while poolCount < 8 and tries < 200 do
		tries += 1
		local x = rng:NextNumber(minX + 30, maxX - 30)
		local z = rng:NextNumber(minZ + 30, maxZ - 30)
		local nearArena = (Vector3.new(x, 0, z) - ac).Magnitude < ar + 15
		if not nearArena and isClear(x, z, avoid, 14) then
			poolCount += 1
			local pool = Build.disc(
				"ToxicPool",
				Vector3.new(x, 0.05, z),
				rng:NextNumber(10, 18),
				0.2,
				COLORS.Toxic,
				Enum.Material.Neon,
				pools
			)
			pool.CanCollide = false
			pool.Transparency = 0.2
			table.insert(avoid, { x, z })
		end
	end
end

---------------------------------------------------------------------------------------------------

function MapBuilder.build(): MapRefs
	local existing = workspace:FindFirstChild("Map")
	if existing then
		existing:Destroy()
	end
	-- If the place was made from Studio's "Baseplate" template, remove the template's floor and
	-- spawn so they don't overlap the generated hub (everything is generated by code).
	for _, name in { "Baseplate", "SpawnLocation" } do
		local templatePart = workspace:FindFirstChild(name)
		if templatePart and templatePart:IsA("BasePart") then
			templatePart:Destroy()
		end
	end
	local root = Instance.new("Model")
	root.Name = "Map"

	local refs: any = {
		Root = root,
		Labs = {},
		CapsuleSpawns = {},
		EnemySpawns = {},
		BossArenaCenters = {},
	}
	buildHub(root, refs)
	local labsFolder = folder("Labs", root)
	for i = 1, MapLayout.Lab.Count do
		refs.Labs[i] = buildLab(labsFolder, i)
	end
	buildTier1(root, refs)
	root.Parent = workspace
	return refs :: MapRefs
end

return MapBuilder
