--!strict
--[[
	MapBuilder
	==========
	Prepares the world when the server starts and gives every service direct references to the
	important parts (MapService keeps them). Supports two MAP MODES (WorldConfig.MapMode):

	  "Generated"  Workspace.World is built by code (World/WorldGenerator.luau). A World folder made by
	               code carries the attribute MH_Generated = true and is rebuilt every start.
	  "Authored"   Workspace.World was built by hand in Studio. Code NEVER deletes, moves or rebuilds
	               anything inside it: gameplay only READS its markers (World/Markers.luau).
	  "Auto"       Authored if a Workspace.World without MH_Generated exists, otherwise Generated.

	Either way the same markers are read, so every service works the same in both modes.
	Things the code creates while the game runs (lab interiors, capsules, enemies, NPC models, quest
	objects, events) go in Workspace.Runtime, which is never part of the authored map.

	Missing or broken markers are collected in refs.Problems and printed as one clear error list.
	Missing REQUIRED markers (hub spawn, lab plots) stop the start with an error, because the game
	cannot work without them.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local MapLayout = require(Shared.Config.MapLayout)
local WorldConfig = require(Shared.Config.WorldConfig)
local CaveConfig = require(Shared.Config.CaveConfig)
local GameConfig = require(Shared.Config.GameConfig)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local ScientistConfig = require(Shared.Config.ScientistConfig)

local Kit = require(script.Parent.HubKit)
local Build = require(script.Parent.Build)
local Markers = require(script.Parent.Markers)
local WorldGenerator = require(script.Parent.WorldGenerator)

local Tags = Markers.Tags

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
	Facing: Vector3, -- world direction the door faces (out of the lab)
	ZoneBox: MapLayout.ZoneBox,
}

export type SpawnPoint = {
	Index: number,
	Position: Vector3,
	Luck: number,
	Tier: number,
	Region: string,
	Cave: boolean,
}
export type EnemySpawn = { Position: Vector3, EnemyId: string, Tier: number, Region: string }
export type GuardianRef = { GuardId: string, EnemyId: string, Position: Vector3, Tier: number, Region: string }
export type BossArenaRef = { BossId: string, Center: Vector3, Tier: number, Region: string }
export type LandmarkRef = { LandmarkId: string, Position: Vector3, Radius: number }
export type ShortcutRef = { ShortcutId: string, A: Vector3?, B: Vector3? }

export type MapRefs = {
	Mode: string, -- "Generated" | "Authored"
	World: Instance,
	Runtime: Folder,
	RuntimeFolders: {
		Capsules: Folder,
		Enemies: Folder,
		PlayerBases: Folder,
		QuestObjects: Folder,
		Events: Folder,
		Stations: Folder, -- prompts for the hub stations
	},
	HubSpawn: SpawnLocation,
	Labs: { LabRefs },
	Stations: { [string]: BasePart }, -- StationId -> counter part
	ShopCounter: BasePart, -- weapons/armor shop (InventoryService)
	GearCounters: { BasePart }, -- every station where gear may be bought/changed (EquipmentService)
	ScientistCounter: BasePart,
	SellCounter: BasePart,
	SellPrompt: ProximityPrompt,
	CapsuleSpawns: { SpawnPoint },
	EnemySpawns: { EnemySpawn },
	Guardians: { GuardianRef },
	BossArenas: { [string]: BossArenaRef }, -- by BossId
	Npcs: { [string]: CFrame }, -- NpcId -> where the NPC stands
	QuestObjects: { [string]: Vector3 }, -- ObjectId -> position
	Landmarks: { LandmarkRef },
	Courses: { [string]: { BasePart } }, -- CourseId -> checkpoint pads in order (1 = start)
	Shortcuts: { [string]: ShortcutRef },
	Gates: { [string]: Vector3 }, -- ConnectionId -> position
	ZoneOverrides: { MapLayout.ZoneBox }, -- authored MH_Zone boxes (checked before the config zones)
	Problems: { string },
}

local MapBuilder = {}

local COLORS = {
	LabFloor = Color3.fromRGB(200, 205, 210),
	LabWall = Color3.fromRGB(235, 238, 240),
	DoorClosed = Color3.fromRGB(220, 60, 60),
}

local function folder(name: string, parent: Instance): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

-- Lab zone (inside the walls). Labs are turned by multiples of 90 degrees, so the box is axis-aligned.
local function labZone(index: number, c: Vector3): MapLayout.ZoneBox
	local half = MapLayout.Lab.Size / 2 - 0.5
	return {
		Name = "Lab" .. index,
		Min = { c.X - half, c.Y - 5, c.Z - half },
		Max = { c.X + half, c.Y + 60, c.Z + half },
		Safe = true,
	}
end

---------------------------------------------------------------------------------------------------
-- LABORATORIES (built at runtime on every lab plot marker, inside Workspace.Runtime.PlayerBases)
---------------------------------------------------------------------------------------------------

local function buildLab(parent: Instance, index: number, plot: CFrame, campus: boolean): LabRefs
	-- `plot` = the lab plot marker's CFrame. Its position is the lab center on the floor, its local
	-- +Z axis points out of the door (toward the hub plaza).
	local c = plot.Position
	local L = MapLayout.Lab
	local S, H, D = L.Size, L.WallHeight, L.DoorWidth
	local facing = plot:VectorToWorldSpace(Vector3.new(0, 0, 1))
	local model = Instance.new("Model")
	model.Name = "Lab_" .. index
	model:SetAttribute("LabIndex", index)
	model.Parent = parent

	-- Lab-local offsets -> world. `at` gives a position, `cf` a rotated CFrame (for non-square parts).
	local function cf(x: number, y: number, z: number): CFrame
		return plot * CFrame.new(x, y, z)
	end
	local function at(x: number, y: number, z: number): Vector3
		return cf(x, y, z).Position
	end

	Build.part({
		Name = "Floor",
		Size = Vector3.new(S, 0.2, S),
		CFrame = cf(0, 0.1, 0),
		Color = COLORS.LabFloor,
		Material = Enum.Material.SmoothPlastic,
		Parent = model,
	})
	Build.part({
		Name = "BackWall",
		Size = Vector3.new(S, H, 1),
		CFrame = cf(0, H / 2, -S / 2),
		Color = COLORS.LabWall,
		Parent = model,
	})
	Build.part({
		Name = "LeftWall",
		Size = Vector3.new(1, H, S),
		CFrame = cf(-S / 2, H / 2, 0),
		Color = COLORS.LabWall,
		Parent = model,
	})
	Build.part({
		Name = "RightWall",
		Size = Vector3.new(1, H, S),
		CFrame = cf(S / 2, H / 2, 0),
		Color = COLORS.LabWall,
		Parent = model,
	})
	local segment = (S - D) / 2

	for _, side in { -1, 1 } do
		local x = side * (D / 2 + segment / 2)
		local name = if side < 0 then "FrontWallLeft" else "FrontWallRight"
		Build.part({
			Name = name,
			Size = Vector3.new(segment, if campus then 4 else H, 1),
			CFrame = cf(x, if campus then 2 else H / 2, S / 2),
			Color = COLORS.LabWall,
			Parent = model,
		})
		if campus then
			Build.part({
				Name = "Window",
				Size = Vector3.new(segment, 7, 1),
				CFrame = cf(x, 7.5, S / 2),
				Material = Enum.Material.Glass,
				Transparency = 0.48,
				Color = Color3.fromRGB(92, 201, 227),
				Parent = model,
			})
			Build.part({
				Name = "Header",
				Size = Vector3.new(segment, H - 11, 1),
				CFrame = cf(x, (H + 11) / 2, S / 2),
				Color = COLORS.LabWall,
				Parent = model,
			})
		end
	end
	if campus then
		Kit.lab(model, plot, S, H)
	end
	local doorHeight = 12
	Build.part({
		Name = "Lintel",
		Size = Vector3.new(D, H - doorHeight, 1),
		CFrame = cf(0, doorHeight + (H - doorHeight) / 2, S / 2),
		Color = COLORS.LabWall,
		Parent = model,
	})

	local door = Build.part({
		Name = "Door",
		Size = Vector3.new(D, doorHeight, 0.6),
		CFrame = cf(0, doorHeight / 2, S / 2),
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
		at(0, H + 1.6, S / 2 + (if campus then 2.8 else 0.2)),
		facing,
		Vector2.new(if campus then 22 else S - 4, 3),
		"LAB " .. index .. " - AVAILABLE",
		model
	)

	-- Door control panel just inside the door
	local panel = Build.part({
		Name = "DoorPanel",
		Size = Vector3.new(2, 3, 0.5),
		CFrame = cf(D / 2 + 3, 4, S / 2 - 1),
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
	local storageLabel =
		Build.billboard(pad, "Storage 0/" .. EconomyConfig.MaxStoredCapsules, 4, 200, 40, if campus then 20 else 60)

	-- Research benches (one per possible scientist)
	local benches, benchLabels = {}, {}
	for k = 0, ScientistConfig.MaxScientists - 1 do
		local bench = Build.part({
			Name = "ResearchBench" .. (k + 1),
			Size = Vector3.new(4, 3, 6),
			CFrame = cf(S / 2 - 4, 1.5, -10 + k * 8),
			Color = Color3.fromRGB(90, 110, 140),
			Material = Enum.Material.Metal,
			Parent = model,
		})
		if campus then
			Kit.bench(model, bench.CFrame)
		end
		table.insert(benches, bench)
		table.insert(
			benchLabels,
			Build.billboard(
				bench,
				"Empty bench",
				if campus then 6.1 else 4.5,
				if campus then 152 else 220,
				if campus then 42 else 60,
				if campus then 12 else 60
			)
		)
	end

	-- Mutant pedestals (two rows along the back wall)
	local pedestals = {}
	local slots = EconomyConfig.LabMutantSlots
	local perRow = math.ceil(slots / 2)
	for slot = 1, slots do
		local row = if slot <= perRow then 0 else 1
		local col = (slot - 1) % perRow
		local x = MapLayout.PedestalX(col, perRow, campus)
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
		CFrame = cf(-2, 0.3, 4) * CFrame.Angles(0, if campus then math.pi else 0, 0),
		Color = Color3.fromRGB(90, 200, 120),
		Material = Enum.Material.Neon,
		Transparency = 0.5,
		CanCollide = false,
		Parent = model,
	})

	if campus then
		model:AddTag("MH_ResearchLab")
	end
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
		Facing = facing,
		ZoneBox = labZone(index, c),
	}
end

---------------------------------------------------------------------------------------------------
-- MODE + RUNTIME
---------------------------------------------------------------------------------------------------

-- Decides the map mode and makes sure Workspace.World exists. Never touches an authored world.
local function prepareWorld(): (string, Instance)
	local mode = WorldConfig.MapMode
	local existing = workspace:FindFirstChild("World")
	local isGenerated = existing ~= nil and existing:GetAttribute("MH_Generated") == true

	if mode == "Auto" then
		mode = if existing and not isGenerated then "Authored" else "Generated"
	end

	if mode == "Authored" then
		if not existing then
			error(
				'[MapBuilder] MapMode is "Authored" but Workspace.World does not exist. Build it in Studio '
					.. '(see MAP_BUILDING_GUIDE.md) or set WorldConfig.MapMode = "Auto".'
			)
		end
		return "Authored", existing :: Instance
	end

	-- Generated mode. Only a World that code made itself may be replaced.
	if existing then
		if not isGenerated then
			error(
				'[MapBuilder] MapMode is "Generated" but Workspace.World was built by hand (no MH_Generated '
					.. 'attribute). Refusing to delete it. Use MapMode "Auto"/"Authored", or rename the folder.'
			)
		end
		existing:Destroy()
	end
	-- Studio's "Baseplate" template adds a floor and a spawn that overlap the generated hub. Only in
	-- generated mode, and only those two exact template objects, are removed.
	for _, name in { "Baseplate", "SpawnLocation" } do
		local templatePart = workspace:FindFirstChild(name)
		if templatePart and templatePart:IsA("BasePart") then
			templatePart:Destroy()
		end
	end
	-- Sculpted terrain is never overwritten: the generator only writes terrain into an empty place.
	local terrainEmpty = workspace.Terrain:CountCells() == 0
	if not terrainEmpty then
		warn("[MapBuilder] Terrain already exists: generated mode keeps it and adds only parts and markers.")
	end
	return "Generated", WorldGenerator.generate(terrainEmpty)
end

local function prepareRuntime(): Folder
	local old = workspace:FindFirstChild("Runtime")
	if old then
		if old:GetAttribute("MH_Runtime") ~= true then
			error(
				"[MapBuilder] Workspace.Runtime exists but was not created by the game. Rename it: "
					.. "Runtime is reserved for objects the server creates while running."
			)
		end
		old:Destroy()
	end
	local runtime = Instance.new("Folder")
	runtime.Name = "Runtime"
	runtime:SetAttribute("MH_Runtime", true)
	runtime.Parent = workspace
	return runtime
end

---------------------------------------------------------------------------------------------------
-- MARKERS
---------------------------------------------------------------------------------------------------

local function partOf(instance: Instance, problems: { string }): BasePart?
	if instance:IsA("BasePart") then
		return instance
	end
	table.insert(problems, instance:GetFullName() .. " is tagged as a marker but is not a Part")
	return nil
end

local function region(instance: Instance, problems: { string }): string
	local value = Markers.attr(instance, "Region", "string", problems)
	if value and WorldConfig.RegionScaling[value] then
		return value
	end
	if value then
		table.insert(problems, instance:GetFullName() .. ': Region must be "A", "B" or "C"')
	end
	return "A"
end

--[[
	Prompts are put on an invisible RUNTIME part at the counter (never inside the authored World, so
	the hand-built map is not changed at all). Distance checks still use the counter itself.
]]
local function stationPrompt(counter: BasePart, station: any, runtime: Instance): ProximityPrompt?
	local distance = GameConfig.StationDistance - 4
	if station.Id ~= "SellStation" and not station.Panel then
		return nil
	end
	local anchor = Build.part({
		Name = "Prompt_" .. station.Id,
		Size = Vector3.new(1, 1, 1),
		CFrame = counter.CFrame,
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		Parent = runtime,
	})
	if station.Id == "SellStation" then
		return Build.prompt(anchor, "Sell All Loot", "Sell Station", 0.3, distance)
	end
	local prompt = Build.prompt(anchor, "Open", station.Title, 0, distance)
	prompt:SetAttribute("OpensPanel", station.Panel)
	return prompt
end

local function readHub(world: Instance, refs: any, problems: { string }, fatal: { string })
	local spawns = Markers.collect(world, Tags.HubSpawn)
	if #spawns == 0 or not spawns[1]:IsA("SpawnLocation") then
		table.insert(fatal, "missing a SpawnLocation tagged " .. Tags.HubSpawn .. " (the hub spawn)")
	else
		refs.HubSpawn = spawns[1]
	end

	local byId: { [string]: BasePart } = {}
	for _, instance in Markers.collect(world, Tags.Station) do
		local part = partOf(instance, problems)
		local id = Markers.attr(instance, "StationId", "string", problems)
		if part and id then
			byId[id] = part
		end
	end
	refs.Stations = byId
	refs.GearCounters = {}
	for _, station in MapLayout.Hub.Stations do
		local counter = byId[station.Id]
		if not counter then
			table.insert(problems, "missing hub station marker " .. Tags.Station .. " with StationId " .. station.Id)
		else
			local prompt = stationPrompt(counter, station, refs.RuntimeFolders.Stations)
			if station.Id == "SellStation" then
				refs.SellPrompt = prompt
			end
			if station.Panel == "Shop" or station.Panel == "Gear" then
				table.insert(refs.GearCounters, counter)
			end
		end
	end
	refs.ShopCounter = byId.WeaponShop
	refs.ScientistCounter = byId.ScientistStation
	refs.SellCounter = byId.SellStation
	for _, required in { "WeaponShop", "ScientistStation", "SellStation", "BackpackShop", "EnchantStation" } do
		if not byId[required] then
			table.insert(fatal, "missing required station " .. required)
		end
	end
end

local function readLabs(world: Instance, refs: any, problems: { string }, fatal: { string })
	local plots: { [number]: BasePart } = {}
	for _, instance in Markers.collect(world, Tags.LabPlot) do
		local part = partOf(instance, problems)
		local index = Markers.attr(instance, "LabIndex", "number", problems)
		if part and index then
			if plots[index] then
				table.insert(problems, "two lab plots have LabIndex " .. index .. ": " .. part:GetFullName())
			end
			plots[index] = part
		end
	end
	for i = 1, MapLayout.Lab.Count do
		local plot = plots[i]
		if not plot then
			table.insert(fatal, string.format("missing lab plot %d (%s with LabIndex = %d)", i, Tags.LabPlot, i))
		else
			-- Only the plot's position and yaw are used (tilted plots are flattened).
			local p = plot.Position
			-- The door faces the plot part's FRONT face (its LookVector), i.e. toward the plaza.
			local look = plot.CFrame.LookVector
			local yaw = math.atan2(look.X, look.Z)
			local snapped = math.floor(yaw / (math.pi / 2) + 0.5) * (math.pi / 2)
			if math.abs(yaw - snapped) > 0.02 then
				table.insert(problems, plot:GetFullName() .. " is not turned by a multiple of 90 degrees (snapped)")
			end
			local plotCFrame = CFrame.new(p.X, p.Y + plot.Size.Y / 2, p.Z) * CFrame.Angles(0, snapped, 0)
			refs.Labs[i] = buildLab(refs.RuntimeFolders.PlayerBases, i, plotCFrame, refs.Mode == "Generated")
		end
	end
end

local function readGameplay(world: Instance, refs: any, problems: { string })
	for i, instance in Markers.collect(world, Tags.CapsuleSpawn) do
		local tier = Markers.attr(instance, "Tier", "number", problems)
		local luck = instance:GetAttribute("Luck")
		if tier and instance:IsA("BasePart") then
			table.insert(refs.CapsuleSpawns, {
				Index = i,
				Position = instance.Position,
				Luck = if type(luck) == "number" then luck else 1,
				Tier = tier,
				Region = region(instance, problems),
				Cave = instance:GetAttribute("Cave") == true,
			})
		end
	end
	for _, instance in Markers.collect(world, Tags.EnemySpawn) do
		local enemyId = Markers.attr(instance, "EnemyId", "string", problems)
		local tier = Markers.attr(instance, "Tier", "number", problems)
		if enemyId and tier and instance:IsA("BasePart") then
			table.insert(
				refs.EnemySpawns,
				{ Position = instance.Position, EnemyId = enemyId, Tier = tier, Region = region(instance, problems) }
			)
		end
	end
	for _, instance in Markers.collect(world, Tags.Guardian) do
		local guardId = Markers.attr(instance, "GuardId", "string", problems)
		local enemyId = Markers.attr(instance, "EnemyId", "string", problems)
		local tier = Markers.attr(instance, "Tier", "number", problems)
		if guardId and enemyId and tier and instance:IsA("BasePart") then
			table.insert(refs.Guardians, {
				GuardId = guardId,
				EnemyId = enemyId,
				Position = instance.Position,
				Tier = tier,
				Region = region(instance, problems),
			})
		end
	end
	for _, instance in Markers.collect(world, Tags.BossArena) do
		local bossId = Markers.attr(instance, "BossId", "string", problems)
		local tier = Markers.attr(instance, "Tier", "number", problems)
		if bossId and tier and instance:IsA("BasePart") then
			refs.BossArenas[bossId] =
				{ BossId = bossId, Center = instance.Position, Tier = tier, Region = region(instance, problems) }
		end
	end
	for _, instance in Markers.collect(world, Tags.Npc) do
		local npcId = Markers.attr(instance, "NpcId", "string", problems)
		if npcId and instance:IsA("BasePart") then
			refs.Npcs[npcId] = instance.CFrame
		end
	end
	for _, instance in Markers.collect(world, Tags.QuestObject) do
		local objectId = Markers.attr(instance, "ObjectId", "string", problems)
		if objectId and instance:IsA("BasePart") then
			refs.QuestObjects[objectId] = instance.Position
		end
	end
	for _, instance in Markers.collect(world, Tags.Landmark) do
		local landmarkId = Markers.attr(instance, "LandmarkId", "string", problems)
		local radius = Markers.attr(instance, "Radius", "number", problems)
		if landmarkId and radius and instance:IsA("BasePart") then
			table.insert(refs.Landmarks, { LandmarkId = landmarkId, Position = instance.Position, Radius = radius })
		end
	end
	local courses: { [string]: { [number]: BasePart } } = {}
	for _, instance in Markers.collect(world, Tags.Checkpoint) do
		local courseId = Markers.attr(instance, "CourseId", "string", problems)
		local index = Markers.attr(instance, "Index", "number", problems)
		local part = partOf(instance, problems)
		if courseId and index and part then
			if not part.CanTouch then
				-- QuestService listens to Touched; the authored part is reported, never changed
				table.insert(problems, part:GetFullName() .. ": parkour checkpoints need CanTouch = true")
			end
			courses[courseId] = courses[courseId] or {}
			courses[courseId][index] = part
		end
	end
	for courseId, pads in courses do
		local ordered = {}
		for i = 1, #pads do
			ordered[i] = pads[i]
		end
		local count = 0
		for _ in pads do
			count += 1
		end
		if count ~= #ordered or #ordered < 2 then
			table.insert(problems, "parkour course " .. courseId .. " needs checkpoints numbered 1..N without gaps")
		else
			refs.Courses[courseId] = ordered
		end
	end
	for _, instance in Markers.collect(world, Tags.Shortcut) do
		local shortcutId = Markers.attr(instance, "ShortcutId", "string", problems)
		local endName = Markers.attr(instance, "End", "string", problems)
		if shortcutId and endName and instance:IsA("BasePart") then
			local entry = refs.Shortcuts[shortcutId] or { ShortcutId = shortcutId }
			if endName == "A" then
				entry.A = instance.Position
			elseif endName == "B" then
				entry.B = instance.Position
			else
				table.insert(problems, instance:GetFullName() .. ': End must be "A" or "B"')
			end
			refs.Shortcuts[shortcutId] = entry
		end
	end
	for _, instance in Markers.collect(world, Tags.Gate) do
		local connectionId = Markers.attr(instance, "ConnectionId", "string", problems)
		if connectionId and instance:IsA("BasePart") then
			refs.Gates[connectionId] = instance.Position
		end
	end
	-- Optional authored zone boxes (must be axis-aligned: rotation 0/90/180/270 around Y only).
	for _, instance in Markers.collect(world, Tags.Zone) do
		local name = Markers.attr(instance, "ZoneName", "string", problems)
		if name and instance:IsA("BasePart") then
			local tier = instance:GetAttribute("Tier")
			local layer = instance:GetAttribute("CaveLayer")
			local regionValue = instance:GetAttribute("Region")
			local storyGate = instance:GetAttribute("StoryGate")
			local gateMessage = instance:GetAttribute("GateMessage")
			local size = instance.CFrame:VectorToWorldSpace(instance.Size)
			local half = Vector3.new(math.abs(size.X), math.abs(size.Y), math.abs(size.Z)) / 2
			local p = instance.Position
			table.insert(
				refs.ZoneOverrides,
				{
					Name = name,
					Min = { p.X - half.X, p.Y - half.Y, p.Z - half.Z },
					Max = { p.X + half.X, p.Y + half.Y, p.Z + half.Z },
					Safe = instance:GetAttribute("Safe") == true,
					Tier = if type(tier) == "number" then tier else nil,
					Region = if type(regionValue) == "string" then regionValue else nil,
					CaveLayer = if type(layer) == "number" then layer else nil,
					-- story-gated areas (QuestService pushes players without the chapter/flag back out)
					StoryGate = if type(storyGate) == "string" and storyGate ~= "" then storyGate else nil,
					GateMessage = if type(gateMessage) == "string" then gateMessage else nil,
				} :: any
			)
		end
	end
end

-- Config entries that should have a marker. Missing ones are reported (the feature just stays off).
local function checkExpected(refs: any, problems: { string })
	for _, arena in WorldConfig.BossArenas do
		if not refs.BossArenas[arena.BossId] then
			table.insert(problems, "missing boss arena marker for " .. arena.BossId)
		end
	end
	for _, arena in CaveConfig.BossArenas do
		if not refs.BossArenas[arena.BossId] then
			table.insert(problems, "missing boss arena marker for " .. arena.BossId)
		end
	end
	for _, placement in CaveConfig.NpcPlacements do
		if not refs.Npcs[placement.NpcId] then
			table.insert(problems, "missing NPC marker for " .. placement.NpcId)
		end
	end
	for _, placement in CaveConfig.ObjectPlacements do
		if not refs.QuestObjects[placement.ObjectId] then
			table.insert(problems, "missing quest object marker for " .. placement.ObjectId)
		end
	end
	for _, list in { CaveConfig.Courses, CaveConfig.SurfaceCourses } do
		for _, course in list do
			if not refs.Courses[course.CourseId] then
				table.insert(problems, "missing parkour checkpoints for " .. course.CourseId)
			end
		end
	end
	for _, shortcut in CaveConfig.Shortcuts do
		local entry = refs.Shortcuts[shortcut.ShortcutId]
		if not entry or not entry.A or not entry.B then
			table.insert(problems, "shortcut " .. shortcut.ShortcutId .. " needs both End A and End B markers")
		end
	end
	if #refs.CapsuleSpawns == 0 then
		table.insert(problems, "no capsule spawn markers: no capsules will appear")
	end
	if #refs.EnemySpawns == 0 then
		table.insert(problems, "no enemy spawn markers: no regular enemies will appear")
	end
end

---------------------------------------------------------------------------------------------------

function MapBuilder.build(): MapRefs
	local mode, world = prepareWorld()
	local runtime = prepareRuntime()
	local runtimeFolders = {
		Capsules = folder("Capsules", runtime),
		Enemies = folder("Enemies", runtime),
		PlayerBases = folder("PlayerBases", runtime),
		QuestObjects = folder("QuestObjects", runtime),
		Events = folder("Events", runtime),
		Stations = folder("Stations", runtime),
	}
	local refs: any = {
		Mode = mode,
		World = world,
		Runtime = runtime,
		RuntimeFolders = runtimeFolders,
		Labs = {},
		CapsuleSpawns = {},
		EnemySpawns = {},
		Guardians = {},
		BossArenas = {},
		Npcs = {},
		QuestObjects = {},
		Landmarks = {},
		Courses = {},
		Shortcuts = {},
		Gates = {},
		ZoneOverrides = {},
		Problems = {},
	}
	local fatal: { string } = {}
	readHub(world, refs, refs.Problems, fatal)
	readLabs(world, refs, refs.Problems, fatal)
	readGameplay(world, refs, refs.Problems)
	checkExpected(refs, refs.Problems)

	if #refs.Problems > 0 then
		warn(
			string.format(
				"[MapBuilder] %s world has %d marker problem(s):\n  - %s",
				mode,
				#refs.Problems,
				table.concat(refs.Problems, "\n  - ")
			)
		)
	end
	if #fatal > 0 then
		error("[MapBuilder] the world cannot be used:\n  - " .. table.concat(fatal, "\n  - "))
	end
	return refs :: MapRefs
end

return MapBuilder
