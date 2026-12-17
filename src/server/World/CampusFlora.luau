--!strict
-- Hand-placed botanical islands and silhouettes. No colliders outside the planter footprint.
local A = require(script.Parent.CampusParts)
local part, drum, rod, wedge, group = A.part, A.drum, A.rod, A.wedge, A.group
local slate, steel, ivory, aqua, gold = A.slate, A.steel, A.ivory, A.aqua, A.gold
local v, cf, rot = Vector3.new, CFrame.new, CFrame.Angles
local rgb = Color3.fromRGB
local neon, metal = Enum.Material.Neon, Enum.Material.Metal

local Flora = {}
local bark = rgb(88, 63, 52)
local leaf = { rgb(38, 99, 70), rgb(76, 138, 63), rgb(136, 169, 57), rgb(171, 192, 67) }
local blooms = { rgb(255, 131, 45), rgb(255, 194, 61), rgb(188, 108, 235), rgb(242, 94, 83) }

-- A staggered crown with sunlit upper clusters, sloping boughs and a shaded underside.
function Flora.crown(p: Instance, o: CFrame, width: number, shade: Color3, rich: boolean)
	local layers = if rich then 10 else 5
	for i = 1, layers do
		local t = i / layers
		local branch = o * rot(0, i * 2.4 + width * 0.52, 0)
		local reach = if i == layers then 0 else width * (0.55 - 0.31 * t)
		local height = width * (t * 0.43 - 0.1)
		local d = width * (0.74 + 0.17 * math.cos(2.7 * i))
		if (rich and i <= 4) or (not rich and i <= 2) then
			rod(p, branch * v(0, -width * 0.4, 0), branch * v(0, height, reach), width * 0.08, bark, Enum.Material.Wood)
		end
		local b = part(
			p,
			"Crown",
			branch * cf(0, height, reach) * rot(0.18 * math.cos(i), 0, 0.15),
			v(d, d * 0.67, d * 0.88),
			shade:Lerp(if t < 0.35 then leaf[1] else leaf[4], if t < 0.35 then 0.6 else (t - 0.35) * 0.8),
			Enum.Material.Grass
		)
		-- Sphere mesh keeps the broad, flattened shape (Ball parts snap to a sphere).
		local canopy = Instance.new("SpecialMesh")
		canopy.MeshType = Enum.MeshType.Sphere
		canopy.Parent = b
		if rich and i <= 5 then
			local tip = branch * cf(0, height, reach)
			for _, side in { -1, 1 } do
				local tuft = tip * cf(side * d * 0.19, d * 0.13, d * 0.26) * rot(0.23, side * 0.48, 0.12)
				wedge(
					p,
					tuft,
					v(d * 0.36, d * 0.22, d * 0.52),
					shade:Lerp(leaf[4], 0.25 + 0.07 * i),
					Enum.Material.Grass
				)
			end
		end
	end
end
function Flora.tree(p: Instance, o: CFrame, height: number, shade: Color3, span: number?)
	local f = o * rot(0, height, 0)
	local top = f * v(1.6, height, 0)
	rod(p, f.Position, f * v(0, height * 0.44, 0), height * 0.14, bark, Enum.Material.Wood)
	rod(p, f * v(0, height * 0.4, 0), top, height * 0.105, bark, Enum.Material.Wood)
	for i = 1, 4 do
		local t = f * rot(0, i * 1.57 + 0.27, 0)
		wedge(
			p,
			t * cf(0, height * 0.074, -height * 0.12),
			v(height * 0.096, height * 0.19, height * 0.31),
			bark,
			Enum.Material.Wood
		)
		local elbow = t * v(0, height * (0.47 + 0.04 * i), height * 0.22)
		rod(p, f * v(0, height * 0.37, 0), elbow, height * 0.092, bark, Enum.Material.Wood)
		rod(p, elbow, t * v(0, height * 0.96, height * 0.43), height * 0.061, bark, Enum.Material.Wood)
	end
	Flora.crown(p, cf(top), span or height * 1.13, shade, true)
end

-- Broad oval leaves have a gently rolled edge. Reserve the close detail for the two
-- beds beside the arrival path instead of increasing the cost of every tree on the map.
local function oval(parent: Instance, name: string, f: CFrame, size: Vector3, color: Color3)
	local b = part(parent, name, f, size, color)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = b
end

local function twig(p: Instance, start: Vector3, finish: Vector3, seed: number)
	rod(p, start, finish, 0.16, bark, Enum.Material.Wood)
	local axis = CFrame.lookAt(start, finish)
	for i = 1, 7 do
		local at = start:Lerp(finish, i / 7)
		local sign = if i % 2 == 0 then -1 else 1
		local tip = at
			+ axis.RightVector * (sign * (0.8 + math.sin(seed + i) * 0.29))
			+ v(0, -0.68 + 0.42 * math.cos(i), -0.4)
		local face = CFrame.lookAt((at + tip) / 2, tip) * rot(0, 0, sign * (0.47 + 0.28 * math.cos(i * 1.7)))
		local green = leaf[2 + (i + seed) % 3]:Lerp(rgb(212, 222, 70), (i % 4) * 0.08)
		oval(p, "Leaf", face, v(0.76, 0.2, (tip - at).Magnitude * 1.28), green)
	end
end

-- Deliberately leave a break to the right of the spire so the summit stays visible.
function Flora.arbor(p: Instance)
	local trunk, elbow = v(-21, 7.2, 45), v(-15, 12.95, 41)
	local knot = v(-8.1, 14.55, 41.6)
	rod(p, trunk, elbow, 1.04, bark, Enum.Material.Wood)
	rod(p, elbow, knot, 0.68, bark, Enum.Material.Wood)
	for i = 0, 4 do
		local start = elbow:Lerp(knot, i / 4)
		twig(p, start, start + v(2.84, -0.65 + math.sin(i * 1.4) * 0.58, if i % 2 == 0 then -1.6 else 0.6), i)
	end
	twig(p, knot, v(-3.2, 13.6, 42.7), 6)
	local fork = v(15, 15.2, 39.3)
	rod(p, v(24, 9.3, 47), fork, 0.65, bark, Enum.Material.Wood)
	twig(p, fork, v(12.1, 14.35, 39.2), 2)
	twig(p, fork, v(15.7, 13.5, 37.4), 7)
	twig(p, fork, v(18.9, 14.4, 36.8), 4)
	twig(p, fork, v(19.8, 13.4, 39.3), 9)
end

function Flora.border(p: Instance, o: CFrame, side: number)
	for i = 1, 7 do
		local seed = i + side
		local base = o * cf(0.97 * math.cos(seed * 2.35), 1.69, 1.33 * (i - 4))
		-- Turn each fan away from its neighbours to break the repeated profile.
		for j = 1, 6 do
			local root = base * rot(0, j * 2.4 + seed, 0)
			local reach = 0.88 + 0.57 * math.sin(j * 0.78 + seed)
			local h = 1.12 + 0.65 * math.cos(j * 2.5 - seed)
			local tip = root * v(0, h, reach)
			local f = CFrame.lookAt((tip + root.Position) * 0.5, tip) * rot(0, 0, 0.62 * math.cos(j))
			local tone = leaf[1 + (seed + j) % 4]
			oval(p, "Frond", f, v(0.62, 0.16, (root.Position - tip).Magnitude * 1.17), tone)
		end
		if i % 2 == 1 then
			local flower = base * cf(0.28, 1.22 + 0.38 * math.sin(i + side), 0) * rot(0.82, 0, 0.32 * side)
			rod(p, base.Position, flower.Position, 0.085, leaf[1])
			for j = 1, 5 do
				local petal = flower * rot(0, math.pi * 0.4 * j, 0) * cf(0, 0.08, 0.31) * rot(-0.4, 0, 0)
				oval(p, "Blossom", petal, v(0.36, 0.16, 0.63), blooms[1 + (i + side + 1) % 4])
			end
			oval(p, "Stamen", flower * cf(0, 0.14, 0), v(0.39, 0.27, 0.39), gold)
		else
			local f = base * cf(0, 0.27, 0) * rot(0.24, seed, 0.25)
			part(p, "Shale", f, v(1.43, 1.2, 1.38), rgb(115, 100, 107), Enum.Material.Slate)
		end
	end
end

function Flora.tuft(p: Instance, o: CFrame, k: number, seed: number, flower: boolean)
	for i = 1, 5 do
		local f = o * rot(0, seed + i * 2.4, 0)
		local h = k * (0.7 + 0.3 * math.sin(3.1 * seed + i))
		wedge(p, f * cf(0, h * 0.45, 0.45 * h) * rot(-0.8, 0, 0), v(k * 0.46, 0.18, h * 1.6), leaf[1 + (seed + i) % 4])
	end
	if flower then
		local t = o * cf(0, k * 0.88, 0)
		rod(p, o.Position, t.Position, 0.105, leaf[1])
		for i = 1, 5 do
			local c = t * rot(0, math.pi * 0.4 * i, 0) * cf(0, k * 0.08, k * 0.19) * rot(-0.45, 0, 0)
			local b = part(p, "Petal", c, v(k * 0.31, k * 0.24, k * 0.5), blooms[1 + seed % 4])
			b.Shape = Enum.PartType.Ball
		end
		part(p, "Pollen", t * cf(0, k * 0.19, 0), v(1, 1, 1) * k * 0.22, gold).Shape = Enum.PartType.Ball
	end
end

function Flora.planter(parent: Instance, o: CFrame, seed: number, tall: boolean)
	local p = group(parent, if tall then "ShadeTree" else "PocketGarden")
	drum(p, o * cf(0, 1, 0), 14, 1.55, steel, metal, true)
	drum(p, o * cf(0, 1.72, 0), 14.45, 0.32, ivory)
	drum(p, o * cf(0, 1.9, 0), 13, 0.18, leaf[1], Enum.Material.Grass)
	if tall then
		Flora.tree(p, o * cf(0, 1.9, 0), 15 + seed % 5 * 2, leaf[2 + seed % 2])
	else
		for i = 1, 3 do
			local f = o * rot(0, i * 2.1, 0) * cf(0, 2.25, 1.6) * rot(0.25, 0.5, 0.3)
			part(p, "Basalt", f, v(3, 2 + i * 0.34, 3), rgb(105, 100, 98), Enum.Material.Slate)
		end
	end
	for i = 0, 5 do
		local f = o * rot(0, i * math.pi / 3, 0)
		Flora.tuft(p, f * cf(0, 1.95, 4.4), 1.45 + (i % 3) * 0.65, seed + i, i % 2 == 0)
		if i % 2 == 1 then
			part(p, "Marker", f * cf(0, 1.1, 6.99), v(3.1, 0.56, 0.25), slate)
			part(p, "Strip", f * cf(0, 1.1, 7.15), v(2.6, 0.24, 0.1), aqua, neon)
		end
	end
end

function Flora.vine(p: Instance, o: CFrame, k: number)
	for i = 1, 6 do
		local b = part(
			p,
			"Ivy",
			o * cf(k * (0.32 * math.cos(i * 2.9) + i * 0.09), -i * k * 0.6, 0.1) * rot(0.18, i, 0.55),
			v(1.1, 0.97, 0.65) * k,
			leaf[1 + i % 3]
		)
		b.Shape = Enum.PartType.Ball
	end
end

-- The north face is on the narrow, impassable ridge between the Warden and the
-- Tier 2 pass. Keep the 60-stud playable strip behind it completely clear.
local function slope(p: Instance, o: CFrame, w: number, h: number, depth: number, tone: Color3, snow: number)
	for _, s in { -1, 1 } do
		local span = w * (if s < 0 then 0.95 else 0.73)
		local f = o * rot(0, -s * math.pi / 2, 0)
		local col = if s == 1 then tone else tone:Lerp(rgb(177, 191, 213), 0.27)
		wedge(p, f * cf(0, h / 2, -span / 2), v(depth, h, span), col, Enum.Material.Slate)
		if snow > 0 then
			wedge(
				p,
				f * cf(0, h * (1 - snow / 2), -span * snow / 2),
				v(depth + 0.7, h * snow + 2, span * snow + 2),
				if s == 1 then rgb(199, 220, 248) else rgb(246, 247, 254),
				Enum.Material.Snow
			)
		end
	end
end

function Flora.fir(p: Instance, o: CFrame, h: number)
	rod(p, o.Position, o * v(0, h * 0.8, 0), h * 0.085, bark)
	for j = 0, 2 do
		local d = h * (0.55 - 0.105 * j)
		local layer = o * cf(0, h * (0.36 + j * 0.22), 0) * rot(0, j * 1.5, 0)
		local green = rgb(31 + j * 12, 76 + j * 14, 69 + j * 5)
		for _, s in { -1, 1 } do
			wedge(
				p,
				layer * rot(0, s * math.pi / 2, 0) * cf(0, 0, -d * 0.25),
				v(d * 0.6, h * 0.46, d * 0.5),
				green,
				Enum.Material.Grass
			)
		end
	end
end
local function refinery(p: Instance, o: CFrame)
	local bronze = rgb(158, 90, 54)
	for i = 0, 3 do
		local f = o * cf(i * 36, 0, 0)
		local h = if i == 2 then 121 else 73 + i * 6
		part(p, "Podium", f * cf(0, 13, 0), v(29, 47 + (i % 3) * 5, 22), rgb(102, 74, 63), Enum.Material.CorrodedMetal)
		drum(p, f * cf(0, h * 0.5, 0), 18, h, bronze, Enum.Material.CorrodedMetal)
		for j = 0, 2 do
			drum(p, f * cf(0, h - 4 - j * 14, 0), 20, 4, if j == 1 then gold else slate, metal)
		end
		part(p, "Ledge", f * cf(0, 25, 11.5), v(36, 3.8, 5), bronze, metal)
		part(p, "Windows", f * cf(0, 31, 11.3), v(18, 6, 1), slate)
		for j = -1, 1 do
			part(p, "Vent", f * cf(j * 6, 31, 12), v(3, 3.2, 1), gold, neon)
		end
		if i ~= 3 then
			rod(p, f * v(0, 64, 5), f * v(36, 64, 5), 4, bronze)
			rod(p, f * v(0, 37, 5), f * v(36, 64, 5), 3, bronze)
			rod(p, f * v(0, 37, 5), f * v(36, 37, 5), 4, steel)
		end
	end
end
local function geode(p: Instance, o: CFrame)
	for i = 0, 5 do
		local scale = 1 + 0.64 * math.sin(1 + i * 3.2)
		local f = o * cf(i * 22, 0, 0) * rot(0, 0.15 * i, (i - 2) * -0.13)
		local h = 64 * scale
		local tone = if i % 2 == 0 then rgb(128, 70, 200) else rgb(181, 104, 235)
		part(p, "Crystal", f * cf(0, h * 0.5, 0), v(19, h, 13), tone, Enum.Material.Glass)
		slope(p, f * cf(0, h, 0), 12, 20, 13, rgb(216, 149, 255), 0)
		part(p, "Fracture", f * cf(4, h * 0.58, 6.65), v(1, h * 0.83, 0.4), rgb(224, 146, 255), neon)
	end
end

-- No collisions at the falls or on the old climbing route.
function Flora.falls(parent: Instance)
	local p = group(parent, "Cascade")
	for i = -5, 5 do
		local z = -96 + i * 1.92
		local h = 43 + math.sin(i * 1.89)
		local f = cf(-401.84 + 0.41 * math.cos(i * 1.47), h / 2, z)
		part(
			p,
			"Rush",
			f * rot(0, 0, -0.021),
			v(0.55, h, 1.52),
			if i % 3 == 0 then ivory else rgb(131, 220, 236),
			Enum.Material.Ice
		).Transparency =
			0.44
		part(
			p,
			"Foam",
			cf(-400.6, 1.1, z) * rot(0.26, i * 1.3, 0.34),
			v(4.6, 2.4, 3.8),
			rgb(197, 235, 248),
			Enum.Material.SmoothPlastic
		).Transparency =
			0.24
		if i % 2 == 0 then
			local spark = part(p, "Spindrift", f * cf(0.69, math.sin(i) * 7, 0), v(0.07, 8 + i, 0.32), ivory, neon)
			spark.Transparency = 0.37
		end
	end
	for _, s in { -1, 1 } do
		for i = 0, 5 do
			local base = cf(-403 + i * 3.3, 1, -96 + s * (14 + i * 1.5))
			local h = if i < 2 then 26 - i * 9 else 4 + math.sin(i) * 1.3
			part(
				p,
				"Boulder",
				base * cf(0, h * 0.35, 0) * rot(0.14, i * 1.7, -0.12),
				v(6.6, h, 7.8),
				rgb(79, 98, 102),
				Enum.Material.Slate
			)
			Flora.tuft(p, base * cf(1, h * 0.81, 0), 2.86, i + 2, i % 2 == 0)
		end
	end
end
function Flora.trail(paths: Instance)
	local p = group(paths, "Survey Trail")
	for _, s in { -1, 1 } do
		local rail = cf(s * 6.92, 2.64, -382)
		part(p, "Rail", rail, v(0.42, 0.44, 36), bark, Enum.Material.Wood)
		part(p, "Guide", rail * cf(-0.2 * s, 0, 0), v(0.08, 0.18, 36), aqua, neon)
		for i = -2, 2 do
			local post = cf(6.88 * s, 1.3, -382 + i * 8.6)
			part(p, "Timber", post, v(0.75, 4.2, 0.75), bark, Enum.Material.Wood)
			part(p, "Band", post * cf(0, 1.53, 0), v(0.82, 0.38, 0.82), gold)
		end
		for i = 0, 8 do
			local pos = cf(s * (9 + math.sin(1.7 * i)), 1.86, -171 - 22 * i)
			Flora.tuft(p, pos, 2.7, i + 4, true)
			local verge = pos * cf(s * (4 + i % 3), 0, 3.4)
			local size = 2.2 + math.cos(i) * 0.82
			part(
				p,
				"Shale",
				verge * rot(0.14, i * 1.7, 0.29),
				v(2, 1.18, 1.55) * size,
				rgb(93, 103, 91),
				Enum.Material.Slate
			)
			Flora.tuft(p, verge * cf(0, 0, 3.8), 2.3, i + 1, false)
			if i % 3 == 1 then
				Flora.tree(p, verge * cf(7 * s, -0.35, -4), 20 + math.sin(i) * 4, leaf[2 + i % 2])
			end
			if i % 3 == 0 then
				part(p, "Waymarker", pos * cf(0, 2.12, 0), v(1.1, 4.7, 1.1), slate, metal)
				part(p, "Beam", pos * cf(0, 4.15, 0), v(1.25, 0.54, 1.25), aqua, neon)
				part(p, "Cap", pos * cf(0, 4.62, 0), v(1.4, 0.46, 1.4), gold)
			end
		end
	end
end

function Flora.horizon(world: Instance)
	local p = group(world, "NorthernRange")
	for i = -4, 4 do
		local h = if i == 2 then 360 else 145 + math.abs(math.sin(i * 1.73)) * 98
		local f = cf(i * 85, 50, -651)
		slope(p, f, if i == 2 then 216 else 146, h, 12, rgb(88, 123, 168), 0.38)
		slope(p, f * cf(-26, 0, 9), 98, h * 0.8, 9, rgb(87, 124, 164), 0.32)
		slope(p, f * cf(15, 0, 16), 96, h * 0.64, 6, rgb(74, 109, 136), 0.14)
		for j = 0, 3 do
			local y = 70 + math.sin(i * 1.87 + j * 0.64) * 28
			local base = f * cf(j * 22 - 34, y * 0.5, 24)
			part(p, "Foothill", base * rot(0.02, 0.07, 0.07), v(31, y, 12), rgb(74, 114, 80), Enum.Material.Rock)
			Flora.fir(p, base * cf(0, y * 0.5 - 5, 0), 28 + 7 * math.cos(j * i))
		end
	end
	-- Snow shelves interrupt the straight edges of the peak. The falls descend to
	-- the rock boundary, behind the playable forest and in front of the ridge path.
	for i = -3, 3 do
		local f = cf(184 + i * 25, 145, -636)
		local h = 218 - math.abs(i) * 23 + 12 * math.sin(1.65 * i)
		slope(p, f, 76, h, 6, rgb(97, 129, 169), 0.27 + 0.06 * math.cos(1.4 * i))
	end
	for i = 0, 6 do
		local h = 105 + 8 * math.cos(i * 1.6)
		local flow = cf(205 + i * 6, 71 + h * 0.5, -620) * rot(0, 0, 0.024 * math.sin(i))
		part(
			p,
			"Waterfall",
			flow,
			v(8, h, 3),
			if i % 2 == 0 then rgb(115, 192, 226) else rgb(168, 222, 247),
			Enum.Material.Ice
		)
		part(p, "Spray", flow * cf(-2, 0, 1.61), v(0.76, h, 0.4), ivory, neon).Transparency = 0.36
	end
	-- Broken snowfields and buttresses in front of the distant ridgeline.
	for i = -6, 6 do
		local h = 210 - 12 * math.abs(i) + 18 * math.cos(i * 2.7)
		local f = cf(159 + 23 * i, 110, -629) * rot(0, 0, i * -0.048)
		slope(p, f, 38, h, 5, rgb(82, 109, 151), 0.17 + 0.12 * math.sin(1.7 * i))
		local lip = f * cf(-4, h * 0.58, 3) * rot(0, 0, 0.22 * math.sin(i))
		wedge(p, lip * rot(0, 1.57, 0), v(1.5, 15, 51), rgb(209, 226, 242), Enum.Material.Snow)
	end
	local summit = cf(170, 409, -651)
	drum(p, summit * cf(0, 12, 0), 12, 30, steel, metal)
	drum(p, summit * cf(0, 28, 0), 2, 42, aqua, neon)
	A.rim(p, summit * cf(0, 20, 0), 26, 1, 1, 16, aqua, neon)
	-- Visible frontier installations above the passes. Real routes wind around the cliffs.
	for _, s in { -1, 1 } do
		local f = cf(s * 329, 62, -646)
		for i = -3, 3 do
			local h = (if s < 0 then 171 else 132) + math.cos(i * 2.7) * 11
			local foot = f * cf(i * 32, h * 0.5, 0)
			part(
				p,
				"Terrace",
				foot * rot(0.05, 0.06, 0.05),
				v(38, h, 21),
				if s < 0 then rgb(154, 105, 80) else rgb(122, 94, 155),
				Enum.Material.Rock
			)
			part(
				p,
				"Lip",
				foot * cf(0, h * 0.5, 0),
				v(39, 7, 23),
				if s < 0 then rgb(102, 132, 73) else rgb(142, 102, 178),
				Enum.Material.Slate
			)
		end
	end
	refinery(p, cf(-395, 230, -646))
	refinery(p, cf(-329, 232, -633) * rot(0, -0.24, 0))
	geode(p, cf(260, 193, -646))
	-- Side ridges are in the same compass direction as the playable tiers.
	for _, s in { -1, 1 } do
		for i = 0, 8 do
			local z = -490 + i * 65
			if (i ~= 6 or s > 0) and (i ~= 0 or s < 0) then
				local f = cf(437 * s, 45, z) * rot(0, -s * math.pi / 2, 0)
				local height = 65 + 47 * math.sin(i * 2.1) ^ 2
				slope(p, f, 104, height, 17, rgb(84, 101, 108), 0)
				if i % 2 == 0 then
					Flora.fir(p, f * cf(-22, height * 0.48, 6), 29)
				end
			end
		end
	end
end
Flora.peak = slope
Flora.geode = geode
Flora.refinery = refinery
return Flora
