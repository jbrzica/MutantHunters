--!strict
-- Visual landmarks along the existing playable routes. Every part is non-interactive.
-- Terrain, parkour, combat cover, gate fields and spawn anchors still belong to TierWorld.
local A = require(script.Parent.CampusParts)
local Flora = require(script.Parent.CampusFlora)
local part, rod, drum, group = A.part, A.rod, A.drum, A.group
local slate, steel, ivory, aqua, gold = A.slate, A.steel, A.ivory, A.aqua, A.gold
local v, cf, rot = Vector3.new, CFrame.new, CFrame.Angles
local rgb = Color3.fromRGB
local metal, neon, rust = Enum.Material.Metal, Enum.Material.Neon, Enum.Material.CorrodedMetal
local ochre, orange = rgb(160, 84, 38), rgb(255, 131, 45)
local purple, iris = rgb(108, 69, 154), rgb(201, 124, 255)
local Art = {}

-- Taper the tall prisms with two facets and carry their colour down into the rock.
function Art.gem(p: Instance, crystal: BasePart)
	local o = crystal.CFrame
	local d = crystal.Size.X
	local h = crystal.Size.Y
	for _, s in { -1, 1 } do
		local facet = o * cf(0, h / 2, 0) * rot(0, s * math.pi / 2, 0) * cf(0, d * 0.56, -d * 0.25)
		A.wedge(
			p,
			facet,
			v(d, d * 1.14, d * 0.5),
			if s > 0 then crystal.Color else crystal.Color:Lerp(ivory, 0.46),
			Enum.Material.Glass
		)
	end
	part(p, "Facet", o * cf(d * 0.34, h * 0.08, d * 0.51), v(d * 0.08, h * 0.8, 0.09), iris, neon)
	if d > 2.5 then
		local base = o * cf(0, 1.5 - h / 2, 0)
		for _, s in { -1, 1 } do
			part(
				p,
				"Shard",
				base * cf(s * d * 0.57, 0, 0) * rot(0, 0, -s * 0.53),
				v(d * 0.46, d * 1.85, d * 0.52),
				purple,
				Enum.Material.Glass
			)
		end
	end
end

-- Broken roof trusses, a row of dark clerestories and oxidised service pipes on the north shelf.
local function mill(p: Instance, o: CFrame)
	local width = 27
	for i = -3, 3 do
		local f = o * cf(i * width, 0, 0)
		local h = if i == 1 then 16 elseif i == 2 then 31 else 43
		part(p, "Brick", f * cf(0, h / 2, 0), v(width - 0.18, h, 12), rgb(113, 64, 53), Enum.Material.Brick)
		for _, s in { -1, 1 } do
			part(p, "Column", f * cf(s * 12.7, 22, 6), v(1.7, 48, 3), ochre, rust)
			if i ~= 1 then
				local t = f * cf(s * 6, h - 9, 6.1)
				part(p, "Window", t, v(10, 11, 0.6), slate, metal)
				for k = 0, 2 do
					if (k + i + s) % 4 ~= 1 then
						part(
							p,
							"Pane",
							t * cf((k - 1) * 3.1, 0, 0.36),
							v(2.7, 9.3, 0.25),
							rgb(114, 139, 145),
							Enum.Material.Glass
						)
					end
				end
				part(p, "Sash", t * cf(0, 0, 0.52), v(10, 0.72, 0.24), ochre, rust)
			end
			local apex = f * v(0, 57, 6)
			if s < 0 or i ~= 1 then
				rod(p, f * v(s * 12.9, 45, 6), apex, 1.64, ochre, rust)
				rod(p, f * v(s * 7, 45, 6), apex, 0.96, steel, rust)
			end
			if i < 1 or i == 3 then
				part(p, "Roof", f * cf(s * 6.82, 51, 0) * rot(0, 0, -s * 0.73), v(19, 1.4, 16), steel, rust)
			end
		end
		part(p, "Beam", f * cf(0, 45, 6), v(27, 2, 2), ochre, rust)
		part(p, "ServiceDuct", f * cf(0, 20, 7.6) * rot(0, 0, math.pi / 2), v(27, 3, 3), ochre, rust).Shape =
			Enum.PartType.Cylinder
		if i % 2 == 0 then
			part(p, "RunningLight", f * cf(0, 22, 7), v(10, 0.55, 0.74), orange, neon)
		end
	end
	A.badge(p, o * cf(-54, 34, 8), Vector2.new(41, 10), "OXIDE  /  02", gold, slate)
end

function Art.foundry(parent: Instance, y: number)
	local p = group(parent, "Oxide Works")
	local a, b = v(620, y + 62, -290), v(780, y + 62, -370)
	local truss = CFrame.lookAt((a + b) * 0.5, b)
	local length = (b - a).Magnitude
	for _, side in { -1, 1 } do
		local f = truss * cf(5 * side, 0, 0)
		for _, h in { -7, 7 } do
			part(p, "Span", f * cf(0, h, 0), v(1.7, 2.4, length), ochre, rust)
		end
		for i = 0, 11 do
			local k = if i % 2 == 0 then 7 else -7
			rod(p, f * v(0, k, (i / 12 - 0.5) * length), f * v(0, -k, ((i + 1) / 12 - 0.5) * length), 1.45, ochre, rust)
		end
	end
	part(p, "Gantry", truss * cf(0, -7, 0), v(10, 1.55, length), steel, metal)
	for _, side in { -1, 1 } do
		drum(
			p,
			truss * cf(side * 2.35, 0, 0) * rot(math.pi / 2, 0, 0),
			4,
			length,
			if side == 1 then gold else slate,
			metal
		)
	end
	for i, base in { a, b } do
		local origin = cf(base.X, y, base.Z)
		local height = if i == 1 then 100 else 120
		for _, h in { 12, 22, 54, 70, height - 14, height - 3 } do
			drum(p, origin * cf(0, h, 0), 16, 2.7, ochre, rust)
			drum(p, origin * cf(0, h + 1.6, 0), 15, 0.65, orange, neon)
		end
		for j = 0, 5 do
			local f = origin * rot(0, j * math.pi / 3, 0) * cf(0, 0, 7.2)
			part(p, "Flue", f * cf(0, 36, 0), v(1.4, 71, 1.5), steel, metal)
		end
	end
	-- Put the far installations on the north and east perimeter instead of the combat floor.
	-- The perimeter cliff is around 30 studs tall. Raise the broken factory above it.
	part(p, "FactoryFooting", cf(798, y + 11, -710), v(190, 23, 14), rgb(86, 68, 67), Enum.Material.Rock)
	mill(p, cf(798, y + 22, -710))
	Flora.refinery(p, cf(593, y + 25, -722))
	Flora.refinery(p, cf(927, y + 24, -432) * rot(0, -math.pi / 2, 0))
end

function Art.expanse(parent: Instance, y: number)
	local p = group(parent, "Amethyst Fault")
	-- Arch and eroded lip on the outer canyon wall, away from the floor and research bridges.
	for i = 0, 13 do
		local h = 57 + 24 * math.cos(i * 1.77)
		local f = cf(-929, y - 6, -668 + i * 53) * rot(0, math.pi / 2, 0)
		part(
			p,
			"Escarpment",
			f * cf(0, h / 2, 0) * rot(0, 0, i % 3 * 0.037 - 0.037),
			v(60, h, 16),
			if i % 3 == 0 then rgb(107, 83, 147) else rgb(83, 68, 124),
			Enum.Material.Rock
		)
		part(p, "Strata", f * cf(0, h - 4, 0), v(59, 5, 17), purple, Enum.Material.Slate)
		if i % 3 == 1 then
			Flora.geode(p, f * cf(-42, h - 7, 0))
		end
	end
	for _, x in { -810, -652 } do
		local f = cf(x, y, -712)
		for _, s in { -1, 1 } do
			part(p, "Vault", f * cf(s * 49, 47, 0) * rot(0, 0, s * 0.09), v(21, 101, 15), purple, Enum.Material.Slate)
			part(p, "Vault", f * cf(s * 29, 98, 0) * rot(0, 0, s * 0.68), v(21, 60, 15), purple, Enum.Material.Slate)
		end
		part(p, "Keystone", f * cf(0, 115, 0), v(36, 20, 19), rgb(135, 99, 180), Enum.Material.Rock)
		part(p, "Cut", f * cf(0, 114, 10), v(19, 1, 1), iris, neon)
	end
	-- Faceted spurs and hanging shards frame the two natural arches.
	for i = 0, 7 do
		local t = cf(-867 + i * 38, y + 12, -703) * rot(0, 0.22, 0.49 * math.sin(1.85 * i))
		local h = 26 + 13 * math.cos(1.63 * i)
		local spike = part(
			p,
			"VioletQuartz",
			t * cf(0, h * 0.5, 0),
			v(6, h, 5),
			rgb(146 + 9 * (i % 3), 85, 207),
			Enum.Material.Glass
		)
		Art.gem(p, spike)
	end
	for _, x in { -810, -652 } do
		for j = -2, 2 do
			local tip = cf(x + 7 * j, y + 103, -703) * rot(0.13, j, 0.08 * j)
			local h = 10 + 8 * math.cos(j * 2.7)
			part(p, "Pendant", tip * cf(0, -h / 2, 0), v(3.9, h, 3.8), purple, Enum.Material.Glass)
			A.wedge(p, tip * cf(0, -h - 3, 0) * rot(math.pi, 0, 0), v(3.9, 6.1, 3.8), iris, neon)
		end
	end
	Flora.geode(p, cf(-903, y, -706))
	Flora.geode(p, cf(-926, y, -381) * rot(0, -math.pi / 2, 0))
	for i = 0, 5 do
		local f = cf(-825 + i * 46, y + 6, -705)
		local h = 39 + 23 * math.sin(1.7 * i)
		part(p, "Basalt", f * cf(0, h / 2 - 5, 0) * rot(0, 0.05, 0.04), v(48, h, 14), purple, Enum.Material.Rock)
		part(p, "Shelf", f * cf(0, h - 4, 0), v(51, 5, 16), rgb(158, 105, 205), Enum.Material.Slate)
		if i % 2 == 0 then
			Flora.fir(p, f * cf(0, h - 5, 0), 24)
		end
	end
end

function Art.crossing(p: Instance, o: CFrame, width: number)
	for _, s in { -1, 1 } do
		part(p, "Guide", o * cf(0, 3.18, s * 4.4), v(width + 10, 0.36, 0.7), iris, neon)
		for _, k in { -1, 1 } do
			local f = o * cf(s * (width * 0.5 + 3), 0, k * 4.5)
			part(p, "Tower", f * cf(0, 3, 0), v(1.7, 10, 1.7), slate, metal)
			part(p, "Socket", f * cf(0, 7, 0), v(2.4, 1.8, 2.4), purple, metal)
			part(p, "Beacon", f * cf(0, 8.5, 0) * rot(0.65, 0, 0.76), v(1.5, 1.5, 1.5), iris, neon)
		end
	end
end

-- The station sits beyond the north play boundary. It silhouettes the summit from the ramps.
local function station(p: Instance, o: CFrame)
	for i = -1, 1 do
		local f = o * cf(42 * i, 0, if i == 0 then 4 else 0)
		local h = if i == 0 then 44 else 25
		part(p, "Base", f * cf(0, h * 0.5 - 6, 0), v(40, h + 12, 21), slate, metal)
		for _, s in { -1, 1 } do
			local side = f * cf(s * 17.8, 0, 11)
			part(p, "Buttress", side * cf(0, h * 0.5, 0), v(3.55, h + 3, 4), ivory, metal)
			part(p, "Indicator", side * cf(0, h * 0.64, 2.1), v(1.2, h * 0.37, 0.34), orange, neon)
			part(p, "Brace", side * cf(0, 4, 0) * rot(0.33, 0, 0), v(4.5, 18, 6), steel, metal)
		end
		for j = 0, 4 do
			local pane = f * cf((j - 2) * 6.33, h - 7, 10.72)
			part(p, "Window", pane, v(5.96, 8, 0.65), rgb(33, 127, 164), Enum.Material.Glass)
			part(p, "CabinLight", pane * cf(0, 3.6, 0.44), v(5.8, 0.51, 0.36), aqua, neon)
		end
		part(p, "Cornice", f * cf(0, h, 1), v(42, 3, 25), steel, metal)
		part(p, "Snow", f * cf(0, h + 2.6, 1), v(42.4, 2.33, 25.6), ivory, Enum.Material.Snow)
		part(p, "Band", f * cf(0, h - 13, 11.3), v(32, 2, 1.1), gold, metal)
		if i == 0 then
			A.badge(p, f * cf(0, 22, 11.5), Vector2.new(31, 8), "POLAR  /  04", ivory, slate)
			drum(p, f * cf(0, h + 7, 0), 21, 8, slate, metal)
			part(p, "Radome", f * cf(0, h + 11, 0), v(23, 23, 23), ivory, Enum.Material.SmoothPlastic).Shape =
				Enum.PartType.Ball
			A.rim(p, f * cf(0, h + 9, 0), 11.7, 1.2, 0.75, 16, aqua, neon)
		else
			local mast = f * cf(9 * i, h, 0)
			drum(p, mast * cf(0, 17, 0), 1.7, 34, steel, metal)
			drum(p, mast * cf(0, 34, 0), 2.3, 2.9, orange, neon)
			for k = 0, 3 do
				part(p, "Antenna", mast * cf(0, 19 + 3.2 * k, 0), v(13 - k * 2, 0.75, 1), ivory, metal)
			end
		end
	end
end

function Art.summit(parent: Instance, top: number)
	local p = group(parent, "Polar Observatory")
	for i = -5, 5 do
		local h = if i == 0 then 237 else 112 + 65 * math.cos(1.6 * i) ^ 2
		local f = cf(i * 76, top, -1284)
		Flora.peak(p, f, 137, h, 32, rgb(106, 137, 167), 0.49)
		Flora.peak(p, f * cf(-24, 0, 18), 79, h * 0.71, 12, rgb(77, 102, 135), 0.24)
		for j = 0, 1 do
			Flora.fir(p, f * cf(j * 37, 9, 25), 25 + 14 * math.cos(i * 0.65 + j) ^ 2)
		end
	end
	station(p, cf(166, top + 10, -1268))
	local peak = cf(0, top + 234, -1284)
	drum(p, peak, 22, 18, slate, metal)
	drum(p, peak * cf(0, 16, 0), 5, 36, ivory, metal)
	A.rim(p, peak * cf(0, 15, 0), 26, 1.4, 1.45, 20, aqua, neon)
	for _, s in { -1, 1 } do
		local x = if s < 0 then -575 else 417
		for j = 0, 4 do
			local f = cf(x, top - 32, -900 - j * 72) * rot(0, s * math.pi / 2, 0)
			Flora.peak(p, f, 90, 116 + 47 * math.sin(j * 1.6), 13, rgb(102, 131, 162), 0.38)
		end
	end
end

function Art.gate(parent: Instance, o: CFrame, width: number, tier: number)
	local p = group(parent, "Ascent_" .. tier)
	local tone = if tier == 2 then ochre elseif tier == 3 then purple else ivory
	local light = if tier == 2 then orange elseif tier == 3 then iris else aqua
	for _, s in { -1, 1 } do
		local post = o * cf(s * (width / 2 - 0.9), 0, 0)
		part(p, "Column", post * cf(0, 15, 0), v(4.5, 30, 4.7), slate, metal)
		part(p, "Facade", post * cf(0, 16, 2.4), v(4.5, 27, 1), tone, metal)
		part(p, "Guide", post * cf(0, 16, 3), v(1.3, 18, 0.32), light, neon)
		for _, h in { 5, 26, 30 } do
			part(p, "Shoulder", post * cf(0, h, 0), v(6.7, 2.4, 7), steel, metal)
		end
		part(p, "Brace", post * cf(-s * 5.7, 24, 0) * rot(0, 0, s * 0.78), v(4, 17, 5), tone, metal)
		part(p, "Light", post * cf(-s * 5.7, 24, 2.65) * rot(0, 0, s * 0.78), v(0.56, 14, 0.3), light, neon)
		for j = 0, 4 do
			local f = o * cf((width * 0.48 - 2) * s, -j * 0.25, j * 9 + 5)
			if tier == 2 then
				f = f * cf(0, -j * 2.3 - 1, 0)
			end
			part(p, "Trailpost", f * cf(0, 2.4, 0), v(1.35, 7, 1.35), slate, metal)
			part(p, "Signal", f * cf(0, 5.25, 0), v(1.42, 0.66, 1.42), light, neon)
		end
	end
	part(p, "Lintel", o * cf(0, 30, 2.24), v(width, 1.1, 0.7), light, neon)
end
return Art
