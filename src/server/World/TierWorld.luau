--!strict
--[[
	TierWorld
	=========
	Generated greybox for Tiers 2-4 (Stage E), called by WorldGenerator. Terrain does most of the work
	(cheap to render, no part spam); parts are used for landmarks, cover, bridges and machinery.

	  Tier 2 Toxic Wasteland (east)  ochre industrial plateau at y 40: slag heaps, containers, pipes,
	                                 smokestacks (one is the parkour climb), copper/green lamps.
	  Northern Ridge                 a walled ledge north of Tier 1 linking Tier 2 to Tier 3.
	  Tier 3 Crystal Expanse (west)  slate plateau cut by two crystal canyons with research bridges,
	                                 crystal spires (one is the parkour climb), tuning pylons.
	  Summit Trail                   a ramp cut into the rock from Tier 3 up to the Tier 4 mesa.
	  Tier 4 Forbidden Summit        snow mesa with three terraces (y 80 / 100 / 120), ramps, the
	                                 derelict ZERO complex around the boss arena, a giant crystal.

	Everything gameplay-related (spawns, arenas, NPCs, objects, courses) is placed by WorldGenerator
	from config as MARKERS; this module only shapes the land and the scenery.
	The geometry follows WorldConfig numbers, so moving a tier box moves its land too.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local WorldConfig = require(Shared.Config.WorldConfig)

local Build = require(script.Parent.Build)
local Art = require(script.Parent.FrontierArt)

local TierWorld = {}

export type Context = {
	fillBox: (min: Vector3, max: Vector3, material: Enum.Material) -> (),
	fillBall: (center: Vector3, radius: number, material: Enum.Material) -> (),
	fillOriented: (cf: CFrame, size: Vector3, material: Enum.Material) -> (),
	folder: (name: string, parent: Instance) -> Folder,
	keepClear: (center: Vector3, radius: number) -> (),
	addAvoid: (p: Vector3) -> (),
	nearAvoid: (p: Vector3, radius: number) -> boolean,
	rng: Random,
	surfaceBottom: number,
	wallHeight: number,
}

local MATERIALS = {
	[2] = { A = Enum.Material.Sandstone, B = Enum.Material.Mud, C = Enum.Material.CrackedLava },
	[3] = { A = Enum.Material.Slate, B = Enum.Material.Basalt, C = Enum.Material.Glacier },
	[4] = { A = Enum.Material.Rock, B = Enum.Material.Snow, C = Enum.Material.Snow },
} :: { [number]: { [string]: Enum.Material } }

local function v3(a: { number }): Vector3
	return Vector3.new(a[1], a[2], a[3])
end

local function connection(id: string): any
	for _, c in WorldConfig.Connections do
		if c.Id == id then
			return c
		end
	end
	error("TierWorld: missing connection " .. id)
end

local function arena(bossId: string): any
	for _, a in WorldConfig.BossArenas do
		if a.BossId == bossId then
			return a
		end
	end
	error("TierWorld: missing boss arena " .. bossId)
end

local function lamp(parent: Instance, base: Vector3, color: Color3, height: number)
	Build.part({
		Name = "LampPost",
		Size = Vector3.new(0.8, height, 0.8),
		Position = base + Vector3.new(0, height / 2, 0),
		Color = Color3.fromRGB(70, 60, 55),
		Material = Enum.Material.Metal,
		Parent = parent,
	})
	local head = Build.part({
		Name = "LampHead",
		Size = Vector3.new(2, 1, 2),
		Position = base + Vector3.new(0, height + 0.5, 0),
		Color = color,
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = parent,
	})
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 28
	light.Brightness = 1.4
	light.Parent = head
end

-- Ground of every region box, from the bottom to the region's surface height.
local function regionGround(ctx: Context, tier: number)
	local info = WorldConfig.Tiers[tier]
	for region, boxes in info.Regions do
		for _, box in boxes do
			ctx.fillBox(
				Vector3.new(box.Min[1], ctx.surfaceBottom, box.Min[3]),
				Vector3.new(box.Max[1], info.Surface[region], box.Max[3]),
				MATERIALS[tier][region]
			)
		end
	end
end

local function wall(ctx: Context, x1: number, z1: number, x2: number, z2: number, top: number?)
	ctx.fillBox(Vector3.new(x1, ctx.surfaceBottom, z1), Vector3.new(x2, top or ctx.wallHeight, z2), Enum.Material.Rock)
end

-- A straight terrain ramp from `low` to `high` (both on the walking surface), `width` wide.
local function ramp(ctx: Context, low: Vector3, high: Vector3, width: number, material: Enum.Material, carve: boolean?)
	local delta = high - low
	local length = delta.Magnitude
	local mid = (low + high) / 2
	local cf = CFrame.lookAt(mid, mid + delta) -- local -Z runs uphill
	if carve then
		-- Clip only the footprint of this path. An inclined air block also cuts behind
		-- the lower landing, which can undermine adjacent terrain at steep grades.
		local pad = if math.abs(delta.X) > math.abs(delta.Z)
			then Vector3.new(0, 0, width / 2)
			else Vector3.new(width / 2, 0, 0)
		ctx.fillBox(low:Min(high) - pad, low:Max(high) + pad + Vector3.new(0, 52, 0), Enum.Material.Air)
	end
	local thick = math.max(6, delta.Y + 6)
	ctx.fillOriented(cf * CFrame.new(0, -thick / 2, 0), Vector3.new(width, thick, length + 6), material)
	if carve then
		for i = 0, 4 do
			ctx.keepClear(low:Lerp(high, i / 4), width / 2)
		end
	end
end

---------------------------------------------------------------------------------------------------
-- TIER 2: Toxic Wasteland
---------------------------------------------------------------------------------------------------

local function tier2(ctx: Context, parent: Instance)
	regionGround(ctx, 2)
	local y = WorldConfig.Tiers[2].Surface.A
	local b = WorldConfig.Tiers[2].Bounds
	local x1, x2, z1, z2 = b.Min[1], b.Max[1], b.Min[3], b.Max[3]
	wall(ctx, x2, z1 - 40, x2 + 20, z2 + 20) -- east (stops before the reserved area at x 940)
	wall(ctx, x1 + 40, z2, x2 + 20, z2 + 20) -- south
	wall(ctx, x1, z1 - 40, x2 + 20, z1) -- north
	for _ = 1, 18 do
		local side = ctx.rng:NextInteger(1, 3)
		local p = if side == 1
			then Vector3.new(x2 + 6, ctx.wallHeight - 8, ctx.rng:NextNumber(z1, z2))
			elseif side == 2 then Vector3.new(ctx.rng:NextNumber(x1 + 60, x2), ctx.wallHeight - 8, z2 + 8)
			else Vector3.new(ctx.rng:NextNumber(x1 + 60, x2), ctx.wallHeight - 8, z1 - 12)
		ctx.fillBall(p, ctx.rng:NextNumber(18, 30), Enum.Material.Sandstone)
	end
	-- The Tier 1 -> Tier 2 gate opening through the Tier 1 east wall (climb from the forest shelf to the industrial district)
	local gate = v3(connection("T1_T2_Gate").Position)
	ctx.fillBox(Vector3.new(x1 - 4, y, gate.Z - 16), Vector3.new(x1 + 44, 135, gate.Z + 16), Enum.Material.Air)
	ctx.fillBox(
		Vector3.new(x1 - 4, ctx.surfaceBottom, gate.Z - 16),
		Vector3.new(x1 + 44, y, gate.Z + 16),
		Enum.Material.Pavement
	)

	local foot = Vector3.new(x1 - 84, WorldConfig.DeepPlateauHeight, gate.Z)
	ctx.fillBox(foot - Vector3.new(12, 0, 17), Vector3.new(x1, y + 80, gate.Z + 17), Enum.Material.Air)
	ramp(ctx, foot, gate, 32, Enum.Material.Pavement)
	for i = 0, 5 do
		ctx.keepClear(foot:Lerp(gate, i / 5), 21)
	end
	local deco = ctx.folder("Scenery", parent)
	Art.foundry(deco, y)
	-- Slag heaps (terrain mounds = natural cover)
	for _ = 1, 14 do
		local p = Vector3.new(ctx.rng:NextNumber(480, 900), y - 2, ctx.rng:NextNumber(-680, 80))
		if not ctx.nearAvoid(p, 26) then
			ctx.fillBall(p, ctx.rng:NextNumber(6, 10), Enum.Material.Basalt)
		end
	end
	-- Smokestacks: the iconic silhouette of the wasteland. The middle one carries the parkour spiral.
	for i, spot in { { 620, -290 }, { 700, -150 }, { 780, -370 } } do
		local height = if i == 2 then 64 else 90 + i * 10
		local base = Vector3.new(spot[1], y, spot[2])
		Build.part({
			Name = "Smokestack",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(height, if i == 2 then 8 else 14, if i == 2 then 8 else 14),
			CFrame = CFrame.new(base + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(110, 92, 75),
			Material = Enum.Material.CorrodedMetal,
			Parent = deco,
		})
		Build.part({
			Name = "StackGlow",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * (if i == 2 then 6 else 16),
			Position = base + Vector3.new(0, height + 4, 0),
			Color = Color3.fromRGB(150, 255, 60),
			Material = Enum.Material.Neon,
			CanCollide = false,
			Parent = deco,
		})
		ctx.keepClear(base, if i == 2 then 20 else 14)
	end
	-- Containers and pipe runs: cover along the routes
	local containerColors = { Color3.fromRGB(170, 110, 50), Color3.fromRGB(120, 80, 45), Color3.fromRGB(90, 110, 80) }
	for _ = 1, 16 do
		local p = Vector3.new(ctx.rng:NextNumber(480, 900), y, ctx.rng:NextNumber(-680, 80))
		if not ctx.nearAvoid(p, 18) then
			local yaw = ctx.rng:NextNumber(0, math.pi)
			Build.part({
				Name = "Container",
				Size = Vector3.new(8, 8, 18),
				CFrame = CFrame.new(p + Vector3.new(0, 4, 0)) * CFrame.Angles(0, yaw, 0),
				Color = containerColors[ctx.rng:NextInteger(1, #containerColors)],
				Material = Enum.Material.CorrodedMetal,
				Parent = deco,
			})
			ctx.addAvoid(p)
		end
	end
	for _, run in { { 520, -620, 520, -380 }, { 610, 40, 740, 40 }, { 760, -660, 900, -660 }, { 860, -250, 860, -60 } } do
		local a, c = Vector3.new(run[1], y + 3, run[2]), Vector3.new(run[3], y + 3, run[4])
		local length = (c - a).Magnitude
		Build.part({
			Name = "Pipe",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(length, 4, 4),
			CFrame = CFrame.lookAt((a + c) / 2, c) * CFrame.Angles(0, math.rad(90), 0),
			Color = Color3.fromRGB(150, 110, 70),
			Material = Enum.Material.CorrodedMetal,
			Parent = deco,
		})
		for t = 0, 1, 0.25 do
			Build.part({
				Name = "PipeSupport",
				Size = Vector3.new(1, 6, 1),
				Position = a:Lerp(c, t) - Vector3.new(0, 1.5, 0),
				Color = Color3.fromRGB(70, 60, 55),
				Material = Enum.Material.Metal,
				Parent = deco,
			})
		end
	end
	for i = 1, 10 do
		local p = Vector3.new(450 + (i % 5) * 100, y, -620 + math.floor((i - 1) / 5) * 520)
		lamp(deco, p, if i % 2 == 0 then Color3.fromRGB(255, 170, 90) else Color3.fromRGB(140, 255, 120), 10)
	end
end

---------------------------------------------------------------------------------------------------
-- NORTHERN RIDGE (Tier 2 content) and the valley below the summit
---------------------------------------------------------------------------------------------------

local function ridge(ctx: Context, parent: Instance)
	local zone = WorldConfig.ExtraZones[1]
	local x1, x2, z1, z2 = zone.Min[1], zone.Max[1], zone.Min[3], zone.Max[3]
	local bottom, top = WorldConfig.Tiers[2].Surface.A, WorldConfig.Tiers[3].Surface.A
	local low = Vector3.new(x2, bottom, -690)
	local high = Vector3.new(x1, top, -690)
	ctx.fillBox(Vector3.new(x1 - 40, ctx.surfaceBottom, z1), Vector3.new(x2 + 40, bottom - 3, z2), Enum.Material.Ground)
	ctx.fillBox(Vector3.new(x1 - 40, bottom - 3, z1), Vector3.new(x2 + 40, 140, z2), Enum.Material.Air)
	ramp(ctx, low, high, 60, Enum.Material.Ground)
	ctx.fillBox(Vector3.new(x2, ctx.surfaceBottom, z1), Vector3.new(x2 + 40, bottom, z2), Enum.Material.Ground)
	wall(ctx, x1, z1 - 20, x2 + 40, z1, top + 18)
	-- the valley between the ridge and the summit mesa: low ground, no gameplay (reserved area inside)
	ctx.fillBox(Vector3.new(x1, ctx.surfaceBottom, -850), Vector3.new(x2, 0, z1 - 20), Enum.Material.Ground)
	local deco = ctx.folder("Scenery", parent)
	for x = x1 + 60, x2 - 60, 120 do
		lamp(deco, Vector3.new(x, low:Lerp(high, (x2 - x) / (x2 - x1)).Y, z2 - 8), Color3.fromRGB(255, 200, 120), 9)
	end
end

---------------------------------------------------------------------------------------------------
-- TIER 3: Crystal Expanse
---------------------------------------------------------------------------------------------------

local CRYSTAL_COLORS = { Color3.fromRGB(150, 110, 255), Color3.fromRGB(100, 170, 255), Color3.fromRGB(200, 140, 255) }

local function crystal(parent: Instance, base: Vector3, height: number, width: number, rng: Random, collide: boolean)
	local gem = Build.part({
		Name = "Crystal",
		Size = Vector3.new(width, height, width),
		CFrame = CFrame.new(base + Vector3.new(0, height / 2 - 1, 0)) * CFrame.Angles(
			math.rad(rng:NextNumber(-12, 12)),
			rng:NextNumber(0, math.pi),
			math.rad(rng:NextNumber(-12, 12))
		),
		Color = CRYSTAL_COLORS[rng:NextInteger(1, #CRYSTAL_COLORS)],
		Material = Enum.Material.Glass,
		Transparency = 0.15,
		CanCollide = collide,
		Parent = parent,
	})
	if collide then
		Art.gem(parent, gem)
	end
end

local function tier3(ctx: Context, parent: Instance)
	regionGround(ctx, 3)
	local y = WorldConfig.Tiers[3].Surface.A
	local b = WorldConfig.Tiers[3].Bounds
	local x1, x2, z1, z2 = b.Min[1], b.Max[1], b.Min[3], b.Max[3]
	local trail = WorldConfig.ExtraZones[2]
	wall(ctx, x1 - 20, z1 - 20, x1, z2 + 20) -- west (stops before the reserved area at x -940)
	wall(ctx, x1 - 20, z2, x2 - 40, z2 + 20) -- south
	wall(ctx, x1 - 20, z1 - 20, trail.Min[1] - 20, z1) -- north, open where the trail starts
	for _ = 1, 16 do
		local p = Vector3.new(ctx.rng:NextNumber(x1, x2 - 60), ctx.wallHeight - 8, z2 + 8)
		local r = ctx.rng:NextNumber(18, 28)
		-- A boulder can overhang the end of the ramp even after its footprint has been cut.
		local atExit = false
		for _, canyon in WorldConfig.Canyons do
			if math.abs(canyon.X - p.X) < r + canyon.Width + 6 then
				atExit = true
			end
		end
		if not atExit then
			ctx.fillBall(p, r, Enum.Material.Slate)
		end
	end
	local deco = ctx.folder("Scenery", parent)
	Art.expanse(deco, y)
	-- Canyons with research bridges; a ramp out at the south end of each
	for _, canyon in WorldConfig.Canyons do
		local half = canyon.Width / 2
		ctx.fillBox(
			Vector3.new(canyon.X - half, canyon.Floor, canyon.Min),
			Vector3.new(canyon.X + half, y + 20, canyon.Max),
			Enum.Material.Air
		)
		ctx.fillBox(
			Vector3.new(canyon.X - half, ctx.surfaceBottom, canyon.Min),
			Vector3.new(canyon.X + half, canyon.Floor, canyon.Max),
			Enum.Material.Glacier
		)
		ramp(
			ctx,
			Vector3.new(canyon.X, canyon.Floor, canyon.Max),
			Vector3.new(canyon.X, y, canyon.Max + 30),
			canyon.Width,
			Enum.Material.Slate,
			true
		)
		for _, z in canyon.Bridges do
			Art.crossing(deco, CFrame.new(canyon.X, y, z), canyon.Width)
			Build.part({
				Name = "ResearchBridge",
				Size = Vector3.new(canyon.Width + 10, 1, 9),
				Position = Vector3.new(canyon.X, y - 0.5, z),
				Color = Color3.fromRGB(150, 160, 175),
				Material = Enum.Material.DiamondPlate,
				Parent = deco,
			})
			for _, side in { -1, 1 } do
				Build.part({
					Name = "Railing",
					Size = Vector3.new(canyon.Width + 10, 3, 0.4),
					Position = Vector3.new(canyon.X, y + 1.5, z + side * 4.4),
					Color = Color3.fromRGB(90, 200, 255),
					Material = Enum.Material.Neon,
					Transparency = 0.3,
					Parent = deco,
				})
			end
		end
		-- crystals growing from the canyon floor (visible from the bridges)
		for _ = 1, 8 do
			local z = ctx.rng:NextNumber(canyon.Min + 10, canyon.Max - 10)
			crystal(
				deco,
				Vector3.new(canyon.X + ctx.rng:NextNumber(-half + 2, half - 2), canyon.Floor, z),
				ctx.rng:NextNumber(5, 10),
				2,
				ctx.rng,
				false
			)
		end
	end
	-- Crystal spires: tall landmarks; the parkour spire is the one at the landmark LM_T3_Spire
	ctx.keepClear(Vector3.new(-690, y, -160), 20)
	Build.part({
		Name = "ParkourSpire",
		Size = Vector3.new(7, 64, 7),
		Position = Vector3.new(-690, y + 32, -160),
		Color = Color3.fromRGB(170, 130, 255),
		Material = Enum.Material.Glass,
		Transparency = 0.1,
		Parent = deco,
	})
	for _ = 1, 26 do
		local p = Vector3.new(ctx.rng:NextNumber(x1 + 20, x2 - 20), y, ctx.rng:NextNumber(z1 + 20, z2 - 20))
		local nearCanyon = false
		for _, canyon in WorldConfig.Canyons do
			if math.abs(p.X - canyon.X) < canyon.Width / 2 + 8 then
				nearCanyon = true
			end
		end
		if not nearCanyon and not ctx.nearAvoid(p, 16) then
			crystal(deco, p, ctx.rng:NextNumber(10, 34), ctx.rng:NextNumber(3, 6), ctx.rng, true)
			ctx.addAvoid(p)
		end
	end
	-- the tuning pylons (quest objects T3_Pylon_1..3): low, middle, high
	for i, id in { "T3_Pylon_1", "T3_Pylon_2", "T3_Pylon_3" } do
		for _, object in WorldConfig.SurfaceObjects do
			if object.ObjectId == id then
				local p = v3(object.Position)
				Build.part({
					Name = "Pylon_" .. i,
					Size = Vector3.new(2, 3 + i * 3, 2),
					Position = p + Vector3.new(3, (3 + i * 3) / 2, 0),
					Color = CRYSTAL_COLORS[i],
					Material = Enum.Material.Neon,
					Parent = deco,
				})
			end
		end
	end
	for i = 1, 8 do
		local p = Vector3.new(-460 - (i % 4) * 140, y, -620 + math.floor((i - 1) / 4) * 560)
		lamp(deco, p, Color3.fromRGB(150, 200, 255), 9)
	end
end

---------------------------------------------------------------------------------------------------
-- SUMMIT TRAIL (Tier 3) and TIER 4: Forbidden Summit
---------------------------------------------------------------------------------------------------

local function summitTrail(ctx: Context)
	local zone = WorldConfig.ExtraZones[2]
	local x1, x2, z1, z2 = zone.Min[1], zone.Max[1], zone.Min[3], zone.Max[3]
	local top = WorldConfig.Tiers[4].Surface.A
	-- solid rock block, then the trail is cut into it as a ramp corridor
	ctx.fillBox(Vector3.new(x1 - 20, ctx.surfaceBottom, z1), Vector3.new(x2 + 20, top + 30, z2), Enum.Material.Rock)
	local midX = (x1 + x2) / 2
	ramp(
		ctx,
		Vector3.new(midX, WorldConfig.Tiers[3].Surface.A, z2),
		Vector3.new(midX, top, z1),
		40,
		Enum.Material.Ground,
		true
	)
end

local function tier4(ctx: Context, parent: Instance)
	local info = WorldConfig.Tiers[4]
	regionGround(ctx, 4)
	local b = info.Bounds
	local x1, x2, z1, z2 = b.Min[1], b.Max[1], b.Min[3], b.Max[3]
	local rimTop = info.Surface.C + 15
	wall(ctx, x1 - 20, z1 - 20, x2 + 20, z1, rimTop) -- north rim
	wall(ctx, x2, z1 - 20, x2 + 20, z2, rimTop) -- east rim
	wall(ctx, x1 - 20, z1 - 20, x1, z2, rimTop) -- west rim
	local trail = WorldConfig.ExtraZones[2]
	-- low south rim along the valley edge (the trail end stays open)
	ctx.fillBox(
		Vector3.new(trail.Max[1], info.Surface.A, z2 - 6),
		Vector3.new(x2, info.Surface.A + 12, z2),
		Enum.Material.Rock
	)
	-- ramps between the terraces (A 80 -> B 100 at z -950, B 100 -> C 120 at z -1100)
	local aB = WorldConfig.Tiers[4].Regions.B[1].Max[3]
	local bC = WorldConfig.Tiers[4].Regions.C[1].Max[3]
	for _, x in { -320, -120, 120, 320 } do
		ramp(
			ctx,
			Vector3.new(x, info.Surface.A, aB + 24),
			Vector3.new(x, info.Surface.B, aB - 24),
			22,
			Enum.Material.Snow,
			true
		)
	end
	for _, x in { -150, 150 } do
		ramp(
			ctx,
			Vector3.new(x, info.Surface.B, bC + 24),
			Vector3.new(x, info.Surface.C, bC - 24),
			22,
			Enum.Material.Snow,
			true
		)
	end
	-- storm-scoured boulders (terrain)
	for _ = 1, 20 do
		local p = Vector3.new(ctx.rng:NextNumber(x1 + 30, x2 - 30), 0, ctx.rng:NextNumber(z1 + 30, z2 - 30))
		local surface = if p.Z > aB then info.Surface.A elseif p.Z > bC then info.Surface.B else info.Surface.C
		p = Vector3.new(p.X, surface, p.Z)
		if not ctx.nearAvoid(p, 30) then
			ctx.fillBall(p, ctx.rng:NextNumber(5, 9), Enum.Material.Rock)
			ctx.addAvoid(p)
		end
	end
	local deco = ctx.folder("Scenery", parent)
	Art.summit(deco, info.Surface.C)
	-- The derelict ZERO complex: broken walls and pillars around the main boss arena
	local boss = arena("Tier4Boss")
	local c = v3(boss.Center)
	for i = 0, 11 do
		local a = (i / 12) * math.pi * 2
		if i % 3 ~= 1 then
			local p = c + Vector3.new(math.cos(a) * (boss.Radius + 14), 0, math.sin(a) * (boss.Radius + 14))
			local h = 14 + (i % 4) * 6
			Build.part({
				Name = "ComplexPillar",
				Size = Vector3.new(5, h, 5),
				Position = p + Vector3.new(0, h / 2, 0),
				Color = Color3.fromRGB(85, 90, 100),
				Material = Enum.Material.Concrete,
				Parent = deco,
			})
			Build.part({
				Name = "ComplexLight",
				Size = Vector3.new(1, 1, 5.2),
				Position = p + Vector3.new(0, h - 2, 0),
				Color = Color3.fromRGB(255, 70, 70),
				Material = Enum.Material.Neon,
				CanCollide = false,
				Parent = deco,
			})
		end
	end
	for _, side in { -1, 1 } do
		Build.part({
			Name = "ComplexWall",
			Size = Vector3.new(60, 22, 4),
			Position = c + Vector3.new(side * 90, 11, -40),
			Color = Color3.fromRGB(70, 75, 85),
			Material = Enum.Material.Concrete,
			Parent = deco,
		})
	end
	-- The giant crystal (visible from everywhere) and the frost ledges pillar beside it
	local h = WorldConfig.Tier4Height
	local giant = Build.part({
		Name = "GiantCrystal",
		Size = Vector3.new(16, 120, 16),
		CFrame = CFrame.new(0, h + 58, -1050) * CFrame.Angles(0, 0.4, math.rad(6)),
		Color = Color3.fromRGB(200, 110, 255),
		Material = Enum.Material.Neon,
		Parent = deco,
	})
	Art.gem(deco, giant)
	ctx.keepClear(Vector3.new(0, h, -1050), 22)
	Build.part({
		Name = "FrostPillar",
		Size = Vector3.new(7, 44, 7),
		Position = Vector3.new(-60, info.Surface.B + 22, -990),
		Color = Color3.fromRGB(200, 235, 255),
		Material = Enum.Material.Ice,
		Parent = deco,
	})
	ctx.keepClear(Vector3.new(-60, info.Surface.B, -990), 20)
	for i = 1, 6 do
		local z = if i <= 2 then -880 elseif i <= 4 then -1020 else -1160
		local surface = if i <= 2 then info.Surface.A elseif i <= 4 then info.Surface.B else info.Surface.C
		lamp(deco, Vector3.new(if i % 2 == 0 then 360 else -360, surface, z), Color3.fromRGB(190, 230, 255), 9)
	end
end

-- Builds Tiers 2-4, the ridge and the trail. `biomes` = Workspace.World.Biomes.
function TierWorld.build(ctx: Context, biomes: Instance)
	tier2(ctx, ctx.folder("Tier2", biomes))
	ridge(ctx, ctx.folder("NorthernRidge", biomes))
	tier3(ctx, ctx.folder("Tier3", biomes))
	summitTrail(ctx)
	tier4(ctx, ctx.folder("Tier4", biomes))
end

return TierWorld
