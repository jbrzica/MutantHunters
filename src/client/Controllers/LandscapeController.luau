--!strict
-- Sparse local weather on the generated surface. Respect the player's Effects and motion settings.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local WorldConfig = require(game:GetService("ReplicatedStorage").Shared.Config.WorldConfig)
local crossings: { [string]: number } = {}
for _, zone in WorldConfig.ExtraZones do
	crossings[zone.Name] = zone.Tier
end
local player = Players.LocalPlayer
local Controller = {}
local v, rgb = Vector3.new, Color3.fromRGB
local sprayAt = v(-398, 2, -96)
local color = {
	[0] = rgb(255, 235, 153),
	[1] = rgb(222, 255, 140),
	[2] = rgb(255, 176, 112),
	[3] = rgb(219, 148, 255),
	[4] = rgb(226, 246, 255),
}
local function emitter(parent: Instance, name: string, size: Vector3, texture: string): ParticleEmitter
	local source = Instance.new("Part")
	source.Name = name
	source.Transparency = 1
	source.Size = size
	source.Anchored = true
	source.CanQuery = false
	source.CanCollide = false
	source.CanTouch = false
	source.CastShadow = false
	local mist = Instance.new("ParticleEmitter")
	mist.Name = name
	mist.Enabled = false
	mist.Texture = "rbxasset://textures/particles/" .. texture .. ".dds"
	mist.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, 0.44),
		NumberSequenceKeypoint.new(0.72, 0.6),
		NumberSequenceKeypoint.new(1, 1),
	})
	mist.Rotation = NumberRange.new(0, 360)
	mist.RotSpeed = NumberRange.new(-16, 16)
	mist.LightEmission = 0.34
	mist.Parent = source
	source.Parent = parent
	return mist
end
local function bed(parent: Instance, group: SoundGroup, name: string, file: string, speed: number): Sound
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = "rbxasset://sounds/" .. file
	s.Looped = true
	s.PlaybackSpeed = speed
	s.SoundGroup = group
	s.Volume = 0
	s.Parent = parent
	return s
end
local function volume(s: Sound, target: number)
	s.Volume += (target - s.Volume) * 0.28
	if target > 0 and not s.Playing then
		s:Play()
	elseif target == 0 and s.Volume < 0.001 and s.Playing then
		s:Stop()
	end
end

-- Animate the fast surface layer using a built-in texture. The long
-- highlights follow gravity over the same lip as the static water sheets.
local function current(source: BasePart, width: number, streams: { Beam }, narrow: boolean?)
	local axis = Vector3.xAxis
	local function knot(pos: Vector3, direction: Vector3)
		local a = Instance.new("Attachment")
		a.CFrame = CFrame.fromMatrix(pos, direction.Unit, axis)
		a.Parent = source
		return a
	end
	local span = if narrow then 3 else 6
	for i = -span, span do
		local x = width * i / (2 * span + 1)
		local skew = math.sin(i * 1.83 + width)
		local launch = if narrow then x + 0.53 * skew else x
		local near = knot(v(launch, 1, if narrow then -1.64 else -7.2), v(0, -0.1, 1))
		local reach = if math.abs(i) < 2 then 8.6 else 5.48
		local far = knot(
			v(x + 1.65 * skew, if narrow then -43 else -47, if narrow then reach + skew else 5.6 + skew),
			v(0, -1, 0.15)
		)
		local b = Instance.new("Beam")
		b.Name = if narrow then "Forest cascade" else "Torrent"
		b.Enabled = false
		b.Attachment0 = near
		b.Attachment1 = far
		b.CurveSize0 = (if narrow then reach * 0.64 else 10.4) + 1.28 * skew
		b.CurveSize1 = if narrow then 15 else 21
		b.Segments = 10
		b.Width0 = width / (2 * span) * (1.15 + 0.39 * skew)
		b.Width1 = b.Width0 * (1.35 + 0.2 * skew)
		b.Color = ColorSequence.new(rgb(209, 243, 246), rgb(238, 247, 247))
		b.Texture = "rbxasset://textures/particles/smoke_main.dds"
		b.TextureMode = Enum.TextureMode.Wrap
		b.TextureLength = (if narrow then 15 else 29) + 7 * skew
		b.TextureSpeed = 1.28 + 0.38 * math.cos(i)
		b.LightEmission = if narrow then 0.11 else 0.07
		b.LightInfluence = 0.46
		b.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.64),
			NumberSequenceKeypoint.new(0.21, 0.15),
			NumberSequenceKeypoint.new(0.82, 0.21),
			NumberSequenceKeypoint.new(1, 0.87),
		})
		b.Parent = source
		table.insert(streams, b)
	end
end

-- The two drops share a small client-side particle budget and the existing
-- reduced-motion toggle. No server loops or requests for external textures.
local function spillway(parent: Instance, centre: Vector3, width: number): { ParticleEmitter }
	local fall = emitter(parent, "Veil", v(width, 1, 3), "smoke_main")
	local origin = fall.Parent :: BasePart
	origin.Position = centre
	fall.EmissionDirection = Enum.NormalId.Bottom
	fall.Color = ColorSequence.new(rgb(192, 233, 249), rgb(239, 250, 255))
	fall.Size = NumberSequence.new(5, 12)
	fall.Speed = NumberRange.new(11, 14)
	fall.Acceleration = v(0, -29, 4.2)
	fall.Lifetime = NumberRange.new(1.33, 1.56)
	fall.SpreadAngle = Vector2.new(6, 5)
	fall.Rate = 21
	fall.LightEmission = 0.11
	local impact = emitter(parent, "Spindrift", v(width, 1, 6), "smoke_main")
	local bank = impact.Parent :: BasePart
	bank.Position = centre + v(0, -43, 6)
	impact.Color = ColorSequence.new(rgb(205, 240, 253), rgb(229, 246, 255))
	impact.Size = NumberSequence.new(8, 21)
	impact.Speed = NumberRange.new(5, 10)
	impact.Acceleration = v(2.5, -2, 4.5)
	impact.Lifetime = NumberRange.new(1.1, 2.1)
	impact.SpreadAngle = Vector2.new(35, 24)
	impact.Rate = 17
	impact.LightEmission = 0.17
	return { fall, impact }
end

-- This wheel has no gameplay collisions. Animate locally only near the river.
local function millDrive(world: Instance, effects: Instance)
	local splash = emitter(effects, "MillSpray", v(2.4, 0.32, 2.4), "smoke_main")
	splash.Rate = 9
	splash.Speed = NumberRange.new(2, 5)
	splash.Lifetime = NumberRange.new(0.42, 0.72)
	splash.SpreadAngle = Vector2.new(24, 22)
	splash.Size = NumberSequence.new(0.58, 2.1)
	splash.LightEmission = 0.1
	local connection: RBXScriptConnection? = nil
	local rotor: Model? = nil
	local rest = CFrame.identity
	local angle = 0
	return function(active: boolean)
		if connection then
			if active and rotor and rotor.Parent then
				return
			end
			connection:Disconnect()
			connection = nil
			splash.Enabled = false
			splash:Clear()
		end
		if not active then
			return
		end
		local biomes = world:FindFirstChild("Biomes")
		local first = biomes and biomes:FindFirstChild("Tier1")
		local valley = first and first:FindFirstChild("Mountain Valley")
		local mill = valley and valley:FindFirstChild("WatermillLandmark")
		local wheel = mill and mill:FindFirstChild("MillWheel")
		if not wheel or not wheel:IsA("Model") then
			return
		end
		if rotor ~= wheel then
			rotor = wheel
			rest = wheel:GetPivot()
			angle = 0
			local nozzle = splash.Parent :: BasePart
			nozzle.Position = rest.Position + v(2, -9, 0)
		end
		splash.Enabled = true
		local elapsed = 0
		connection = RunService.Heartbeat:Connect(function(dt)
			elapsed += math.min(dt, 0.1)
			if elapsed < 1 / 30 or not wheel.Parent or not world.Parent then
				return
			end
			angle = (angle + elapsed * 0.49) % (2 * math.pi)
			elapsed = 0
			wheel:PivotTo(rest * CFrame.Angles(0, 0, angle))
		end)
	end
end

-- A simplified middle distance for the entrance. Low graphics settings cull
-- the real ridgeline over a thousand studs away. These silhouettes are local,
-- never block rays or cast shadows, and recede before the player leaves town.
local function entranceVista(effects: Instance)
	local view = Instance.new("Model")
	view.Name = "Valley silhouettes"
	local cf, turn = CFrame.new, CFrame.Angles
	local iron, clay, copper = rgb(81, 78, 87), rgb(150, 90, 64), rgb(184, 103, 54)
	local slate, ice, snow = rgb(94, 117, 148), rgb(144, 178, 205), rgb(217, 232, 248)
	local pieces: { BasePart } = {}
	local function shape(body: BasePart, frame: CFrame, size: Vector3, tone: Color3, finish: Enum.Material)
		body.Anchored = true
		body.CanCollide = false
		body.CanTouch = false
		body.CanQuery = false
		body.CastShadow = false
		body.Size = size
		body.CFrame = frame
		body.Color = tone
		body.Material = finish
		body.Parent = view
		table.insert(pieces, body)
	end
	local function block(f: CFrame, w: number, h: number, d: number, tone: Color3)
		shape(Instance.new("Part"), f, v(w, h, d), tone, Enum.Material.Metal)
	end
	-- Each pair of slopes meets at the summit; offset spurs cut across the foot.
	local function ridge(
		x: number,
		z: number,
		y: number,
		left: number,
		right: number,
		bottom: number,
		tone: Color3,
		cap: Color3
	)
		local rise = y - bottom
		for _, s in { -1, 1 } do
			local span = if s < 0 then left else right
			local col = if s < 0 then tone:Lerp(ice, 0.22) else tone
			local top = if s < 0 then cap else cap:Lerp(slate, 0.28)
			local f = cf(x, y, z) * turn(0, -s * math.pi / 2, 0)
			shape(
				Instance.new("WedgePart"),
				f * cf(0, -rise / 2, -span / 2),
				v(12, rise, span),
				col,
				Enum.Material.Rock
			)
			local fraction = if s < 0 then 0.38 + 0.12 * math.sin(x) else 0.27 + 0.09 * math.cos(x)
			shape(
				Instance.new("WedgePart"),
				f * cf(0, -rise * fraction / 2, -span * fraction / 2),
				v(12.6, rise * fraction, span * fraction),
				top,
				Enum.Material.Slate
			)
		end
	end
	local moss = rgb(114, 144, 72)
	ridge(-231, -264, 138, 121, 96, 0, clay, moss)
	ridge(-146, -277, 130, 92, 78, 0, clay, moss)
	ridge(-188, -248, 115, 56, 47, 0, iron, moss)
	for i, stack in { { -249, 158, 10 }, { -224, 172, 8 }, { -208, 155, 6 }, { -161, 144, 7 }, { -137, 151, 9 } } do
		local x, top, d = stack[1], stack[2], stack[3]
		local foot = cf(x, 0, -253 + i)
		local y = if i < 4 then 131 else 124
		block(foot * cf(0, y - 18, 0), d + 12, 42, 18, clay)
		block(foot * cf(0, y + 3, 0), d + 15, 3, 20, iron)
		block(foot * cf(0, y - 5, 9.3), d + 4, 3, 1, rgb(238, 177, 71))
		local pipe = Instance.new("Part")
		pipe.Shape = Enum.PartType.Cylinder
		shape(
			pipe,
			foot * cf(0, (y + top) / 2, 0) * turn(0, 0, math.pi / 2),
			v(top - y, d, d),
			copper,
			Enum.Material.Brick
		)
		for _, h in { top - 7, top } do
			block(foot * cf(0, h, 0), d + 1.6, 1.9, d + 1.6, iron)
		end
	end
	local conveyor = cf(-186, 135, -243) * turn(0, 0, -0.13)
	for _, dy in { 0, 9 } do
		block(conveyor * cf(0, dy, 0), 58, 2, 4, copper)
	end
	for i = -3, 3 do
		block(conveyor * cf(8 * i, 4.5, 0) * turn(0, 0, if i % 2 == 0 then -0.75 else 0.75), 1.6, 12, 2, iron)
	end
	-- Fold the skyline toward the camera. The foot of one snow flute is the
	-- shoulder of the next, so there is no seam even from the side of the plaza.
	local function face(a: Vector3, b: Vector3, c: Vector3, tone: Color3, finish: Enum.Material)
		local ab, ac, bc = (a - b).Magnitude, (a - c).Magnitude, (b - c).Magnitude
		if ab >= ac and ab >= bc then
			a, c = c, a
		elseif ac >= bc then
			a, b = b, a
		end
		local axis = (c - b).Unit
		local foot = b + axis * (a - b):Dot(axis)
		local up = a - foot
		if up.Magnitude < 0.08 then
			return
		end
		for _, tip in { b, c } do
			local back = foot - tip
			if back.Magnitude > 0.08 then
				local frame = CFrame.fromMatrix((tip + a) / 2, up.Unit:Cross(back.Unit), up.Unit, back.Unit)
				shape(Instance.new("WedgePart"), frame, v(0.47, up.Magnitude, back.Magnitude + 0.24), tone, finish)
			end
		end
	end
	-- x, summit altitude, snow-line altitude, depth of the spur.
	local skyline = {
		{ 26, 74, 62, 18 },
		{ 51, 101, 81, 27 },
		{ 63, 130, 113, 24 },
		{ 71, 125, 92, 33 },
		{ 83, 147, 131, 26 },
		{ 86, 143, 119, 17 },
		{ 96, 154, 134, 31 },
		{ 102, 150, 103, 22 },
		{ 109, 166, 135, 29 },
		{ 112, 175, 160, 14 },
		{ 119, 177, 129, 25 },
		{ 123, 165, 146, 15 },
		{ 129, 163, 106, 33 },
		{ 135, 169, 148, 18 },
		{ 143, 152, 123, 31 },
		{ 151, 145, 137, 16 },
		{ 157, 151, 107, 30 },
		{ 168, 130, 119, 17 },
		{ 177, 132, 103, 28 },
		{ 189, 113, 94, 34 },
		{ 213, 74, 62, 18 },
	}
	local prev: { Vector3 } = {}
	for i, data in skyline do
		local x, y, line, depth = data[1], data[2], data[3], data[4]
		local wind = math.sin(1.47 * i)
		local row = {
			v(x, y, -273 + wind * 3),
			v(x + 2.4 * wind - 2, line, -272 + depth * 0.71),
			v(x + 3 * wind, 48, -253 + depth),
		}
		if i > 1 then
			local crest = snow:Lerp(rgb(255, 254, 249), 0.49 + wind * 0.39)
			local cool = ice:Lerp(snow, 0.43 + wind * 0.34)
			local shadow = slate:Lerp(ice, 0.4 + wind * 0.36)
			local dark = rgb(76, 100, 136)
			face(prev[1], row[1], prev[2], if i % 4 == 0 then cool else crest, Enum.Material.Snow)
			face(row[1], row[2], prev[2], if depth < 19 then shadow else cool, Enum.Material.Glacier)
			face(prev[2], row[2], prev[3], if depth > 30 then cool else shadow, Enum.Material.Rock)
			face(row[2], prev[3], row[3], dark:Lerp(shadow, 0.34), Enum.Material.Slate)
		end
		prev = row
	end
	-- Forested foothills wrap around the snowfields. Tiny tapered firs
	-- give a scale cue without replicating more trees from the server.
	local foothills = { { 27, 59 }, { 69, 97 }, { 98, 86 }, { 131, 96 }, { 161, 85 }, { 195, 106 }, { 220, 57 } }
	for i = 2, #foothills do
		local a, b = foothills[i - 1], foothills[i]
		local left, right = v(a[1], a[2], -216), v(b[1], b[2], -216)
		local baseA, baseB = v(a[1], 0, -204), v(b[1], 0, -204)
		local pine = rgb(52, 97, 98):Lerp(rgb(104, 146, 111), 0.48 + 0.31 * math.sin(i))
		face(left, right, baseA, pine, Enum.Material.Grass)
		face(baseA, baseB, right, pine:Lerp(slate, 0.3), Enum.Material.Rock)
		for j = 1, 4 do
			local t = (j - 0.46) / 4
			local height = 5.2 + 3.8 * math.sin(i * 7.8 + j * 2.37)
			local tree = cf(left:Lerp(right, t) + v(0, -2.7 + height / 2, 0))
			for _, side in { -1, 1 } do
				shape(
					Instance.new("WedgePart"),
					tree * cf(side * 0.92, 0, 0) * turn(0, -side * math.pi / 2, 0),
					v(1.1, height + 3, 1.86),
					pine:Lerp(slate, 0.22),
					Enum.Material.Grass
				)
			end
		end
	end
	-- A distant antenna and a slender halo echo the observatory at the trail's end.
	block(cf(116, 176, -271), 8, 5, 7, slate)
	for i = -1, 1 do
		local h = if i == 0 then 14 else 8
		block(cf(116 + i * 3.2, 178 + h / 2, -271), 0.88, h, 0.87, slate)
	end
	for i = 0, 11 do
		local f = cf(116, 183, -271) * turn(0, i * math.pi / 6, 0) * cf(0, 0, 9)
		shape(Instance.new("Part"), f, v(5, 0.59, 0.5), rgb(143, 226, 240), Enum.Material.Neon)
	end
	local purple = rgb(111, 84, 144)
	ridge(231, -246, 114, 84, 122, 0, purple, rgb(174, 122, 195))
	for i, x in { 192, 211, 240, 254, 270 } do
		local h = if i == 3 then 58 else 35 + 11 * math.cos(i * 3)
		local f = cf(x, 94, -249) * turn(0, 0, 0.27 * math.cos(i * 2))
		local hue = rgb(149, 92, 193)
		block(f * cf(0, h / 2, 0), 11, h, 11, hue)
		block(f * cf(-3.9, h / 2, 5.6), 2.6, h, 0.42, rgb(218, 159, 238))
		for _, s in { -1, 1 } do
			shape(
				Instance.new("WedgePart"),
				f * cf(s * 2.75, h + 5, 0) * turn(0, -s * math.pi / 2, 0),
				v(11, 10, 5.5),
				if s < 0 then rgb(227, 161, 255) else hue,
				Enum.Material.Slate
			)
		end
	end
	-- A fast camera zoom can cross the whole fade in one weather tick.
	-- Track it before rendering, but only while the entrance is in range.
	local previous = 1
	local connection: RBXScriptConnection? = nil
	local pos = Vector3.zero
	local function render()
		local camera = workspace.CurrentCamera
		local from = if camera then camera.CFrame.Position else pos
		local fade = math.clamp(
			math.max(((pos - v(0, 3, 39)).Magnitude - 44) / 42, (from.Y - 23) / 26, ((from - pos).Magnitude - 35) / 36),
			0,
			1
		)
		fade = math.round(fade * 24) / 24
		if fade == previous then
			return
		end
		previous = fade
		if fade >= 1 then
			view.Parent = nil
			return
		end
		for _, piece in pieces do
			piece.Transparency = fade
		end
		if view.Parent ~= effects then
			view.Parent = effects
		end
	end
	local function update(at: Vector3)
		pos = at
		if (pos - v(0, 3, 39)).Magnitude >= 86 then
			if connection then
				connection:Disconnect()
				connection = nil
				previous = 1
				view.Parent = nil
			end
		elseif not connection then
			render()
			connection = RunService.PreRender:Connect(render)
		end
	end
	return update, view
end

-- A handful of leaves drift through the entrance in local space. The
-- connection is only alive near the garden and respects reduced motion.
local function canopyDrift(effects: Instance)
	local leaves: { BasePart } = {}
	local clock = 0
	local connection: RBXScriptConnection? = nil
	local function step(dt: number)
		clock += math.min(0.1, dt)
		for i, b in leaves do
			local t = (clock / (5.4 + i * 0.3) + i * 0.618) % 1
			local phase = i * 1.77 + t * 8
			local s = if i % 2 == 0 then 1 else -1
			local x = s * (14 - 4 * t + 2.6 * math.sin(phase))
			local z = 48 - i * 3.7 - 6.2 * t + 1.4 * math.cos(phase)
			b.CFrame = CFrame.new(x, 14 - 13 * t + 0.39 * math.sin(phase * 1.6), z)
				* CFrame.Angles(phase * 1.63, i + t * 4, math.sin(phase * 1.9))
			b.Transparency = 1 - math.clamp(math.min(t, 1 - t) * 9, 0, 1)
		end
	end
	return function(active: boolean)
		if active == (connection ~= nil) then
			return
		end
		if not active then
			if connection then
				connection:Disconnect()
			end
			connection = nil
			for _, b in leaves do
				b:Destroy()
			end
			table.clear(leaves)
			return
		end
		for i = 1, 7 do
			local leaf = Instance.new("Part")
			leaf.Anchored = true
			leaf.Name = "Falling leaf"
			leaf.CanQuery = false
			leaf.CanCollide = false
			leaf.CanTouch = false
			leaf.CastShadow = false
			leaf.Color = if i % 3 == 0 then rgb(224, 175, 53) else rgb(147, 179, 62)
			leaf.Size = v(0.27, 0.06, 0.54)
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = leaf
			leaf.Parent = effects
			table.insert(leaves, leaf)
		end
		step(0)
		local elapsed = 0
		connection = RunService.Heartbeat:Connect(function(dt)
			elapsed += dt
			if elapsed >= 1 / 24 then
				step(elapsed)
				elapsed = 0
			end
		end)
	end
end

-- A survey dirigible drifts over the eastern ridge. Its full silhouette
-- is local scenery, with no physics or streamed server assemblies.
local function airship(effects: Instance)
	local ship = Instance.new("Model")
	ship.Name = "Meridian"
	local cream, orange, navy = rgb(255, 230, 179), rgb(235, 90, 35), rgb(31, 53, 76)
	local mint = rgb(102, 253, 232)
	local cf, angles = CFrame.new, CFrame.Angles
	local function piece(at: CFrame, size: Vector3, tone: Color3, kind: Enum.PartType?)
		local b = Instance.new("Part")
		b.Name = "Hull"
		b.Anchored = true
		b.CanCollide = false
		b.CanTouch = false
		b.CanQuery = false
		b.CastShadow = false
		b.Size = size
		b.CFrame = at
		b.Color = tone
		b.Shape = kind or Enum.PartType.Block
		b.Material = if tone == mint then Enum.Material.Neon else Enum.Material.SmoothPlastic
		b.Parent = ship
		return b
	end
	local function ellipsoid(
		x: number,
		y: number,
		z: number,
		length: number,
		height: number,
		width: number,
		tint: Color3
	)
		local shell = piece(cf(x, y, z), v(length, height, width), tint)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = shell
	end
	ellipsoid(0, 0, 0, 103, 34, 32, cream)
	ellipsoid(-31, 0, 0, 47, 27.7, 26, orange)
	ellipsoid(36, 0, 0, 34, 24, 22.4, orange)
	-- Rib diameters follow the changing radius of the envelope.
	for _, x in { -34, -26, 24, 32 } do
		local d = 34.55 * math.sqrt(1 - (x / 51.5) ^ 2)
		piece(cf(x, 0, 0), v(1.3, d, d), navy, Enum.PartType.Cylinder)
	end
	piece(cf(0, -14, 0), v(63, 3.8, 9), navy)
	piece(cf(1, -23, 0), v(29, 6, 9), cream)
	piece(cf(1, -25.9, 0), v(31, 1.3, 10), navy)
	piece(cf(1, -19.8, 0), v(32, 1, 10.5), orange)
	piece(cf(15.7, -22, 0), v(0.5, 3.6, 8), mint)
	for _, s in { -1, 1 } do
		for i = -2, 2 do
			piece(cf(1 + 5.25 * i, -22.3, 4.58 * s), v(4.3, 2.8, 0.28), navy)
			piece(cf(1 + 5.25 * i, -22.3, 4.77 * s), v(3.6, 2.05, 0.1), mint)
		end
		for _, j in { -1, 1 } do
			local a, b = v(22 * j, -12, 8 * s), v(11 * j, -20, 4 * s)
			piece(CFrame.lookAt((a + b) / 2, b), v(0.58, 0.58, (a - b).Magnitude), navy)
		end
		piece(cf(-17, -14, s * 9) * angles(0, 0, 0.12), v(8, 3, 14), navy)
		piece(cf(-17, -14, s * 14), v(13, 6, 6), orange, Enum.PartType.Cylinder)
		piece(cf(-23.6, -14, s * 14), v(1.2, 5.2, 5.2), navy, Enum.PartType.Cylinder)
		piece(cf(-24.4, -14, s * 14), v(0.45, 3.2, 3.2), mint, Enum.PartType.Cylinder)
		for i = -1, 1 do
			piece(cf(i * 3.1, 0, s * 16.1) * angles(0, 0, -0.33), v(1.6, 7 - i, 0.33), navy)
		end
	end
	for i = 0, 3 do
		local fin = angles(i * math.pi / 2, 0, 0) * cf(-44, 13, 0) * angles(0, 0, 0.36)
		piece(fin, v(12, 18, 1.35), orange)
		piece(fin * cf(0, 7, 0), v(12.1, 1.55, 1.5), cream)
	end
	ship.WorldPivot = CFrame.identity
	local function pose(t: number)
		ship:PivotTo(
			cf(-117 + 16 * math.sin(t * 0.035), 78 + 2.6 * math.sin(t * 0.22), -151 + 10 * math.cos(t * 0.035))
				* angles(0, 0.48 + 0.12 * math.sin(t * 0.035), 0.025 * math.cos(t * 0.18))
		)
	end
	pose(0)
	ship.Parent = effects
	local moving = false
	return function(on: boolean)
		if on then
			pose(workspace:GetServerTimeNow())
		elseif moving then
			pose(0)
		end
		moving = on
	end
end

local function run(world: Instance, group: SoundGroup)
	local effects = Instance.new("Folder")
	effects.Name = "LocalWeather"
	effects.Parent = workspace
	local updateShip = airship(effects)
	local updateMill = millDrive(world, effects)
	local updateLeaves = canopyDrift(effects)
	local updateVista, vista = entranceVista(effects)
	local bloom = Instance.new("BloomEffect")
	bloom.Name = "MH_Lens"
	bloom.Intensity = 0.17
	bloom.Size = 19
	bloom.Threshold = 1.28
	bloom.Parent = Lighting
	local rays = Instance.new("SunRaysEffect")
	rays.Name = "MH_HighSun"
	rays.Intensity = 0.048
	rays.Spread = 0.82
	rays.Parent = Lighting
	local flurry = emitter(effects, "Drift", v(47, 1, 47), "sparkles_main")
	local source = flurry.Parent :: BasePart
	flurry.Lifetime = NumberRange.new(2.5, 4.2)
	flurry.SpreadAngle = Vector2.new(14, 14)
	local spray = emitter(effects, "Spray", v(4, 1, 21), "smoke_main")
	local pool = spray.Parent :: BasePart
	pool.Position = sprayAt
	local curtain = pool:Clone()
	curtain.Name = "Forest lip"
	curtain:ClearAllChildren()
	curtain.CFrame = CFrame.new(-402, 43, -96) * CFrame.Angles(0, math.pi / 2, 0)
	curtain.Parent = effects
	local western: { Beam } = {}
	current(curtain, 20, western, true)
	spray.Color = ColorSequence.new(rgb(189, 231, 247))
	spray.Size = NumberSequence.new(2.1, 8.7)
	spray.Lifetime = NumberRange.new(0.78, 1.63)
	spray.Speed = NumberRange.new(2, 7)
	spray.SpreadAngle = Vector2.new(37, 25)
	spray.LightEmission = 0.09
	spray.Rate = 18
	spray.Acceleration = v(2.2, 0, 0)
	local plumes = { spillway(effects, v(67, 95, -752), 71), spillway(effects, v(67, 45, -718), 94) }
	local streams: { Beam } = {}
	for _, pair in plumes do
		local lip = pair[1].Parent :: BasePart
		current(lip, lip.Size.X, streams)
	end
	local wind = bed(effects, group, "Wind", "action_falling.ogg", 0.76)
	local water = bed(effects, group, "Cascade", "action_swim.mp3", 0.69)
	local last = -1
	while world.Parent do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local reduced = player:GetAttribute("ReducedMotion") == true
		local zone = tostring(player:GetAttribute("Zone"))
		local tier = tonumber(zone:match("^Tier(%d)")) or crossings[zone] or 0
		local surface = root and root:IsA("BasePart") and root.Position.Y > -2 and (tier > 0 or zone == "Hub")
		local pos = if surface and root and root:IsA("BasePart") then root.Position else v(0, -1000, 0)
		updateMill(not reduced and (pos - v(138, 7, -385)).Magnitude < 180)
		updateShip(not reduced and (pos - v(-117, 78, -151)).Magnitude < 700)
		updateLeaves(not reduced and zone == "Hub" and (pos - v(0, 3, 36)).Magnitude < 49)
		updateVista(if zone == "Hub" then pos else v(0, -1000, 0))
		local falls = math.clamp(1 - (pos - sprayAt).Magnitude / 86, 0, 1)
		local outside = surface and (tier > 0 or (math.abs(pos.X) < 27 and pos.Z > 0))
		-- Let the cold front arrive before the last gate, without changing access tiers.
		local snow = tier == 4 or (zone == "SummitTrail" and pos.Z < -775)
		local weather = if snow then 4 else tier
		if weather ~= last then
			flurry.Color = ColorSequence.new(color[weather] or color[0])
			flurry.Rate = if snow then 32 elseif tier > 0 then 8 else 4
			flurry.Speed = if snow then NumberRange.new(4.5, 6.4) else NumberRange.new(0.5, 1.3)
			flurry.EmissionDirection = if snow then Enum.NormalId.Bottom else Enum.NormalId.Top
			flurry.Acceleration = v(1.2, 0, 0.7)
			flurry.Size = NumberSequence.new(if snow then 0.46 else 0.21)
			last = weather
		end
		-- Particles stay in world space so they do not follow the camera when turning.
		source.Position = pos + v(0, if snow then 13 else 0, 0)
		flurry.Enabled = outside == true and not reduced
		spray.Enabled = falls > 0 and not reduced
		local close = not reduced and (pos - sprayAt).Magnitude < 218
		if western[1].Enabled ~= close then
			for _, b in western do
				b.Enabled = close
			end
		end
		if reduced then
			flurry:Clear()
			spray:Clear()
		end
		rays.Enabled = surface == true and not reduced
		volume(wind, if surface and tier > 0 then (if snow then 0.13 else 0.039) else 0)
		local cascadeDistance = (pos - v(67, 51, -730)).Magnitude
		local showFalls = not reduced and cascadeDistance < 375
		local moving = not reduced and cascadeDistance < 540
		if streams[1].Enabled ~= moving then
			for _, b in streams do
				b.Enabled = moving
			end
		end
		for _, pair in plumes do
			for _, mist in pair do
				if mist.Enabled ~= showFalls then
					mist.Enabled = showFalls
					if not showFalls then
						mist:Clear()
					end
				end
			end
		end
		local riverSound = math.clamp(1 - cascadeDistance / 166, 0, 1)
		local banks = math.clamp(1 - math.abs(pos.Z + 382) / 42, 0, 1) * math.clamp((364 - math.abs(pos.X)) / 48, 0, 1)
		volume(water, math.max(falls, riverSound, if surface and tier == 1 then banks * 0.42 else 0) * 0.16)
		task.wait(0.24)
	end
	updateLeaves(false)
	updateMill(false)
	updateVista(v(0, -1000, 0))
	vista:Destroy()
	effects:Destroy()
	rays:Destroy()
	bloom:Destroy()
end
function Controller.Start()
	task.spawn(function()
		local world = workspace:WaitForChild("World", 30)
		local group = SoundService:WaitForChild("Effects", 10)
		if world and world:GetAttribute("MH_Generated") == true and group and group:IsA("SoundGroup") then
			run(world, group)
		end
	end)
end
return Controller
