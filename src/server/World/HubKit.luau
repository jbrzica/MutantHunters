--!strict
-- Campus: generated world only. Keep the hub spawn and all station, lab and exit anchors in MapLayout.
local Build = require(script.Parent.Build)
local Grounds = require(script.Parent.CampusGrounds)
local Flora = require(script.Parent.CampusFlora)
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Creatures = require(Shared.Art.CreatureFactory)
local A = require(script.Parent.CampusParts)
local part, drum, rod, group, rim, badge = A.part, A.drum, A.rod, A.group, A.rim, A.badge
local slate, steel, ivory, aqua, gold, blue = A.slate, A.steel, A.ivory, A.aqua, A.gold, A.blue
local v, cf, rot = Vector3.new, CFrame.new, CFrame.Angles
local rgb = Color3.fromRGB
local neon, metal = Enum.Material.Neon, Enum.Material.Metal

local Kit = {}
local size = Vector2.new
local teal = rgb(15, 102, 107)
local dark = rgb(26, 35, 48)
local stone = rgb(164, 163, 168)
local function stairs(p: Instance, o: CFrame, width: number, count: number)
	for i = 1, count do
		local h = 0.48 * i
		local f = o * cf(0, 0.2 + h / 2, (count - i) * 1.3)
		part(p, "Tread", f, v(width, h, 1.31), stone, Enum.Material.Concrete, true)
		part(p, "Nosing", f * cf(0, h / 2, 0.61), v(width, 0.08, 0.14), ivory)
	end
	for _, s in { -1, 1 } do
		local a = o * v(s * width * 0.5, 1.6, (count - 1) * 1.3)
		local b = o * v(s * width * 0.5, 1.6 + count * 0.48, -0.5)
		rod(p, a, b, 1.05, steel, metal)
		rod(p, a + v(0, 0.55, 0), b + v(0, 0.55, 0), 0.16, aqua, neon)
	end
end

local function reactor(parent: Instance)
	local p = group(parent, "Helix Institute")
	local o = cf(0, 0, -32)
	drum(p, o * cf(0, 2.1, 0), 34, 3.8, slate, metal, true)
	drum(p, o * cf(0, 3.95, 0), 34.6, 0.38, ivory)
	drum(p, o * cf(0, 4.6, 0), 25, 1.2, steel, metal, true)
	drum(p, o * cf(0, 24, 0), 18, 38, rgb(54, 247, 191), Enum.Material.SmoothPlastic, true).Transparency = 0.66
	drum(p, o * cf(0, 24, 0), 16, 37, rgb(47, 253, 164), neon).Transparency = 0.62
	for _, y in { 5.5, 42 } do
		drum(p, o * cf(0, y, 0), 22, 1.6, steel, metal)
		drum(p, o * cf(0, y + 1, 0), 20, 0.35, aqua, neon)
	end
	for _, y in { 16, 39 } do
		rim(p, o * cf(0, y, 0), 13, 1.45, 1.1, 18, slate, metal)
		rim(p, o * cf(0, y + 0.76, 0), 13, 0.21, 1, 18, ivory)
	end
	rim(p, o * cf(0, 39, 0), 13.58, 0.44, 0.12, 18, aqua, neon)
	drum(p, o * cf(0, 46, 0), 15, 7, slate, metal)
	drum(p, o * cf(0, 49.5, 0), 16, 1, ivory)
	drum(p, o * cf(0, 51, 0), 10, 2, steel)
	drum(p, o * cf(0, 53, 0), 4, 2, aqua, neon)
	rim(p, o * cf(0, 39.6, 0), 17.3, 1.1, 1.85, 24, steel, metal)
	rim(p, o * cf(0, 39.52, 0), 18.3, 0.48, 0.24, 24, aqua, neon)
	for i = 0, 5 do
		local f = o * rot(0, (i + 0.5) * math.pi / 3, 0)
		local a, b, c, d = f * v(0, 4, 14), f * v(0, 13, 11), f * v(0, 32, 11), f * v(0, 42, 7)
		rod(p, a, b, 3.4, steel, metal)
		rod(p, b, c, 2.6, slate, metal)
		rod(p, c, d, 3, steel, metal)
		part(p, "Fin", f * cf(0, 23, 12.35), v(1.75, 18, 0.5), ivory, metal)
		part(p, "Conduit", f * cf(0, 24, 12.65), v(0.44, 11, 0.16), aqua, neon)
		part(p, "Collar", f * cf(0, 32, 11), v(3, 1, 3), gold)
		part(p, "RadialLink", f * cf(0, 39.6, 13), v(1.8, 1.34, 10.2), steel, metal)
		part(p, "Trim", f * cf(0, 39.64, 18.48), v(2.2, 1.28, 0.38), gold, metal)
		for j = 0, 3 do
			part(p, "Intake", f * cf(0, 30 - j * 0.69, 12.85), v(1.77, 0.32, 0.27), slate, metal)
		end
		part(p, "Stack", f * cf(0, 46, 7.3), v(3, 5, 1.2), steel)
		part(p, "Footing", f * cf(0, 6, 14), v(4.5, 4, 4), ivory)
		part(p, "Hatch", f * cf(0, 6, 16), v(3, 3.2, 0.2), dark)
		for j = 0, 2 do
			part(p, "Gills", f * cf(0, 5.25 + j * 0.68, 16.2), v(2.4, 0.28, 0.35), steel)
		end
	end
	local spiral = group(p, "DNA")
	local function strand(i: number, side: number): Vector3
		return o * v(4.6 * side * math.cos(i * 0.28), 6.8 + i * 0.72, 4.6 * side * math.sin(i * 0.28))
	end
	for i = 0, 47 do
		for _, side in { -1, 1 } do
			rod(spiral, strand(i, side), strand(i + 1, side), 0.74, rgb(188, 255, 221), neon)
		end
		if i % 2 == 0 then
			rod(spiral, strand(i, 1), strand(i, -1), 0.23, aqua, neon)
		end
	end
	for j = 1, 28 do
		local y = 8 + (j * 7.38) % 32
		local fleck = o * rot(0, j * 2.39, 0) * cf(0, y, 7.15)
		local glint = part(spiral, "Plasma", fleck, v(0.19, 0.28 + j % 3 * 0.15, 0.19), rgb(185, 255, 209), neon)
		glint.Shape = Enum.PartType.Ball
	end
	spiral.WorldPivot = o * cf(0, 24, 0)
	spiral:AddTag("MH_Helix")
	for i = 0, 1 do
		local f = o * rot(0, i * math.pi, 0)
		stairs(p, f * cf(0, 0, 16.6), 11, 8)
		part(p, "AccessBay", f * cf(0, 8.5, 10.5), v(9, 8.5, 4), steel, metal, true)
		for _, s in { -1, 1 } do
			part(p, "Seal", f * cf(s * 1.72, 8.3, 12.65), v(3.3, 7.5, 0.4), rgb(67, 201, 188), Enum.Material.Glass)
			part(p, "Rib", f * cf(s * 3.65, 8.3, 12.85), v(0.28, 6, 0.25), aqua, neon)
			part(p, "Handle", f * cf(s * 0.45, 8, 12.95), v(0.3, 2, 0.4), dark)
		end
		for _, sign in { -1, 1 } do
			local garden = f * rot(0, sign * 0.71, 0) * cf(0, 4.35, 15)
			part(p, "Planter", garden, v(7, 1.3, 4), ivory, metal)
			Flora.tuft(p, garden * cf(1, 0.66, 0), 2.6, i + 1, true)
			Flora.tuft(p, garden * cf(-1, 0.66, 0), 2, i + 3, true)
			Flora.vine(p, garden * cf(0, 0.6, 2.1), 1.25)
		end
		part(p, "DoorLight", f * cf(0, 12.32, 12.81), v(6.6, 0.48, 0.26), aqua, neon)
		for _, s in { -1, 1 } do
			part(p, "Corner", f * cf(s * 3.59, 11.67, 12.97) * rot(0, 0, -s * 0.72), v(0.67, 2.45, 0.72), gold, metal)
		end
		local sign = f * cf(0, 16, 13.3)
		part(p, "Nameplate", sign, v(18.9, 5.35, 1.05), slate)
		for _, s in { -1, 1 } do
			part(p, "Bezel", sign * cf(0, s * 2.7, 0.21), v(18.88, 0.14, 0.94), steel, metal)
			part(p, "Clasp", sign * cf(s * 9.41, 0, 0.11), v(0.28, 3.5, 1.06), gold, metal)
		end
		badge(p, sign * cf(1.83, 0, 0.64), size(13.45, 4.56), "MUTANT\nHUNTERS", ivory, slate)
		local helix = sign * cf(-6.07, 0, 0.69) * rot(0, 0, -0.64)
		for j = 0, 7 do
			local x, x2 = 0.88 * math.cos(j * 0.89), 0.88 * math.cos((j + 1) * 0.89)
			local y = (j - 4) * 0.52
			for _, side in { -1, 1 } do
				rod(p, helix * v(side * x, y, 0), helix * v(side * x2, y + 0.52, 0), 0.17, aqua, neon)
			end
			if j % 2 == 0 then
				rod(p, helix * v(x, y, 0), helix * v(-x, y, 0), 0.095, ivory)
			end
		end
	end
	for _, s in { -1, 1 } do
		local f = o * cf(s * 15, 0, 0)
		part(p, "Standard", f * cf(0, 17, 0), v(0.38, 29, 0.38), steel, metal)
		part(p, "Pennant", f * cf(s * 2.35, 24, 0), v(4.5, 13, 0.4), teal, Enum.Material.Fabric)
		part(p, "Crossbar", f * cf(s * 2.35, 30.5, 0), v(5.5, 0.35, 0.55), gold)
		local flag = f * cf(s * 2.35, 20, 0.27)
		for j = 0, 9 do
			local x, x2 = math.cos(j * 0.71), math.cos((j + 1) * 0.71)
			for _, sign in { -1, 1 } do
				rod(p, flag * v(sign * x, j * 0.76, 0), flag * v(sign * x2, (j + 1) * 0.76, 0), 0.17, aqua)
			end
			if j % 2 == 0 then
				rod(p, flag * v(x, j * 0.76, 0), flag * v(-x, j * 0.76, 0), 0.1, ivory)
			end
		end
	end
end

local function portal(parent: Instance)
	local p = group(parent, "Arena Gate")
	local o = cf(43, 0, -46) * rot(0, -0.55, 0)
	Grounds.stadium(p, o)
	local mid = o * cf(0, 11, 0)
	drum(p, o * cf(0, 1.34, 0), 29, 2.2, steel, metal, true)
	drum(p, o * cf(0, 2.5, 0), 29.3, 0.24, ivory)
	stairs(p, o * cf(0, 0, 14), 13, 5)
	for i = -3, 3 do
		local f = mid * rot(0, 0, i * math.pi / 4)
		part(p, "Arch", f * cf(0, 10.5, 0), v(10.3, 4.25, 10), slate, metal, true)
		part(p, "Trim", f * cf(0, 10.2, 5.1), v(8.9, 0.88, 0.25), gold)
		part(p, "Shield", f * cf(0, 12.3, 0), v(10.4, 1.1, 11), ivory)
		part(p, "Field", f * cf(0, 8.35, 3.5), v(7.1, 0.55, 1), blue, neon)
		for j = 1, 3 do
			part(p, "Echo", f * cf(0, 8 - j, 2.7 - j * 2.1), v((8 - j) * 0.85, 0.19, 0.3), blue, neon)
		end
	end
	local portalFace = mid * cf(0, 0, -3.9) * rot(math.pi / 2, 0, 0)
	drum(p, portalFace, 16, 0.21, rgb(42, 52, 153), neon).Transparency = 0.33
	for i = 1, 22 do
		local star = mid * rot(0, 0, i * 2.4) * cf(0, (i % 7) + 0.4, -3)
		part(p, "Spark", star, v(0.17, 0.17, 0.17), ivory, neon)
	end
	local pad = drum(p, o * cf(0, 2.71, 5), 12, 0.1, blue, neon)
	Build.prompt(pad, "Open Arena", "Mutant Arena", 0, 12).Name = "MH_ArenaPortal"
	badge(p, o * cf(0, 22.4, 5.7), size(15, 4.6), "ARENA")
	local crest = o * cf(0, 27, 5.6)
	drum(p, crest * rot(math.pi / 2, 0, 0), 7.8, 0.65, slate, metal)
	for _, s in { -1, 1 } do
		local blade = crest * cf(0, 0, 0.5) * rot(0, 0, s * 0.75)
		part(p, "Blade", blade * cf(0, 0.53, 0), v(0.54, 4.15, 0.23), ivory, metal)
		part(p, "Hilt", blade * cf(0, -1.47, 0), v(1.7, 0.38, 0.4), gold, metal)
		part(p, "Handle", blade * cf(0, -2.16, 0), v(0.38, 1.16, 0.29), ivory)
	end
	for _, s in { -1, 1 } do
		local f = o * cf(s * 13.8, 0, 0)
		part(p, "Pylon", f * cf(0, 8, 0), v(4.6, 16, 10), steel, metal)
		part(p, "Light", f * cf(0, 10, 5.1), v(2, 8, 0.35), gold, neon)
		part(p, "Crown", f * cf(0, 16, 0), v(5.5, 2, 11), slate)
		Flora.vine(p, f * cf(0, 17, 5.7), 1.2)
	end
end

-- The client builds displays only while they are in view of the campus. They have no owner,
-- inventory, hitbox or server-side simulation, and do not count as lab assignments.
local function specimen(p: Instance, origin: CFrame, species: string, scale: number)
	local anchor = part(p, "SpecimenAnchor", origin, v(0.1, 0.1, 0.1), slate)
	anchor.Transparency = 1
	anchor:SetAttribute("Specimen", species)
	anchor:SetAttribute("DisplayScale", scale)
	anchor:AddTag("MH_CampusDisplay")
end

local function exhibit(parent: Instance, x: number, z: number, id: string, angle: number)
	local p = group(parent, "Discovery_" .. id)
	local o = cf(x, 0, z)
	drum(p, o * cf(0, 1, 0), 13, 1.6, steel, metal, true)
	drum(p, o * cf(0, 1.84, 0), 13.4, 0.3, ivory)
	drum(p, o * cf(0, 2, 0), 12, 0.2, rgb(93, 126, 60), Enum.Material.Grass)
	local f = o * rot(0, angle, 0)
	part(p, "Outcrop", f * cf(0, 2.3, 0), v(6.3, 1.5, 7.2), rgb(115, 106, 100), Enum.Material.Rock, true)
	specimen(p, f * cf(0, 3.05, 0), id, if id == "STORMREND" then 1.48 else 1.86)
	for i = 1, 8 do
		local a = o * rot(0, i * math.pi / 4, 0)
		Flora.tuft(p, a * cf(0, 2.1, 5), 1.4, i, true)
		part(p, "RailPost", a * cf(0, 2.6, 6.52), v(0.24, 2.5, 0.24), steel)
		rod(p, a * v(0, 3.75, 6.52), a * rot(0, math.pi / 4, 0) * v(0, 3.75, 6.52), 0.19, slate, metal)
	end
	local terminal = o * rot(0, -0.7, 0) * cf(0, 1.56, 6.94)
	part(p, "Terminal", terminal, v(3.9, 2.95, 1.4), slate, metal)
	badge(p, terminal * cf(0, 0.65, 0.78), size(3.65, 1.45), string.upper(Creatures.stageName(id, 3)), aqua)
	part(p, "Indicator", terminal * cf(0, -0.5, 0.75), v(2.2, 0.1, 0.15), aqua, neon)
end

-- Wrap the sight baffles, without removing their cover or narrowing either path around them.
local function exit(parent: Instance, o: CFrame)
	local p = group(parent, "Forest Approach")
	-- Follow the perimeter gate with a timber trailhead on the forest side.
	for _, s in { -1, 1 } do
		local post = o * cf(12.8 * s, 0, 168)
		part(p, "Oak", post * cf(0, 6.6, 0), v(1.35, 14, 1.35), rgb(104, 75, 46), Enum.Material.Wood)
		part(p, "Boot", post * cf(0, 2, 0), v(1.9, 4.2, 1.9), steel, metal)
		part(p, "Lantern", post * cf(0, 10, 0), v(1.54, 2.3, 1.54), gold, neon)
		rod(p, post * v(0, 13, 0), post * v(s * 2.9, 18.4, -18), 0.95, slate, metal)
		part(p, "Guide rail", post * cf(0, 4, 8), v(0.58, 0.62, 16), rgb(102, 74, 43), Enum.Material.Wood)
		part(p, "End", post * cf(0, 2.3, 16), v(1.12, 5.6, 1.12), rgb(102, 74, 43), Enum.Material.Wood)
		Flora.tuft(p, post * cf(s * 2, 2, 0), 3.7, 2, true)
		Flora.vine(p, o * cf(s * 12, 18, 147.45), 1.2)
	end

	local back = o * cf(0, 0, 95)
	part(p, "Cladding", back * cf(0, 6, -1.15), v(40, 12, 0.32), steel, metal)
	part(p, "Coping", back * cf(0, 12, 0), v(41, 0.7, 3), ivory)
	badge(p, back * cf(0, 7, -1.6) * rot(0, math.pi, 0), size(25, 4), "‹    T1   /   FOREST    ›", ivory)
	for _, s in { -1, 1 } do
		local f = back * cf(17.5 * s, 0, 0)
		part(p, "Buttress", f * cf(0, 6, 0), v(4, 13, 4), slate)
		part(p, "Marker", f * cf(0, 7, -2.1), v(1, 8, 0.35), gold, neon)
		local post = o * cf(15.7 * s, 0, 150)
		part(p, "Gate", post * cf(0, 9, 0), v(3, 18, 4), steel, metal)
		part(p, "Pillar", post * cf(0, 9, 2.1), v(0.65, 15, 0.3), aqua, neon)
		part(p, "Beam", post * cf(-s * 2, 17, 0) * rot(0, 0, -s * 0.7), v(8, 3, 4), ivory)
		for i = 0, 3 do
			local d = cf(s * (11 + i * 5), 0.33, 80 + i * 2.7)
			part(p, "Direction", o * d * rot(0, -s * 0.5, 0), v(3.2, 0.08, 0.56), ivory)
		end
	end
	part(p, "Crossbeam", o * cf(0, 19, 150), v(25, 3, 4), slate)
	badge(p, o * cf(0, 19, 147.85) * rot(0, math.pi, 0), size(21, 2.7), "FOREST   /   01")
end

function Kit.plaza(parent: Instance)
	local p = group(parent, "Promenade")
	for x = -7, 7 do
		for z = -7, 7 do
			local shade = if (x * 7 + z * 13) % 3 == 0 then rgb(164, 159, 158) else rgb(173, 171, 170)
			part(p, "Paver", cf(20 * x, 0.22, 20 * z), v(19.88, 0.05, 19.88), shade, Enum.Material.Concrete)
		end
	end
	-- Narrower, staggered paving and broken kerb inlays on the four pedestrian axes.
	for i = 0, 3 do
		local f = rot(0, i * math.pi / 2, 0)
		for j = 0, 12 do
			for k = -1, 1 do
				local tone = if (j + k) % 3 == 0
					then rgb(151, 139, 142)
					elseif (j + 2 * k) % 4 == 0 then rgb(169, 158, 156)
					else rgb(159, 151, 154)
				part(
					p,
					"Stone",
					f * cf(k * 6, 0.268, 13 + j * 6),
					v(5.91, 0.065, 5.91),
					tone:Lerp(rgb(220, 199, 186), 0.54),
					Enum.Material.Pavement
				)
			end
		end
		for _, s in { -1, 1 } do
			part(p, "Lane", f * cf(9.68 * s, 0.27, 48), v(1.25, 0.06, 76), steel)
			local bars = if i == 0 then 36 else 24
			local spacing = 72 / bars
			for j = 1, bars do
				part(
					p,
					"Inlay",
					f * cf(9.68 * s, 0.32, 11 + (j - 0.5) * spacing),
					v(1, 0.06, spacing - 0.32),
					if j % (bars / 6) == 0 then gold else ivory
				)
			end
		end
		if i ~= 0 then
			exit(parent, f)
		end
	end
	for i, o in
		{
			cf(-34, 0, 68),
			cf(-27, 0, -4),
			cf(-28, 0, 56),
			cf(24, 0, -19),
			cf(29, 0, 56),
			cf(-68, 0, -51),
			cf(78, 0, -70),
			cf(82, 0, 11),
			cf(-72, 0, -14),
			cf(24, 0, 81),
			cf(-22, 0, 85),
			cf(-92, 0, -65),
			cf(17, 0, -58),
			cf(86, 0, 114),
			cf(-92, 0, 132),
		}
	do
		Flora.planter(parent, o, i, i ~= 2 and i ~= 4)
	end
	Grounds.plant(parent)
	Grounds.trim(parent)
	exhibit(parent, 24, 16, "STORMREND", 2.05)
	exhibit(parent, 27, 30, "PEBBLEHORN", 2.03)
	reactor(parent)
	portal(parent)
end

function Kit.gardens(parent: Instance)
	local p = group(parent, "South Gardens")
	Grounds.waterfront(parent)
	part(p, "Foundation", cf(0, -0.32, 179), v(300, 1.04, 62), stone, Enum.Material.Concrete, true)
	for i = 0, 11 do
		local f = cf(0, 0, 92 + i * 10)
		part(p, "Walk", f * cf(0, 0.27, 0), v(17, 0.08, 9.92), steel, Enum.Material.Pavement)
		for _, s in { -1, 1 } do
			part(p, "Kerb", f * cf(s * 9, 0.29, 0), v(0.65, 0.12, 10), ivory)
		end
	end
	for i = 1, 12 do
		local side = if i % 2 == 0 then 1 else -1
		local tree = cf(side * (15 + i * 8), 0, 219 + i % 4 * 14)
		Flora.tree(p, tree, 17 + i % 5 * 3, rgb(87, 145, 59))
	end
	for i = 0, 9 do
		local f = cf(-i * 16, 1.94, 235)
		part(p, "Trail", f * cf(0, 0.17, 0), v(16, 0.25, 10), stone, Enum.Material.Pavement)
	end
	badge(p, cf(-118, 8, 241) * rot(0, math.pi / 2, 0), size(17, 3), "RADIO TRAIL   /   01")
	for _, z in { 233, 241 } do
		part(p, "Post", cf(-118, 5, z), v(0.6, 7, 0.6), steel)
	end
end

-- One level landing and a continuous ramp at each raised lab, including the owner's ejection point.
local function terrace(p: Instance, o: CFrame)
	local y = o.Position.Y
	local front = o * cf(0, 0, 18)
	if y < 0.5 then
		part(p, "Apron", front * cf(0, 0.265, 5), v(14, 0.05, 10), ivory, Enum.Material.Pavement)
		return
	end
	part(p, "Podium", o * cf(0, -y / 2, 3.8), v(38, y, 44), steel, Enum.Material.Slate, true)
	part(p, "Landing", front * cf(0, 0.07, 3.87), v(38, 0.14, 7.8), ivory, Enum.Material.Concrete, true)
	local length = y * 2.15
	local slope = front * cf(0, -y / 2 + 0.12, 7.65 + length / 2) * rot(math.atan(y / length), 0, 0)
	local distance = math.sqrt(y * y + length * length)
	part(p, "Ramp", slope * cf(0, -0.25, 0), v(12, 0.5, distance + 0.35), stone, Enum.Material.Pavement, true)
	for _, s in { -1, 1 } do
		part(p, "RampLight", slope * cf(s * 5.6, 0.03, 0), v(0.25, 0.1, distance), aqua, neon)
		part(p, "Balustrade", front * cf(s * 12, 1.4, 7.72), v(11, 0.26, 0.26), slate)
		for _, x in { 7, 17 } do
			part(p, "Post", front * cf(s * x, 0.75, 7.72), v(0.23, 1.5, 0.23), slate)
		end
		Flora.tuft(p, front * cf(s * 13, 0.16, 4.4), 2.75, if s == 1 then 2 else 1, true)
	end
end

function Kit.lab(p: Instance, o: CFrame, s: number, h: number)
	terrace(p, o)
	Grounds.sides(p, o)
	local r = s / 2
	local id = tonumber(p:GetAttribute("LabIndex")) or 1
	local alt = if id % 2 == 0 or id == 1 then 4 else 0
	local roof = o * cf(0, h, 0)
	part(p, "Roof", roof * cf(0, 0.5, 0), v(s + 2, 1, s + 2), steel, metal, true)
	part(p, "Crown", roof * cf(0, 1.4, -2), v(s - 3, 1, s - 5), ivory)
	part(p, "Canopy", roof * cf(0, -0.6, r + 1), v(s + 1, 1, 5), slate, metal)
	part(p, "Guide", roof * cf(0, -1.2, r + 3.45), v(s - 2, 0.25, 0.25), aqua, neon)
	local top = roof * cf(0, 2, 1)
	local exhibits: { [number]: string } = {
		[1] = "VOLTKIT",
		[2] = "LUMIFIN",
		[3] = "CINDERJAW",
		[8] = "APEX_RAPTOR",
		[9] = "VINESHELL",
		[12] = "PEBBLEHORN",
	}
	local species = exhibits[id]
	local height = 9 + alt
	local recess = if species then 4.5 else 0
	part(p, "Penthouse", top * cf(0, height / 2, -1 - recess / 2), v(28, height, 24 - recess), steel, metal)
	part(
		p,
		"UpperGlass",
		top * cf(0, height / 2, 11.1 - recess),
		v(24, height - 1, 0.38),
		rgb(29, 106, 135),
		Enum.Material.Glass
	)
	part(p, "Eave", top * cf(0, height, 0), v(27, 1.4, if species then 30 else 26), ivory)
	-- Rounded end caps on the service deck, behind the existing number plate.
	-- The canopy is decorative. Door jambs, roof collision and lab volume stay put.
	local edge = if species then 15 else 13
	local lip = top * cf(0, height, edge)
	part(p, "Cornice", lip * cf(0, 0.12, -0.36), v(24, 1.76, 1.38), ivory, metal)
	part(p, "Copper seam", lip * cf(0, -0.94, -0.06), v(24, 0.24, 0.52), gold, metal)
	for _, slope in { -1, 1 } do
		local corner = lip * cf(12 * slope, 0, -1.85)
		drum(p, corner, 5.1, 2.1, ivory, metal)
		drum(p, corner * cf(0, -1.01, 0), 5.24, 0.33, gold, metal)
		local elbow = lip * cf(slope * 10.86, -1.72, -0.52) * rot(0, 0, -slope * math.pi / 4)
		part(p, "Corner shield", elbow, v(1.35, 4.36, 1.06), steel, metal)
		part(p, "Window return", elbow * cf(-slope * 0.67, 0, 0), v(0.17, 4.12, 0.58), aqua, neon)
	end
	part(p, "LabBand", top * cf(0, height - 1, 12), v(23, 0.32, 0.5), aqua, neon)
	badge(p, top * cf(0, height, if species then 15.36 else 13.2), size(12, 2.85), string.format("LAB  %02d", id))
	if species then
		specimen(
			p,
			top * cf(0, 0.6, 11.02) * rot(0, if id % 2 == 1 then -1.96 else 1.96, 0),
			species,
			if height > 10 then 2.25 else 1.63
		)
		part(
			p,
			"Vivarium",
			top * cf(0, height / 2, 15.2),
			v(24, height - 0.8, 0.16),
			rgb(95, 230, 240),
			Enum.Material.Glass
		).Transparency =
			0.82
		part(p, "Backdrop", top * cf(0, height / 2, 6.97), v(21, height - 2, 0.15), rgb(39, 155, 188), neon).Transparency =
			0.63
		part(p, "Habitat", top * cf(0, 0, 10), v(24, 1, 7), steel)
		for _, sign in { -1, 1 } do
			part(p, "Light", top * cf(sign * 7, height - 0.84, 12), v(6, 0.42, 0.7), aqua, neon)
			Flora.tuft(p, top * cf(sign * 8.6, 0.48, 12), 3.12, id, true)
			Flora.vine(p, top * cf(sign * 11, 0, 15.7), 1.75)
		end
	end
	for j = -1, 1 do
		if species and j == 0 then
			continue
		end
		part(p, "Mullion", top * cf(j * (if species then 11 else 6), height / 2, 11.46), v(0.42, height, 0.6), dark)
	end
	part(p, "Balcony", top * cf(0, 0, 12.7), v(29, 0.6, 6), slate, metal)
	part(p, "Railing", top * cf(0, 1.65, 15), v(28, 0.18, 0.22), steel)
	for _, side in { -1, 1 } do
		local x = side * (r - 1)
		part(p, "Frame", o * cf(x, h / 2, r) * rot(0, 0.785, 0), v(3, h, 3), steel, metal)
		part(p, "Band", o * cf(x, 3, r), v(4.3, 0.65, 4.3), gold)
		part(p, "Jamb", o * cf(side * 5.6, 6, r + 0.6), v(1, 12, 1), slate)
		part(p, "Access", o * cf(side * 5.6, 8, r + 1.15), v(0.25, 6, 0.1), aqua, neon)
		part(p, "Sill", o * cf(side * 11, 3.8, r + 0.6), v(10, 0.5, 1.3), steel)
		part(p, "InteriorLight", o * cf(side * 9, h - 0.1, 0), v(1, 0.2, 25), ivory, neon)
		part(p, "FloorTrack", o * cf(side * 6, 0.29, 10), v(0.25, 0.05, 16), steel)
		part(p, "Stanchion", top * cf(side * 13, 0.9, 15), v(0.32, 1.8, 0.32), steel)
		part(p, "Chassis", top * cf(side * 13, height / 2, 11.6), v(2.2, height, 2.4), ivory)
		part(p, "Shoulder", top * cf(side * 13, height - 0.6, 11.6) * rot(0, 0, side * 0.73), v(2.6, 3, 2.6), gold)
		part(p, "Accent", top * cf(side * 13, height * 0.43, 12.95), v(0.56, height * 0.58, 0.2), steel)
		part(p, "Corner", o * cf(15.25 * side, 11.6, r + 0.85) * rot(0, 0, -side * 0.75), v(4, 1.42, 1.5), steel)
		part(p, "Inlay", o * cf(11 * side, 11.4, r + 0.48), v(9, 0.65, 0.38), slate)
		part(p, "Plinth", o * cf(11 * side, 1.6, r + 0.48), v(10, 2.65, 0.4), stone)
		part(p, "Liner", o * cf(side * (r - 0.52), 3, 0), v(0.13, 5.6, s - 1), steel)
		part(p, "LinerTrim", o * cf(side * (r - 0.4), 5.65, 0), v(0.14, 0.28, s - 1), teal)
	end
	Grounds.rooftop(p, top * cf(0, height, 0), id)
	local flank = if id % 2 == 0 then 1 else -1
	Flora.vine(p, lip * cf(flank * 12, 0.96, 0.72), 1.25)
	if id <= 3 or id == 8 or id == 9 then
		local planter = lip * cf(flank * 10.6, 1.38, -0.69)
		part(p, "Roof box", planter, v(5.2, 0.84, 2), teal, metal)
		Flora.tuft(p, planter * cf(0, 0.39, 0), 1.68, id, true)
		Flora.vine(p, planter * cf(flank * 0.88, 0.47, 1.34), 0.94)
	end
	local inside = o * cf(0, 8, -r + 0.68)
	part(p, "LabPanel", inside, v(s - 2, 11, 0.5), slate, metal)
	part(p, "LabStripe", inside * cf(0, 4, 0.3), v(s - 3, 0.35, 0.2), aqua, neon)
	badge(p, inside * cf(0, 1, 0.43), size(20, 3.4), string.format("LAB %02d   /   RESEARCH", id), ivory, teal)
	for j = -1, 1 do
		part(p, "FloorPanel", o * cf(j * 10, 0.218, -2), v(9.8, 0.035, 28), stone, Enum.Material.DiamondPlate)
	end
	local lamp = part(p, "Luminaire", o * cf(0, h - 0.2, 0), v(5, 0.35, 5), ivory, neon)
	local light = Instance.new("PointLight")
	light.Brightness = 1.2
	light.Range = 27
	light.Color = rgb(204, 240, 255)
	light.Parent = lamp
end
function Kit.bench(p: Instance, o: CFrame)
	part(p, "Worktop", o * cf(0, 1.55, 0), v(4.3, 0.3, 6.3), ivory)
	part(p, "Readout", o * cf(1.7, 2.7, 0) * rot(0, 0, -0.18), v(0.3, 2, 4), slate)
	part(p, "Sequence", o * cf(1.5, 2.7, 0) * rot(0, 0, -0.18), v(0.1, 0.45, 3), aqua, neon)
end
-- The outfitter stands behind the existing counter. Only the original station owns a prompt.
local function outfitter(p: Instance, o: CFrame)
	local npc = group(p, "Outfitter")
	local skin = rgb(232, 161, 106)
	local hair = rgb(70, 43, 36)
	local amber = rgb(223, 113, 34)
	local f = o * cf(0, 0, -2.96)
	local head = f * cf(0, 6.42, 0) * rot(-0.035, -0.11, 0)
	part(npc, "Vest", f * cf(0, 4.52, 0), v(2.15, 2.25, 1.22), amber, Enum.Material.Fabric)
	part(npc, "Apron", f * cf(0, 4.56, 0.65), v(1.59, 1.62, 0.12), slate)
	part(npc, "NameTag", f * cf(-0.41, 5.08, 0.73), v(0.52, 0.2, 0.08), aqua, neon)
	drum(npc, head, 1.78, 1.82, skin)
	drum(npc, head * cf(0, 0.62, 0), 2.04, 0.84, hair)
	drum(npc, head * cf(0, 0.91, 0), 2.16, 0.62, amber)
	drum(npc, head * cf(0, 1.24, 0), 1.81, 0.22, amber)
	part(npc, "Brim", head * cf(0, 0.59, 0.9), v(2.15, 0.13, 0.98), amber)
	part(npc, "Smile", head * cf(0, -0.41, 0.89), v(0.34, 0.068, 0.06), hair)
	for _, s in { -1, 1 } do
		part(npc, "Eye", head * cf(s * 0.35, -0.04, 0.816), v(0.135, 0.28, 0.08), hair)
		part(npc, "Smile", head * cf(s * 0.207, -0.36, 0.867) * rot(0, 0, s * 0.74), v(0.17, 0.07, 0.065), hair)
		part(npc, "Hair", head * cf(s * 0.846, 0.06, 0.2), v(0.26, 0.74, 0.62), hair)
		local lens = head * cf(s * 0.45, 0.97, 1.08) * rot(math.pi / 2, 0, 0)
		drum(npc, lens, 0.81, 0.3, dark)
		drum(npc, lens * cf(0, 0.17, 0), 0.58, 0.1, teal, Enum.Material.Glass)
		drum(npc, lens * cf(0.07, 0.25, 0.1), 0.2, 0.04, ivory)
		part(npc, "Tee", f * cf(s * 1.35, 4.93, 0.25) * rot(-0.36, 0, 0.17 * s), v(0.73, 1.24, 1.06), ivory)
		part(npc, "Glove", f * cf(s * 1.29, 4.53, 1.14) * rot(0.02, -0.22 * s, 0), v(0.69, 0.68, 1.5), hair)
		part(npc, "Cuff", f * cf(s * 1.34, 4.55, 0.82), v(0.76, 0.74, 0.36), gold, metal)
		part(npc, "Crate", o * cf(s * 5, 1.66, 2.66), v(3, 2.66, 1.72), steel, metal)
		part(npc, "Cap", o * cf(s * 5, 3.05, 2.66), v(3.14, 0.37, 1.83), gold, metal)
		part(npc, "Panel", o * cf(s * 5, 1.87, 3.54), v(2.41, 1.8, 0.14), slate, metal)
		part(npc, "Seal", o * cf(s * 5, 2.65, 3.66), v(0.65, 0.92, 0.21), ivory)
		part(npc, "Power", o * cf(s * 5, 1.55, 3.64), v(1.35, 0.18, 0.12), aqua, neon)
	end
end

function Kit.kiosk(p: Instance, o: CFrame, title: string, color: Color3)
	part(p, "Base", o * cf(0, 0.45, -2), v(16, 0.4, 10), steel)
	part(p, "Back", o * cf(0, 5, -5), v(14, 9, 1), slate, metal, true)
	part(p, "Worktop", o * cf(0, 4, 0), v(15, 0.4, 4.5), ivory)
	part(p, "Fascia", o * cf(0, 2, 2.1), v(13, 2.6, 0.25), slate)
	part(p, "Status", o * cf(0, 2.8, 2.3), v(11, 0.25, 0.2), color, neon)
	for _, s in { -1, 1 } do
		part(p, "Post", o * cf(s * 6.6, 5, -3), v(1.3, 10, 2), steel, metal, true)
		part(p, "Beacon", o * cf(s * 6.6, 7, -1.95), v(0.45, 4, 0.2), color, neon)
		part(p, "Wing", o * cf(s * 7, 10, -1) * rot(0, 0, -s * 0.55), v(4, 1.6, 10), steel)
	end
	part(p, "Roof", o * cf(0, 10.6, -1), v(13, 1.7, 10), color)
	part(p, "Awning", o * cf(0, 9.7, 4), v(14, 0.35, 0.4), ivory, neon)
	Build.sign("Sign", o * v(0, 12, 4.1), o.ZVector, Vector2.new(15, 2.8), title, p)
	if p.Name == "WeaponShop" then
		outfitter(p, o)
	else
		-- A small service robot behind the counter.
		part(p, "Body", o * cf(0, 4, -3), v(2.6, 3, 1.6), color)
		part(p, "Head", o * cf(0, 6.6, -3), v(3.2, 2.3, 2), steel)
		part(p, "Visor", o * cf(0, 6.6, -1.95), v(2.8, 1.5, 0.2), slate)
		for _, s in { -1, 1 } do
			part(p, "Optic", o * cf(s * 0.6, 6.6, -1.8), v(0.36, 0.7, 0.15), aqua, neon)
			part(p, "Arm", o * cf(s * 1.65, 4.8, -2) * rot(-0.8, 0, 0), v(0.8, 0.9, 2), color)
		end
		part(p, "Brim", o * cf(0, 7.85, -2.62), v(3.55, 0.28, 2.92), color)
		drum(p, o * cf(0, 8.15, -3), 2.72, 0.63, slate)
	end

	for _, s in { -1, 1 } do
		local f = o * cf(7.5 * s, 0, 1.3)
		part(p, "Locker", f * cf(0, 1.96, 0), v(2.6, 3.8, 3.6), steel, metal)
		part(p, "Lid", f * cf(0, 4, 0), v(2.8, 0.46, 3.8), dark, metal)
		part(p, "Latch", f * cf(0, 3.72, 1.9), v(0.75, 0.92, 0.3), gold)
		part(p, "Display", f * cf(0, 1.9, 1.84), v(0.45, 1.5, 0.15), aqua, neon)
		part(p, "Chevron", o * cf(5 * s, 2.1, 2.3) * rot(0, 0, s * 0.43), v(0.8, 2, 0.22), ivory)
	end
	part(p, "Terminal", o * cf(-4, 4.95, 1) * rot(-0.35, 0, 0), v(3, 1.6, 0.6), dark)
	part(p, "Screen", o * cf(-4, 5.08, 1.32) * rot(-0.35, 0, 0), v(2.6, 1.18, 0.08), teal, neon)
	for i = 0, 3 do
		local d = o * cf(4, 4.8 + i * 1.12, -4.12)
		part(p, "Shelf", d, v(3.3, 0.15, 1.52), steel)
		for j = -1, 1 do
			drum(p, d * cf(j, 0.47, 0), 0.62, 0.83, if j == 0 then aqua else color)
		end
	end
end
return Kit
