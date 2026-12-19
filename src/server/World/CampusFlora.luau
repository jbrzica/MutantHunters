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

-- Broad, overlapping leaf fans. Flattened crowns leave daylight below the
-- upper layer, with warm edges on the sky-facing side and a cool underside.
local function fan(p: Instance, f: CFrame, size: Vector3, tint: Color3)
	local b = part(p, "Crown", f, size, tint, Enum.Material.Grass)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = b
end
function Flora.crown(p: Instance, o: CFrame, width: number, shade: Color3, rich: boolean)
	-- Spend the extra leaf clusters only at eye level in the central gardens.
	-- The outer forest keeps its spread, using fewer, broader fans per tree.
	local garden = math.abs(o.X) < 157 and math.abs(o.Z) < 157
	local count = if rich then (if garden then 8 else 6) else 5
	local seed = math.sin(o.X * 0.49 + o.Z * 0.23) * 3
	local shadow = shade:Lerp(rgb(26, 84, 65), 0.56)
	local light = shade:Lerp(rgb(210, 205, 61), 0.48)
	for i = 1, count do
		local t = i / count
		local angle = i * 2.4 + seed
		local pivot = o * rot(0, angle, 0)
		local d = width * ((if garden then 0.68 else 0.724) + 0.098 * math.sin(1.8 * i + seed))
		local reach = if i == count then 0 else width * (0.50 - 0.31 * t)
		local y = width * (t * 0.43 - 0.11 + 0.057 * math.cos(angle * 2))
		local f = pivot * cf(0, y, reach) * rot(0.13 * math.cos(angle), 0, 0.12 * math.sin(angle))
		if i <= (if garden and rich then 4 else 2) then
			rod(p, o * v(0, -width * 0.34, 0), f.Position, width * 0.068, bark, Enum.Material.Wood)
		end
		local hue = if t < 0.44 then shadow:Lerp(shade, t / 0.44) else shade:Lerp(light, (t - 0.44) * 1.58)
		fan(p, f, v(d * 1.14, d * (0.44 + 0.1 * t), d * 0.86), hue)
		if rich and (if garden then i % 2 == 0 else i == 4) then
			-- Smaller outer lobes break up the round silhouette without a mesh asset.
			for _, side in { -1, 1 } do
				local offset = f
					* cf(d * 0.31 * side, d * (0.16 + side * 0.049), d * 0.13)
					* rot(0.14, side * 0.7, -0.13 * side)
				fan(p, offset, v(d * 0.67, d * 0.27, d * 0.45), hue:Lerp(light, 0.49 + side * 0.21))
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

-- The original solid stem stays in the same position; only the cap is ornamental.
function Flora.mushroom(p: Instance, o: CFrame, seed: number)
	local tint = if seed % 3 == 0 then rgb(13, 157, 154) else rgb(80, 169, 94)
	local f = o * rot(0, seed, 0.12 * math.sin(seed))
	oval(p, "MushroomCap", f * cf(0, 1, 0), v(10.7, 4.8, 10.7), tint)
	local skirt = drum(p, f * cf(0, -0.23, 0), 9.2, 0.37, rgb(146, 251, 184), neon)
	skirt.Transparency = 0.18
	drum(p, f * cf(0, -0.64, 0), 6.4, 0.47, rgb(223, 202, 151), Enum.Material.Wood)
	for i = 0, 5 do
		local q = f * rot(0, 1.047 * i, 0) * cf(0, 2.85, 3.2) * rot(0.39, 0, 0)
		oval(p, "Spot", q, v(1.6, 0.4, 1.28), rgb(218, 243, 156))
	end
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
	-- The foreground bough arches over the lane. Keep the centre and the
	-- right-hand view to the snow peak clear at player height.
	local tip = v(-7.3, 15.2, 39.6)
	rod(p, elbow, tip, 0.45, bark, Enum.Material.Wood)
	for i = 0, 4 do
		local joint = elbow:Lerp(tip, i / 4)
		twig(p, joint, joint + v(2.76, 0.48 + 0.84 * math.sin(i * 1.85), -1.42), i + 2)
	end
	twig(p, knot, v(-5.4, 14.83, 39.2), 3)
	local fork = v(15, 15.2, 39.3)
	rod(p, v(24, 9.3, 47), fork, 0.65, bark, Enum.Material.Wood)
	twig(p, fork, v(12.1, 14.35, 39.2), 2)
	twig(p, fork, v(11.9, 15.15, 37.1), 5)
	twig(p, fork, v(17.2, 15.25, 40.86), 8)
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

-- Each fan is three pointed boughs, offset by a sixth of a turn from the
-- next fan. The high corner of a CornerWedge is at (+X,-Z) in local space.
-- Two fans keep the six foliage parts of the old distant silhouette.
function Flora.fir(p: Instance, o: CFrame, h: number, frost: boolean?)
	local seed = math.sin(o.X * 0.71 + o.Z * 0.28)
	local snowbound = if frost ~= nil then frost else o.Z < -833 and o.Y > 79
	local rise = if h >= 38 then 3 else 2
	local span = h * (0.208 + 0.022 * seed)
	local root = o * rot(0.021 * seed, seed * 2.7, 0.038 * math.cos(o.Z))
	rod(p, o.Position, root * v(0, h * 0.84, 0), h * 0.076, bark, Enum.Material.Wood)
	for j = 1, rise do
		local t = (j - 1) / (rise - 1)
		local bottom = h * (0.154 + t * 0.356)
		local length = h * (0.41 + t * 0.08)
		local w = span * (1.14 - t * 0.45)
		local tier = root * cf(0, bottom + length / 2, 0) * rot(0, j * 1.047, 0)
		local low = rgb(24, 78, 65):Lerp(rgb(51, 102, 79), t)
		local sun = rgb(87, 141, 76):Lerp(rgb(118, 166, 88), t)
		local cap = snowbound and j == rise
		for side = 0, 2 do
			local twist = math.sin(1.91 * side + 3.2 * seed + j)
			local axis = tier * rot(0, side * math.pi * 2 / 3 + twist * 0.082, 0)
			local spread = w * (1 + 0.18 * twist)
			local lift = if cap then 0 else h * 0.048 * twist
			local light = math.clamp(0.35 + 0.51 * axis.LookVector.X + 0.17 * seed, 0, 1)
			local tint = if cap then rgb(164, 196, 220):Lerp(rgb(237, 246, 253), light) else low:Lerp(sun, light)
			local b = part(
				p,
				if cap then "Rime" else "Bough",
				axis * cf(-0.47 * spread, lift / 2, 0.47 * w),
				v(spread, length - lift, w),
				tint,
				if cap then Enum.Material.Snow else Enum.Material.Grass
			)
			b.Shape = Enum.PartType.CornerWedge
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
	-- Spring just under the treeline, set back into the cliff. All decoration
	-- stays outside the centre lane behind the original translucent curtain.
	local function bank(f: CFrame, w: number, h: number, d: number, tone: Color3, mat: Enum.Material)
		local stone = part(p, "Waterworn ledge", f, v(w, h, d), tone, mat)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = stone
		return stone
	end
	local wet = rgb(72, 92, 102)
	local fern = rgb(111, 149, 62)
	local pool = rgb(107, 195, 205)
	local white = rgb(206, 239, 241)
	local water = bank(cf(-406, 43.48, -96), 11, 1.56, 24, pool, Enum.Material.Ice)
	water.Transparency = 0.16
	for _, s in { -1, 1 } do
		for i = 0, 4 do
			local h = 52 - 8 * i + 4 * math.sin(1.7 * i + s)
			local z = -96 + s * (14 + i * 2.35)
			local base = cf(-406 + 1.86 * i, 0, z) * rot(0.06 * s, 0.27 * math.sin(i + s), -0.09)
			local tip = base * cf(0, h, 0)
			local w = 10.4 - 0.75 * i
			part(
				p,
				"Schist",
				base * cf(0, h * 0.39, 0),
				v(w, h * 1.14, 8.2),
				wet:Lerp(rgb(109, 115, 128), i / 5),
				Enum.Material.Rock
			)
			wedge(
				p,
				base * cf(w * 0.47, h * 0.33, 0) * rot(0, -math.pi / 2, 0),
				v(7, h * 0.9, w * 0.93),
				wet,
				Enum.Material.Slate
			)
			bank(tip * cf(0, -1.98, 0), w * 1.33, 6.6, 10.6, wet, Enum.Material.Rock)
			bank(tip * cf(0, 0.34, 0), w * 1.22, 2.7, 9.4, fern, Enum.Material.Grass)
			if i == 1 or i == 4 then
				Flora.fir(p, cf(tip.Position), 14 + i + s)
			else
				Flora.tuft(p, tip * cf(1, 1, 1), 3.7, i + 4, i == 2)
			end
			if i < 3 then
				Flora.vine(p, tip * cf(w * 0.57, 0.7, 0) * rot(0, math.pi / 2, 0), 1.9)
			end
		end
		for j = 0, 4 do
			local f = cf(-398 + j * 3.1, 1.1, -96 + s * (15.6 + 1.1 * math.sin(j + s))) * rot(-0.15 * s, 0.33 * j, 0.16)
			local size = if j == 0 then 11 else 4 + 2 * math.cos(j + s) ^ 2
			bank(f, 7.3, size, 6.4, wet, Enum.Material.Rock)
			bank(f * cf(0, 0.41 * size, 0), 5.4, size * 0.24, 5.1, fern, Enum.Material.Grass)
			Flora.tuft(p, f * cf(0, size * 0.46, 0), 2.6, j + 2, j % 2 == 1)
		end
	end
	-- The original see-through curtain stays behind the water. Three curved
	-- tongues spill off the lip at different depths and broaden into the pool.
	local function froth(f: CFrame, w: number, h: number, d: number, opacity: number)
		local foam = bank(f, w, h, d, white, Enum.Material.SmoothPlastic)
		foam.Name = "Foam"
		foam.Transparency = 1 - opacity
		foam.CastShadow = false
	end
	local function spill(z: number, width: number, reach: number, drift: number, shade: Color3)
		-- One continuous untextured beam per channel also works when motion
		-- is disabled. Local weather only adds the fast highlights and mist.
		local function knot(pos: Vector3, tangent: Vector3)
			local node = Instance.new("Attachment")
			node.CFrame = CFrame.fromMatrix(pos - water.Position, tangent.Unit, -Vector3.zAxis)
			node.Parent = water
			return node
		end
		local lip = v(-403.58, 44.12, -96 + z)
		local last = v(-404.1 + reach, -0.4, -96 + z + drift)
		local sheet = Instance.new("Beam")
		sheet.Name = "Spring veil"
		sheet.Attachment0 = knot(lip, v(1, -0.14, 0))
		sheet.Attachment1 = knot(last, v(reach / 85, -1, 0))
		sheet.Width0 = width * 1.12
		sheet.Width1 = width * 1.32
		sheet.Segments = 14
		-- Horizontal launch and gravity give a round lip and a steep lower fall.
		sheet.CurveSize0 = reach / 3
		sheet.CurveSize1 = 28.6
		sheet.LightInfluence = 0.56
		sheet.LightEmission = 0.055
		sheet.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, white),
			ColorSequenceKeypoint.new(0.18, shade),
			ColorSequenceKeypoint.new(0.63, shade:Lerp(rgb(199, 224, 241), 0.38)),
			ColorSequenceKeypoint.new(1, rgb(232, 249, 255)),
		})
		sheet.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.18),
			NumberSequenceKeypoint.new(0.45, 0.34),
			NumberSequenceKeypoint.new(1, 0.14),
		})
		sheet.Parent = water
		froth(cf(lip), 2.85, 0.78, width * 1.18, 0.62)
		for i = -2, 2 do
			local offset = math.sin(2.23 * i + z)
			local f = cf(last + v(0.44 + offset, 0.56 + 0.43 * offset, width * i * 0.21))
			froth(f, 4.4, 1.72 + offset, width * 0.55, 0.7)
			froth(f * cf(2.46, -0.5, 0.34), 4.2, 0.57, 3.64, 0.53)
			local wake = f * cf(5.2 + 1.55 * offset, -0.69 - 0.43 * offset, i * 0.64)
			froth(wake * rot(0, -0.19 * i, 0), 1.46, 0.17, 3.17, 0.57)
		end
	end
	spill(-7.12, 7.3, 5.3, -1.1, rgb(81, 154, 183))
	spill(-0.9, 10.1, 9.2, 0.73, rgb(98, 189, 207))
	spill(6.88, 6.4, 6.4, 1.2, rgb(85, 163, 187))
	-- Split the outside flow with dark, wet rock and trailing vegetation.
	for index, ledge in { { -8, 34, 7 }, { 9.2, 23, 8.6 }, { -10.5, 10, 11 }, { 10.1, 4, 8 } } do
		local f = cf(-401.1, ledge[2], -96 + ledge[1]) * rot(0.19 * math.sin(index), 0.34 * index, -0.18)
		local size = ledge[3]
		bank(f, size, size * 0.86, size * 0.85, wet, Enum.Material.Slate)
		bank(f * cf(0.3, size * 0.32, 0), size * 0.78, 1.5, size * 0.72, fern, Enum.Material.Grass)
		Flora.tuft(p, f * cf(0.32, size * 0.42, 0), 1.95, index + 2, false)
	end
end

-- Stone pavers gradually give way to forest dirt. Root flares on the two
-- gateway trees leave the middle free for the trail and shoulder camera.
local function greenway(p: Instance)
	local granite = rgb(126, 127, 116)
	local rng = Random.new(64931)
	for i = 0, 11 do
		for _, s in { -1, 1 } do
			local x = s * (2.9 + rng:NextNumber(-0.4, 0.4))
			local f = cf(x, 1.88, -152 - 3.74 * i) * rot(0, rng:NextNumber(-0.09, 0.09), 0)
			if i < 6 or i % 3 == s + 1 then
				part(
					p,
					"Worn paver",
					f,
					v(5.5 - i * 0.15, 0.63, 3.57 - i * 0.048),
					granite:Lerp(rgb(137, 112, 81), i / 12),
					Enum.Material.Cobblestone
				)
			end
		end
	end
	for _, s in { -1, 1 } do
		local f = cf(17 * s, 1.53, if s == 1 then -187 else -171)
		local base = f * cf(0, 1, 0)
		local elbow = f * cf(-s * 2, 11, 0)
		local head = elbow * cf(-s * 4, 9, -2)
		rod(p, base.Position, elbow.Position, 4.2, bark, Enum.Material.Wood)
		rod(p, elbow.Position, head.Position, 2.85, bark, Enum.Material.Wood)
		for j = 0, 5 do
			local f2 = f * rot(0, j * math.pi / 3, 0)
			rod(p, f2 * v(0, 6, 0), f2 * v(0, 1.4, 4.5), 1.7, bark, Enum.Material.Wood)
			rod(p, f2 * v(0, 1.4, 4.5), f2 * v(0, -0.2, 8.5), 1.1, bark, Enum.Material.Wood)
			local stem = f2 * cf(0, 0.55, 5)
			Flora.tuft(p, stem, 2.9, j, j % 2 == 0)
		end
		local leafTip = head * v(-s * 8, 1.4, -3)
		rod(p, head.Position, leafTip, 1.35, bark, Enum.Material.Wood)
		Flora.crown(p, head * cf(0, 3, 0), 17, leaf[3], true)
		Flora.crown(p, cf(leafTip), 11, leaf[2], false)
		for j = 0, 3 do
			local a = head.Position:Lerp(leafTip, 0.18 + j * 0.19)
			twig(p, a, a + v(-s, 0.52, 4), j)
		end
		for j = 0, 8 do
			local z = -212 - j * 15
			local edge = cf(s * (7.6 + 1.6 * math.cos(j)), 2.1, z)
			for k = 0, 2 do
				local bed = edge * cf(s * rng:NextNumber(0, 2.5), -0.18, 3 * k)
				local height = rng:NextNumber(0.75, 2)
				local body = bed * rot(0.15, j * 0.22, 0.27)
				part(p, "Stone", body, v(3, height, 3.2), granite, Enum.Material.Rock)
				part(p, "Moss cap", body * cf(0, height / 2, 0), v(3, 0.29, 3.2), leaf[2 + j % 2], Enum.Material.Grass)
			end
			if j % 2 == 0 then
				Flora.tuft(p, edge * cf(0, 0.6, 2), 1.83, j, true)
			end
		end
	end
	local deck = cf(0, 0.81, -382)
	for j = -8, 8 do
		part(
			p,
			"Plank",
			deck * cf(0, 0, j * 2.08),
			v(13.6, 0.13, 2.01),
			if j % 3 == 0 then rgb(153, 101, 61) else rgb(130, 87, 56),
			Enum.Material.Wood
		)
	end
end

-- Low reed beds and broken foam lines mark the water level at the bridge.
-- The two fords, the mill wheel and the entire centre channel stay open.
local function riverMargin(p: Instance)
	local rng = Random.new(9604)
	local ripple = rgb(179, 226, 228)
	for _, side in { -1, 1 } do
		for i, x in { -166, -116, -98, -54, -35, -18, 21, 34, 72, 95, 172, 211 } do
			local root = cf(x + 2 * math.cos(i * 2), -1.6, -382 + side * 9.2)
			local toward = if side > 0 then math.pi else 0
			local bank = root * rot(0, toward, 0)
			local ledge = bank * cf(0, 0, -0.6) * rot(0.23, rng:NextNumber(-0.3, 0.3), 0.17)
			part(p, "Waterline", ledge, v(rng:NextNumber(5, 9), 3.7, 4.2), rgb(83, 95, 89), Enum.Material.Rock)
			local tip = bank * cf(2, 0.3, 1)
			for j = -1, 1 do
				local stem = tip * cf(j * 0.68, 0, rng:NextNumber(-0.7, 0.5))
				local endPoint = stem * v(0.35 * j, rng:NextNumber(2.3, 4.8), 0.4)
				rod(p, stem.Position, endPoint, 0.13, leaf[2], Enum.Material.Grass)
				oval(p, "Reed", cf(endPoint) * rot(0.13, 0, -0.11 * j), v(0.36, 1.42, 0.36), rgb(177, 106, 56))
			end
			for j = 0, 1 do
				local foam = part(
					p,
					"Eddy",
					bank * cf(-1 + j * 2, 0.23, 1.5 + j * 0.79) * rot(0, 0.16 - j * 0.28, 0),
					v(6.7 - j * 2, 0.19, 0.53),
					ripple,
					Enum.Material.Ice
				)
				foam.Shape = Enum.PartType.Cylinder
				foam.Transparency = 0.31 + 0.18 * j
				foam.CastShadow = false
			end
		end
	end
end
function Flora.trail(paths: Instance)
	riverMargin(group(paths, "Reed beds"))
	local p = group(paths, "Survey Trail")
	greenway(p)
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

Flora.peak = slope
Flora.geode = geode
Flora.refinery = refinery
return Flora
