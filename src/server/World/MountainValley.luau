--!strict
-- Playable links and landmarks for the ascending valley. Static scenery has no raycast surface.
local WorldConfig = require(game:GetService("ReplicatedStorage").Shared.Config.WorldConfig)
local K = require(script.Parent.CampusParts)
local Flora = require(script.Parent.CampusFlora)
local Mill = require(script.Parent.Watermill)
local Valley = {}
local v, cf, rot, rgb = Vector3.new, CFrame.new, CFrame.Angles, Color3.fromRGB
local metal, neon, rock = Enum.Material.Metal, Enum.Material.Neon, Enum.Material.Rock
local rust, iron, stone = rgb(162, 76, 41), rgb(57, 53, 60), rgb(92, 105, 117)
local amber, aqua, snow = rgb(255, 172, 54), rgb(46, 234, 244), rgb(218, 234, 246)
local part = K.part

local function lantern(p: Instance, f: CFrame, col: Color3)
	part(p, "Foot", f * cf(0, 0.6, 0), v(1.3, 1.3, 1.3), iron, metal)
	part(p, "Post", f * cf(0, 3.8, 0), v(0.52, 6, 0.52), iron, metal)
	part(p, "Lantern", f * cf(0, 7, 0), v(1.1, 2.4, 1.1), col, neon)
	part(p, "Cap", f * cf(0, 8.35, 0), v(1.6, 0.4, 1.6), iron, metal)
end

-- A continuous deck carries both feet and pathfinding across the entire span.
function Valley.bridge(parent: Instance, a: Vector3, b: Vector3)
	local p = K.group(parent, "Foundry Viaduct")
	local f = CFrame.lookAt((a + b) / 2, b)
	local length = (b - a).Magnitude
	local span = length / 8
	part(p, "Ballast", f * cf(0, -1.6, 0), v(30, 3.2, length + 4), rgb(106, 81, 68), Enum.Material.Cobblestone, true)
	for i = -69, 69 do
		part(p, "Tie", f * cf(0, 0.05, i * length / 140), v(12, 0.27, 1.7), rgb(91, 59, 48), Enum.Material.Wood)
	end
	for _, s in { -1, 1 } do
		-- Keep the safety collision outside the parapet. An overlapping full-length
		-- wall can split the navigation mesh at the centre of the inclined bridge.
		for section = 0, 7 do
			local guard = part(
				p,
				"Bridge safety",
				f * cf(16 * s, 5.5, (section - 3.5) * span),
				v(1, 11, span + 0.1),
				iron,
				metal,
				true
			)
			guard.Transparency = 1
			guard.CastShadow = false
		end
		part(p, "Rail", f * cf(4 * s, 0.22, 0), v(0.56, 0.42, length + 3), iron, metal)
		part(p, "Plate girder", f * cf(14 * s, -2, 0), v(2.4, 5, length + 2), rust, metal)
		part(p, "Flange", f * cf(14 * s, -4.5, 0), v(3, 0.55, length + 2), iron, metal)
		part(p, "Parapet", f * cf(14 * s, 2.4, 0), v(1.15, 1, length + 1), iron, metal, true)
		for section = 0, 15 do
			local hue = amber:Lerp(rgb(222, 143, 249), math.clamp((section - 5) / 8, 0, 1))
			local segment = f * cf(14 * s, 2.93, length / 2 - length * (section + 0.5) / 16)
			part(p, "Reflector", segment, v(0.69, 0.12, length / 16 - 0.8), hue, neon)
		end
		for i = -40, 40 do
			part(p, "Baluster", f * cf(14 * s, 1.3, i * length / 80), v(0.68, 2.6, 0.68), rust, metal)
		end
	end
	for i = 0, 8 do
		local base = a:Lerp(b, i / 8)
		part(p, "Masonry", cf(base.X, base.Y / 2 - 5, base.Z), v(13, base.Y + 4, 35), stone, Enum.Material.Slate, true)
		part(p, "Abutment", cf(base - v(0, 7, 0)), v(20, 6, 37), iron, metal)
		-- Stepped cutwaters and weathered copper shoes on the original piers.
		if i > 0 and i < 8 then
			local foot = cf(base.X, 0, base.Z)
			part(p, "Foundation", foot * cf(0, 3, 0), v(20, 12, 39), rgb(76, 80, 87), Enum.Material.Rock)
			part(p, "Bearing", foot * cf(0, 10, 0), v(17, 2, 37), rgb(132, 101, 83), Enum.Material.Brick)
			part(p, "Coping", cf(base - v(0, 10.3, 0)), v(21, 1.4, 39), rgb(164, 125, 94), Enum.Material.Slate)
			for _, side in { -1, 1 } do
				local face = cf(base - v(0, 10, 0)) * cf(0, 0, 17.4 * side)
				local h = base.Y - 21
				part(p, "Masonry inset", face * cf(0, -h / 2, 0), v(7, h, 0.82), rgb(97, 76, 68), Enum.Material.Brick)
				part(p, "Tie plate", face * cf(0, -4, 0.56 * side), v(3, 5, 0.48), rust, metal)
			end
		end
		for _, s in { -1, 1 } do
			lantern(p, cf(base + v(0, 0, s * 13.8)), amber:Lerp(rgb(227, 164, 255), math.clamp((i - 3) / 4, 0, 1)))
			if i < 8 then
				local o = f * cf(s * 13, 0, length / 2 - (i + 0.5) * span)
				local function point(j: number): Vector3
					local t = (j / 12 - 0.5) * math.pi
					return (o * cf(0, -33 + 25 * math.cos(t), span * 0.46 * math.sin(t))).Position
				end
				for j = 1, 12 do
					K.rod(p, point(j - 1), point(j), 4.6, rust, metal)
					if j % 2 == 1 then
						local q = point(j)
						local high = o * v(0, -4, o:PointToObjectSpace(q).Z)
						K.rod(p, q, high, 1.8, iron, metal)
						-- The alternating diagonals transfer each arch to its top chord.
						local nextJoint = point(if j < 6 then j + 1 else j - 1)
						K.rod(p, high, nextJoint, 1.24, rgb(197, 103, 54), metal)
					end
				end
			end
		end
	end
end

-- The industrial spur and quartz arch mark opposite ends of the crossing.
-- All silhouettes sit beyond the walkable railway and in front of the summit.
local function spurs(p: Instance)
	local ochre = rgb(162, 91, 53)
	local violet = rgb(107, 73, 145)
	local rng = Random.new(8839)
	for _, s in { -1, 1 } do
		local tint = if s < 0 then ochre else violet
		for i = 0, 9 do
			local x = (224 + 19 * i) * s
			local h = 54 + i * 5 + 17 * math.sin(1.63 * i)
			local f = cf(x, 0, -782 + 13 * math.cos(1.33 * i))
			local angle = rot(-0.09, rng:NextNumber(-0.5, 0.5), -0.09 * s)
			part(
				p,
				"Column",
				f * cf(0, h / 2 - 5, 0) * angle,
				v(39, h + 10, 46),
				tint:Lerp(stone, 0.63),
				Enum.Material.Slate
			)
			part(p, "Mineral seam", f * cf(0, h - 4, 0) * angle, v(39, 6, 47), tint, rock)
			if i < 4 then
				Flora.fir(p, f * cf(3, h - 6, 9), 28 + i * 3)
			end
		end
		local o = cf(s * 336, 0, -797)
		part(p, "Upper shelf", o * cf(0, 49, 0), v(129, 103, 63), tint:Lerp(stone, 0.46), rock)
		part(p, "Cap", o * cf(0, 100, 0), v(132, 5, 64), tint, Enum.Material.Slate)
	end
	Flora.refinery(p, cf(-390, 101, -795))
	-- Trussed jib, suspended ore bin and amber work lights.
	local mast = cf(-280, 102, -776)
	for _, dx in { -5, 5 } do
		part(p, "Mast", mast * cf(dx, 31, 0), v(2.4, 64, 5), iron, metal)
		part(p, "Jib", mast * cf(19, 66 + dx, 0), v(92, 2.4, 6), rust, metal)
	end
	for i = 0, 5 do
		local a = if i % 2 == 0 then 5 else -5
		K.rod(p, mast * v(a, 10 * i, 0), mast * v(-a, 10 * i + 10, 0), 2.3, rust, metal)
	end
	for i = 0, 8 do
		local a = if i % 2 == 0 then 5 else -5
		K.rod(p, mast * v(-26 + 10 * i, 66 + a, 2), mast * v(-16 + 10 * i, 66 - a, 2), 2, iron, metal)
	end
	part(p, "Motor", mast * cf(-16, 66, 0), v(18, 13, 12), ochre, metal)
	part(p, "Worklight", mast * cf(63, 66, 0), v(3, 3, 7), amber, neon)
	for _, dx in { -4, 4 } do
		K.rod(p, mast * v(55 + dx, 61, 0), mast * v(55 + dx, 34, 0), 0.8, iron, metal)
	end
	part(p, "Ore bucket", mast * cf(55, 30, 0), v(13, 10, 12), iron, metal)
	part(p, "Stripe", mast * cf(55, 32, 0), v(13.3, 1.3, 12.3), amber, metal)
	-- A fractured arch on the eastern gorge shelf.
	local geode = cf(336, 101, -780)
	for i = 0, 12 do
		local angle = (i - 6) * math.pi / 12
		local f = geode * cf(57 * math.sin(angle), 56 * math.cos(angle), 0) * rot(0, 0, -angle)
		part(p, "Basalt arch", f, v(23, 18 + 6 * math.cos(i * 2.7), 25), violet:Lerp(stone, 0.43), rock)
		if i % 2 == 0 then
			part(p, "Vein", f * cf(2, 0, 12.7), v(1.5, 17, 1), rgb(199, 109, 245), neon)
		end
	end
	for _, s in { -1, 1 } do
		for i = 0, 3 do
			local f = geode * cf(s * (41 + 6 * i), 0, 13) * rot(0, 0, -s * (0.1 + 0.12 * i))
			local h = if i == 1 then 93 else 36 + 8 * math.cos(i)
			local col = if i == 1 then rgb(183, 109, 243) else rgb(135, 64, 196)
			part(p, "Quartz", f * cf(0, h / 2, 0), v(10, h, 10), col, Enum.Material.Glass)
			part(p, "Luminous vein", f * cf(1, h / 2, 5.1), v(1.3, h, 0.4), rgb(229, 143, 255), neon)
			for _, side in { -1, 1 } do
				K.wedge(
					p,
					f * cf(2.5 * side, h + 6, 0) * rot(0, side * math.pi / 2, 0),
					v(10, 12, 5),
					col:Lerp(snow, 0.34),
					Enum.Material.Glass
				)
			end
		end
	end
end

-- The approach shelf extends east of the two upper terraces. Seal the
-- cutout with a physical glacier so players cannot fall into an unzoned area.
local function glacier(p: Instance, nativeTerrain: boolean)
	local summit = WorldConfig.Tiers[4]
	local entry = summit.Regions.A[1]
	local middle = summit.Regions.B[1]
	local left, right = middle.Max[1], entry.Max[1]
	local back, front = summit.Bounds.Min[3], entry.Min[3]
	local w, d = right - left, front - back
	if w <= 0 or d <= 0 then
		return
	end
	local top = summit.Surface.C + 20
	local center = cf((left + right) / 2, top, (back + front) / 2)
	local ice = rgb(95, 154, 193)
	local cliff = rgb(85, 108, 140)
	part(p, "Glacier bed", center * cf(0, -top / 2, 0), v(w, top, d), cliff, Enum.Material.Slate, true)
	part(p, "Ice shelf", center * cf(0, -5, 0), v(w + 0.15, 10, d + 0.15), ice, Enum.Material.Glacier)
	part(p, "Snow cover", center * cf(0, 1.5, 0), v(w + 0.5, 3, d + 0.5), snow, Enum.Material.Snow)
	for i = 0, 5 do
		local h = 44 + 36 * math.cos(i * 1.12) ^ 2
		local f = cf(left + (i + 0.5) * w / 6, top, front - 32 - 8 * math.sin(1.7 * i))
		local angle = rot(-0.2, 0.2 * i, 0.08 * math.sin(i))
		part(
			p,
			"Blue ice",
			f * cf(0, -26, 20) * rot(0.06, 0.13, 0),
			v(w / 6 + 4, 58, 27),
			if i % 2 == 0 then ice else rgb(117, 178, 213),
			Enum.Material.Glacier
		)
		part(p, "Ice tooth", f * cf(4, -11, 34), v(3, 29 + i * 2, 3), rgb(154, 212, 237), Enum.Material.Ice)
		part(p, "Spire", f * cf(0, h * 0.42, 0) * angle, v(31, h, 38), cliff, rock)
		part(p, "Crest", f * cf(0, h * 0.92, 0) * angle, v(33, 8, 39), snow, Enum.Material.Snow)
	end
	for i = 0, 7 do
		local f = cf(left + 22, top, (back + 58) + i * 25)
		local h = 28 + 13 * math.sin(1.74 * i)
		part(p, "Serac", f * cf(0, h / 2 - 3, 0) * rot(0.12, 0.1 * i, -0.23), v(31, h, 31), ice, Enum.Material.Glacier)
		Flora.fir(p, f * cf(-19, 1, 1), h + 9)
	end
	if nativeTerrain then
		return
	end
	for i = 0, 3 do
		local f = cf(left + 55 + i * 20, top, back + 57 + i * 39)
		Flora.peak(p, f, 96, 124 + 45 * math.sin(1.71 * i), 51, rgb(97, 130, 165), 0.44)
	end
end

local function snowline(p: Instance, nativeTerrain: boolean)
	-- Break up the top of the cliff with shelves of snow and clustered spruce.
	for i = -10, 10 do
		local x = i * 27
		local h = if math.abs(x - 66) < 62 then 96 else 91 + 16 * math.cos(i * 1.1)
		local f = cf(x, h - 9, -822 + 8 * math.sin(i * 1.33)) * rot(0.06, 0.2 * math.cos(i), 0.09 * math.sin(i))
		part(p, "Granite shoulder", f * cf(0, -18, 0), v(38, 51, 43), rgb(99, 123, 150), rock)
		part(p, "Snowdrift", f * cf(0, 7, 0), v(39, 6, 45), snow, Enum.Material.Snow)
		if math.abs(x - 66) > 68 then
			local hTree = 19 + 9 * math.sin(i * 1.9)
			Flora.fir(p, f * cf(0, 9, 10), hTree)
			if i % 2 == 0 then
				Flora.fir(p, f * cf(-10, 9, 2), hTree + 13)
			end
		end
	end
	if nativeTerrain then
		return
	end
	-- Underlying rock joins the observatory to the mountain instead of the flat mesa.
	for i = -4, 4 do
		local h = 218 - 28 * math.abs(i) + 13 * math.cos(i * 1.5)
		local f = cf(24 * i, 118, -1306) * rot(0, 0.16 * math.sin(i), 0.085 * i)
		part(p, "Summit face", f * cf(0, h * 0.5, 0), v(63, h, 66), rgb(105, 134, 170), Enum.Material.Slate)
		part(p, "Cornice", f * cf(0, h, 0), v(66, 13, 69), snow, Enum.Material.Snow)
	end
end

local function escarpment(p: Instance)
	-- Two spillways, separated by a projecting granite shelf.
	for j = -12, 12 do
		local h = 88 + 9 * math.sin(j * 1.6)
		local x = j * 33
		local f = cf(x, 0, -825 + 10 * math.cos(j))
		part(
			p,
			"Glacial wall",
			f * cf(0, h / 2 - 4, 0) * rot(-0.15, 0.16 * math.cos(j), 0.07),
			v(42, h, 67),
			stone,
			rock
		)
		if math.abs(x - 66) > 72 then
			local h2 = 49 + 21 * math.sin(1.56 * j)
			local q = cf(x, h2 / 2 - 5, -776 + 12 * math.sin(j))
			part(
				p,
				"Shelf",
				q * rot(0.09, 0.24 * math.sin(1.37 * j), 0.19 * math.cos(j)),
				v(53, h2, 62),
				rgb(73, 98, 109),
				rock
			)
			Flora.fir(p, q * cf(-4, h2 / 2 - 4, 1), 22 + 6 * math.cos(j))
		end
	end
	-- The pool lip is broken up by rock teeth, with deep turquoise water
	-- between them. The dark core stays visible when local effects are off.
	local rng = Random.new(91834)
	local function froth(pos: Vector3, w: number, d: number, angle: number, opacity: number)
		local foam =
			part(p, "Whitewater", cf(pos) * rot(0, angle, 0), v(w, 0.62, d), rgb(205, 230, 232), Enum.Material.Ice)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = foam
		foam.CastShadow = false
		foam.Transparency = 1 - opacity
	end
	for layer = 1, 2 do
		local base = if layer == 1 then 48 else -2
		local z = if layer == 1 then -761 else -727
		local width = if layer == 1 then 9 else 13
		local waterline = if layer == 1 then 46 else 0
		local turquoise = rgb(47, 131, 145)
		part(p, "Cascade ledge", cf(67, base + 19, z - 26), v(width * 10, 54, 49), stone, rock)
		part(p, "Pool", cf(67, base + 47, z - 21.8), v(width * 9.8, 2, 44), turquoise, Enum.Material.Ice)
		for j = -4, 4 do
			local x = 67 + width * j
			local bias = math.cos(1.72 * j + layer) * 1.6
			local reach = 9.6 + 1.6 * math.sin(4.5 * j + layer)
			local points = {
				v(x, base + 47, z - 1.6),
				v(x, base + 44, z + 3.6 + bias),
				v(x, base + 31, z + reach * 0.69 + bias),
				v(x, base - 0.8, z + reach + bias),
			}
			local tint = rgb(71, 138, 161):Lerp(rgb(166, 198, 202), 0.38 + 0.29 * math.sin(j * 1.63 + layer))
			for k = 1, 3 do
				local start, finish = points[k], points[k + 1]
				local drop = start - finish
				local f = cf((start + finish) * 0.5) * rot(math.atan2(drop.Z, drop.Y), 0, 0)
				local sheet = part(
					p,
					"Falls",
					f,
					v(width + 0.4, drop.Magnitude + 1.3, 4),
					tint:Lerp(snow, if k == 1 then 0.54 else 0.11),
					Enum.Material.Ice
				)
				sheet.CastShadow = false
			end
			-- Narrow ribbons stay legible from the far bank on lower graphics settings.
			for k = 1, 2 do
				local y = rng:NextNumber(2.2, 15.8)
				local offset = width * (if k == 1 then -0.23 else 0.23)
				local start = points[2] + v(offset, 1.3, 2.4)
				local finish = points[4] + v(offset + rng:NextNumber(-1.2, 1.2), y, 2.4)
				local spray = part(
					p,
					"Rill",
					CFrame.lookAt((start + finish) / 2, finish, v(1, 0, 0)),
					v(0.65, rng:NextNumber(0.72, 2.2), (finish - start).Magnitude),
					rgb(193, 225, 230),
					Enum.Material.SmoothPlastic
				)
				spray.CastShadow = false
				spray.Transparency = rng:NextNumber(0.32, 0.58)
			end
			local impact = v(x, waterline + 0.4, z + reach + bias)
			froth(impact, width * 1.84, 8.5, 0.11 * math.sin(j), 0.78)
			for k = 1, 3 do
				local offset = v(rng:NextNumber(-5, 5), 0.03 * k, 3.8 * k)
				froth(
					impact + offset,
					rng:NextNumber(1.8, 4.2),
					rng:NextNumber(5, 11),
					rng:NextNumber(-0.49, 0.49),
					0.6 - 0.11 * k
				)
			end
			-- A staggered edge with wet seams and a moss or snow cap on the larger teeth.
			if j == -4 or j == 4 or j == layer or j == -2 then
				local h = if math.abs(j) == 4 then 16 else 5 + 3 * math.sin(j + layer)
				local bank = cf(x, base + 47, z - 1) * rot(0.18, j * 1.92, -0.16)
				part(p, "Rock lip", bank * cf(0, -h * 0.3, 0), v(width * 0.85, h, 13), rgb(79, 94, 105), rock)
				part(
					p,
					"Lip shelf",
					bank * cf(0, h * 0.18, 0),
					v(width * 0.9, 1.52, 13.2),
					if layer == 1 then snow else rgb(94, 138, 60),
					if layer == 1 then Enum.Material.Snow else Enum.Material.Grass
				)
				if layer == 2 then
					Flora.tuft(p, bank * cf(0, h * 0.18 + 0.68, 0), 2.8, j + 5, false)
				end
			end
		end
	end
	-- Small breakers lead away from the pool between the existing masonry piers.
	for i = 0, 15 do
		local x = 67 + math.sin(1.83 * i) * 36
		local pos = v(x, 0.25, -705 + 3.3 * i)
		froth(pos, 1.5 + rng:NextNumber(0, 2), rng:NextNumber(6, 14), 0.29 * math.cos(i), 0.29)
		if i % 3 == 0 then
			local f = cf(pos) * rot(0.26, i * 1.27, 0.36)
			part(p, "River tooth", f, v(6.6, 4.8, 8.4), rgb(72, 86, 92), Enum.Material.Rock)
			froth(pos + v(0, 0.19, -3.5), 9.2, 4.2, 0.23, 0.71)
		end
	end
	for _, s in { -1, 1 } do
		for j = 0, 4 do
			local h = if j < 2 then 45 + j * 10 else 78 + 9 * math.sin(3.47 * j)
			local f = cf(67 + s * (57 + 12 * j), h / 2 - 2, -733 - j * 7) * rot(0.06, j * 0.33, s * math.cos(j) * 0.17)
			part(p, "Cascade buttress", f, v(23, h, 26), rgb(74, 94, 105), rock)
			part(p, "Moss cap", f * cf(0, h / 2, 0), v(23, 3, 26), rgb(76, 117, 72), Enum.Material.Grass)
			if j % 2 == 0 then
				Flora.fir(p, f * cf(0, h / 2 - 1, 0), 21)
			end
		end
	end
	-- River edge and scattered spurs at the foot of the forest.
	for j = -17, 17 do
		local h = 14 + 9 * math.sin(j * 1.85)
		local f = cf(j * 24, h / 2 - 3, -643 + 6 * math.sin(j * 3.4))
		part(p, "Bank", f * rot(0.15, 0.27, 0.23), v(33, h + 11, 34), stone, rock)
		if j % 3 == 0 then
			Flora.fir(p, f * cf(0, h / 2, 0), 24)
		end
	end
end

local function coast(p: Instance)
	local function point(x: number, z: number, seed: number)
		local o = cf(x, -5, z) * rot(0.15, seed * 0.72, 0.25)
		local h = 9 + 4 * math.cos(seed * 2.7)
		part(p, "Breakwater", o, v(24, h, 21), if seed % 3 == 1 then rgb(119, 122, 126) else stone, rock)
		if seed % 3 == 0 then
			Flora.tuft(p, o * cf(0, h / 2, 0), 3.7, seed, true)
		end
	end
	for s = -1, 1, 2 do
		for i = 0, 16 do
			local z = 48 + i * 15
			if s == 1 or z < 160 or z > 268 then
				point(s * (154 + 6 * math.cos(i * 1.47)), z, i)
			end
			if i > 1 then
				point(s * (143 + i * 16), 51 + 9 * math.cos(i * 2.28), i)
			end
		end
		for i = 1, 9 do
			point(s * (14 + i * 15), 304 + 6 * math.sin(i * 1.45), i)
		end
	end
	for i = 0, 7 do
		point(-267, 170 + i * 13, i)
		point(-259 + i * 14, 266, i)
		point(-259 + i * 14, 164, i)
	end
	local wood = rgb(145, 95, 58)
	for i = 0, 27 do
		part(
			p,
			"Jetty",
			cf(0, 0.25, 297 + i * 2.3),
			v(if i >= 22 then 50 else 16, 0.6, 2.23),
			if i % 3 == 1 then rgb(171, 118, 74) else wood,
			Enum.Material.WoodPlanks,
			true
		)
	end
	for _, s in { -1, 1 } do
		for i = 0, 4 do
			local f = cf(s * 8, 0, 300 + i * 12)
			K.drum(p, f * cf(0, -3, 0), 1.85, 10, wood, Enum.Material.Wood)
			K.drum(p, f * cf(0, 1.5, 0), 2, 0.35, iron, metal)
			if i % 2 == 0 then
				lantern(p, f, amber)
			end
		end
		for _, z in { 348, 359 } do
			K.drum(p, cf(24 * s, -3, z), 2, 11, wood, Enum.Material.Wood)
		end
	end
end

local function pass(p: Instance)
	-- A ribbon of ice curves across the broader snow ramp. The centre stays open for navigation.
	local function trail(i: number): Vector3
		return v(490 + 30 * math.sin(math.pi * i / 8), 66.4 + 16 * i / 16, -700 - 150 * i / 16)
	end
	for j = 1, 16 do
		local a, b = trail(j - 1), trail(j)
		local f = CFrame.lookAt((a + b) / 2, b)
		part(
			p,
			"Glacier trail",
			f * cf(0, -0.5, 0),
			v(16, 0.65, (a - b).Magnitude + 9),
			rgb(155, 195, 210),
			Enum.Material.Glacier
		)
		if j % 3 == 0 then
			lantern(p, f * cf(9, 0, 0), aqua)
		end
	end
	for _, s in { -1, 1 } do
		for j = 1, 8 do
			local f = cf(490 + s * (57 + 5 * math.sin(j)), 67 + j * 2, -699 - j * 17)
			if j <= 3 then
				for d = -1, 1 do
					local h = 30 - 4 * j + 7 * math.cos(d * 2)
					local jolt = f * rot(0.1, 0.4 * j, d * 0.47)
					part(p, "Quartz", jolt * cf(0, h / 2, 0), v(4, h, 4), rgb(161, 86, 223), Enum.Material.Glass)
					part(p, "Prism", jolt * cf(0, h / 2, 0), v(1, h + 1, 1), rgb(229, 161, 255), neon)
				end
			else
				Flora.fir(p, f, 22 + 10 * math.cos(j))
			end
		end
	end
	local peak = cf(0, 347, -1292)
	K.drum(p, peak * cf(0, 29, 0), 76, 58, stone, metal)
	K.drum(p, peak * cf(0, 59, 0), 84, 6, iron, metal)
	K.drum(p, peak * cf(0, 64, 0), 75, 6, aqua, neon)
	part(p, "Observatory", peak * cf(0, 66, 0), v(74, 74, 74), snow, metal).Shape = Enum.PartType.Ball
	for i = 1, 12 do
		local f = peak * rot(0, i * math.pi / 6, 0)
		part(p, "Rib", f * cf(0, 44, 38), v(5, 54, 6), snow, metal)
	end
	K.drum(p, peak * cf(0, 108, 0), 3, 25, iron, metal)
	K.rim(p, peak * cf(0, 94, 0), 54, 2, 2, 36, aqua, neon)
end

local function approach(p: Instance)
	for _, s in { -1, 1 } do
		local a, b = v(-336, 17.8, -540 + s * 6), v(-420, 41.8, -540 + s * 6)
		K.rod(p, a + v(0, 0.6, 0), b + v(0, 0.6, 0), 0.66, iron, metal)
		for j = 0, 5 do
			lantern(p, cf(a:Lerp(b, j / 5) + v(0, 0, 7 * s)), amber)
		end
	end
	for i = 0, 21 do
		local f = cf(-336 - i * 4, 17.8 + i * 24 / 21, -540) * rot(0, 0, -math.atan(24 / 84))
		part(p, "Sleeper", f, v(1.65, 0.6, 16), rgb(116, 73, 53), Enum.Material.Wood)
	end
end

-- Build silhouettes from overlapping rock outcrops. Use a separate deterministic
-- stream so that adding foliage never re-rolls gameplay encounters.
function Valley.bluffs(parent: Instance, ball: (Vector3, number, Enum.Material) -> ())
	local p = K.group(parent, "Headlands")
	local rng = Random.new(2718)
	local function stoneCap(x: number, y: number, z: number, r: number, m: Enum.Material)
		ball(v(x, y, z), r, m)
		if r > 17 then
			local f = cf(x, y + r - 3, z)
			if m == Enum.Material.Rock then
				Flora.fir(p, f, rng:NextNumber(15, 35))
			elseif m == Enum.Material.Slate then
				for j = -1, 1 do
					local g = f * rot(0, rng:NextNumber(-0.2, 0.2), j * 0.42)
					local h = rng:NextNumber(14, 32)
					part(p, "Amethyst", g * cf(0, h / 2, 0), v(6, h, 5), rgb(147, 93, 207), Enum.Material.Glass)
					part(p, "Core", g * cf(0, h / 2, 0), v(2, h + 1, 1), rgb(209, 126, 255), neon)
				end
			end
		end
	end
	for _, s in { -1, 1 } do
		local m = if s < 0 then Enum.Material.Sandstone else Enum.Material.Slate
		for i = 0, 21 do
			local x = 460 + 21 * i
			local r = rng:NextNumber(29, 55)
			local h = if s < 0 then 13 else 35
			local z = 118 + 29 * math.sin(0.58 * i) + rng:NextNumber(-9, 9)
			-- The high shelf stays south of the canyon exits.
			stoneCap(s * x, h + 4, math.max(108 + r, z), r, m)
			ball(v(s * x, -4, z + 24), r * 0.9, Enum.Material.Rock)
			if i % 3 == 1 then
				stoneCap(s * x, 2, z + 42, 24, Enum.Material.Rock)
			end
		end
		for i = 0, 19 do
			local z = 42 - i * 34
			if (s > 0 or math.abs(z + 540) > 75) and (s > 0 or math.abs(z + 96) > 59) and math.abs(z + 382) > 29 then
				local w = rng:NextNumber(21, 37)
				local y = rng:NextNumber(17, 37)
				stoneCap(424 * s, y, z, w, Enum.Material.Rock)
				ball(v(427 * s, 3, z), w * 1.1, Enum.Material.Rock)
				local h = if s < 0 then 45 else 64
				stoneCap(
					435 * s,
					h + rng:NextNumber(-3, 19),
					z - 6,
					rng:NextNumber(17, 30),
					if i % 3 == 0 then m else Enum.Material.Rock
				)
			end
		end
		for i = 0, 17 do
			local x = (162 + 14 * i) * s
			local z = 54 + math.sin(0.55 * i) * 19
			local r = 13 + rng:NextNumber(0, 11)
			ball(v(x, -r * 0.68, z), r, Enum.Material.Rock)
			if i % 3 == 0 then
				Flora.fir(p, cf(x, r * 0.28 - 2, z), 22)
			end
		end
		for i = 1, 8 do
			local z = 65 + i * 27
			if s > 0 or z < 150 or z > 269 then
				local r = 16 + 9 * math.sin(i * 1.1) ^ 2
				ball(v(s * 153, -r * 0.8, z), r, Enum.Material.Rock)
			end
		end
		for i = 0, 7 do
			local x = (38 + i * 16) * s
			ball(v(x, -15, 299 + 6 * math.cos(i * 1.12)), 20 + 3 * math.sin(i), Enum.Material.Rock)
		end
	end
end

-- Wayfinding follows the existing ramps. Leave the paths and the gate volumes unobstructed.
local function waymarks(p: Instance)
	local wood = rgb(99, 64, 43)
	local function flag(x: number, y: number, z: number, shade: Color3)
		local o = cf(x, y, z)
		part(p, "Marker pole", o * cf(0, 5, 0), v(0.58, 12, 0.58), iron, metal)
		part(p, "Marker light", o * cf(0, 11.4, 0), v(1.05, 1, 1.05), shade, neon)
		part(p, "Cross arm", o * cf(2, 10, 0), v(5, 0.35, 0.4), iron, metal)
		part(p, "Pennant", o * cf(2.2, 7, 0), v(3.9, 5.8, 0.27), rgb(27, 65, 84), Enum.Material.Fabric)
		for _, s in { -1, 1 } do
			part(p, "Chevron", o * cf(2.2 + s * 0.72, 7, 0) * rot(0, 0, -0.73 * s), v(0.44, 2.4, 0.36), shade, neon)
		end
	end
	for _, x in { -330, 0, 360 } do
		for _, s in { -1, 1 } do
			local a, b = v(x + s * 10, 2, -401), v(x + s * 10, 18, -461)
			K.rod(p, a + v(0, 2.5, 0), b + v(0, 2.5, 0), 0.45, wood, Enum.Material.Wood)
			for i = 0, 4 do
				local pt = cf(a:Lerp(b, i / 4))
				part(p, "Post", pt * cf(0, 1.1, 0), v(0.82, 4.7, 0.82), wood, Enum.Material.Wood)
				part(p, "Cap", pt * cf(0, 3.55, 0), v(0.95, 0.42, 0.95), amber, metal)
			end
		end
	end
	-- The switchback to the summit starts by the eastern trailhead.
	for _, route in
		{
			{ 320, 80, -950 },
			{ 150, 100, -1100 },
			{ -320, 80, -950 },
			{ -120, 80, -950 },
			{ 120, 80, -950 },
			{
				-150,
				100,
				-1100,
			},
		}
	do
		local x, y, z = route[1], route[2], route[3]
		flag(x + 11, y + 2, z + 27, aqua)
		for _, s in { -1, 1 } do
			local a, b = v(x + s * 9, y + 2, z + 24), v(x + s * 9, y + 22, z - 24)
			for j = 0, 4 do
				local pt = a:Lerp(b, j / 4)
				part(p, "Snow stake", cf(pt), v(0.68, 6.6, 0.68), iron, metal)
				part(p, "Trail light", cf(pt + v(0, 3.6, 0)), v(0.86, 1.4, 0.86), aqua, neon)
			end
			K.rod(p, a + v(0, 2, 0), b + v(0, 2, 0), 0.29, amber, metal)
		end
	end
	-- Ore line gantries and suspended work lamps over the line.
	for _, f in
		{
			cf(-450, 42, -540) * rot(0, math.pi / 2, 0),
			cf(-544, 42, -467) * rot(0, -0.38, 0),
			cf(-621, 42, -642) * rot(0, 1.47, 0),
		}
	do
		for _, s in { -1, 1 } do
			local post = f * cf(s * 13, 0, 0)
			part(p, "Footing", post * cf(0, 1, 0), v(4, 4, 5), stone, Enum.Material.Concrete)
			part(p, "Girder", post * cf(0, 10, 0), v(1.8, 20, 2.6), rust, metal)
			for j = 1, 3 do
				part(p, "Safety band", post * cf(0, 2 + 1.6 * j, 0), v(2, 0.7, 2.8), amber, metal)
			end
			K.rod(p, post * v(0, 11, 0), post * v(-s * 7, 19, 0), 1.6, iron, metal)
		end
		part(p, "Crossbeam", f * cf(0, 19, 0), v(31, 2, 3), iron, metal)
		part(p, "Beacon", f * cf(0, 17.8, 0), v(9, 0.55, 1.4), amber, neon)
	end
	-- Crystal gardens on the safe shoulders approaching the first canyon.
	for j, q in
		{ v(456, 65, -672), v(511, 65, -659), v(548, 65, -626), v(502, 65, -594), v(557, 65, -579), v(536, 65, -547) }
	do
		local o = cf(q) * rot(0, j * 1.1, 0)
		for k = -1, 1 do
			local h = if k == 0 then 14 + 6 * math.sin(1.73 * j) else 7
			local f = o * cf(-k * 2, 0, 0) * rot(0, 0, 0.39 * k)
			local col = if k == 0 then rgb(127, 75, 203) else rgb(185, 98, 221)
			part(p, "Amethyst", f * cf(0, h / 2, 0), v(2.6, h, 2.6), col, Enum.Material.Glass)
			part(p, "Edge", f * cf(1.3, h / 2, 1.3), v(0.22, h, 0.22), rgb(235, 143, 255), neon)
			for _, s in { -1, 1 } do
				K.wedge(
					p,
					f * cf(s * 0.65, h + 1.5, 0) * rot(0, s * math.pi / 2, 0),
					v(2.6, 3, 1.3),
					col:Lerp(snow, 0.4),
					Enum.Material.Glass
				)
			end
		end
	end
end

local function trails(p: Instance)
	local function ribbon(points: { Vector3 }, width: number, col: Color3, rails: boolean)
		for i = 2, #points do
			local a, b = points[i - 1], points[i]
			a += v(0, 1.98, 0)
			b += v(0, 1.98, 0)
			local line = CFrame.lookAt((a + b) * 0.5, b)
			local length = (b - a).Magnitude
			part(p, "Track", line * cf(0, -0.42, 0), v(width, 1, length + 1), col, Enum.Material.Ground)
			K.drum(p, cf(b - v(0, 0.46, 0)), width, 1, col, Enum.Material.Ground)
			if rails then
				for _, side in { -4, 4 } do
					part(p, "Rail", line * cf(side, 0.38, 0), v(0.6, 0.48, length + 1.6), iron, metal)
				end
				for j = 1, math.floor(length / 5) do
					part(
						p,
						"Sleeper",
						line * cf(0, 0.18, length / 2 - j * 5),
						v(12, 0.35, 1.5),
						rgb(96, 65, 56),
						Enum.Material.Wood
					)
				end
			end
		end
	end
	local earth = rgb(164, 132, 88)
	-- Lay small patches at the bends to frame the path without blocking combat.
	for i = 0, 17 do
		local s = if i % 2 == 0 then 1 else -1
		local x = -51 - 14 * i
		local z = -494 + 17 * math.sin(i * 0.43) + s * 22
		local o = cf(x, 17.4, z) * rot(0, i, 0.08)
		part(p, "Fieldstone", o, v(6, 3 + 1.5 * math.sin(i), 5), stone, rock)
		Flora.tuft(p, o * cf(-3, 0.28, 1), 2.6, i, true)
	end
	-- Continue the central ascent west, without cutting through the Warden arena.
	ribbon({
		v(0, 16, -462),
		v(-52, 16, -480),
		v(-105, 16, -512),
		v(-174, 16, -502),
		v(-234, 16, -476),
		v(-292, 16, -491),
		v(-336, 16, -540),
	}, 14, earth, false)
	ribbon(
		{ v(154, 0, -398), v(161, 0, -426), v(131, 0, -435), v(77, 0, -416), v(24, 0, -411), v(0, 0, -401) },
		11,
		earth,
		false
	)
	local ice = rgb(123, 173, 195)
	ribbon(
		{ v(490, 80, -856), v(490, 80, -887), v(456, 80, -924), v(392, 80, -913), v(352, 80, -894), v(320, 80, -926) },
		14,
		ice,
		false
	)
	ribbon({
		v(320, 100, -976),
		v(294, 100, -994),
		v(240, 100, -976),
		v(191, 100, -995),
		v(157, 100, -1029),
		v(150, 100, -1076),
	}, 14, ice, false)
	ribbon({ v(150, 120, -1124), v(124, 120, -1140), v(67, 120, -1132), v(16, 120, -1118) }, 14, ice, false)

	ribbon(
		{ v(0, 0, -200), v(60, 0, -220), v(83, 0, -258), v(155, 0, -285), v(167, 0, -341), v(154, 0, -371) },
		15,
		earth,
		false
	)
	ribbon({
		v(0, 0, -280),
		v(-70, 0, -268),
		v(-120, 0, -289),
		v(-162, 0, -346),
		v(-233, 0, -355),
		v(-270, 0, -332),
		v(-352, 0, -326),
	}, 15, earth, false)
	ribbon({
		v(-420, 40, -540),
		v(-475, 40, -540),
		v(-527, 40, -510),
		v(-563, 40, -420),
		v(-613, 40, -398),
		v(-674, 40, -420),
		v(-747, 40, -486),
		v(-761, 40, -558),
		v(-732, 40, -620),
		v(-645, 40, -644),
		v(-553, 40, -635),
		v(-470, 40, -690),
		v(-420, 40, -690),
	}, 21, rgb(118, 81, 66), true)
	ribbon(
		{ v(420, 64, -690), v(496, 64, -690), v(534, 64, -634), v(521, 64, -590), v(548, 64, -560), v(570, 64, -560) },
		15,
		rgb(126, 107, 153),
		false
	)
	for _, s in { -1, 1 } do
		for i = 1, 21 do
			local x = s * (23 + i * 17)
			if math.abs(x - 132) > 18 and math.abs(x + 360) > 36 and math.abs(x - 360) > 26 then
				local z = if i % 2 == 0 then -392 else -372
				local o = cf(x, 0, z) * rot(0, 0.8 * i, 0.18)
				part(p, "River rock", o, v(7 + 3 * math.sin(i), 4, 5), stone, rock)
				Flora.tuft(p, o * cf(0, 1.3, 1), 3.7, i, i % 2 == 1)
			end
		end
	end
end

-- Below the pines at the mill, place stone and colour in uneven clumps.
-- The boards and their approach stay clear from x=148 through x=160.
local function millBank(p: Instance)
	local moss = rgb(98, 133, 61)
	for i, site in
		{
			{ 113, 1.9, -397, 5.5 },
			{ 106, 1.8, -402, 3.8 },
			{ 120, 1.1, -370, 4.5 },
			{ 141, 1.1, -370, 3.1 },
			{ 166, 1, -370, 4.5 },
			{ 166, 1.8, -397, 3.6 },
			{ 182, 1.9, -401, 6.1 },
		}
	do
		local w = site[4]
		local foot = cf(site[1], site[2], site[3]) * rot(0, i * 1.72, 0)
		local split = foot * rot(-0.2, 0.25, 0.17)
		part(p, "Schist", split, v(w, w * 0.82, w * 0.76), stone, Enum.Material.Slate)
		part(p, "Moss", split * cf(0, w * 0.38, 0), v(w * 0.95, w * 0.12, w * 0.69), moss, Enum.Material.Grass)
		part(
			p,
			"Shingle",
			foot * cf(w * 0.43, 0, 1.16) * rot(0.25, 0, -0.41),
			v(w * 0.62, 2.1, 2.45),
			rgb(119, 119, 107),
			rock
		)
		Flora.tuft(p, foot * cf(0.42, w * 0.41, 0.16), w * 0.49, i + 3, true)
		Flora.tuft(p, foot * cf(-0.68, 0.04, -w * 0.45), w * 0.56, i + 9, false)
	end
	-- Reeds at the entrance and a broken streak of foam under the turning paddles.
	for _, x in { 120, 141, 166 } do
		for i = -1, 1 do
			local foot = v(x + i * 0.73, -1.84, -373.1 + math.sin(i + x) * 0.43)
			local top = foot + v(i * 0.52, 3.9 + math.cos(x + i), -0.18)
			K.rod(p, foot, top, 0.15, moss, Enum.Material.Grass)
			K.drum(p, cf(top) * rot(0, 0, -0.14 * i), 0.38, 1.18, rgb(138, 84, 47), Enum.Material.Wood)
		end
	end
	for i = 0, 5 do
		local wash = part(
			p,
			"Wheel wake",
			cf(139 + i * 1.44, -1.37, -385 + math.sin(i * 2) * 1.46) * rot(0, i * 0.06 - 0.14, 0),
			v(4.6 - i * 0.41, 0.17, 0.61),
			rgb(181, 226, 228),
			Enum.Material.Ice
		)
		wash.Shape = Enum.PartType.Cylinder
		wash.Transparency = 0.25 + 0.07 * i
		wash.CastShadow = false
	end
end

local function millCrossing(p: Instance)
	local f = cf(154, 2, -382)
	part(p, "Mill bridge", f * cf(0, -0.5, 0), v(12, 1, 33), rgb(148, 95, 52), Enum.Material.WoodPlanks, true)
	for j = -7, 7 do
		part(
			p,
			"Crossboard",
			f * cf(0, 0.12, j * 2.15),
			v(12, 0.34, 2),
			if j % 3 == 0 then rgb(132, 86, 52) else rgb(159, 108, 66),
			Enum.Material.Wood
		)
	end
	for _, s in { -1, 1 } do
		part(p, "Rail", f * cf(5.7 * s, 2.8, 0), v(0.52, 0.58, 32), iron, metal, true)
		for i = -2, 2 do
			local q = f * cf(s * 5.7, 0, i * 7.5)
			part(p, "Pile", q * cf(0, -2, 0), v(0.88, 11, 0.88), rgb(105, 65, 41), Enum.Material.Wood)
			if math.abs(i) == 2 then
				-- Small copper river lamps sit directly on the timber piers.
				local copper = rgb(167, 89, 52)
				K.drum(p, q * cf(0, 3.62, 0), 1.46, 0.35, iron, metal)
				K.drum(p, q * cf(0, 4.38, 0), 0.97, 1.28, rgb(212, 137, 62), neon)
				K.drum(p, q * cf(0, 5.08, 0), 1.65, 0.21, iron, metal)
				K.drum(p, q * cf(0, 5.32, 0), 1.22, 0.31, copper, metal)
				K.drum(p, q * cf(0, 5.61, 0), 0.48, 0.33, iron, metal)
				for _, dx in { -0.53, 0.53 } do
					part(p, "Cage", q * cf(dx, 4.38, 0), v(0.12, 1.32, 0.18), iron, metal)
				end
			else
				K.drum(p, q * cf(0, 3.47, 0), 1.31, 0.29, iron, metal)
			end
		end
	end
end

-- Keep players out of the scenery below the railway and beyond the sea floor.
local function edge(p: Instance, f: CFrame, length: number)
	local barrier = part(p, "Drop guard", f, v(length, 44, 1), stone, rock, true)
	barrier.Transparency = 1
	barrier.CastShadow = false
	barrier.CanQuery = true
end

function Valley.build(parent: Instance, nativeTerrain: boolean)
	local p = K.group(parent, "Mountain Valley")
	trails(K.group(p, "Valley trails"))
	waymarks(K.group(p, "Ascent markers"))
	millCrossing(p)
	millBank(K.group(p, "Mill gardens"))
	edge(p, cf(0, 25, -626), 842)
	edge(p, cf(0, 2, 882), 1912)
	for _, s in { -1, 1 } do
		edge(p, cf(s * 948, 2, 456) * rot(0, math.pi / 2, 0), 860)
	end
	Mill.build(p, cf(132, 1.65, -398))
	escarpment(K.group(p, "Cascade"))
	spurs(K.group(p, "Viaduct landmarks"))
	snowline(K.group(p, "Snowfields"), nativeTerrain)
	glacier(K.group(p, "East glacier"), nativeTerrain)
	coast(K.group(p, "Research Wharf"))
	pass(K.group(p, "High Pass"))
	approach(K.group(p, "Ore Line"))
end
return Valley
