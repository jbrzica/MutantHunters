--!strict
-- Human scale paths, shadow-line planting beds and observation galleries.
local Flora = require(script.Parent.CampusFlora)
local MapLayout = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config.MapLayout)
local A = require(script.Parent.CampusParts)
local part, rod, group = A.part, A.rod, A.group
local slate, steel, ivory, aqua, gold = A.slate, A.steel, A.ivory, A.aqua, A.gold
local v, cf, rot = Vector3.new, CFrame.new, CFrame.Angles
local rgb = Color3.fromRGB
local neon, metal = Enum.Material.Neon, Enum.Material.Metal
local Grounds = {}

-- Rounded cushions of foliage sit well below the signs and sight lines.
local function shrub(p: Instance, o: CFrame, size: Vector3, color: Color3)
	local b = part(p, "Foliage", o, size, color, Enum.Material.Grass)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = b
end

function Grounds.sides(p: Instance, o: CFrame)
	for _, angle in { math.pi / 2, math.pi, -math.pi / 2 } do
		local side = o * rot(0, angle, 0)
		local face = side * cf(0, 0, 18.55)
		part(p, "Skirt", face * cf(0, 1.66, 0), v(36, 3.3, 0.24), steel, metal)
		part(p, "Gallery", face * cf(0, 8, 0), v(28, 6, 0.22), slate)
		part(p, "RibbonGlass", face * cf(0, 8, 0.15), v(26, 4.7, 0.18), rgb(38, 99, 117), Enum.Material.Glass)
		part(p, "Louvre", face * cf(0, 10.8, 0.65), v(29, 0.51, 1.6), steel)
		part(p, "Ribbon", face * cf(0, 10, 0.34), v(25, 0.12, 0.1), aqua, neon)
		part(p, "Clerestory", side * cf(0, 20, 14.18), v(21, 3.6, 0.6), slate, metal)
		for _, s in { -1, 1 } do
			part(p, "Pilaster", face * cf(s * 15, 7, 0), v(1.7, 14, 1.1), steel)
			part(p, "Joint", face * cf(s * 15, 3, 0.32), v(1.9, 1, 1.3), gold)
			part(p, "Mullion", face * cf(s * 5, 8, 0.33), v(0.42, 6, 0.3), slate)
		end
	end
end

local function bed(p: Instance, o: CFrame, length: number, side: number?)
	part(p, "Bed", o * cf(0, 0.84, 0), v(4.6, 1.28, length), steel, metal, true)
	part(p, "Coping", o * cf(0, 1.47, 0), v(4.85, 0.27, length + 0.25), ivory)
	part(p, "Ground", o * cf(0, 1.62, 0), v(4.2, 0.15, length - 0.5), rgb(60, 106, 65), Enum.Material.Grass)
	part(p, "Marker", o * cf(-2.33, 0.84, 0), v(0.13, 0.25, length * 0.43), aqua, neon)
	if side then
		Flora.border(p, o, side)
		if side == 1 then
			for i = -1, 1 do
				local post = o * cf(-2.18, 2.45, i * 4.78)
				part(p, "Post", post, v(0.28, 1.93, 0.33), steel, metal)
				part(p, "Ferrule", post * cf(0, -0.62, 0), v(0.41, 0.37, 0.44), slate)
			end
			for _, y in { 2.16, 3.35 } do
				part(p, "Rail", o * cf(-2.18, y, 0), v(0.29, 0.18, 9.85), slate, metal)
			end
		end
		return
	end
	for i = 1, math.floor(length / 2) do
		Flora.tuft(p, o * cf(math.sin(i) * 0.75, 1.66, -length / 2 + i * 2 - 1), 1.25 + i % 3 * 0.55, i, i % 2 == 0)
	end
end

local function causeway(p: Instance, a: Vector3, b: Vector3)
	local bridge = CFrame.lookAt((a + b) * 0.5, b)
	local l = (a - b).Magnitude
	part(p, "Skybridge", bridge, v(5, 1.2, l), steel, metal, true)
	part(p, "Spine", bridge * cf(0, -0.8, 0), v(3, 0.55, l), slate)
	for _, s in { -1, 1 } do
		part(p, "Edge", bridge * cf(2.4 * s, 0, 0), v(0.32, 0.23, l), aqua, neon)
		part(p, "Rail", bridge * cf(2.4 * s, 2.4, 0), v(0.28, 0.18, l), slate)
		for i = 0, 6 do
			part(p, "Post", bridge * cf(2.4 * s, 1.45, l * (i / 6 - 0.5)), v(0.22, 2, 0.22), ivory)
		end
	end
	for i = 1, 2 do
		local pos = a:Lerp(b, i / 3)
		local base = cf(pos.X, 0, pos.Z)
		part(p, "Pier", base * cf(0, pos.Y / 2, 0), v(2.6, pos.Y, 2.6), slate, metal, true)
		part(p, "Cap", base * cf(0, pos.Y - 2, 0), v(4.5, 2, 4.5), ivory)
		part(p, "Band", base * cf(0, 4, 0), v(2.9, 0.56, 2.9), gold)
		for _, s in { -1, 1 } do
			rod(p, pos - v(0, 6, 0), pos + bridge.LookVector * (s * 6) - v(0, 1, 0), 1.6, steel)
		end
	end
end

local function ranger(p: Instance, o: CFrame, coat: Color3)
	local npc = group(p, "FieldResearcher")
	local skin = rgb(172, 109, 76)
	local hair = rgb(53, 42, 38)
	part(npc, "Coat", o * cf(0, 3.35, 0), v(2, 2.43, 1.03), coat)
	part(npc, "Collar", o * cf(0, 4.35, 0), v(2.1, 0.42, 1.08), slate)
	part(npc, "Placket", o * cf(0, 3.32, 0.56), v(0.31, 2, 0.1), steel)
	part(npc, "Badge", o * cf(-0.58, 3.8, 0.56), v(0.46, 0.22, 0.11), aqua, neon)
	local head = o * cf(0, 5.25, 0)
	A.drum(npc, head, 1.38, 1.45, skin)
	A.drum(npc, head * cf(0, 0.57, 0), 1.56, 0.54, hair)
	for i = 1, 5 do
		part(npc, "Tuft", head * cf((i - 3) * 0.28, 0.6, 0.4) * rot(0.5, 0.2, -0.54), v(0.42, 0.7, 0.62), hair)
	end
	for _, s in { -1, 1 } do
		part(npc, "Lens", head * cf(s * 0.31, 0.06, 0.65), v(0.52, 0.38, 0.16), slate)
		part(npc, "Glint", head * cf(s * 0.31, 0.08, 0.75), v(0.28, 0.08, 0.05), aqua)
		part(npc, "Trouser", o * cf(0.48 * s, 1.45, 0), v(0.87, 2.2, 0.88), slate)
		part(npc, "Boot", o * cf(0.48 * s, 0.47, 0.12), v(0.93, 0.54, 1.2), steel)
		part(npc, "Sleeve", o * cf(1.25 * s, 3.54, 0.12) * rot(-0.17, 0, 0.2 * s), v(0.64, 1.68, 0.78), coat)
		part(npc, "Hand", o * cf(1.11 * s, 2.93, 0.75), v(0.59, 0.53, 0.74), skin)
	end
	part(npc, "Tablet", o * cf(0.18, 3.2, 1) * rot(0.48, 0, 0), v(1.89, 1.25, 0.25), slate)
	part(npc, "Signal", o * cf(0.18, 3.15, 1.14) * rot(0.48, 0, 0), v(1.2, 0.16, 0.09), aqua, neon)
end

-- Landmark roofs give each lab cluster a different skyline. Keep the plot
-- footprint, door and all owner interactions on the original floor.
function Grounds.rooftop(p: Instance, o: CFrame, id: number)
	local deck = o * cf(0, 0.8, 0)
	-- The rooftop service strip is outside the variable conservatory footprint.
	local side = if id % 2 == 0 then -1 else 1
	local box = deck * cf(side * 11, 0.51, 0)
	part(p, "Rain garden", box, v(3.2, 1.3, 18.3), steel, metal)
	part(p, "Flashing", box * cf(0, 0.64, 0), v(3.46, 0.22, 18.6), ivory, metal)
	for i = -2, 2 do
		local k = i + id
		local sprout = box * cf(0, 1.1 + 0.38 * math.sin(1.7 * k), 3.29 * i)
		shrub(
			p,
			sprout,
			v(3.52, 2.18 + 0.7 * math.cos(k), 4.65),
			rgb(72, 131, 62):Lerp(rgb(171, 188, 57), 0.5 + 0.46 * math.cos(k * 2.6))
		)
	end
	if id == 3 or id == 6 or id == 9 or id == 15 then
		local greenhouse = group(p, "Conservatory")
		part(greenhouse, "Sill", deck * cf(0, 0.4, 0), v(16, 1, 23), steel, metal)
		part(greenhouse, "Canopy", deck * cf(0, 3.8, 0), v(14, 6, 21), rgb(54, 187, 172), Enum.Material.Glass).Transparency =
			0.46
		for _, s in { -1, 1 } do
			local f = deck * cf(3.55 * s, 8, 0) * rot(0, 0, -0.38 * s)
			part(greenhouse, "Glazing", f, v(7.7, 0.35, 21.5), rgb(72, 196, 185), Enum.Material.Glass).Transparency =
				0.32
			part(greenhouse, "Gutter", deck * cf(s * 7, 6.52, 0), v(0.55, 0.62, 22), ivory, metal)
			for j = -2, 2 do
				part(greenhouse, "Frame", deck * cf(7 * s, 3.6, j * 5.25), v(0.42, 6.8, 0.46), ivory, metal)
				part(greenhouse, "Rafter", f * cf(0, 0.17, j * 5.25), v(7.9, 0.42, 0.46), ivory, metal)
			end
			for j = -1, 1 do
				local stem = deck * cf(s * 3, 2.4, j * 6)
				part(
					greenhouse,
					"Foliage",
					stem * rot(0, 0, j * 0.52),
					v(3.2, 5.7, 4.6),
					rgb(66 + j * 13, 145, 73),
					Enum.Material.Grass
				).Shape =
					Enum.PartType.Ball
			end
		end
		part(greenhouse, "Ridge", deck * cf(0, 9.52, 0), v(0.72, 0.55, 22), steel, metal)
	elseif id == 5 or id == 11 or id == 14 then
		local dish = group(p, "Telemetry")
		A.drum(dish, deck * cf(0, 1.3, 1), 9, 2.5, slate, metal)
		A.drum(dish, deck * cf(0, 4, 1), 2.6, 6, steel, metal)
		local pivot = deck * cf(0, 7, 1) * rot(0, 0.49 * id, 0) * rot(0.83, 0, 0)
		A.drum(dish, pivot, 6, 1, ivory, metal)
		for i = 0, 11 do
			local r = pivot * rot(0, i * math.pi / 6, 0)
			part(dish, "Reflector", r * cf(0, 0.9, 4.8) * rot(-0.4, 0, 0), v(3.6, 0.45, 5.8), ivory, metal)
			if i % 4 == 0 then
				rod(dish, r * v(0, 1.7, 6.5), r * v(0, 6.4, 0), 0.28, steel, metal)
			end
		end
		A.drum(dish, pivot * cf(0, 6.4, 0), 1.6, 1.8, aqua, neon)
	else
		for _, s in { -1, 1 } do
			local f = deck * cf(s * 9, 0.18, -4)
			part(p, "RoofUnit", f, v(7, 1.5, 10), slate)
			for j = -1, 1 do
				part(p, "Grille", f * cf(0, 0.82, j * 2.3), v(5, 0.3, 0.76), steel)
			end
		end
	end
end

-- A low stadium curves around the existing arena entrance. The two open
-- sides preserve the player's route to the portal and the scientist desk.
function Grounds.stadium(p: Instance, o: CFrame)
	local core = o * cf(0, 0, -13)
	A.drum(p, core * cf(0, 18, 0), 34, 4, slate, metal)
	A.drum(p, core * cf(0, 20.2, 0), 35, 0.6, A.blue, neon)
	local dome = part(p, "Dome", core * cf(0, 20, 0), v(34, 11, 34), rgb(66, 109, 153), metal)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = dome
	for i = -6, 6 do
		local f = core * rot(0, i * math.pi / 8, 0) * cf(0, 0, -17)
		part(p, "Arena glazing", f * cf(0, 9, 0), v(6.96, 15, 0.95), rgb(35, 81, 120), Enum.Material.Glass)
		part(p, "Ring beam", f * cf(0, 17.4, 0), v(7.6, 2.7, 3.1), ivory, metal)
		part(p, "Amber band", f * cf(0, 16.3, -1.62), v(7.45, 0.55, 0.23), gold, neon)
		part(p, "Pier", f * cf(3.33, 8, 0), v(1.45, 16, 2), steel, metal)
		part(p, "Skirt", f * cf(0, 1.5, 0), v(7.4, 3, 2.4), slate, metal)
	end
	for i = 0, 7 do
		local f = core * rot(0, i * math.pi / 4, 0)
		rod(p, f * v(0, 20.6, 16.8), f * v(0, 25.3, 6.4), 0.57, ivory, metal)
	end
end

local function borderTree(p: Instance, x: number, z: number, h: number, tone: Color3)
	local o = cf(x, 0.25, z)
	A.drum(p, o * cf(0, 0.54, 0), 18, 1.3, steel, metal)
	A.drum(p, o * cf(0, 1.24, 0), 18.3, 0.32, ivory)
	A.drum(p, o * cf(0, 1.46, 0), 17, 0.32, rgb(62, 115, 60), Enum.Material.Grass)
	Flora.tree(p, o * cf(0, 1.5, 0), h, tone, h * 1.14)
	for i = 0, 4 do
		local t = o * rot(0, i * 1.2566, 0) * cf(0, 1.6, 6.8)
		part(p, "Shrub", t * rot(0.1, 0, 0.44), v(4, 3.8, 3.1), rgb(76 + i * 12, 137 + i * 6, 54), Enum.Material.Grass).Shape =
			Enum.PartType.Ball
		part(p, "Blossoms", t * cf(0.6, 1.65, 0), v(2.4, 1.25, 1.8), if i % 2 == 0 then gold else rgb(242, 156, 187)).Shape =
			Enum.PartType.Ball
	end
end

function Grounds.waterfront(parent: Instance)
	local p = group(parent, "Botanical waterfront")
	local pink = rgb(255, 91, 178)
	local green = rgb(71, 142, 79)
	-- Soft terraced edges replace long exposed stretches of concrete.
	for _, spot in
		{
			{ -137, 122, 25 },
			{ -99, 153, 19 },
			{ -84, 181, 24 },
			{ -133, 188, 30 },
			{ -94, 39, 17 },
			{ -84, 22, 16 },
			{ -107, -47, 24 },

			{ 23, -121, 22 },
			{ 130, -20, 22 },
			{ 118, 130, 28 },
			{ 104, 181, 24 },
			{ 135, 160, 20 },
			{ -22, 114, 17 },
			{ 24, 131, 18 },
		}
	do
		local x, z, h = spot[1], spot[2], spot[3]
		borderTree(p, x, z, h, if h % 3 == 0 then pink else green)
	end
	for _, s in { -1, 1 } do
		for i = 0, 8 do
			local z = 62 + i * 17
			local f = cf((152 + 4 * math.cos(i * 1.4)) * s, -4, z) * rot(0, 0.36 * math.sin(1.7 * i), 0.14 * s)
			part(p, "Outcrop", f, v(19, 13 + 4 * math.cos(i), 22), rgb(89, 101, 108), Enum.Material.Rock)
			part(p, "Turf", f * cf(0, 6 + 2 * math.cos(i), 0), v(19, 1.9, 22), rgb(83, 137, 69), Enum.Material.Grass)
			if i % 2 == 0 then
				Flora.fir(p, f * cf(0, 6, 0), 25 + 4 * math.cos(i))
			end
		end
	end
	-- Shallow plaza at the pier, with open access to the west radio footpath.
	local o = cf(0, 2.1, 263)
	A.drum(p, o, 57, 0.26, rgb(146, 145, 151), Enum.Material.Pavement)
	A.drum(p, o * cf(0, 0.16, 0), 49, 0.18, ivory, Enum.Material.Concrete)
	A.drum(p, o * cf(0, 0.26, 0), 45, 0.15, rgb(146, 145, 151), Enum.Material.Pavement)
	-- Inlaid helix on the landing. The emblem stays below players' feet.
	local crest = o * cf(0, 0.42, 0)
	A.drum(p, crest, 31, 0.13, slate, metal)
	A.drum(p, crest * cf(0, 0.08, 0), 29, 0.1, aqua, neon)
	A.drum(p, crest * cf(0, 0.16, 0), 28, 0.1, rgb(39, 77, 92), metal)
	local function strand(i: number, s: number): Vector3
		return crest * v(5.4 * s * math.sin(math.pi * i / 8), 0.29, 1.34 * i)
	end
	for j = -8, 7 do
		for _, s in { -1, 1 } do
			rod(p, strand(j, s), strand(j + 1, s), 0.57, ivory, metal)
		end
		if j % 2 == 0 and j ~= 0 and j ~= -8 then
			rod(p, strand(j, -1), strand(j, 1), 0.38, aqua, neon)
		end
	end
	for _, s in { -1, 1 } do
		for i = -2, 2 do
			local f = o * rot(0, s * math.pi / 2 + i * 0.31, 0) * cf(0, 0, 23)
			Flora.tuft(p, f, 3.8, 5 + i, true)
		end
	end

	for i = 0, 9 do
		local f = cf(0, 2.2, 213 + 8.8 * i)
		part(p, "Approach", f, v(16, 0.12, 8.75), rgb(146, 145, 151), Enum.Material.Pavement)
		for _, s in { -1, 1 } do
			if i < 2 or i > 8 then
				part(p, "Edge", f * cf(s * 8, 0.1, 0), v(0.55, 0.28, 8.7), ivory)
			end
		end
	end
	for _, s in { -1, 1 } do
		for i = -3, 3 do
			local f = o * rot(0, s * math.pi / 2 + i * 0.287, 0) * cf(0, 0, 27)
			part(p, "Seawall", f * cf(0, 0.81, 0), v(7.96, 1.65, 2.2), steel, metal)
			part(p, "Inset", f * cf(0, 1.04, -1.12), v(5.5, 0.38, 0.09), aqua, neon)
			part(p, "Railing", f * cf(0, 3.15, 0), v(8, 0.32, 0.43), slate, metal)
			part(p, "Upright", f * cf(-3.78, 2.37, 0), v(0.39, 1.8, 0.42), slate, metal)
		end
	end
end

-- The perimeter still blocks line of sight. These shallow planted embankments
-- hide the straight outside face without moving a single collision surface.
function Grounds.perimeter(parent: Instance)
	local p = group(parent, "Garden retaining walls")
	for _, turn in { -1, 1, 2 } do
		local side = rot(0, turn * math.pi / 2, 0)
		for _, s in { -1, 1 } do
			for j = 0, 7 do
				local h = 9 + 4 * math.cos(j * 2.7 + turn)
				local f = side * cf(s * (29 + 16 * j), 0, 154 + 1.8 * math.sin(j * 1.04))
				local sea = turn ~= 2 and f.Position.Z > 44
				local g = f * cf(0, (h - 7) * 0.5, 0) * rot(-0.15, 0.22 * math.sin(j), 0.14 * math.cos(j))
				part(p, "Stone bank", g, v(20, h + 7, 10), rgb(95, 102, 105), Enum.Material.Rock)
				part(p, "Moss", g * cf(0, h / 2 + 3.55, 0), v(20.3, 1.6, 10.4), rgb(85, 139, 62), Enum.Material.Grass)
				if j % 3 == 0 and not sea then
					Flora.fir(p, f * cf(1, h - 1, 0), 15 + 6 * math.cos(j))
				end
				local rail = side * cf(s * (22.5 + 17 * j), 12, 150)
				part(p, "Cap", rail, v(17, 0.7, 3.8), ivory, metal)
				part(p, "Rail post", rail * cf(0, 1.6, 0), v(0.48, 3.1, 0.48), steel, metal)
				part(p, "Handrail", rail * cf(0, 3, 0), v(17, 0.46, 0.48), slate, metal)
				if j % 2 == 0 then
					part(p, "Light", rail * cf(0, 1, 0), v(0.74, 0.84, 0.74), aqua, neon)
				end
			end
		end
	end
end

-- The two stepped beds draw the eye towards the reactor stairs.
function Grounds.arrival(parent: Instance)
	local p = group(parent, "Atrium")
	for _, s in { -1, 1 } do
		for i = 0, 3 do
			local f = cf(0, 0, -32) * rot(0, s * (0.66 + i * 0.25), 0) * cf(0, 0, 18.3)
			part(p, "Retaining wall", f * cf(0, 1.17, 0), v(5.1, 2.4, 2.9), steel, metal)
			part(p, "Stone lip", f * cf(0, 2.36, 0), v(5.3, 0.32, 3.1), ivory)
			part(p, "Light strip", f * cf(0, 1.45, 1.49), v(3, 0.25, 0.15), aqua, neon)
			local leaf = f * cf(0, 2.9, 0)
			shrub(p, leaf, v(5, 2.34, 2.95), rgb(89 + i * 10, 147, 51))
			Flora.tuft(p, leaf * cf(s * 1, 0, 0), 2.3, i + 1, true)
		end
		local stem = cf(15 * s, 0, -24)
		part(p, "Bough", stem * cf(0, 4.1, 0) * rot(0, 0, -s * 0.15), v(1, 8.5, 1), rgb(90, 65, 41), Enum.Material.Wood)
		Flora.crown(p, stem * cf(0.6 * s, 8.6, 0), 8.7, rgb(150, 180, 40), true)
	end
end

-- A two-tone compass set into the plaza, on top of the uninterrupted
-- collision floor. Leave the existing four path inlays visible at the edges.
local function compass(parent: Instance)
	local p = group(parent, "Survey compass")
	local f = cf(0, 0.31, 0)
	A.drum(p, f, 20.45, 0.052, rgb(85, 83, 91), Enum.Material.Slate)
	A.drum(p, f * cf(0, 0.034, 0), 19.6, 0.05, rgb(204, 167, 114), metal)
	A.drum(p, f * cf(0, 0.062, 0), 19.12, 0.04, rgb(166, 146, 139), Enum.Material.Pavement)
	A.drum(p, f * cf(0, 0.09, 0), 12.8, 0.036, rgb(97, 97, 105), Enum.Material.Slate)
	A.drum(p, f * cf(0, 0.115, 0), 12.26, 0.037, rgb(151, 133, 130), Enum.Material.Pavement)
	for i = 0, 15 do
		local dir = f * rot(0, i * math.pi / 8, 0)
		local main = i % 4 == 0
		part(
			p,
			"Inlay",
			dir * cf(0, 0.106, 8.04),
			v(if main then 1.18 else 0.26, 0.04, if main then 2.42 else 1.43),
			if main then ivory else slate,
			metal
		)
		if i % 2 == 0 then
			local length = if main then 5.85 else 3.84
			for _, s in { -1, 1 } do
				local a = dir * cf(s * 0.52, 0.15, length / 2) * rot(0, math.pi, s * math.pi / 2)
				A.wedge(p, a, v(0.055, 1.04, length), if s > 0 then rgb(114, 98, 90) else rgb(206, 179, 139), metal)
			end
		end
	end
	A.drum(p, f * cf(0, 0.19, 0), 3.5, 0.08, slate, metal)
	A.drum(p, f * cf(0, 0.24, 0), 2.68, 0.05, rgb(47, 158, 150), metal)
	A.drum(p, f * cf(0, 0.28, 0), 1.6, 0.05, ivory, metal)
end

-- Sculpt a low stone garden around each tree beside the player. The
-- walkable plaza and both approach lanes keep their original width.
local function arboretum(parent: Instance)
	local p = group(parent, "Arrival gardens")
	local rng = Random.new(14031)
	for _, s in { -1, 1 } do
		local tree = if s == -1 then cf(-21, 0, 45) else cf(24, 0, 47)
		A.drum(p, tree * cf(0, 0.265, 0), 13.1, 0.035, rgb(100, 94, 98), Enum.Material.Concrete)
		A.drum(p, tree * cf(0, 0.39, 0), 12.4, 0.29, rgb(94, 94, 105), Enum.Material.Slate)
		A.drum(p, tree * cf(0, 0.55, 0), 11.8, 0.23, rgb(86, 124, 62), Enum.Material.Grass)
		for i = 0, 8 do
			local d = tree * rot(0, 2 * math.pi * i / 9, 0)
			local f = d * cf(0, 0.65, 4.35)
			local h = rng:NextNumber(1.2, 3.8)
			if i % 3 == 0 then
				local stone = f * rot(0.23, i, -0.27)
				part(p, "Shale", stone, v(2.6, h, 3.1), rgb(114, 100, 104), Enum.Material.Rock)
				part(p, "Moss", stone * cf(0, h / 2, 0), v(2.69, 0.38, 3.24), rgb(103, 149, 58), Enum.Material.Grass)
			else
				shrub(p, f * cf(0, 0.48, 0), v(3.6, h, 2.8), rgb(64 + 8 * i, 130 + 4 * i, 48))
			end
			if i % 2 == 0 then
				Flora.tuft(p, f * cf(1, 0.05, 0.78), 1.89 + 0.3 * math.sin(i), i + 2, i % 4 == 0)
			end
		end
	end
	-- Narrow terraced borders frame the stairs, outside the two crossing lanes.
	for _, s in { -1, 1 } do
		for j = 0, 2 do
			local f = cf(s * (15.9 + 3.1 * j), 0, -12.1 - j * 0.48) * rot(0, s * 0.16, 0)
			local h = 1.5 + 0.27 * j
			part(p, "Tier", f * cf(0, h / 2, 0), v(3.16, h, 3.6), rgb(134, 127, 130), Enum.Material.Concrete)
			part(p, "Lip", f * cf(0, h, 0), v(3.21, 0.23, 3.76), ivory, metal)
			shrub(p, f * cf(0, h + 0.36, 0), v(3.53, 1.64, 3.56), rgb(89, 142 + 9 * j, 56))
			Flora.tuft(p, f * cf(0, h + 0.52, 0.7), 2.05, j + 2, true)
		end
	end
end

-- Use the planted beds as plinths. The centre of each lane stays clear.
local function conservatory(parent: Instance)
	local p = group(parent, "Glasshouse walk")
	local mist = rgb(162, 226, 217)
	local coral = rgb(245, 97, 111)
	local jade = rgb(42, 123, 88)
	local lime = rgb(176, 216, 81)
	local function leaf(o: CFrame, w: number, h: number, tone: Color3)
		local blade = part(p, "Blade", o * cf(0, h * 0.5, 0), v(w, h, w * 0.41), tone, Enum.Material.SmoothPlastic)
		local m = Instance.new("SpecialMesh")
		m.MeshType = Enum.MeshType.Sphere
		m.Parent = blade
	end
	local function vitrine(at: CFrame, kind: number)
		local ink = if kind == 1 then coral elseif kind == 2 then aqua else gold
		A.drum(p, at * cf(0, 0.84, 0), 3.64, 1.66, slate, metal)
		A.drum(p, at * cf(0, 1.7, 0), 3.92, 0.21, ivory, metal)
		A.drum(p, at * cf(0, 1.86, 0), 3.74, 0.09, ink, neon)
		local base = at * cf(0, 1.96, 0)
		local glass = A.drum(p, base * cf(0, 1.92, 0), 3.62, 3.8, mist, Enum.Material.SmoothPlastic)
		glass.Transparency = 0.81
		local lid = part(p, "Dome", base * cf(0, 3.82, 0), v(3.62, 3.62, 3.62), mist, Enum.Material.SmoothPlastic)
		lid.Shape = Enum.PartType.Ball
		lid.Transparency = 0.8
		A.drum(p, base * cf(0, 3.85, 0), 3.77, 0.14, steel, metal)
		A.drum(p, base * cf(0, 5.55, 0), 1.31, 0.12, ink, neon)
		for i = 0, 5 do
			local root = base * rot(0, i * math.pi / 3, 0)
			if i % 2 == 0 then
				part(p, "Spine", root * cf(0, 1.9, 1.8), v(0.11, 4, 0.13), steel, metal)
			end
			leaf(root * rot(0, 0, 0.8 + 0.16 * (i % 2)), 0.67, 1.86, if i % 2 == 0 then jade else lime)
		end
		if kind == 1 then
			rod(p, base.Position, (base * cf(0, 3.2, 0)).Position, 0.17, jade, metal)
			for i = 0, 5 do
				leaf(
					base * cf(0, 3.12, 0) * rot(0, i * math.pi / 3, 1.1),
					0.97,
					1.51,
					if i % 2 == 0 then coral else rgb(255, 154, 151)
				)
			end
			leaf(base * cf(0, 3.22, 0), 0.9, 1.13, gold)
		elseif kind == 2 then
			for i = -1, 1 do
				local f = base * cf(i * 0.61, 0, 0) * rot(0, 0, -0.23 * i)
				local h = if i == 0 then 4.12 else 2.67
				leaf(f, 1.08, h, jade)
				leaf(f * cf(0, h - 0.18, 0), 0.49, 0.51, coral)
			end
		else
			for i = 0, 7 do
				local f = base * cf(0, 0.34 * i, 0) * rot(0, i * 2.39, 1 - i * 0.064)
				leaf(f, 0.82, 1.86, if i % 2 == 0 then lime else jade)
			end
		end
	end
	vitrine(cf(-13.65, 1.71, 44.6), 1)
	vitrine(cf(13.65, 1.71, 44.6), 2)
	vitrine(cf(-13, 1.71, -10), 3)
	vitrine(cf(13, 1.71, -10), 1)
	-- Folded pennants echo the orange port and teal field stations.
	for _, s in { -1, 1 } do
		local ink = if s < 0 then rgb(242, 119, 50) else rgb(31, 157, 153)
		local root = cf(12.12 * s, 0, 37)
		part(p, "Mast", root * cf(0, 7.77, 0), v(0.22, 10, 0.22), steel, metal)
		part(p, "Crossbar", root * cf(1.51 * s, 12.53, 0), v(3.5, 0.18, 0.26), ivory, metal)
		for i = 1, 3 do
			local flag = root * cf(i * 0.78 * s, 9.82, 0.12 * math.sin(1.9 * i)) * rot(0, 0.17 * math.sin(i * 2), 0)
			part(p, "Banner", flag, v(0.84, 3.78 + 0.32 * i, 0.12), ink, Enum.Material.Fabric)
			part(p, "Stripe", flag * cf(0, -1.47, 0), v(0.85, 0.27, 0.16), ivory, metal)
			part(p, "Claw", flag * cf(0, 0.51, 0.11) * rot(0, 0, -0.24), v(0.24, 2.1 - 0.23 * i, 0.08), ivory, metal)
		end
	end
end

function Grounds.plant(parent: Instance)
	conservatory(parent)
	compass(parent)
	arboretum(parent)
	Grounds.perimeter(parent)
	Grounds.arrival(parent)
	local p = group(parent, "Research Gardens")
	for _, s in { -1, 1 } do
		bed(p, cf(s * 13, 0, 42) * rot(0, if s == 1 then 0 else math.pi, 0), 10, s)
		bed(p, cf(s * 13, 0, -10) * rot(0, if s == 1 then 0 else math.pi, 0), 8)
		for _, z in { 37, 47 } do
			local f = cf(s * 12.1, 0, z)
			part(p, "Bollard", f * cf(0, 1.85, 0), v(0.55, 3.2, 0.55), slate)
			part(p, "Beacon", f * cf(0, 3.22, 0), v(0.61, 0.44, 0.61), aqua, neon)
		end
		for i = 0, 2 do
			local f = cf(s * (24 + i * 12), 0, if s < 0 then -81 - i * 2 else -71 + (i % 2) * 4)
			Flora.tree(p, f, 18 + i * 2, rgb(93, 143, 54))
		end
	end
	Flora.tree(p, cf(-21, 0, 45), 17, rgb(104, 145, 54), 13.5)
	Flora.tree(p, cf(24, 0, 47), 21, rgb(69, 135, 75), 15)
	Flora.arbor(p)
	causeway(p, v(-61, 20, -90), v(96, 20, -90))

	ranger(p, cf(14, 0, 14) * rot(0, -0.65, 0), ivory)
	ranger(p, cf(-18, 0, 8) * rot(0, 1.35, 0), rgb(230, 144, 46))
end
-- Clip the generated garden canopy against the lab shells, including slanted branches.
-- This runs once before any gameplay models are created and never on an authored map.
function Grounds.trim(parent: Instance)
	for _, garden in parent:GetChildren() do
		if garden.Name ~= "ShadeTree" and garden.Name ~= "Research Gardens" then
			continue
		end
		for _, node in garden:GetChildren() do
			if not node:IsA("BasePart") or node.CanCollide then
				continue
			end
			if node.Material ~= Enum.Material.Wood and node.Material ~= Enum.Material.Grass then
				continue
			end
			local f, r = node.CFrame, node.Size * 0.5
			local edge = f.XVector:Abs() * r.X + f.YVector:Abs() * r.Y + f.ZVector:Abs() * r.Z
			for i = 1, MapLayout.Lab.Count do
				local center = MapLayout.GetLabPlacement(i)
				local delta = f.Position - v(center[1], center[2], center[3])
				local half = MapLayout.Lab.Size * 0.5
				if
					math.abs(delta.X) < half + edge.X
					and math.abs(delta.Z) < half + edge.Z
					and delta.Y - edge.Y < MapLayout.Lab.WallHeight + 1
					and delta.Y + edge.Y > 0
				then
					node:Destroy()
					break
				end
			end
		end
	end
end
return Grounds
