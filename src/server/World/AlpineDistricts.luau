--!strict
-- Landscape and walkable structures for the generated map only. All props share the
-- campus primitives. No remote assets, per-frame scripts, or changes to authored terrain.
local K = require(script.Parent.CampusParts)
local Flora = require(script.Parent.CampusFlora)
local World = require(game:GetService("ReplicatedStorage").Shared.Config.WorldConfig)
local Districts = {}
local v, cf, rot, rgb = Vector3.new, CFrame.new, CFrame.Angles, Color3.fromRGB
local part, rod, drum, group = K.part, K.rod, K.drum, K.group
local stone, metal, glow = Enum.Material.Slate, Enum.Material.Metal, Enum.Material.Neon
local iron, rust, brass = rgb(49, 54, 67), rgb(148, 68, 39), rgb(224, 137, 61)
local ash, ice, white = rgb(81, 99, 124), rgb(141, 185, 213), rgb(216, 231, 247)
local amber, mint, pink = rgb(255, 154, 54), rgb(56, 247, 212), rgb(238, 152, 255)

-- Split a triangle at the altitude to its longest side. Both wedges meet along
-- that altitude. Shared vertices keep the skyline continuous from every angle.
local function facet(p: Instance, a: Vector3, b: Vector3, c: Vector3, tint: Color3, mat: Enum.Material)
	local ab, ac, bc = (a - b).Magnitude, (a - c).Magnitude, (b - c).Magnitude
	if ab >= ac and ab >= bc then
		a, c = c, a
	elseif ac >= bc then
		a, b = b, a
	end
	local axis = (c - b).Unit
	local foot = b + axis * (a - b):Dot(axis)
	local h = (a - foot).Magnitude
	if h < 0.08 then
		return
	end
	local up = (a - foot).Unit
	for _, endPoint in { b, c } do
		local back = foot - endPoint
		if back.Magnitude > 0.08 then
			local frame = CFrame.fromMatrix((endPoint + a) / 2, up:Cross(back.Unit), up, back.Unit)
			K.wedge(p, frame, v(0.52, h, back.Magnitude + 0.38), tint, mat)
		end
	end
end

local function ridge(
	p: Instance,
	base: CFrame,
	count: number,
	spacing: number,
	depth: number,
	heights: { number },
	tone: Color3,
	cap: Color3,
	seed: number
)
	local rng = Random.new(seed)
	local old: { Vector3 } = {}
	for i = 0, count do
		local x = i * spacing
		local h = heights[i + 1]
		local skew = rng:NextNumber(-0.4, 0.4) * spacing
		local row = {
			base * v(x, -8, depth),
			base * v(x + skew, h * rng:NextNumber(0.2, 0.42), depth * rng:NextNumber(0.48, 0.76)),
			base * v(x - skew * 0.55, h * rng:NextNumber(0.55, 0.85), depth * rng:NextNumber(0.19, 0.45)),
			base * v(x + skew * 0.4, h, 0),
			base * v(x, 0, -0.27 * depth),
		}
		if i > 0 then
			for j = 1, 4 do
				local glaze = if j == 3 then cap else tone
				local col = glaze:Lerp(ash, rng:NextNumber(0.01, 0.27))
				local material = if j == 3 and cap == white then Enum.Material.Snow else stone
				local a, b, c, d = old[j], row[j], old[j + 1], row[j + 1]
				if i % 2 == 0 then
					a, b, c, d = b, a, d, c
				end
				facet(p, a, b, c, if j == 2 and i % 3 == 0 then tone:Lerp(cap, 0.53) else col, material)
				facet(p, b, c, d, col:Lerp(if i % 2 == 1 then white else iron, 0.14), material)
			end
		end
		old = row
	end
end

-- Break the largest snow face into an irregular cornice, rock ribs
-- and run-out gullies. Consecutive sections share exact vertices.
local function iceSpine(p: Instance, summit: Vector3, half: number, drop: number, seed: number)
	local rng = Random.new(seed)
	local old: { Vector3 } = {}
	local outline = {
		0.92,
		0.72,
		0.65,
		0.49,
		0.51,
		0.39,
		0.26,
		0.29,
		0.2,
		0.14,
		0.09,
		0,
		0.13,
		0.18,
		0.33,
		0.38,
		0.32,
		0.47,
		0.58,
		0.72,
		0.76,
		0.9,
	}
	for i, cut in outline do
		local t = (i - 1) / (#outline - 1)
		local u = 2 * t - 1
		local d = math.sin(t * math.pi)
		local tooth = math.sin(i * 2.35 + 0.52)
		local x = u * half * 1.1
		local lip = summit + v(x, -cut * drop, -9 + math.cos(1.7 * i) * 13)
		local h = (1 - cut) * drop
		local bend = math.sin(i * 0.94)
		local knee = lip + v((-7 + 9 * bend) * d, -h * (0.16 + 0.07 * tooth), d * (26 + 9 * tooth))
		local saddle = lip
			+ v((u * 26 - 14 + 12 * bend) * d, -h * (0.43 + 0.13 * math.sin(1.6 * i)), d * (73 + 12 * tooth))
		local toe = lip + v((u * 45 - 7 - 14 * bend) * d, -h * (0.71 + 0.1 * bend), d * (126 + 12 * tooth))
		local foot = summit + v(u * half * 1.3, -drop - 24, half * d * 0.6 - 29)
		local row = { lip, knee, saddle, toe, foot }
		if i > 1 then
			local shade = rng:NextNumber(0.06, 0.27)
			local frost = rgb(144, 178, 211):Lerp(white, 0.47 + tooth * 0.19)
			local rock = rgb(79, 104, 139):Lerp(white, shade + 0.08)
			for j = 1, 4 do
				local a, b, c, e = old[j], row[j], old[j + 1], row[j + 1]
				if (i + j) % 2 == 0 then
					a, b, c, e = b, a, e, c
				end
				local chute = math.sin(i * 1.52 + j * 0.88) > 0.68
				local snow = j == 1 or chute or (j == 2 and i % 3 == 0)
				local glaze = if snow then frost else rock
				local colour = if j == 1 or (j == 2 and tooth > 0) or chute then frost else rock
				facet(p, a, b, c, glaze, if snow then Enum.Material.Snow else Enum.Material.Rock)
				facet(p, b, c, e, colour:Lerp(ash, shade), if colour == frost then Enum.Material.Glacier else stone)
			end
		end
		old = row
	end
end

-- A folded crest rises out of the rounded voxel skyline. Each gully has
-- one shared snow line and one lit and one shaded flank. The lower points
-- go back into the massif, well beyond the walkable terraces.
local function crowningRidges(p: Instance)
	local rng = Random.new(8697)
	local peaks = {
		{ -810, 345, -1098, 124, 187 },
		{ -702, 312, -1072, 87, 159 },
		{ -598, 388, -1151, 128, 209 },
		{ -507, 296, -1122, 68, 172 },
		{ -311, 285, -1336, 93, 168 },
		{ 303, 312, -1341, 106, 182 },
		{ 641, 331, -1121, 71, 176 },
		{ 733, 412, -1170, 112, 227 },
		{ 842, 324, -1043, 94, 189 },
		-- The high point sits in the gap between the reactor and arena from spawn.
		{ 460, 604, -1425, 212, 432 },
		{ 626, 471, -1377, 126, 313 },
	}
	for index, peak in peaks do
		local summit = v(peak[1], peak[2], peak[3])
		local half, drop = peak[4], peak[5]
		if drop > 400 then
			iceSpine(p, summit, half, drop, 8127)
			continue
		end
		-- Broad shoulders, a secondary peak and an off-centre summit. The roots
		-- bend back into the existing rock so the ridge also reads from the side.
		local old: { Vector3 } = {}
		local profile = { 0.85, 0.52, 0.32, 0.4, 0.16, 0, 0.28, 0.22, 0.41, 0.56, 0.87 }
		for i = 1, #profile do
			local u = (i - 6) / 5
			local angle = if index % 2 == 1 then u else -u
			local ridge = if index % 2 == 1 then profile[i] else profile[12 - i]
			local wobble = if i == 6 then 0 else rng:NextNumber(-0.066, 0.066)
			local h = math.max(0, ridge + wobble)
			local span = half * 1.08
			local peakPoint = summit + v(span * u, -drop * h, -14 + 15 * math.sin(1.7 * i + index))
			local depth = math.sqrt(1 - u * u)
			-- Stagger the snow line down sheltered gullies and expose rock on
			-- wind-scoured spurs. Keep every summit and the foot of the ridge fixed.
			local shelter = 0.5 + 0.5 * math.sin(index * 2.91 + i * 1.83)
			local fall = 0.12 + 0.45 * shelter
			local scale = math.max(1, drop / 230)
			local shelf = peakPoint
				+ v(
					13 * angle - 7 + 5.2 * math.sin(index + i * 2.32),
					-math.min(drop * fall, (1 - h) * drop * 0.77),
					depth * scale * (19 + 17 * shelter + 8 * math.sin(i * 2.1))
				)
			local foot = summit + v(half * u * 1.24, -drop - 8, half * depth * 0.62 - 24 + 11 * math.sin(1.8 * i))
			local row = { peakPoint, shelf, foot }
			if i > 1 then
				local sun = math.clamp(0.52 - u * 0.34 + 0.16 * math.cos(index + i), 0.1, 0.96)
				local snowTone = rgb(163, 191, 224):Lerp(rgb(252, 248, 242), sun)
				local stoneTone = rgb(67, 87, 118):Lerp(rgb(133, 153, 183), sun)
				local iceFace = stoneTone:Lerp(snowTone, 0.36 + 0.61 * shelter)
				facet(p, old[1], row[1], row[2], snowTone, Enum.Material.Snow)
				facet(p, old[1], row[2], old[2], iceFace, Enum.Material.Glacier)
				facet(p, old[2], row[2], old[3], stoneTone:Lerp(snowTone, 0.12 + shelter * 0.26), Enum.Material.Rock)
				facet(p, row[2], row[3], old[3], stoneTone, stone)
				if shelter > 0.7 and depth > 0.4 then
					-- An inset tongue tapers away before reaching the foot.
					local lip = old[2]:Lerp(row[2], 0.58) + v(0, 0, 0.92)
					local toe = row[2]:Lerp(old[3], 0.57 * shelter) + v(0, 0, 0.92)
					facet(p, lip, row[2] + v(0, 0, 0.92), toe, iceFace, Enum.Material.Snow)
				end
			end
			old = row
		end
	end
end

-- The uphill end of the smelting district. Footings run into the western
-- escarpment, off the play surface. From the plaza the elevated ore line
-- frames open sky between the stacks, opposite the glacial horn.
local function upperWorks(p: Instance)
	local brick = Enum.Material.Brick
	local copper = rgb(180, 88, 49)
	local oxide = rgb(121, 68, 54)
	local function block(
		name: string,
		x: number,
		lo: number,
		hi: number,
		z: number,
		w: number,
		d: number,
		tint: Color3,
		mat: Enum.Material
	)
		part(p, name, cf(x, (lo + hi) * 0.5, z), v(w, hi - lo, d), tint, mat)
	end
	-- Stepped retaining walls with stone buttresses.
	for i, building in { { -612, 320, -1089, 73, 55 }, { -549, 271, -1072, 59, 46 }, { -476, 259, -1114, 52, 61 } } do
		local x, y, z, w, h = building[1], building[2], building[3], building[4], building[5]
		block("Footings", x, 114, y, z, w + 7, 49, oxide, stone)
		block("Casting house", x, y, y + h, z, w, 43, if i == 2 then copper else rust, brick)
		block("Sawtooth eaves", x, y + h - 3, y + h + 4, z, w + 6, 49, iron, metal)
		for j = -1, 1 do
			local bx = x + j * w * 0.32
			block("Rib", bx, 131, y + 4, z + 23, 7, 9, oxide, Enum.Material.Rock)
			block("Lightwell", bx, y + 12, y + h - 10, z + 22, w * 0.21, 2, iron, metal)
			block("Furnace slot", bx, y + 16, y + h - 14, z + 23, w * 0.10, 1, rgb(202, 112, 43), glow)
		end
		-- Warm return pipes and rain hoods give the windows a visible recess.
		for _, side in { -1, 1 } do
			local bx = x + side * (w / 2 - 2)
			drum(p, cf(bx, y + h * 0.5 - 23, z + 24), 4.8, h + 54, copper, metal)
			for _, height in { y - 34, y + 6, y + h - 5 } do
				drum(p, cf(bx, height, z + 24), 6.2, 2.4, iron, metal)
			end
			rod(p, v(bx, y + h + 3, z + 24), v(bx, y + h + 11, z + 16), 4.8, copper, metal)
			rod(p, v(bx, y + h + 11, z + 16), v(bx, y + h + 11, z + 5), 4.8, copper, metal)
			rod(p, v(bx, y + h + 11, z + 5), v(bx, y + h + 2, z + 5), 4.8, copper, metal)
		end
		block("Lintel", x, y + h - 10, y + h - 7, z + 25, w - 6, 9, oxide, metal)
		block("Pipewalk", x, y + 6, y + 9, z + 25, w + 12, 14, iron, metal)
		block("Handrail", x, y + 12, y + 13, z + 31, w + 12, 1.3, brass, metal)
		for j = -2, 2 do
			local bx = x + j * (w + 10) * 0.25
			block("Upright", bx, y + 9, y + 13, z + 31, 1, 1, brass, metal)
		end
		-- Tilt the toe of the retaining wall down into the measured slope.
		for j = 0, 3 do
			local bx = x + w * (j / 3 - 0.5)
			local top = y - 8 - 7 * math.sin(1.7 * j + x)
			local ledge = cf(bx, (top + 78) / 2, z + 28 + 6 * math.cos(j)) * rot(-0.15, 0.28 * j, 0.045 * math.cos(j))
			part(p, "Ore seam", ledge, v(w * 0.43, top - 78, 35), oxide:Lerp(ash, 0.33 + 0.12 * j), Enum.Material.Rock)
			part(
				p,
				"Weathered cap",
				ledge * cf(0, (top - 78) / 2, 0),
				v(w * 0.44, 6, 36),
				rgb(119, 119, 67),
				Enum.Material.Ground
			)
		end
	end
	-- Cross-braced headframe on the eastern end of the ore line.
	local head = cf(-470, 321, -1106)
	for _, s in { -1, 1 } do
		rod(p, head * v(s * 22, 0, 9), head * v(s * 15, 86, 9), 4, copper, metal)
		rod(p, head * v(s * 15, 86, 9), head * v(s * 19, 0, -12), 3, oxide, metal)
	end
	for i = 0, 3 do
		local y = i * 21
		local w = 22 - 1.75 * i
		local s = if i % 2 == 0 then -1 else 1
		rod(p, head * v(-w, y, 9), head * v(w, y, 9), 3.7, iron, metal)
		rod(p, head * v(-w * s, y, 9), head * v((w - 1.75) * s, y + 21, 9), 2.6, copper, metal)
	end
	part(p, "Headframe", head * cf(0, 87, 1), v(43, 7, 26), rust, metal)
	part(p, "Roof", head * cf(0, 92, 1), v(47, 4, 30), iron, metal)
	part(p, "Roof beacon", head * cf(0, 87, 14.4), v(34, 2, 1.4), brass, glow)
	for i, spec in
		{
			{ -632, 365, -1094, 429, 22 },
			{ -598, 365, -1086, 466, 18 },
			{ -551, 310, -1072, 432, 14 },
			{ -481, 305, -1119, 465, 21 },
			{ -456, 308, -1120, 442, 12 },
		}
	do
		local x, y, z, h, d = spec[1], spec[2], spec[3], spec[4], spec[5]
		local foot = cf(x, y, z)
		local rise = h - y
		drum(p, foot * cf(0, rise / 2, 0), d, rise, if i % 2 == 0 then copper else rust, brick)
		drum(p, foot * cf(0, rise * 0.22, 0), d * 1.35, rise * 0.44, oxide, metal)
		for _, pct in { 0.43, 0.81, 1 } do
			drum(p, foot * cf(0, pct * rise, 0), d + 4, 4, iron, metal)
		end
		drum(p, foot * cf(0, rise - 4, 0), d + 1, 4, brass, metal)
	end
	-- Silhouette of an open lattice conveyor; alternate the diagonal braces.
	local a, b = v(-607, 372, -1063), v(-479, 328, -1090)
	for _, dy in { 0, 20 } do
		rod(p, a + v(0, dy, 0), b + v(0, dy, 0), 5, copper, metal)
	end
	for i = 0, 7 do
		local pt = a:Lerp(b, i / 7)
		rod(p, pt, pt + v(0, 20, 0), 3, oxide, metal)
		if i < 7 then
			local rise = 20 * (i % 2)
			rod(p, pt + v(0, rise, 0), a:Lerp(b, (i + 1) / 7) + v(0, 20 - rise, 0), 2.6, iron, metal)
		end
	end
	for _, dx in { -9, 9 } do
		rod(p, v(-555 + dx, 313, -1076), v(-555 + dx, 361, -1076), 5, rust, metal)
	end
end

local function skyline(p: Instance)
	-- Back range, main massif and a separate fore-ridge leave parallax between them.
	ridge(
		p,
		cf(-925, 0, -1630),
		20,
		92,
		255,
		{ 216, 382, 256, 445, 312, 371, 284, 352, 310, 368, 332, 359, 318, 419, 325, 296, 440, 358, 403, 228, 260 },
		rgb(110, 139, 174),
		white,
		38
	)
	ridge(
		p,
		cf(-532, 99, -1392),
		20,
		53,
		129,
		{ 68, 160, 119, 189, 105, 154, 209, 187, 264, 224, 297, 246, 202, 157, 221, 141, 108, 165, 99, 139, 72 },
		rgb(71, 97, 135),
		white,
		71
	)
	ridge(
		p,
		cf(-929, 14, -1025),
		11,
		45,
		272,
		{ 111, 173, 104, 161, 226, 147, 180, 119, 177, 154, 198, 120 },
		rgb(112, 76, 63),
		rgb(180, 111, 66),
		76
	)
	ridge(
		p,
		cf(604, 20, -987),
		8,
		42,
		247,
		{ 151, 202, 163, 193, 119, 184, 158, 192, 103 },
		rgb(89, 71, 120),
		rgb(141, 101, 172),
		27
	)
	-- Near slopes face the player on the actual entrance side of each district.
	for _, s in { -1, 1 } do
		local tone = if s < 0 then rgb(132, 76, 49) else rgb(83, 73, 118)
		local cap = if s < 0 then rgb(174, 100, 54) else rgb(129, 89, 158)
		local base = cf(s * 451, 0, if s == 1 then -478 else 32) * rot(0, -s * math.pi / 2, 0)
		ridge(p, base, 12, 42, 28, { 93, 107, 79, 120, 88, 111, 73, 128, 92, 113, 83, 98, 70 }, tone, cap, 813 + s)
	end
end

local function puff(p: Instance, at: CFrame, dims: Vector3, color: Color3, mat: Enum.Material): Part
	local b = part(p, "Cluster", at, dims, color, mat)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = b
	return b
end

local pine = Flora.fir

-- Compact industrial sheds at the foot of the smelter stacks. Keep the centre
-- stack completely open for the existing climb.
local function kiln(p: Instance, o: CFrame)
	local brick = Enum.Material.Brick
	part(p, "Furnace", o * cf(0, 12, 0), v(23, 24, 17), rgb(115, 61, 45), brick, true)
	for _, s in { -1, 1 } do
		part(
			p,
			"Roof",
			o * cf(0, 25.9, 5 * s) * rot(s * 0.37, 0, 0),
			v(27, 1.3, 11.6),
			iron,
			Enum.Material.CorrodedMetal
		)
		part(p, "Flue", o * cf(10 * s, 15, 8.5), v(2.4, 31, 2.4), rust, metal)
		for j = 1, 3 do
			part(p, "Collar", o * cf(10 * s, j * 7, 8.5), v(2.9, 1, 2.9), iron, metal)
		end
		part(p, "Vent", o * cf(11.62 * s, 15, 0), v(0.48, 9, 13), iron, metal)
		for j = -2, 2 do
			part(p, "Hot slot", o * cf(11.9 * s, 15, j * 2.35), v(0.27, 6.8, 1.1), amber, glow)
		end
	end
	part(p, "Mouth", o * cf(0, 8, 8.8), v(14, 15, 1.4), iron, metal)
	part(p, "Heat", o * cf(0, 6, 9.55), v(11, 10, 0.44), rgb(255, 87, 28), glow)
	for j = -3, 3 do
		part(p, "Grate", o * cf(j * 1.6, 6, 10), v(0.7, 11, 0.7), iron, metal)
	end
	for j = 0, 3 do
		part(p, "Duct", o * cf(0, 17 + j * 1.8, 8.9), v(15, 0.8, 1), brass, metal)
	end
	local light = Instance.new("PointLight")
	light.Color = amber
	light.Range = 17
	light.Brightness = 1.6
	light.Parent = part(p, "Furnace light", o * cf(0, 6, 10.6), v(0.5, 0.5, 0.5), amber, glow)
end

local function crane(p: Instance, o: CFrame)
	local gold = rgb(212, 124, 39)
	for _, s in { -1, 1 } do
		local f = o * cf(s * 5, 0, 0)
		part(p, "Column", f * cf(0, 25, 0), v(2.5, 50, 5), iron, metal)
		part(p, "Girder", o * cf(17, 52 + s * 4, 0), v(76, 2, 7), gold, metal)
	end
	for i = 0, 6 do
		local side = if i % 2 == 0 then 1 else -1
		rod(p, o * v(5 * side, i * 7, 1), o * v(-5 * side, (i + 1) * 7, 1), 1.75, rust, metal)
		rod(p, o * v(-20 + 10 * i, 52 + 4 * side, 3), o * v(-10 + 10 * i, 52 - 4 * side, 3), 1.6, iron, metal)
	end
	part(p, "Cab", o * cf(-6, 43, 0), v(14, 10, 13), rust, metal)
	part(p, "Windshield", o * cf(-6, 44, 6.65), v(11, 4, 0.5), rgb(64, 127, 144), Enum.Material.Glass)
	part(p, "Carriage", o * cf(39, 48, 0), v(10, 4, 9), iron, metal)
	for _, s in { -1, 1 } do
		rod(p, o * v(39 + s * 3, 47, 0), o * v(39 + s * 3, 26, 0), 0.56, iron, metal)
	end
	part(p, "Hopper", o * cf(39, 23, 0), v(11, 8, 10), rust, metal)
	part(p, "Stripe", o * cf(39, 24, 0), v(11.3, 1.3, 10.3), gold, metal)
end
-- A second way up, made of straight walkable spans and level turning
-- platforms. The original ground approach remains open between the piers.
local function trestle(p: Instance, nodes: { Vector3 }, width: number, deck: Color3, accent: Color3, snow: boolean)
	local half = width / 2
	for i = 2, #nodes do
		local a, b = nodes[i - 1], nodes[i]
		-- Stop at the disc edge. An incline buried below a turn creates a step.
		local direction = ((b - a) * v(1, 0, 1)).Unit
		local inset = half + 1
		if i > 2 then
			a += direction * inset
		end
		if i < #nodes then
			b -= direction * inset
		elseif snow then
			b -= direction * 19
		end
		local distance = (b - a).Magnitude
		local path = CFrame.lookAt((a + b) * 0.5, b)
		part(
			p,
			"Walkable incline",
			path * cf(0, -0.73, 0),
			v(width, 1.5, distance + 0.9),
			deck,
			if snow then Enum.Material.Pavement else Enum.Material.WoodPlanks,
			true
		)
		for _, s in { -1, 1 } do
			local side = path * cf(s * (half - 0.6), 0, 0)
			part(p, "Rim", side * cf(0, -1.2, 0), v(1.7, 2.4, distance), iron, metal)
			part(p, "Reflector", side * cf(0, 0.12, 0), v(0.27, 0.12, distance), accent, glow)
			local gap = math.min(2, distance / 5)
			part(p, "Guard", side * cf(0, 2.65, 0), v(0.55, 0.68, distance - gap * 2), iron, metal, true)
			for j = 0, 4 do
				local f = side * cf(0, 0, (j / 4 - 0.5) * (distance - 2 * gap))
				part(p, "Stanchion", f * cf(0, 1.57, 0), v(0.55, 3.2, 0.55), iron, metal)
				if j % 2 == 0 then
					part(p, "Lamp", f * cf(0, 3.36, 0), v(0.83, 0.56, 0.83), accent, glow)
				end
			end
			if not snow then
				part(p, "Track", path * cf(s * 3.4, 0.19, 0), v(0.56, 0.38, distance), rust, metal)
			end
		end
		if i < #nodes then
			local f = cf(nodes[i])
			drum(p, f * cf(0, -1, 0), width + 4, 2, deck, metal, true)
			local ground = if not snow
				then 40
				elseif nodes[i].Z > -950 then 80
				elseif nodes[i].Z > -1100 then 100
				else 120
			-- Mount the upper traverses to the rock face. Keep the existing paths underneath clear.
			if snow and nodes[i].X > 0 then
				local center = nodes[i]
				local upper = center.Y > 200
				for _, side in { -1, 1 } do
					local tip = center + v(0, -3, side * 6)
					local anchor = if upper
						then v(center.X + side * 5, math.max(203, center.Y - 43), -1319)
						else v(center.X + side * 5, 120, center.Z + side * 5)
					rod(p, tip, anchor, 3.8, ash, metal)
					rod(p, tip, center - v(0, 6, 0), 2.3, iron, metal)
					if upper then
						local girder = v(anchor.X, center.Y - 6, anchor.Z)
						rod(p, tip, girder, 2.24, iron, metal)
						for j = 1, 3 do
							local low, high = tip:Lerp(anchor, j / 4), tip:Lerp(girder, j / 4)
							rod(p, low, high, 1.2, ash, metal)
							rod(p, high, tip:Lerp(anchor, (j + 1) / 4), 1.1, iron, metal)
						end
					else
						local foot = cf(anchor + v(0, 2, 0))
						drum(p, foot, 6, 5, ash, metal)
						drum(p, foot * cf(0, 2, 0), 6.2, 0.8, amber, metal)
					end
				end
				continue
			end
			local delta = b.Y - ground
			for _, s in { -1, 1 } do
				part(
					p,
					"Trestle",
					f * cf(s * half, -delta / 2 - 1, 0),
					v(2.4, delta + 2, 3.4),
					if snow then ash else rust,
					metal
				)
				rod(p, f * v(s * half, -3, 0), f * v(-s * half, -delta + 1, 0), 1.2, iron, metal)
			end
		end
	end
end

local function foundry(p: Instance)
	local y = World.Tiers[2].Surface.A + 2
	local a = cf(-620, y, -290) * rot(0, 1.13, 0)
	local b = cf(-780, y, -370) * rot(0, -0.4, 0)
	kiln(p, a)
	kiln(p, b)
	-- Wrapping the existing chimneys keeps the parkour stack to the south clear.
	for _, stack in { { -620, -290, 100 }, { -780, -370, 120 } } do
		local f = cf(stack[1], y, stack[2])
		for j = 0, 4 do
			drum(
				p,
				f * cf(0, 34 + j * (stack[3] - 38) / 4, 0),
				15.4,
				if j % 2 == 0 then 5 else 2,
				if j % 2 == 0 then rust else brass,
				metal
			)
		end
		local top = f * cf(0, stack[3] + 4, 0)
		drum(p, top, 19, 17, iron, metal)
		drum(p, top * cf(0, 8.75, 0), 16, 0.6, amber, glow)
		local vent = part(p, "Hot air", top * cf(0, 10, 0), v(2, 1, 2), iron)
		vent.Transparency = 1
		local smoke = Instance.new("Smoke")
		smoke.Size = 15
		smoke.Opacity = 0.25
		smoke.RiseVelocity = 9
		smoke.Color = rgb(126, 115, 106)
		smoke.Parent = vent
	end
	crane(p, cf(-710, y, -604) * rot(0, 0.36, 0))
	crane(p, cf(-540, y, -263) * rot(0, -2.61, 0))
	trestle(group(p, "Smelter loop"), {
		v(-553, y, -434),
		v(-596, y + 21, -389),
		v(-655, y + 34, -403),
		v(-715, y + 38, -414),
		v(-757, y + 30, -451),
		v(-738, y + 17, -519),
		v(-731, y, -609),
	}, 15, rgb(126, 87, 64), amber, false)
	-- Bays above the west boundary. The open courtyard stays playable below.
	for i = 0, 6 do
		local f = cf(-931, 57, -610 + i * 94) * rot(0, math.pi / 2, 0)
		local h = 38 + 13 * math.cos(i * 1.88)
		part(p, "Factory hall", f * cf(0, h / 2, 0), v(93, h, 23), rgb(130, 72, 54), Enum.Material.Brick)
		part(p, "Roof", f * cf(0, h, 1) * rot(0.12, 0, 0), v(95, 4, 27), iron, metal)
		for j = -2, 2 do
			local g = f * cf(18 * j, h - 12, 12)
			part(p, "Recess", g, v(15, 13, 1), iron, metal)
			part(
				p,
				"Kiln glow",
				g * cf(0, 0, 0.56),
				v(12, 9, 0.4),
				if (i + j) % 3 == 0 then rgb(127, 74, 45) else amber,
				if (i + j) % 3 == 0 then metal else glow
			)
			part(p, "Crossbar", g * cf(0, 0, 0.9), v(0.98, 10, 0.5), iron, metal)
		end
		if i % 2 == 0 then
			drum(p, f * cf(0, h + 18, 0), 13, 42, rust, metal)
			drum(p, f * cf(0, h + 38, 0), 15, 4, iron, metal)
		end
	end
end

local function quartz(p: Instance, o: CFrame, h: number, w: number, index: number)
	local dark = if index % 2 == 0 then rgb(110, 66, 182) else rgb(158, 82, 214)
	local lit = dark:Lerp(pink, 0.68)
	local near = o * cf(0, h * 0.49, 0)
	part(p, "Amethyst", near, v(w, h, w), dark, Enum.Material.Glass)
	local cap = h * 0.24
	for side = 0, 3 do
		local axis = o * rot(0, side * math.pi / 2, 0)
		local plane = part(
			p,
			"Facet",
			axis * cf(-w / 4, h * 0.98 + cap / 2, w / 4),
			v(w / 2, cap, w / 2),
			dark:Lerp(lit, 0.12 + 0.28 * side),
			Enum.Material.Glass
		)
		plane.Shape = Enum.PartType.CornerWedge
	end
	for _, s in { -1, 1 } do
		part(p, "Luminous seam", near * cf(s * w / 2, 0, w / 2), v(w * 0.054, h, w * 0.054), pink, glow)
	end
end

local function orchard(p: Instance, o: CFrame, scale: number)
	local trunk = rgb(75, 47, 83)
	rod(p, o.Position, o * v(0, 9 * scale, 0), 1.48 * scale, trunk, Enum.Material.Wood)
	for i = 0, 4 do
		local f = o * rot(0, 2.41 * i, 0)
		local tip = f * cf(4.8 * scale, scale * (10 + i * 1.38), 0)
		rod(p, f * v(0, 6 * scale, 0), tip.Position, scale, trunk, Enum.Material.Wood)
		puff(
			p,
			tip,
			v(12, 6, 10) * scale,
			if i % 2 == 0 then rgb(155, 76, 166) else rgb(223, 111, 205),
			Enum.Material.SmoothPlastic
		)
		puff(p, tip * cf(1, 2 * scale, 0), v(8, 4, 7) * scale, rgb(248, 156, 217), Enum.Material.SmoothPlastic)
	end
end

-- An eroded arch on the far lip of the gorge. Its open centre frames the
-- next snowy range. The footprint stays north of the crystal district and
-- well east of the trail, with no collision in the playable valley.
local function mineralRim(p: Instance, ball: (Vector3, number, Enum.Material) -> ())
	local rng = Random.new(3812)
	for _, s in { -1, 1 } do
		local east = s > 0
		for j = 0, 12 do
			local x = s * (600 + j * 24)
			local z = -748 - rng:NextNumber(2, 26)
			if east and math.abs(x - 726) < 94 then
				continue
			end
			local h = 41 + 29 * math.sin(1.1 * j + s) + rng:NextNumber(6, 23)
			local r = rng:NextNumber(21, 32)
			local base = v(x, 64, z)
			local cap = base + v(0, h - r * 0.68, 0)
			for k = 0, 3 do
				ball(
					base:Lerp(cap, k / 3),
					r * (1 - k * 0.07),
					if east then Enum.Material.Basalt else Enum.Material.Sandstone
				)
			end
			ball(cap + v(0, r * 0.26, 3), r * 0.61, if east then Enum.Material.Slate else Enum.Material.Rock)
			local root = cf(cap + v(0, r * 0.79, 4))
			if east and j % 2 == 1 then
				orchard(p, root, 1.36)
			elseif j % 3 ~= 2 then
				pine(p, root, rng:NextNumber(21, 36), false)
			else
				local f = root * rot(0, j * 0.3, -0.25)
				part(p, "Vein", f, v(14, 7, 10), if east then rgb(155, 104, 181) else rgb(156, 73, 43), stone)
			end
		end
	end
	local center = v(726, 89, -747)
	local function point(a: number): Vector3
		return center + v(82 * math.cos(a), 99 * math.sin(a) + 5 * math.sin(5 * a), -9 * math.sin(a * 3))
	end
	for j = 0, 26 do
		local a = math.pi * j / 26
		local at = point(a)
		local radius = 18 + 7 * math.cos(a) ^ 2 + 3.1 * math.sin(7 * a)
		ball(at, radius, Enum.Material.Basalt)
		ball(at + v(0, 4, 7), radius * 0.71, if j % 3 == 2 then Enum.Material.Rock else Enum.Material.Slate)
		if j % 2 == 1 then
			local dir = v(math.cos(a), math.sin(a), 0)
			local tip = at + dir * (radius - 4)
			local root = cf(tip) * rot(0, 0, a - math.pi / 2)
			if j == 11 or j == 17 or j == 7 then
				orchard(p, cf(at + v(0, radius - 3, 4)), 1)
			else
				quartz(p, root * rot(0, j * 0.64, 0), rng:NextNumber(14, 35), 6.2, j)
			end
		end
	end
	for _, side in { -1, 1 } do
		local foothold = center + v(side * 82, -22, 0)
		ball(foothold, 31, Enum.Material.Basalt)
		for j = -2, 2 do
			local f = cf(foothold + v(j * 6, 7, 22)) * rot(0, j * 2.7, -0.21 * j)
			quartz(p, f, 48 - 13 * math.abs(j), 8, j)
		end
	end
end

local function crystalVale(p: Instance, nativeTerrain: boolean)
	local y = World.Tiers[3].Surface.A + 2
	-- Open-sided hoist at the first canyon, framing both directions of travel.
	for _, x in { 553, 608 } do
		local o = cf(x, y, -560)
		for _, s in { -1, 1 } do
			local f = o * cf(0, 0, s * 11)
			part(p, "Anchor", f * cf(0, 3, 0), v(7, 8, 7), ash, stone)
			part(p, "Support", f * cf(0, 15, 0), v(4, 30, 4), iron, metal)
			part(p, "Signal", f * cf(0, 16, -2.06 * s), v(1.25, 14, 0.2), pink, glow)
			rod(p, f * v(0, 19, 0), o * v(0, 28, 3 * s), 2.2, rust, metal)
		end
		part(p, "Hoist", o * cf(0, 30, 0), v(9, 4, 31), iron, metal)
		part(p, "Headlamp", o * cf(0, 27.8, 0), v(4, 0.6, 10), mint, glow)
	end
	for _, s in { -1, 1 } do
		part(p, "Crane rail", cf(580.5, y + 32, -560 + s * 9), v(66, 1.8, 2.4), rust, metal)
	end
	for i, canyon in World.Canyons do
		for j = 0, 12 do
			local z = -599 + 49 * j
			local open = true
			for _, cross in canyon.Bridges do
				if math.abs(z - cross) < 21 then
					open = false
				end
			end
			if open then
				local s = if j % 2 == 0 then -1 else 1
				local f = cf(canyon.X + s * 16, y - 2, z) * rot(0, j * 0.48, 0)
				for k = -1, 1 do
					local t = f * cf(k * 3.6, 0, 0) * rot(0, 0, -0.36 * k)
					quartz(p, t, if k == 0 then 23 + 8 * math.sin(1.7 * j) else 12, 4.2, i + j + k)
				end
				if j % 3 == 1 then
					orchard(p, cf(canyon.X - s * 18, y - 1, z), 1.26)
				end
			end
		end
	end
	-- Coloured blossoms on the rim, clear of the playable bridge.
	for j = 0, 7 do
		local x = 614 + j * 39
		local f = cf(x, 90, -710)
		orchard(p, f, 1.48 + 0.31 * math.sin(j * 1.7))
	end
	for j = 0, 6 do
		local z = -626 + j * 102
		local yRoot = 92
		if nativeTerrain then
			-- The outer rim runs well above the mesa. Read the actual newly written column.
			local cell = Region3.new(v(932, 64, z), v(936, 192, z + 1)):ExpandToGrid(4)
			local _, occupancy = workspace.Terrain:ReadVoxels(cell, 4)
			for k = #occupancy[1], 1, -1 do
				local depth = occupancy[1][k][1]
				if depth > 0.35 then
					yRoot = 64 + 4 * (k - 1 + depth) - 3
					break
				end
			end
		end
		local f = cf(933, yRoot, z)
		orchard(p, f, 1.6)
	end
end

local function crag(p: Instance, o: CFrame, h: number, w: number)
	local rock = o * rot(0.054, 0.28, 0.094)
	part(p, "Bedrock", rock * cf(0, 0.4 * h, 0), v(w, h, w * 0.83), ash, stone)
	part(
		p,
		"Snow shelf",
		rock * cf(0, h * 0.9, 0),
		v(w * 1.04, math.max(1.7, h * 0.12), w * 0.88),
		white,
		Enum.Material.Snow
	)
	K.wedge(
		p,
		rock * cf(0, 0.34 * h, 0.59 * w) * rot(0, math.pi, 0),
		v(w * 0.8, 0.87 * h, w * 0.52),
		rgb(104, 132, 165),
		stone
	)
end

local function lookout(p: Instance)
	local o = cf(-366, 203, -1208)
	crag(p, cf(-371, 119, -1217), 84, 39)
	crag(p, cf(-390, 117, -1198), 46, 28)
	drum(p, o * cf(0, -5, 0), 34, 7, iron, metal)
	drum(p, o * cf(0, -2.8, 0), 39, 1, mint, glow)
	drum(p, o * cf(0, -1.2, 0), 40, 2.4, white, metal, true)
	K.rim(p, o * cf(0, 0.06, 0), 12, 0.1, 0.7, 20, ash, metal)
	for i = 2, 15 do
		local a, b = o * rot(0, i * math.pi / 9, 0), o * rot(0, (i + 1) * math.pi / 9, 0)
		rod(p, a * v(0, 3, 19), b * v(0, 3, 19), 0.46, iron, metal)
		part(p, "Fence", a * cf(0, 1.52, 19), v(0.58, 3.35, 0.58), ash, metal, true)
		if i % 2 == 0 then
			part(p, "Marker", a * cf(0, 3.54, 19), v(0.9, 0.68, 0.9), mint, glow)
		end
	end
	local mast = o * cf(-9, 0, -8)
	drum(p, mast * cf(0, 2, 0), 8, 4, iron, metal)
	drum(p, mast * cf(0, 14, 0), 2, 22, white, metal)
	drum(p, mast * cf(0, 25, 0), 2.5, 2, amber, glow)
	K.rim(p, mast * cf(0, 17, 0), 6, 0.54, 0.65, 14, mint, glow)
	-- The optical axis faces the actual research campus.
	local eye = o * v(10, 4, 9)
	local view = CFrame.lookAt(eye, v(0, 26, 0))
	drum(p, cf(eye - v(0, 2, 0)), 1.6, 4, iron, metal)
	for i = 1, 3 do
		local f = view * cf(0, 0, 3.9 - 2 * i) * rot(math.pi / 2, 0, 0)
		drum(p, f, i * 0.68 + 0.68, 2.1, if i == 2 then white else iron, metal)
	end
	drum(p, view * cf(0, 0, -3.22) * rot(math.pi / 2, 0, 0), 2.12, 0.23, mint, glow)
end

-- The high road winds along the north face entirely inside the final terrace.
-- Its supports run back into the cliff instead of crossing the playable floor.
local function summitRoad(p: Instance, nativeTerrain: boolean)
	local route = {
		v(300, 122, -1127),
		v(215, 149, -1128),
		v(124, 178, -1133),
		v(103, 186, -1176),
		v(206, 216, -1177),
		v(315, 252, -1179),
		v(328, 261, -1227),
		v(237, 291, -1231),
		v(157, 316, -1230),
		v(84, 335, -1228),
	}
	trestle(group(p, "Observatory walk"), route, 16, white, amber, true)
	local terminal = cf(route[#route])
	if not nativeTerrain then
		-- Stepped snowfields recede behind the three traverses. Preserve the outpost below.
		for i = 0, 11 do
			local x = 63 + 25 * i
			local h = 334 - i * 7.9 + 5 * math.sin(1.6 * i)
			local base = if i >= 2 and i <= 6 then 197 else 116
			local rear = cf(x, base, -1298 + 5 * math.cos(1.43 * i))
			local height = h - base
			local f = rear * rot(-0.02, 0.07 * math.sin(i), 0.07 * math.cos(i))
			part(p, "North face", f * cf(0, height / 2, 0), v(38, height, 74), rgb(86, 111, 147), stone)
			part(p, "Rime", f * cf(0, height, 0), v(41, 9, 76), white, Enum.Material.Snow)
			local ledge = cf(x, h - 27, -1258)
			part(p, "Buttress", ledge * rot(-0.13, i * 0.04, 0.21), v(35, 51, 24), ash, stone)
			part(
				p,
				"Ice shelf",
				ledge * cf(0, 23, 0) * rot(0, i * 0.04, 0.21),
				v(36, 5, 26),
				ice,
				Enum.Material.Glacier
			)
			if i % 3 == 2 then
				pine(p, ledge * cf(3, 24, 1), 20, true)
			end
			if i > 0 and i < 10 then
				local y = 179 + (i - 1) * 7.5
				local shelf = cf(x, y, -1207) * rot(0, 0.04, 0.17)
				part(p, "Hanging rock", shelf * cf(0, -14, 0), v(33, 31, 26), rgb(104, 129, 160), stone)
				part(p, "Snow", shelf, v(35, 4, 27), white, Enum.Material.Snow)
				rod(p, shelf * v(0, -26, 5), v(x, y - 48, -1261), 6, ash, stone)
				if i % 2 == 1 then
					pine(p, shelf * cf(0, 1, 1), 19, true)
				end
			end
		end
	end
	-- Portal and padded outer rail of the final viewing gallery.
	drum(p, terminal * cf(0, -7, 0), 33, 11, ash, metal)
	drum(p, terminal * cf(0, -3.3, 0), 39, 1.3, mint, glow)
	drum(p, terminal * cf(0, -1.25, 0), 40, 2.5, white, metal, true)
	K.rim(p, terminal * cf(0, 0.06, 0), 12.8, 0.11, 1.2, 24, iron, metal)
	for j = 0, 23 do
		if j >= 4 and j <= 8 then
			continue
		end
		local f = terminal * rot(0, j * math.pi / 12, 0) * cf(0, 0, 18.9)
		part(p, "Glass", f * cf(0, 1.5, 0), v(5.1, 3, 0.42), ice, Enum.Material.Glass, true).Transparency = 0.56
		part(p, "Handrail", f * cf(0, 3.2, 0), v(5.1, 0.45, 0.5), iron, metal)
		if j % 2 == 1 then
			part(p, "Bollard", f * cf(0, 1.73, 0), v(0.65, 3.52, 0.67), ash, metal)
		end
	end
	-- Optical lab reached by the last turn, with panoramic windows over the valley.
	local lab = terminal * cf(0, 0, -29)
	part(p, "Polar lab", lab * cf(0, 10, 0), v(36, 27, 22), iron, metal)
	part(p, "Polar glass", lab * cf(0, 13, 0), v(36.5, 11, 22.7), rgb(45, 133, 164), Enum.Material.Glass)
	part(p, "Eaves", lab * cf(0, 23, 0), v(41, 3, 26), white, metal)
	for j = -2, 2 do
		part(p, "Rib", lab * cf(j * 8, 12, 11.7), v(1.6, 22, 1.6), white, metal)
	end
	part(p, "Light bar", lab * cf(0, 20, 12), v(35, 0.8, 1.2), mint, glow)
	K.badge(p, lab * cf(0, 11, 12.7), Vector2.new(23, 5), "SUMMIT   /   04", white, iron)
	local dome = cf(0, 347, -1292)
	drum(p, dome * cf(0, 34, 0), 78, 17, rgb(37, 111, 157), Enum.Material.Glass)
	for _, h in { 8, 47, 56 } do
		K.rim(p, dome * cf(0, h, 0), 41, 2.2, 2.3, 24, if h == 47 then mint else white, if h == 47 then glow else metal)
	end
	for i = 1, 16 do
		local f = dome * rot(0, i * math.pi / 8, 0)
		for j = 1, 4 do
			local a, b = (j - 1) * 0.34, j * 0.34
			rod(
				p,
				f * v(0, 66 + 37.4 * math.sin(a), 37.4 * math.cos(a)),
				f * v(0, 66 + 37.4 * math.sin(b), 37.4 * math.cos(b)),
				1.6,
				ash,
				metal
			)
		end
	end
	-- A smaller mast makes the beacon readable above the halo.
	drum(p, dome * cf(0, 121, 0), 1.7, 30, ash, metal)
	drum(p, dome * cf(0, 136, 0), 3.7, 3.2, amber, glow)
end

-- Fractures, hanging ice and ribbons of snow break up the bare north face.
-- All of this layer stays behind the surface routes and the polar station.
local function hangingGlacier(p: Instance, nativeTerrain: boolean)
	if not nativeTerrain then
		local rng = Random.new(1186)
		for i = -10, 16 do
			local x = i * 19
			local height = if x < 0 then math.max(155, 337 + x * 1.04) elseif x < 64 then 341 else 331 - (x - 64) * 0.327
			local floor = if x > 97 and x < 239 then 207 else 122
			local front = if x < 64 then -1263 else -1256
			local h = height - floor
			if h < 30 then
				continue
			end
			local lean = rng:NextNumber(-0.25, 0.25)
			local base = cf(x, floor, front)
			local width = rng:NextNumber(23, 36)
			local edge = base * cf(0, h * 0.41, 0) * rot(-0.068, lean, lean * 0.55)
			local slate = rgb(76, 99, 126):Lerp(ash, rng:NextNumber(0, 1))
			part(p, "Cleavage", edge, v(width, h * 0.93, 24), slate, Enum.Material.Rock)
			for j = 1, 3 do
				local y = h * (0.2 * j + 0.12) + rng:NextNumber(-12, 10)
				local f = base * cf(0, y, 8) * rot(-0.11, 0, 0.24 * math.sin(1.7 * i + j))
				local w = width * rng:NextNumber(0.52, 1.3)
				K.wedge(p, f * rot(0, math.pi, 0), v(w, 18, 19), rgb(119, 149, 179), stone)
				part(
					p,
					"Snow pocket",
					f * cf(0, 9, 0),
					v(w + 1, 2.7, 16),
					if j == 1 then ice else white,
					Enum.Material.Snow
				)
				if j == 3 and i % 3 == 0 then
					pine(p, f * cf(0, 10, 0), 15, true)
				end
			end
			local lip = base * cf(0, h * 0.89, 6) * rot(0, 0, 0.19 * math.cos(i * 1.27))
			K.wedge(p, lip * rot(0, math.pi, 0), v(width + 5, 0.25 * h, 26), white, Enum.Material.Snow)
		end
	end
	-- Thin blue ice streams collect on two separate ledges west of the dome.
	for layer = 1, 2 do
		local x = if layer == 1 then -57 else -66
		local top = if layer == 1 then 273 else 212
		local bottom = if layer == 1 then 208 else 136
		local z = if layer == 1 then -1241 else -1232
		local w = if layer == 1 then 3.2 else 4.5
		for i = -3, 3 do
			local h = top - bottom + 5 * math.cos(i * 1.79)
			local f = cf(x + i * w, top - h / 2, z + 2 * math.cos(1.6 * i)) * rot(-0.075, 0, 0.019 * math.sin(i))
			part(
				p,
				"Blue ice",
				f,
				v(w + 1, h, 6),
				if i % 2 == 0 then rgb(125, 194, 225) else ice,
				Enum.Material.Glacier
			)
			local ribbon = f * cf(-0.3, h * 0.05, 3.2)
			part(p, "Ice trace", ribbon, v(0.64, h * 0.88, 0.26), white, glow).Transparency = 0.46
			puff(p, cf(x + i * w, bottom + 1, z + 4), v(10, 6, 9), white, Enum.Material.Snow)
		end
		part(p, "Spillway", cf(x, bottom - 3, z - 6), v(w * 9, 8, 24), ice, Enum.Material.Glacier)
	end
end

local function highPass(p: Instance, nativeTerrain: boolean)
	hangingGlacier(group(p, "Icefall"), nativeTerrain)
	summitRoad(group(p, "Observatory serpentine"), nativeTerrain)
	-- The first span clears the first terrace lip. High spans leave all existing ramps in place.
	trestle(group(p, "Northwest ascent"), {
		v(-346, 82, -878),
		v(-375, 107, -947),
		v(-344, 130, -1019),
		v(-374, 154, -1087),
		v(-332, 178, -1150),
		v(-366, 203, -1208),
	}, 16, ice, mint, true)
	lookout(p)
	for _, s in { -1, 1 } do
		if not nativeTerrain then
			local base = cf(424 * s, 76, if s == 1 then -1264 else -959) * rot(0, -s * math.pi / 2, 0)
			ridge(p, base, 7, 44, 31, { 74, 140, 165, 99, 132, 171, 127, 99 }, ash, white, 376 + s)
		end
		for j = 0, 8 do
			local z = -963 - j * 31
			local y = if z > -1100 then 100 else 120
			local f = cf((if s < 0 then -394 else 382) + 4 * math.cos(j), y, z)
			crag(p, f, 18 + 13 * math.cos(1.88 * j), 21)
			pine(p, f * cf(-s * 5, 0, 11), 19 + 12 * math.sin(1.7 * j) ^ 2, true)
		end
		for i, key in
			{
				{ 48, -954, 80 },
				{ 202, -954, 80 },
				{ 277, -952, 80 },
				{ 93, -1102, 100 },
				{ 229, -1103, 100 },
				{
					308,
					-1102,
					100,
				},
			}
		do
			local o = cf(key[1] * s, key[3], key[2])
			crag(p, o, 28 + 7 * math.sin(i), 32)
			pine(p, o * cf(15, 0, 14), 22 + 9 * math.cos(i), true)
			pine(p, o * cf(4, 0, 19), 12 + 7 * math.cos(i + 1), true)
		end
	end
end

local function riverbanks(p: Instance)
	local rng = Random.new(514)
	for _, s in { -1, 1 } do
		for _, x in { -283, -243, -198, -123, -78, -44, 57, 86, 195, 222, 279, 307 } do
			local o = cf(x, 1.15, -382 + s * 11)
			local f = o * rot(0, if s == 1 then 0 else math.pi, 0)
			for j = -1, 1 do
				local h = rng:NextNumber(2.3, 6.1)
				local rock = f * cf(j * 5, -1.85, rng:NextNumber(-2, 2)) * rot(-0.15, rng:NextNumber(-0.4, 0.4), 0.18)
				local width = 7.6 + 1.25 * math.sin(1.87 * x + j)
				local hue = rgb(90, 102, 107):Lerp(if x < 0 then rust else ice, 0.12 + 0.12 * math.cos(x + j))
				puff(p, rock, v(width, h * 1.13, 7.8), hue, Enum.Material.Rock)
				puff(
					p,
					rock * cf(0, h * 0.42, 0.24),
					v(width * 0.83, h * 0.37, 5.9),
					rgb(102, 146, 56),
					Enum.Material.Grass
				)
				Flora.tuft(p, f * cf(5 * j, 1, 3), 1.85, j + 4, j == 0)
			end
			if x % 3 == 0 then
				Flora.tree(p, f * cf(0, -0.5, 7), rng:NextNumber(18, 30), rgb(126, 161, 53))
			elseif x % 2 == 0 then
				pine(p, f * cf(3, 0, 6), rng:NextNumber(16, 25), false)
			end
			for i = 1, 3 do
				local f2 = f * cf(i * 4 - 7, -2.24, -3 - i % 2) * rot(0, 0.18 * math.cos(i), 0)
				puff(p, f2, v(5, 0.36, 1.65), rgb(182, 238, 238), Enum.Material.Ice).Transparency = 0.36
			end
		end
	end
end

type Ball = (Vector3, number, Enum.Material) -> ()
type Clearance = (Vector3, number) -> boolean
-- Only shape the generated floor after spawns have been placed. Nothing here
-- consumes the gameplay RNG. Test the whole hazard footprint, including long vents.
local function safeShelf(at: Vector3, r: number, clear: Clearance): boolean
	if clear(at, r + 10) then
		return false
	end
	for _, h in World.Hazards do
		local dx = at.X - math.clamp(at.X, h.Min[1], h.Max[1])
		local dz = at.Z - math.clamp(at.Z, h.Min[3], h.Max[3])
		if dx * dx + dz * dz < (r + 6) ^ 2 then
			return false
		end
	end
	for _, zone in World.BossArenas do
		if (v(zone.Center[1], at.Y, zone.Center[3]) - at).Magnitude < zone.Radius + r + 11 then
			return false
		end
	end
	return true
end

-- Irregular outcrops are built from overlapping terrain volumes instead of
-- hundreds of collidable props. A lower skirt makes each one meet its floor.
local function hummock(ball: Ball, pos: Vector3, r: number, h: number, m: Enum.Material, cap: Enum.Material)
	ball(pos - v(0, r * 0.32, 0), r, m)
	if h > r then
		ball(pos + v(0, h * 0.32, 0), r * 0.83, m)
	end
	ball(pos + v(0, h - r * 0.64, 0), r * 0.64, cap)
end

local function shelves(p: Instance, ball: Ball, clear: Clearance)
	local rng = Random.new(57211)
	-- Open rows correspond to the entry, research bridges and south exits.
	for _, s in { -1, 1 } do
		local east = s == 1
		local y = if east then 66 else 42
		local mat = if east then Enum.Material.Slate else Enum.Material.Sandstone
		local cap = if east then Enum.Material.Basalt else Enum.Material.Rock
		for i = 0, 18 do
			local z = -648 + i * 39
			local r = rng:NextNumber(27, 46)
			local h = if east then rng:NextNumber(42, 72) else rng:NextNumber(19, 31)
			local x = (919 + r * 0.58) * s
			hummock(ball, v(x, y, z), r, h, mat, cap)
			if east and i % 3 == 0 then
				quartz(p, cf(x, y + h - 4, z) * rot(0, i, 0.25), 32, 8, i)
			end
		end
		local rows = if east
			then { -604, -514, -416, -365, -283, -157, -44, 55 }
			else { -602, -494, -347, -265, -192, -68, 12, 70 }
		for i, z in rows do
			for j = 0, 8 do
				local x = 477 + j * 50 + rng:NextNumber(-14, 14)
				local z0 = z + rng:NextNumber(-12, 12)
				local at = v(x * s, y, z0)
				local r = rng:NextNumber(12, 24)
				if east then
					if z0 < -358 and z0 > -630 and (x > 770 or z0 < -482) then
						continue
					end
					if math.abs(x - 580) < 27 + r or math.abs(x - 750) < 27 + r or x < 526 and z0 < -477 then
						continue
					end
				elseif
					(x > 529 and x < 779 and z0 < -373)
					or math.abs(z0 + 540) < r + 16
					or (x < 540 and z0 < -350)
				then
					continue
				end
				if not safeShelf(at, r, clear) then
					continue
				end
				local h = r * rng:NextNumber(0.82, 1.58)
				hummock(ball, at, r, h, mat, cap)
				local tip = cf(at + v(0, h - 2.8, 0))
				if east then
					if (i + j) % 3 == 0 then
						orchard(p, tip, 1.16)
					else
						quartz(p, tip * rot(0, j, 0.13), h * 0.88, 5, j)
						quartz(p, tip * cf(3, 0, 1) * rot(0, i, -0.5), h * 0.48, 3, i)
					end
				else
					local slag = tip * rot(0, j, 0.12)
					part(p, "Ore bed", slag, v(r, 5, r * 0.86), rgb(109, 68, 57), stone)
					part(
						p,
						"Iron oxide",
						slag * cf(0, 2.4, 0),
						v(r + 0.2, 0.95, r * 0.87),
						rust,
						Enum.Material.CorrodedMetal
					)
					if j % 2 == 0 then
						pine(p, tip * cf(2, 2, 0), 17, false)
					end
				end
			end
		end
	end
	-- Windward snow shoulders and little groups of fir on all three terraces.
	for i = 0, 2 do
		local y = 82 + i * 20
		for _, x in { -285, -210, -74, 41, 95, 199, 266, 357 } do
			local z = if i == 0 then -883 elseif i == 1 then -1058 else -1216
			if i == 1 and math.abs(math.abs(x) - 150) < 70 then
				continue
			end
			if i == 2 and (x < -309 or x > 90) then
				continue
			end
			local at = v(x, y, z + rng:NextNumber(-6, 6))
			local r = rng:NextNumber(13, 21)
			if not safeShelf(at, r, clear) then
				continue
			end
			local h = r * rng:NextNumber(0.82, 1.54)
			hummock(ball, at, r, h, Enum.Material.Rock, Enum.Material.Snow)
			local tip = cf(at + v(0, h - 2, 0))
			pine(p, tip, 23 + i * 6, true)
			pine(p, tip * cf(7, -4, 4), 13, true)
		end
	end
end

-- A worn loading track from the western gate and a quartz-paved procession
-- linking the two eastern research bridges. These strips do not affect movement.
local function track(p: Instance, nodes: { Vector3 }, east: boolean)
	local hue = if east then rgb(114, 89, 145) else rgb(131, 83, 56)
	for j = 2, #nodes do
		local a, b = nodes[j - 1], nodes[j]
		local dist = (b - a).Magnitude
		local axis = CFrame.lookAt((a + b) * 0.5, b)
		local length = dist + 3
		part(
			p,
			"Roadbed",
			axis * cf(0, -0.21, 0),
			v(16, 0.55, length),
			hue,
			if east then Enum.Material.Cobblestone else Enum.Material.Ground
		)
		for _, s in { -1, 1 } do
			local edge = axis * cf(if east then s * 7.7 else s * 3.1, 0.12, 0)
			part(p, "Edge", edge, v(0.53, 0.18, length), if east then rgb(193, 161, 211) else iron, metal)
		end
		local pieces = math.max(1, math.floor(dist / 7))
		for i = 1, pieces do
			local f = axis * cf(0, 0, (i - 0.5 - pieces / 2) * dist / pieces)
			if not east then
				part(p, "Sleeper", f * cf(0, 0.07, 0), v(9, 0.15, 1.42), rgb(89, 58, 47), Enum.Material.WoodPlanks)
			elseif i % 2 == 1 then
				part(p, "Quartz inlay", f * cf(6.6, 0.1, 0), v(0.45, 0.14, 3.8), pink, glow)
			end
		end
	end
end

local function routes(p: Instance)
	local freight = {
		v(-527, 42, -510),
		v(-562, 42, -515),
		v(-593, 42, -486),
		v(-591, 42, -453),
		v(-553, 42, -434),
	}
	track(p, freight, false)
	track(p, { v(593, 66, -560), v(664, 66, -574), v(718, 66, -555), v(721, 66, -502), v(737, 66, -480) }, true)
	track(p, { v(763, 66, -480), v(783, 66, -453), v(820, 66, -437), v(872, 66, -401), v(870, 66, -352) }, true)
end

-- The shore curls around the landing. The axis from the pier to the helix,
-- the forest trail and the radio outcrop all remain open.
local function harbour(p: Instance, ball: Ball, clear: Clearance)
	local porcelain = rgb(213, 225, 222)
	local teal = rgb(22, 122, 136)
	local wood = Enum.Material.WoodPlanks
	local rng = Random.new(8824)
	for _, s in { -1, 1 } do
		for i = 0, 7 do
			local x = (35 + 16 * i) * s
			local z = 311 - 0.61 * i * i + 8 * math.cos(i * 1.6 + s)
			local radius = rng:NextNumber(13, 19)
			local h = if i < 2 then 7 else rng:NextNumber(9, 24)
			local base = v(x, -4, z)
			hummock(ball, base, radius, h, Enum.Material.Rock, Enum.Material.Grass)
			local cap = cf(base + v(0, h - 2, 0))
			if i > 1 and i % 2 == 0 then
				Flora.tree(p, cap, if i == 4 then 26 else 15, rgb(133, 159, 55))
			elseif i % 2 == 1 then
				Flora.tuft(p, cap * cf(0, 1.8, 0), 4.8, i, true)
			end
			local toe = cf(x, -3.6, z + radius * 0.85)
			part(p, "Tide rock", toe * rot(0.31, i, -0.36), v(15, 9, 13), rgb(95, 99, 102), Enum.Material.Rock)
			local foam = puff(p, toe * cf(1, 0.19, 8), v(17, 0.42, 3.8), rgb(183, 234, 228), Enum.Material.Ice)
			foam.Transparency = 0.36
			foam.CastShadow = false
		end
		-- Cantilevered promenades, with a gap at the central ramp.
		for i = 0, 6 do
			local f = cf(0, 2, 254) * rot(0, s * (0.39 + i * 0.185), 0) * cf(0, 0, 35)
			part(p, "Promenade", f * cf(0, -0.85, 0), v(8.7, 2.4, 16), rgb(143, 147, 154), Enum.Material.Pavement, true)
			part(p, "Sea wall", f * cf(0, -2.36, 8.05), v(8.4, 7.7, 1.45), porcelain, Enum.Material.Concrete)
			part(p, "Fascia", f * cf(0, 0.1, 8.93), v(8.25, 1.3, 0.4), iron, metal)
			if i % 2 == 0 then
				part(p, "Inset", f * cf(0, 0.25, 9.21), v(5.2, 0.48, 0.2), mint, glow)
			end
			part(p, "Baluster", f * cf(-s * 3.86, 2.2, 7.8), v(0.5, 3.7, 0.5), iron, metal)
			for _, h in { 2.26, 3.87 } do
				part(p, "Rail", f * cf(0, h, 7.8), v(8.16, 0.42, 0.53), iron, metal, true)
			end
		end
		local mast = cf(s * 18, 2.6, 289)
		drum(p, mast * cf(0, 1, 0), 4.3, 2, iron, metal)
		drum(p, mast * cf(0, 10, 0), 0.58, 20, porcelain, metal)
		part(p, "Signal", mast * cf(0, 20, 0), v(1, 1, 1), mint, glow)
		part(p, "Pennant", mast * cf(3 * s, 13, 0), v(5.8, 12, 0.24), teal, Enum.Material.Fabric)
		part(p, "Edge", mast * cf(3 * s, 7.2, 0), v(5.85, 0.55, 0.33), brass, metal)
		for j = -3, 3 do
			for _, sign in { -1, 1 } do
				local x = 3 * s + 1.6 * sign * math.sin(1.11 * j)
				local x2 = 3 * s + 1.6 * sign * math.sin(1.11 * (j + 1))
				rod(p, mast * v(x, 12.5 + j, 0.18), mast * v(x2, 13.5 + j, 0.18), 0.25, porcelain, glow)
			end
		end
	end

	-- Salt-stunted trees on the two outer headlands; keep the approach to the radio mast open.
	for i = 0, 5 do
		local x = -282 + 26 * i
		local z = if i < 2 then 216 + i * 28 else 283
		local size = if i < 2 then 18 else 15
		if not safeShelf(v(x, 0, z), size, clear) then
			continue
		end
		hummock(ball, v(x, -5, z), size, size + 2, Enum.Material.Rock, Enum.Material.Grass)
		pine(p, cf(x, size - 5, z), 20 + 5 * math.sin(i), false)
	end
	for _, s in { -1, 1 } do
		for j = 0, 8 do
			local x = (186 + 26 * j) * s
			local z = 81 + 9 * math.sin(j * 1.8)
			local h = 17 + 15 * math.cos(j * 2.7) ^ 2
			hummock(ball, v(x, -6, z), 24, h, Enum.Material.Rock, Enum.Material.LeafyGrass)
			local f = cf(x, h - 9, z)
			if j % 3 == 0 then
				Flora.tree(p, f, 22, rgb(92, 138, 69))
			else
				pine(p, f, h * 1.12, false)
			end
		end
	end

	-- Survey cutter at the floating dock, built from the same material palette as the labs.
	local boat = cf(32, -2.8, 352) * rot(0, -0.07, 0)
	part(p, "Hull", boat * cf(0, 0.1, 0), v(12, 5, 27), iron, metal, true)
	part(p, "Deck", boat * cf(0, 2.51, 0), v(12.7, 0.8, 27), porcelain, metal, true)
	for _, s in { -1, 1 } do
		part(p, "Flank", boat * cf(s * 5.96, 2, 0), v(1, 1.7, 27), teal, metal)
		part(p, "Reflector", boat * cf(s * 6.53, 2.28, 1), v(0.16, 0.34, 22), mint, glow)
		local prow = boat * cf(s * 3, 0, -17.5) * rot(0, -s * math.pi / 2, 0)
		K.wedge(p, prow * rot(0, 0, s * math.pi / 2), v(5, 8, 6), iron, metal)
		for j = 0, 2 do
			drum(
				p,
				boat * cf(6.39 * s, 1.78, 10 - j * 7) * rot(0, 0, math.pi / 2),
				2.85,
				1.14,
				iron,
				Enum.Material.Rubber
			)
		end
	end
	part(p, "Cabin", boat * cf(0, 5.15, -3), v(8, 5.5, 10), porcelain, metal, true)
	part(p, "Wraparound glass", boat * cf(0, 7.5, -3), v(8.35, 3.58, 10.35), rgb(28, 92, 122), Enum.Material.Glass)
	part(p, "Canopy", boat * cf(0, 9.45, -3), v(10, 0.74, 12), teal, metal)
	part(p, "Antenna", boat * cf(0, 12, -2), v(0.38, 6, 0.38), iron, metal)
	drum(p, boat * cf(0, 14.95, -2), 1.26, 1.1, amber, glow)
	for i = 0, 2 do
		local box = boat * cf(-3 + i * 3, 4.6, 7)
		part(p, "Samples", box, v(2.94, 3.2, 4), if i == 1 then brass else teal, wood)
		part(p, "Latch", box * cf(0, 0.2, 0), v(3, 0.4, 4.1), iron, metal)
	end
end

local function gorge(p: Instance, ball: Ball, clear: Clearance)
	local rng = Random.new(3931)
	-- Conifer stands along the lip of the viaduct, with a window to the main fall.
	for _, s in { -1, 1 } do
		for i = 0, 13 do
			local x = (89 + 22 * i) * s
			local z = -626 + rng:NextNumber(-3, 6)
			local h = rng:NextNumber(12, 39)
			local at = v(x, 17, z)
			if not safeShelf(at, 16, clear) then
				continue
			end
			hummock(ball, at, 19, h, Enum.Material.Rock, Enum.Material.Grass)
			local cap = cf(at + v(0, h - 2, 0))
			if i % 2 == 1 then
				pine(p, cap, 23, false)
			end
			if i % 3 == 0 then
				Flora.tree(p, cap, rng:NextNumber(18, 27), rgb(119, 152, 52))
			end
		end
		for j = 0, 10 do
			local x = (68 + 27 * j) * s
			local z = if s < 0 then -557 + 14 * math.cos(j * 2.35) else -476 - 61 * math.sin(1.7 * j) ^ 2
			local at = v(x, 17, z)
			local r = rng:NextNumber(11, 18)
			if not safeShelf(at, r, clear) or (s < 0 and j >= 8) then
				continue
			end
			hummock(ball, at, r, 14, Enum.Material.Rock, Enum.Material.LeafyGrass)
			local crown = cf(x, 29, z)
			Flora.tree(p, crown, rng:NextNumber(21, 37), if j % 2 == 0 then rgb(126, 161, 46) else rgb(83, 131, 43))
			Flora.tuft(p, crown * cf(6, -1, 1), 3, j, true)
		end
	end
	-- Lower flanks of the two overhanging industrial and geode shelves.
	for _, s in { -1, 1 } do
		for i = 0, 8 do
			local x = s * (196 + 23 * i)
			local r = 26 + 6 * math.cos(1.4 * i)
			local z = -746 - 6 * math.sin(i * 1.35)
			local h = 38 + 5 * i + 13 * math.cos(i * 2.35)
			local o = cf(x, h, z)
			local tone = if s < 0 then rgb(124, 83, 60) else rgb(97, 77, 120)
			part(
				p,
				"Spur",
				o * cf(0, -h / 2, 0) * rot(-0.19, i * 0.16, 0.13),
				v(r + 14, h + 11, r + 8),
				tone,
				Enum.Material.Rock
			)
			part(p, "Terrace", o * rot(0.09, 0, 0.14), v(r + 9, 6, r + 4), rgb(79, 125, 66), Enum.Material.Grass)
			if i % 3 ~= 2 then
				pine(p, o * cf(-4, 1, 7), 16 + 10 * math.sin(i) ^ 2, false)
			end
			if s > 0 and i % 2 == 1 then
				quartz(p, o * rot(0, 0, 0.29), 26, 5, i)
			end
		end
	end
	-- Smoke plumes mark the steelworks from across the valley.
	for i = 1, 2 do
		local tip = cf(-390 + 36 * i, if i == 2 then 222 else 180, -795)
		local vent = drum(p, tip, 22, 4, iron, metal)
		drum(p, tip * cf(0, 2.1, 0), 17, 0.52, amber, glow)
		local smoke = Instance.new("Smoke")
		smoke.Size = 23
		smoke.Opacity = 0.34
		smoke.RiseVelocity = 14
		smoke.Color = rgb(116, 109, 106)
		smoke.Parent = vent
	end
	-- A timbered loading bay and crooked roof at the foot of the amethyst arch.
	local gate = cf(334, 104, -752)
	local oak = rgb(133, 79, 56)
	for _, s in { -1, 1 } do
		local f = gate * cf(21 * s, 0, 0)
		part(p, "Bunkhouse", f * cf(0, 12, 0), v(19, 31, 20), oak, Enum.Material.WoodPlanks)
		part(p, "Gable", gate * cf(16 * s, 34, 0) * rot(0, 0, -s * 0.39), v(38, 4, 27), iron, metal)
		part(p, "Window", f * cf(0, 16, 10.3), v(12, 9, 0.9), amber, glow)
		for _, u in { -1, 1 } do
			part(p, "Mullion", f * cf(3 * u, 16, 11), v(0.85, 10, 1), iron, metal)
			rod(p, f * v(9 * u, 0, 11), f * v(9 * u, 29, 11), 2.6, oak, Enum.Material.Wood)
		end
		rod(p, gate * v(0, 38, 12), gate * v(32 * s, 25, 12), 2.5, brass, metal)
	end
	part(p, "Portal", gate * cf(0, 10, 1), v(24, 30, 10), rgb(72, 40, 103), stone)
	for i = 0, 6 do
		local a = (i - 3) * math.pi / 6
		part(
			p,
			"Portal rim",
			gate * cf(11 * math.sin(a), 12 + 11 * math.cos(a), 8) * rot(0, 0, -a),
			v(6, 1.3, 1),
			pink,
			glow
		)
	end
end

function Districts.build(parent: Instance, ball: Ball, clear: Clearance, terrainAllowed: boolean)
	local p = group(parent, "Alpine districts")
	-- On an existing place leave terrain intact and use the part-only backdrop.
	if not terrainAllowed then
		skyline(group(p, "NorthernRange"))
	end
	foundry(group(p, "Ironworks"))
	highPass(group(p, "Polar ridge"), terrainAllowed)
	riverbanks(group(p, "Riverbanks"))
	routes(group(p, "Service tracks"))
	if terrainAllowed then
		shelves(group(p, "Mineral shelves"), ball, clear)
		mineralRim(group(p, "Amethyst arch"), ball)
		crowningRidges(group(p, "Snow crests"))
		upperWorks(group(p, "Upper foundry"))
		harbour(group(p, "Survey harbour"), ball, clear)
		gorge(group(p, "Gorge foothills"), ball, clear)
	end
	-- Read rim heights only after the last terrain shelf has been built.
	crystalVale(group(p, "Orchid gorge"), terrainAllowed)
end
return Districts
