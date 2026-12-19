--!strict
-- Native terrain for the generated valley only. All synthetic ridges stay
-- outside playable terraces and within the unreserved strip |x| < 960.
local K = require(script.Parent.CampusParts)
local Flora = require(script.Parent.CampusFlora)
local Highlands = {}
local v, cf, rot, rgb = Vector3.new, CFrame.new, CFrame.Angles, Color3.fromRGB
local part, rod, drum = K.part, K.rod, K.drum
local M = Enum.Material
local iron, rust, brass = rgb(52, 57, 65), rgb(160, 77, 43), rgb(221, 147, 72)
local snow, blue, indigo = rgb(223, 235, 244), rgb(92, 151, 192), rgb(81, 62, 107)
local aqua, amber, lilac = rgb(107, 244, 251), rgb(255, 173, 68), rgb(229, 161, 255)
local noise, abs, clamp = math.noise, math.abs, math.clamp

-- Crest locations, altitude and the longitudinal and transverse gradients.
-- The valleys between these spines are warped before the finer gullies are cut.
local summits = {
	{ -890, -1520, 355, 1.04, 1.06 },
	{ -702, -1442, 454, 1.41, 1.39 },
	{ -575, -1480, 380, 1.12, 1.4 },
	{ -421, -1548, 401, 1.03, 1.21 },
	{ -284, -1432, 324, 1.28, 1.34 },
	{ -96, -1424, 305, 1.08, 1.36 },
	{ 85, -1530, 365, 0.98, 1.15 },
	{ 297, -1474, 359, 1.24, 1.13 },
	{ 476, -1501, 448, 1.36, 1.08 },
	{ 593, -1411, 337, 1.31, 1.33 },
	{ 728, -1458, 410, 1.12, 1.25 },
	{ 911, -1543, 454, 1.46, 1.12 },
}
local function ridged(x: number, z: number): number
	return 1 - abs(noise(x, z, 0.391)) * 2
end

local function elevation(x: number, z: number): number
	local dx = x + noise(x / 153, z / 226, 0.4) * 56 + noise(x / 62, z / 89, 0.73) * 13
	local dz = z + noise(x / 177, z / 153, 8.17) * 47
	local cut = 52 * (ridged(dx / 92, dz / 146) - 0.58) + 21 * (ridged(dx / 41, dz / 58) - 0.52)
	cut += noise(dx / 17, dz / 21, 2.4) * 17 + noise(x / 9, z / 8, 9.81) * 6
	local h = 100
	for _, peak in summits do
		local span = abs(dx - peak[1]) * peak[4]
		local rise = abs(dz - peak[2]) * peak[5]
		h = math.max(h, peak[3] - math.sqrt(span * span + rise * rise))
	end
	-- Lower, weathered ridges behind the two industrial districts.
	if z > -1276 then
		local coast = clamp((-z - 744) / 182, 0, 1)
		-- Compact secondary peaks bring the snow line forward at long camera distances.
		local secondary = math.max(
			362 - 1.42 * abs(dx + 612) - 1.04 * abs(dz + 1160),
			324 - 1.25 * abs(dx + 790) - 1.37 * abs(dz + 1092),
			391 - 1.47 * abs(dx - 724) - 1.21 * abs(dz + 1191),
			302 - 1.16 * abs(dx - 879) - 1.15 * abs(dz + 1032)
		)
		h = math.max(h, secondary)
		local apron = 81 + coast * (132 + 72 * noise(dx / 200, dz / 175, 3.54) + 55 * noise(dx / 114, dz / 63, 6.32))
		h = math.max(h, apron - abs(z + 1019) * 0.28)
	end
	local fade = math.min(1, (956 - abs(x)) / 85, (-z - 744) / 132, (z + 1712) / 171)
	if z > -1276 then
		local inner = if x < 0 then -x - 436 else x - 588
		fade = math.min(fade, inner / 88 + 0.38)
	end
	return clamp(64 + math.max(0, fade) * (h - 64 + cut), 52, 488)
end

local function surface(x: number, z: number, y: number, grade: number): Enum.Material
	local streak = noise(x / 42, z / 86, 0.75) + noise(x / 15, z / 22, 9.5) * 0.4
	-- Warped bedding crosses the boundaries of neighbouring voxel batches.
	-- Rock stays exposed on the steep ribs; snow collects in narrow gullies.
	local drift = noise(x / 81, z / 93, 1.3)
	local seam = math.sin(y * 0.115 + x * 0.03 + z * 0.022 + drift * 4)
	local chute = abs(noise((x + 0.29 * y) / 54, z / 131, 2.1))
	local snowline = 193 + streak * 54 + math.min(grade, 3) * 23 + drift * 26
	if y > snowline and (grade < 1.65 or chute < 0.09 or y > 398) then
		return M.Snow
	end
	if y > snowline - 38 and chute < 0.13 then
		return M.Glacier
	end
	if y > 226 then
		return if grade < 1.34 and streak < 0
			then M.Glacier
			elseif seam > 0.53 or streak > 0.19 then M.Limestone
			else M.Rock
	end
	if z > -1190 then
		if grade < 1.04 and streak + drift * 0.55 > -0.07 then
			return M.LeafyGrass
		end
		if grade > 1.3 and seam > 0.72 then
			return M.Rock
		end
		if x < 0 then
			return if streak > -0.02 then M.Sandstone else M.Rock
		end
		return if streak > 0 then M.Slate else M.Basalt
	end
	return if grade < 1.18 and y < 170 then M.LeafyGrass else M.Rock
end

-- Columns are sampled at voxel centres. Each batch owns a disjoint region
-- behind the level. Retain any existing cells, including the terrain rim.
local function mountains(t: Terrain, x0: number, x1: number, z0: number, z1: number)
	local step = 4
	local size = 120
	for left = x0, x1 - step, size do
		for back = z0, z1 - step, size do
			local right, front = math.min(left + size, x1), math.min(back + size, z1)
			local nx, nz = (right - left) / step, (front - back) / step
			local samples: { { number } } = {}
			local top = 0
			for i = 0, nx + 1 do
				local heights: { number } = table.create(nz + 2, 0)
				for k = 0, nz + 1 do
					local h = elevation(left + i * step - 2, back + k * step - 2)
					heights[k + 1] = h
					top = math.max(top, h)
				end
				samples[i + 1] = heights
			end
			local region = Region3.new(v(left, 0, back), v(right, math.ceil(top / 4) * 4, front))
			local mat, fill = t:ReadVoxels(region, step)
			for i = 1, nx do
				local col = samples[i + 1]
				local mats, amounts = mat[i], fill[i]
				for k = 1, nz do
					local h = col[k + 1]
					local gx = (samples[i + 2][k + 1] - samples[i][k + 1]) / 8
					local gz = (col[k + 2] - col[k]) / 8
					local grade = math.sqrt(gx * gx + gz * gz)
					local cap = surface(left + i * 4 - 2, back + k * 4 - 2, h, grade)
					local layers = math.ceil(h / 4)
					for j = 1, layers do
						if mats[j][k] == M.Air then
							mats[j][k] = if j >= layers - 3 then cap else M.Rock
							amounts[j][k] = if j < layers then 1 else h / 4 - layers + 1
						end
					end
				end
			end
			t:WriteVoxels(region, step, mat, fill)
		end
	end
end

-- Only repaint exposed solid voxels. Occupancy, water, the underground map
-- and all clearance volumes stay untouched. Noise crosses region boundaries.
local function groundCover(x: number, y: number, z: number, old: Enum.Material): Enum.Material
	local n = noise(x / 65, z / 74, 4.173) + 0.44 * noise(x / 22, z / 21, 2.94) + 0.22 * noise(x / 11, z / 8, 3.79)
	if z < -850 or x > 420 and z < -700 then
		local chill = clamp((-z - 700) / 161, 0, 1) + n * 0.55
		if old == M.Snow or old == M.Rock then
			if chill < 0.12 then
				return M.Slate
			end
			if chill < 0.55 then
				return M.Rock
			end
			if chill < 0.84 then
				return M.Glacier
			end
			return M.Snow
		end
	elseif x > 420 then
		local seam = math.min(abs(x - 580), abs(x - 750))
		if old == M.Slate or old == M.Basalt then
			if seam < 24 + n * 14 then
				return M.Basalt
			end
			if n > 0.28 then
				return M.LeafyGrass
			end
			return if n < -0.08 then M.Basalt else M.Slate
		end
	elseif x < -420 then
		if old == M.Mud or old == M.Sandstone then
			if n < -0.27 then
				return M.Rock
			end
			return if n > 0.075 then M.Mud else M.Sandstone
		end
	elseif old == M.Grass or old == M.LeafyGrass then
		if abs(z + 382) < 16 + n * 8 then
			return M.Ground
		end
		-- Bare earth follows the existing bridge approaches, including the two
		-- shallow fords. Only the surface changes; water and slope are preserved.
		if z > -372 and z < -178 then
			local mid = 2 * math.sin(z / 31)
			local west = -330 - 0.11 * (z + 382)
			if abs(x - mid) < 6.8 + 3 * n or abs(x - west) < 5.4 + 3 * n or abs(x - 360) < 5.7 + 4 * n then
				return M.Ground
			end
		end
		-- A worn centre widens into gravel at the ore crossing. Let the forest
		-- floor show through between the two spoil banks farther from the road.
		if x < -282 and abs(z + 540) < 42 + 14 * n then
			local wear = clamp((-x - 282) / 98, 0, 1)
			local offset = abs(z + 540 + 4 * n)
			if offset < 2 + 8 * wear then
				return if wear + n * 0.4 > 0.78 then M.Sandstone else M.Ground
			end
			if wear + n > 0.48 + offset / 92 then
				return M.Sandstone
			end
			return if n + wear * 0.6 > 0.27 then M.Ground else old
		end
		if x < -282 and z < -424 and n + (abs(x) - 335) / 105 > 0.36 then
			return M.Sandstone
		end
		if n < -0.42 and y > 10 then
			return M.Ground
		end
		return if n > 0.09 then M.LeafyGrass else M.Grass
	end
	return old
end

local function patina(t: Terrain, lo: Vector3, hi: Vector3)
	local r = Region3.new(lo, hi)
	local materials, weights = t:ReadVoxels(r, 4)
	for i = 1, (hi.X - lo.X) / 4 do
		local col = materials[i]
		for k = 1, (hi.Z - lo.Z) / 4 do
			for j = #col, 1, -1 do
				local m = col[j][k]
				if m ~= M.Air then
					if m ~= M.Water and j < #col then
						local new = groundCover(lo.X + 4 * i - 2, lo.Y + 4 * j - 2, lo.Z + 4 * k - 2, m)
						if new ~= m then
							col[j][k] = new
							if j > 1 and col[j - 1][k] == m then
								col[j - 1][k] = new
							end
						end
					end
					break
				end
			end
		end
	end
	t:WriteVoxels(r, 4, materials, weights)
end

-- Across this face the dominant slope is almost vertical. Sample its depth
-- per (x,y) rather than height per (x,z) to allow cornices and broken ledges.
local function summitFace(t: Terrain)
	for x0 = -384, 320, 64 do
		local region = Region3.new(v(x0, 116, -1380), v(x0 + 64, 364, -1252))
		local mats, fill = t:ReadVoxels(region, 4)
		for i = 1, 16 do
			local x = x0 + i * 4 - 2
			local profile = if x < 0 then 354 + 0.69 * x else 356 - 0.32 * math.max(x - 45, 0)
			local crest = math.max(158, profile + 16 * noise(x / 51, 1.42) + 9 * noise(x / 17, 6.6))
			if abs(x) < 43 then
				crest = 348
			end
			if x > 57 and x < 108 then
				crest = math.max(crest, 332)
			end
			for j = 1, 62 do
				local y = 116 + j * 4 - 2
				if y > crest + 2 then
					break
				end
				local elevationRatio = clamp((y - 124) / (crest - 124), 0, 1)
				local ravine = abs(noise((x + y * 0.32) / 45, y / 123, 4.274))
				local band = math.sin(y * 0.27 + x * 0.058 + 2 * noise(x / 29, y / 41))
				local fissure = noise(x / 21, y / 34, 3.04)
				local spur = noise(x / 72, y / 91, 6.63)
				local zFace = -1255 - 38 * elevationRatio ^ 3 - 23 * ravine + spur * 27 + band * 4 + 10 * fissure
				if abs(x) < 45 then
					zFace = math.max(zFace, -1261)
				end
				if x >= 52 and x <= 112 then
					zFace = math.max(zFace, -1267)
				end
				-- Retain the glazed window fronts of the original lower outpost.
				if x > 94 and x < 238 and y < 199 then
					zFace = math.min(zFace, -1288)
				end
				zFace = math.min(-1253, zFace)
				-- Snow follows sheltered channels. Exposed ribs interrupt the
				-- horizontal strata, with pale ice between snow and bare rock.
				local shelter = clamp(0.5 + ravine - spur + fissure * 0.35, 0, 1)
				local drift = 12 + 44 * shelter + 11 * noise(x / 18, y / 49, 8.2)
				local margin = drift - (crest - y)
				local cap = margin > 0
				local shelf = band > 0.98 - 0.63 * shelter and y > 156 + 40 * fissure
				local runnel = ravine < 0.065 and y > 184 + spur * 47
				local tone = if cap or shelf
					then M.Snow
					elseif margin > -8 or runnel or ravine > 0.48 and y > 186 then M.Glacier
					elseif fissure > 0.16 or band < -0.76 and y > 190 then M.Limestone
					else M.Rock
				local length = math.ceil((zFace + 1380) / 4)
				for k = 1, length do
					if mats[i][j][k] == M.Air then
						mats[i][j][k] = if k >= length - 2 or cap then tone else M.Rock
						fill[i][j][k] = math.min(1, (zFace + 1380) / 4 - k + 1, (crest - y + 2) / 4)
					end
				end
			end
		end
		t:WriteVoxels(region, 4, mats, fill)
	end
end

-- Sculpt the inaccessible roof of the east glacier, leaving its solid safety bed in place.
local function iceField(t: Terrain)
	local region = Region3.new(v(420, 140, -1244), v(552, 340, -984))
	local mats, fill = t:ReadVoxels(region, 4)
	for i = 1, 33 do
		for k = 1, 65 do
			local x, z = 418 + 4 * i, -1246 + k * 4
			local spine = 490 + noise(z / 92, 2.1) * 37
			local falloff = math.min(1, (65.5 - k) / 11, (k - 0.5) / 9, (i - 0.5) / 11, (33.5 - i) / 9)
			local h = math.max(
				5,
				148 - abs(x - spine) * 1.62 + noise(x / 78, z / 83, 1.4) * 68 + noise(x / 21, z / 45, 2.5) * 22
			)
			local cut = clamp(h * falloff, 4, 191)
			local layers = math.ceil(cut / 4)
			for j = 1, layers do
				if mats[i][j][k] == M.Air then
					mats[i][j][k] = if j > layers - 2 and cut > 49
						then M.Snow
						elseif (i + k) % 14 == 2 then M.Glacier
						else M.Limestone
					fill[i][j][k] = math.min(1, cut / 4 - j + 1)
				end
			end
		end
	end
	t:WriteVoxels(region, 4, mats, fill)
end

-- Paint the exposed cliff, using its measured profile for planting.
-- Only change rock material. Keep every occupancy value, even on the margins.
local function foothills(t: Terrain, side: number)
	local east = side > 0
	local x0 = if east then 376 else -432
	local bounds = Region3.new(v(x0, 0, -616), v(x0 + 56, 88, 36))
	local mat, fill = t:ReadVoxels(bounds, 4)
	for k = 1, 163 do
		local z = -616 + k * 4 - 2
		if abs(z + 382) < 28 or not east and (abs(z + 96) < 54 or abs(z + 540) < 62) then
			continue
		end
		local wave = noise(z / 66, side * 1.72, 0.43)
		local rib = noise(z / 29, side * 0.49, 1.36)
		for j = 2, 22 do
			local y = j * 4 - 2
			local fracture = noise((z + y * 0.39) / 19, y / 74, side * 0.74)
			local strata = math.sin(y * 0.23 + z * 0.042 + wave * 5 + noise(z / 16, y / 15) + fracture * 1.6)
			local mineral = if east then M.Slate else M.Sandstone
			if strata > 0.71 then
				mineral = if east then M.Basalt else M.Mud
			end
			if strata < -0.07 + rib * 0.62 or y > 67 + wave * 18 then
				mineral = M.Rock
			end
			if y > 14 and y < 62 and fracture > 0.31 then
				mineral = if east then M.Basalt else M.Sandstone
			elseif east and strata > 0.91 and y > 32 then
				mineral = M.Limestone
			end
			for i = 1, 14 do
				if mat[i][j][k] == M.Rock then
					mat[i][j][k] = if j < 22
							and fill[i][j + 1][k] < 0.12
							and y > 24
							and rib > 0.08
						then M.LeafyGrass
						else mineral
				end
			end
		end
	end
	t:WriteVoxels(bounds, 4, mat, fill)
end

function Highlands.terrain(t: Terrain)
	t:SetMaterialColor(M.Limestone, rgb(86, 108, 139))
	t:SetMaterialColor(M.Glacier, rgb(108, 158, 181))
	t:SetMaterialColor(M.Mud, rgb(118, 78, 59))
	t:SetMaterialColor(M.Ground, rgb(150, 114, 77))
	t:SetMaterialColor(M.Rock, rgb(85, 94, 105))
	mountains(t, -956, 956, -1712, -1276)
	mountains(t, -956, -436, -1276, -744)
	mountains(t, 588, 956, -1276, -744)
	summitFace(t)
	foothills(t, -1)
	foothills(t, 1)
	iceField(t)
	patina(t, v(-416, -4, -616), v(416, 32, -184))
	patina(t, v(-916, 32, -696), v(-424, 52, 96))
	patina(t, v(424, 56, -696), v(916, 76, 96))
	patina(t, v(428, 60, -848), v(552, 96, -700))
	patina(t, v(-396, 72, -1248), v(396, 140, -856))
end

-- A semicircular portal in a local frame. The axes of the gate and the
-- original route are identical; no new collision or invisible barriers.
local function arch(
	p: Instance,
	o: CFrame,
	r: number,
	height: number,
	depth: number,
	material: Enum.Material,
	col: Color3,
	accent: Color3
)
	local count = 13
	local spring = o * cf(0, height, 0)
	for i = 0, count - 1 do
		local a = ((i + 0.5) / count - 0.5) * math.pi
		local stone = spring * rot(0, 0, -a) * cf(0, r, 0)
		local scale = if i == 6 then 1.36 else 1
		local w = (r + 1.6) * 2 * math.tan(math.pi / (count * 2))
		part(p, "Voussoir", stone, v(w, 4.2 * scale, depth * scale), col:Lerp(iron, (i % 3) * 0.12), material)
		if i % 2 == 0 then
			part(p, "Key", stone * cf(0, -2.14 * scale, 0), v(w * 0.64, 0.28, depth * 0.94), accent, M.Neon)
		end
	end
	for _, s in { -1, 1 } do
		local f = o * cf(r * s, 0, 0)
		part(p, "Pier", f * cf(0, height / 2, 0), v(4.5, height + 0.5, depth), col, material)
		part(p, "Footing", f * cf(0, 1.1, 0), v(6.5, 4.1, depth + 2), iron, M.Slate)
		part(p, "Impost", f * cf(0, height, 0), v(5.5, 1.8, depth + 1), col:Lerp(snow, 0.25), material)
	end
end

-- Irregular layers of broken stone with exposed mineral bands.
local function outcrop(p: Instance, f: CFrame, w: number, h: number, tone: Color3, top: Color3, mat: Enum.Material)
	local fault = math.sin(f.X * 0.13 + f.Z * 0.23)
	local shelf = f * rot(-0.09, math.sin(h) * 0.25, fault * 0.13)
	local split = shelf * cf(w * 0.26, h * 0.29, w * 0.12) * rot(0.13, 0.42 + 0.16 * fault, -0.09)
	part(p, "Bed", shelf * cf(-0.12 * w, h * 0.39, 0), v(w * 0.84, h * 1.1, w * 0.74), tone, M.Rock)
	part(p, "Talus", split, v(w * 0.64, h * (0.78 + 0.12 * fault), w * 0.74), tone:Lerp(iron, 0.28), M.Slate)
	local lip = shelf * cf(-0.12 * w, h * 0.92, 0) * rot(-0.1, 0.1 * fault, 0.05)
	part(
		p,
		"Layer",
		lip * cf(0, -0.08 * h, 0),
		v(w * 0.89, math.max(1.5, h * 0.15), w * 0.78),
		tone:Lerp(top, 0.28),
		M.Slate
	)
	local crown = part(p, "Crown", lip, v(w * 1.22, math.max(3, h * 0.23), w * 1.09), top, mat)
	local cap = Instance.new("SpecialMesh")
	cap.MeshType = Enum.MeshType.Sphere
	cap.Parent = crown
	K.wedge(
		p,
		shelf * cf(-0.21 * w, h * 0.27, w * 0.42) * rot(0, math.pi + 0.28 * fault, 0),
		v(w * 0.7, h * 0.91, w * 0.55),
		tone:Lerp(iron, 0.18),
		M.Rock
	)
end

local function verge(p: Instance)
	local rng = Random.new(6384)
	-- Tall spoil banks blend the cut into existing cliff terrain.
	for _, s in { -1, 1 } do
		for i = 0, 7 do
			local x = -338 - i * 12
			local y = 17 + i * 3.35
			local f = cf(x, y, -540 + s * (31 + rng:NextNumber(-2, 6)))
			local r = rng:NextNumber(13, 20)
			local angle = rot(-0.2, rng:NextNumber(-0.43, 0.43), -0.18)
			local exposure = clamp((i + 0.65 * s) / 7, 0, 1)
			local scree = rgb(91, 104, 81):Lerp(rgb(143, 87, 60), exposure)
			local b = part(p, "Talus", f * angle, v(1.48 * r, r, r * 1.25), scree, M.Rock)
			b.Shape = Enum.PartType.Ball
			if i % 2 == 0 then
				local leaf = rgb(85, 145, 57):Lerp(rgb(203, 123, 39), exposure)
				Flora.tree(p, f * cf(0, r * 0.4, 0), 17 + i * 0.8, leaf)
			end
			local bank = cf(x, y, -540 + s * 17.5)
			for j = 0, 2 do
				local h = rng:NextNumber(2.2, 5.9)
				local f2 = bank * cf(j * 4 - 4, 0, s * rng:NextNumber(0, 3)) * rot(0.13, i * 1.17, 0.29)
				part(p, "Scree", f2, v(5, h, 5.1), rgb(114, 92, 80):Lerp(rust, i / 12), M.Slate)
				if i < 4 and j == 1 then
					Flora.tuft(p, f2 * cf(0, h * 0.42, 0), 2.6, i, true)
				end
			end
		end
		-- Coupled iron service pipes and warm uplights along the inner shoulder.
		local a, b = v(-345, 24, -540 + 12 * s), v(-399, 39.43, -540 + 12 * s)
		local axis = CFrame.lookAt((a + b) * 0.5, b)
		for _, offset in { -0.75, 0.75 } do
			local o = axis * cf(0, offset, 0) * rot(math.pi / 2, 0, 0)
			drum(p, o, 1.18, (b - a).Magnitude, if offset > 0 then rust else iron, M.CorrodedMetal)
			for j = -2, 2 do
				drum(p, o * cf(0, j * 11, 0), 1.46, 0.72, brass, M.Metal)
			end
		end
	end
	-- Basalt ribs below the rail deck. Deliberately vary both pitch and thickness.
	for i = 0, 6 do
		for _, s in { -1, 1 } do
			local h = 10 + 12 * math.sin(1.48 * i + s) ^ 2
			local f = cf(318 + i * 15, 60, -690 + s * (24 + 5 * math.sin(i * 1.3)))
			local cliff = f * rot(-0.12 * s, i * 0.18, 0.18 * math.cos(i * 1.2))
			part(p, "Columnar basalt", cliff * cf(0, -12, 0), v(9, 24 + h, 9), indigo:Lerp(iron, i * 0.07), M.Basalt)
			part(p, "Quartz band", cliff * cf(0, h / 2 - 2, 0), v(9.2, 1.1, 9.3), rgb(169, 127, 193), M.Slate)
			if i % 2 == 0 then
				local lip = f * cf(0, h / 2, 0)
				Flora.tuft(p, lip, 3.8, i, true)
				local vine = lip * cf(0, 0, -s * 4.6)
				for j = 0, 4 do
					local tip = vine * cf(math.sin(j * 1.4) * 0.74, -j * 1.5, 0)
					local leaf = part(
						p,
						"Trailing bloom",
						tip * rot(0.4, j * 0.71, 0.27),
						v(2.5, 2.4, 1.7),
						if j % 2 == 0 then rgb(195, 114, 186) else rgb(119, 87, 152),
						M.Grass
					)
					leaf.Shape = Enum.PartType.Ball
				end
			end
		end
	end
end

local function railCut(p: Instance)
	local wood = rgb(105, 65, 41)
	-- Warm covered gallery above the old forest incline. The sign and gate remain visible.
	for i = 0, 3 do
		local f = cf(-348 - i * 15, 21 + i * 30 / 7, -540) * rot(0, math.pi / 2, 0)
		for _, s in { -1, 1 } do
			local frame = f * cf(s * 15, 0, 0)
			part(p, "Post", frame * cf(0, 8, 0), v(1.9, 19, 2.4), wood, M.Wood)
			part(p, "Foot", frame * cf(0, 2, 0), v(2.5, 5, 3), iron, M.CorrodedMetal)
			rod(p, frame * v(0, 11, 0), frame * v(-s * 6, 18, 0), 1.25, wood, M.Wood)
			for _, y in { 4, 10, 16 } do
				part(p, "Clamp", frame * cf(0, y, 0), v(2.2, 0.75, 2.78), rust, M.Metal)
			end
			if i < 3 then
				rod(p, frame * v(0, 17, 0), frame * v(0, 21.29, -15), 1.4, rust, M.CorrodedMetal)
				rod(p, frame * v(0, 6, 0), frame * v(0, 10.29, -15), 0.64, iron, M.Metal)
			end
			local wall = f * cf(s * (29 + 3 * math.cos(i)), 0, 0) * rot(0, -s * math.pi / 2, 0)
			outcrop(
				p,
				wall,
				14 + 2 * math.sin(i + s),
				13 + 7 * math.cos(i + s),
				rgb(115, 84, 65),
				if i < 2 then rgb(113, 149, 58) else rgb(188, 115, 66),
				if i < 2 then M.Grass else M.Sandstone
			)
			if i < 2 then
				Flora.fir(p, wall * cf(0, 11 + 7 * math.cos(i + s), 0), 17 + 3 * i)
			end
		end
		part(p, "Truss", f * cf(0, 18, 0), v(34, 2, 2.6), rust, M.CorrodedMetal)
		part(p, "Fixture", f * cf(0, 16.75, 0), v(6.5, 1, 1.9), iron, M.Metal)
		part(p, "Sodium", f * cf(0, 16.1, 0), v(5.5, 0.48, 1.15), amber, M.Neon)
	end
	-- The cap divides the railway from the mine, leaving both ends open.
	local roof = cf(-371, 50, -540) * rot(0, 0, -math.atan(24 / 84))
	for _, s in { -1, 1 } do
		local f = roof * cf(0, 0, 8.5 * s) * rot(s * 0.26, 0, 0)
		part(p, "Sheet roof", f, v(54, 0.9, 18), rust, M.CorrodedMetal)
		for i = -4, 4 do
			part(p, "Seam", f * cf(i * 6, 0.52, 0), v(0.6, 0.64, 18.3), iron, M.Metal)
		end
	end
	local shaft = cf(-466, 42, -540) * rot(0, math.pi / 2, 0)
	arch(p, shaft, 17, 9, 7, M.Brick, rgb(153, 81, 48), amber)
	for _, s in { -1, 1 } do
		local o = shaft * cf(s * 24, 0, 0)
		drum(p, o * cf(0, 8, 0), 8, 18, rust, M.CorrodedMetal)
		for i = 0, 3 do
			drum(p, o * cf(0, 2 + i * 4.8, 0), 8.6, 0.86, iron, M.Metal)
		end
		drum(p, o * cf(0, 18, 0), 4, 3, brass, M.Metal)
	end
end

local function viaduct(p: Instance)
	local function point(x: number): CFrame
		return cf(x, 52 + x / 35, -690) * rot(0, -math.pi / 2, 0)
	end
	-- West: ironwork and cable conduits. East: a natural fault and hanging geodes.
	local start = point(-377)
	arch(p, start, 17, 11, 5, M.CorrodedMetal, rust, amber)
	local stop = point(363)
	arch(p, stop, 21, 10, 9, M.Slate, indigo, lilac)
	for _, s in { -1, 1 } do
		for i = 0, 4 do
			local f = point(-393 + 9 * i) * cf(s * 16.8, 0, 0)
			if i < 4 then
				local nextFrame = point(-384 + 9 * i) * cf(s * 16.8, 0, 0)
				rod(p, f * v(0, 9, 0), nextFrame * v(0, 9, 0), 1.8, rust, M.CorrodedMetal)
				rod(p, f * v(0, 5, 0), nextFrame * v(0, 5, 0), 0.9, brass, M.Metal)
			end
			part(p, "Bracket", f * cf(0, 2, 0), v(1.8, 15.8, 1.6), iron, M.Metal)
		end
		for j = 0, 5 do
			local f = point(324 + 16 * j) * cf(s * (32 + 5 * math.cos(j * 2.7 + s)), 0, 0)
			local h = 14 + 15 * math.sin(j + s) ^ 2
			part(p, "Fault", f * cf(0, -32, 0) * rot(0.08, j * 0.05, 0.04), v(16, 68 + 0.6 * h, 21), indigo, M.Slate)
			local tip = f * cf(0, 1 + 0.27 * h, 0)
			outcrop(p, tip * rot(0, -s * math.pi / 2, 0), 12, h * 0.5, indigo, rgb(112, 82, 149), M.Slate)
			for k = 0, 1 do
				local q = tip * cf(k * 4 * s, 0, 0) * rot(0, j * 0.13, -s * (0.2 + 0.41 * k))
				local tall = h * (1.46 - 0.49 * k)
				part(p, "Geode", q * cf(0, tall / 2, 0), v(4.4, tall, 4.4), rgb(150, 83, 214), M.Glass)
				part(p, "Vein", q * cf(2.2, tall / 2, 2.2), v(0.35, tall, 0.35), lilac, M.Neon)
				for _, side in { -1, 1 } do
					K.wedge(
						p,
						q * cf(side * 1.1, tall + 3, 0) * rot(0, side * math.pi / 2, 0),
						v(4.4, 6, 2.2),
						if side < 0 then lilac else rgb(173, 98, 220),
						M.Glass
					)
				end
			end
		end
	end
	-- Suspended triangular points run above, never within, the clearance envelope.
	for i = -4, 4 do
		local h = 4 + 3 * math.sin(i * 2.7) ^ 2
		local g = stop * cf(i * 3, 26 - h / 2, 0)
		part(p, "Pendant", g, v(1.86, h, 2.6), rgb(144, 84, 208), M.Glass)
		K.wedge(p, g * cf(0, -h / 2 - 1.6, 0) * rot(math.pi, 0, 0), v(1.86, 3.2, 2.6), lilac, M.Glass)
	end
end

local function thaw(p: Instance)
	-- The continuous snow ramp is 108 studs wide. Follow its wandering trail,
	-- leaving a broad lane on both sides of the centre for multiplayer.
	local function course(t: number): CFrame
		local x = 490 + 30 * math.sin(2 * math.pi * t)
		return cf(x, 66 + 16 * t, -700 - 150 * t)
	end
	for i = 1, 18 do
		local t = i / 19
		local o = course(t)
		local sign = if t < 0.5 then 1 else -1
		local x = sign * (14 + 5 * math.sin(i * 1.21) ^ 2)
		local b = o * cf(x, -0.75, 0) * rot(0, i, 0.19)
		local frost = clamp(t * 1.4 - 0.18, 0, 1)
		local shade = indigo:Lerp(blue, frost)
		local h = 4 + 4 * math.cos(i * 1.7) ^ 2
		local width = 6.9 + 1.3 * math.sin(1.81 * i)
		for layer = 0, 1 do
			local cap = layer == 1
			local rock = part(
				p,
				if cap then "Patina" else "Glacial erratic",
				b * cf(0, if cap then h * 0.36 else 0, 0),
				if cap then v(width * 0.84, h * 0.41, 5.4) else v(width, h, 6.6),
				if cap then rgb(158, 97, 192):Lerp(snow, frost) else shade,
				if cap and i >= 8 then M.Snow elseif cap then M.Slate else M.Rock
			)
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = rock
		end
		if i < 10 and i % 2 == 1 then
			local spur = b * cf(2.4, 0.65, 0.6) * rot(0.21, 0.47, -0.43)
			local tip = rgb(195, 126, 242):Lerp(blue, frost)
			part(p, "Quartz core", spur * cf(0, 1.35, 0), v(1.22, 3.8, 1.32), tip, M.Glass)
			K.wedge(p, spur * cf(0, 3.78, 0), v(1.22, 1.09, 1.32), tip, M.Glass)
		end
		if i % 4 == 0 then
			Flora.fir(p, b * cf(0, 0.4, 0), 17 + 3 * math.sin(i))
		end
	end
	for _, s in { -1, 1 } do
		for i = 0, 9 do
			local y = 65 + i * 1.58
			local f = cf(490 + s * (66 + 4 * math.cos(i)), y, -707 - i * 14.25) * rot(0, -s * math.pi / 2, 0)
			local h = 22 + 21 * math.cos(i * 1.3 + s) ^ 2
			local tone = indigo:Lerp(rgb(96, 131, 160), i / 9)
			outcrop(p, f, 18, h, tone, if i < 3 then rgb(164, 100, 191) else snow, if i < 3 then M.Slate else M.Snow)
			if i > 2 and i % 2 == 1 then
				Flora.fir(p, f * cf(0, h - 2, 0), 23)
			end
		end
	end
	local throat = course(0.5)
	arch(p, throat, 26, 10, 12, M.Glacier, blue, aqua)
	for _, s in { -1, 1 } do
		local f = throat * cf(36 * s, 0, 0)
		outcrop(p, f, 16, 27, blue, snow, M.Snow)
		for i = 1, 7 do
			local a = 0.16 * i * s
			local o = throat * cf(0, 10, 0) * rot(0, 0, -a) * cf(0, 28.5, 0)
			part(p, "Snow pack", o, v(5.2, 3 + math.cos(i * 1.7), 13.5), snow, M.Snow)
			if i <= 5 then
				local h = 4 + 3.1 * math.sin(i * 2.7) ^ 2
				K.wedge(
					p,
					throat * cf(26 * math.sin(a), 10 + 24 * math.cos(a) - h / 2, 3) * rot(math.pi, 0, 0),
					v(1.7, h, 2.4),
					aqua:Lerp(snow, 0.5),
					M.Ice
				)
			end
		end
	end
end

-- The deep end of the forest becomes a rocky ravine below the rail line.
-- Front and rear shoulders meet below the bridge rather than above the path.
local function cascades(p: Instance, t: Terrain)
	local rng = Random.new(71302)
	for _, s in { -1, 1 } do
		for i = 0, 11 do
			local x = 67 + s * (92 + i * 23)
			local z = -764 - 15 * math.cos(i * 1.8)
			local h = 58 + 27 * math.sin(1.63 * i + s)
			local r = rng:NextNumber(19, 31)
			t:FillBall(v(x, h / 2, z), r, M.Rock)
			t:FillBall(v(x, h - 9, z - 2), r * 0.68, if i % 3 == 0 then M.LeafyGrass else M.Rock)
			if i % 2 == 1 then
				Flora.fir(p, cf(x, h - 12 + r * 0.68, z - 2), 25)
			end
		end
	end
	-- Headwater ledges feed the existing double fall.
	for _, s in { -1, 1 } do
		for i = 1, 5 do
			local f = cf(67 + (45 + i * 7) * s, 87, -808 + i * 6)
			local h = 13 + 10 * math.sin(1.6 * i) ^ 2
			outcrop(p, f, 17, h, rgb(89, 112, 130), snow, M.Snow)
			if i == 4 or i == 1 then
				Flora.fir(p, f * cf(0, h - 1, 0), 22)
			end
		end
	end
end

-- Take ledge positions from the actual cliff. The ice and pine clusters
-- follow its recesses rather than forming another straight wall.
local function cornices(p: Instance)
	-- Collision queries may lag terrain writes until the next simulation frame.
	-- Read the generated cliff cells directly so ledges exist even on first launch.
	local _, depths = workspace.Terrain:ReadVoxels(Region3.new(v(-340, 116, -1380), v(340, 364, -1252)), 4)
	local function surfaceZ(x: number, y: number): number?
		local row = depths[math.floor((x + 340) / 4) + 1][math.floor((y - 116) / 4) + 1]
		if not row then
			return nil
		end
		for k = #row, 1, -1 do
			if row[k] > 0.35 then
				return -1380 + (k - 1 + row[k]) * 4
			end
		end
		return nil
	end
	local rng = Random.new(29745)
	local attached = 0
	for i = -16, 17 do
		local x = i * 19 + rng:NextNumber(-4, 4)
		local peak = if x < 0 then math.max(155, 350 + x * 0.68) else 350 - math.max(0, x - 45) * 0.32
		for j = 1, 3 do
			local y = 130 + (peak - 130) * (j / 3) - rng:NextNumber(8, 33)
			if (x > 92 and x < 236 and y < 207) or (x < -31 and x > -89) or (x >= 63 and x <= 112 and y > 292) then
				continue
			end
			local z = surfaceZ(x, y)
			if not z then
				continue
			end
			-- Build into the cliff itself. The back lobe intersects the measured
			-- terrain cell, so no freestanding blocks can appear above the walk.
			local r = rng:NextNumber(8, 15)
			local center = v(x, y - r * 0.49, math.min(z - 2, -1247 - r))
			workspace.Terrain:FillBall(center - v(0, 0, r * 0.6), r * 1.12, M.Rock)
			workspace.Terrain:FillBall(center, r, M.Rock)
			workspace.Terrain:FillBall(center + v(0, r * 0.49, -0.5), r * 0.71, M.Snow)
			attached += 1
			if j < 3 and i % 2 == 0 then
				Flora.fir(p, cf(center + v(0, r * 1.07, 0.5)), rng:NextNumber(13, 24), true)
			end
		end
	end
	p:SetAttribute("AttachedLedges", attached)
	-- Short buttresses and snow chutes run across the cliff in broken bands.
	-- Root the backs in the measured face. Stop behind the upper walkway.
	for i = -10, 10 do
		local x = i * 29
		if x > -90 and x < -28 then
			continue
		end
		local crest = if x < 0 then 350 + x * 0.68 else 345 - math.max(0, x - 45) * 0.32
		local drop = if x > 83 and x < 235 then 200 else 134
		local y = crest - 27 - 13 * math.cos(1.7 * i)
		local z = surfaceZ(x, y)
		if not z or y - drop < 32 then
			continue
		end
		local spine = cf(x, y, math.min(z - 9, -1263)) * rot(0.17, 0.29 * math.cos(i), 0.31 * math.sin(1.4 * i))
		local w = 18 + 7 * math.sin(i * 1.35)
		local h = math.min(y - drop, 37 + 19 * math.sin(i * 1.17) ^ 2)
		local face = spine * cf(0, -h / 2, 0)
		local rib = part(p, "Schist", face * rot(0, math.pi, 0), v(w * 1.36, h, 31), rgb(123, 145, 169), M.Slate)
		rib.Shape = Enum.PartType.CornerWedge
		local shoulder = spine * cf(0, -5, 6) * rot(0.06, 0.26, 0.19)
		K.wedge(p, shoulder * rot(0, math.pi, 0), v(w + 3, 10, 28), snow, M.Snow)
		local length = math.min(h * 0.79, 31 + 21 * math.sin(i * 2.7) ^ 2)
		local streak = part(
			p,
			"Snow chute",
			spine * cf(-0.3 * w, -length * 0.5, 9) * rot(math.pi, 0, 0),
			v(w * 0.81, length, 15),
			rgb(175, 206, 233),
			M.Glacier
		)
		streak.Shape = Enum.PartType.CornerWedge
	end
	-- Add lower, forested shelves at the two ends of the crossing.
	for _, side in { -1, 1 } do
		for j = 0, 17 do
			local x = (474 + j * 24) * side
			if x > 0 and x < 596 then
				continue
			end
			local z = -799 - 55 * math.sin(1.78 * j) ^ 2
			local altitude = elevation(x, z)
			if altitude > 70 then
				local f = cf(x, altitude - 5, z)
				Flora.fir(p, f, rng:NextNumber(23, 42))
				if j % 2 == 1 then
					Flora.fir(p, f * cf(6, -2, 7), 17)
				end
			end
		end
	end
end

-- Irregular rock ribs split the water into several narrower curtains.
local function cataract(p: Instance)
	for level = 1, 2 do
		local top = if level == 1 then 96 else 46
		local z = if level == 1 then -754 else -719
		local span = if level == 1 then 9 else 13
		for _, i in { -4.2, -2.16, 1.58, 4.14 } do
			local h = if abs(i) > 3 then 50 else 14 + 12 * math.cos(2.6 * i) ^ 2
			local x = 67 + span * i
			local radius = if abs(i) > 3 then 9 else 5.5
			-- Keep the outcrops behind the bridge safety rail, including voxel rounding.
			local center = v(x, top - 49, z - 1)
			local count = math.ceil(h / radius)
			for j = 0, count - 1 do
				local point = center + v(math.sin(i + j) * 1.9, j * radius, -math.sin(2.1 * j + i) * 1.8)
				workspace.Terrain:FillBall(point, radius, if j % 3 == 0 then M.Slate else M.Rock)
			end
			if abs(i) > 3 then
				local cap = center + v(0, (count - 1) * radius + 4, -1)
				workspace.Terrain:FillBall(cap, radius * 0.76, if level == 1 then M.Snow else M.LeafyGrass)
				Flora.fir(p, cf(cap + v(0, 4, 0)), 18)
			end
		end
	end
end

-- Buttresses connect the high station landings to the underlying cliff.
-- They taper away from the turn on the walkable side.
local function abutments(p: Instance)
	for _, node in { v(84, 335, -1228), v(157, 316, -1230), v(237, 291, -1231), v(328, 261, -1227) } do
		local x, y, z = node.X, node.Y, node.Z
		local width = if x == 84 then 26 else 15
		local tip = cf(x, y - 8, z - 3)
		part(p, "Plinth", tip, v(width, 8, 19), iron, M.Metal)
		part(p, "High beam", tip * cf(0, 0, -36), v(width - 3, 6, 74), rgb(86, 106, 128), M.Metal)
		for _, s in { -1, 1 } do
			local f = tip * cf(s * (width * 0.5 - 1.6), 0, 1)
			rod(p, f * v(0, -2, 0), f * v(0, -51, -73), 3.3, iron, M.Metal)
			rod(p, f * v(0, 1, 7), f * v(0, 1, -59), 1.2, brass, M.Metal)
		end
		local center = v(x, y - 42, z - 58)
		-- A tapered rock foundation below the open metal bracket.
		for j = 0, 3 do
			local radius = if x == 84 then 26 + j * 2 else 21 + j * 2.7
			workspace.Terrain:FillBall(center + v(2 * math.cos(j), -j * 13, -j * 8), radius, M.Rock)
		end
		workspace.Terrain:FillBall(center + v(-3, 12, 0), 15, M.Snow)
		Flora.fir(p, cf(center + v(-6, 25, 4)), 17)
	end
end

-- Snow-loaded ribs project from the back wall under the middle traverse.
-- Use only visual geometry here. The station, paths and pickups directly
-- below need the original floor and an unobstructed ray to the sky.
local function highShelves(p: Instance)
	local rng = Random.new(547)
	for i = 0, 8 do
		local x = 128 + i * 21
		local y = 186 + 0.308 * (x - 103) - rng:NextNumber(8, 19)
		local f = cf(x, y, -1207 + rng:NextNumber(-2, 2)) * rot(0.06, 0.07 * math.sin(i), 0.14)
		local depth = rng:NextNumber(27, 46)
		local w = rng:NextNumber(22, 31)
		local tint = rgb(89, 104, 130):Lerp(blue, rng:NextNumber(0, 0.32))
		-- A long root penetrates the cliff. The pointed lip faces down-valley.
		part(p, "Rock anchor", f * cf(0, -7, -60), v(w, 13, 126), tint, M.Rock)
		K.wedge(p, f * cf(0, -depth / 2, -33) * rot(math.pi, 0, 0), v(w, depth, 86), tint, M.Slate)
		local edge = f * cf(0, -5, 2) * rot(-0.15, 0.13 * math.cos(i), -0.09)
		part(p, "Wind crust", edge, v(w + 2, 9, 23), blue:Lerp(snow, 0.6), M.Glacier)
		part(p, "Packed snow", edge * cf(0, 4.2, 0), v(w + 2.6, 3.8, 24), snow, M.Snow)
		if i % 3 ~= 1 then
			Flora.fir(p, edge * cf(-4, 4, 1), rng:NextNumber(12, 21))
		end
		for j = -1, 1 do
			local h = rng:NextNumber(4, 14)
			local ice = edge * cf(7 * j, -3 - h / 2, 10.6) * rot(0.09, j * 0.13, 0)
			local shard = part(p, "Icicle", ice * rot(math.pi, 0, 0), v(2.4, h, 3), rgb(160, 206, 228), M.Glacier)
			shard.Shape = Enum.PartType.CornerWedge
		end
	end
end

-- An enclosed ore conveyor hangs from the truss which joins the working
-- chimneys. Its supports sit on the two kilns, not in the combat courtyard.
local function oreWorks(p: Instance)
	local a, b = v(-620, 102, -290), v(-780, 102, -370)
	local axis = CFrame.lookAt((a + b) * 0.5, b) * rot(0, math.pi / 2, 0)
	local width = (b - a).Magnitude
	local wood = M.WoodPlanks
	for _, s in { -1, 1 } do
		local wing = axis * cf(0, 0, s * 7)
		part(p, "Covered conveyor", wing, v(width - 19, 12, 1.3), rgb(119, 66, 47), M.CorrodedMetal)
		part(
			p,
			"Copper roof",
			axis * cf(0, 9, s * 4.5) * rot(s * 0.39, 0, 0),
			v(width - 14, 1.2, 10.6),
			rust,
			M.CorrodedMetal
		)
		for j = -6, 6 do
			local f = wing * cf(j * 11.7, 0, s * 0.83)
			part(p, "Wall framing", f * cf(-5.4, 0, 0), v(0.82, 13, 1.12), iron, M.Metal)
			part(
				p,
				"Fanlight",
				f * cf(0, 2, 0),
				v(9.4, 4.7, 0.6),
				if j % 4 == 0 then iron else rgb(246, 149, 67),
				if j % 4 == 0 then M.Glass else M.Neon
			)
			part(p, "Spandrel", f * cf(0, 2, s * 0.4), v(0.52, 5.2, 0.4), iron, M.Metal)
		end
		local cabin = axis * cf(s * 54, -6, 0)
		part(p, "Feed tower", cabin, v(26, 38, 27), rgb(128, 70, 53), M.Brick)
		part(p, "Gallery", cabin * cf(0, 11, 0), v(29, 8, 31), iron, M.Metal)
		for _, side in { -1, 1 } do
			local flank = cabin * cf(0, 0, side * 14)
			for i = -1, 1 do
				part(p, "Window", flank * cf(i * 7.9, 11, side * 1.7), v(6.6, 5.2, 0.6), amber, M.Neon)
				part(p, "Lintel", flank * cf(i * 7.9, 11, side * 2), v(0.67, 6, 0.38), iron, M.Metal)
				part(p, "Air duct", flank * cf(i * 7.5, -5, 0), v(4.5, 17, 1.6), iron, M.Metal)
				for k = 0, 3 do
					part(p, "Louver", flank * cf(i * 7.5, -11 + k * 3.6, side), v(4.7, 0.93, 0.67), brass, M.Metal)
				end
			end
			part(
				p,
				"Pitch",
				cabin * cf(0, 19, side * 8.15) * rot(side * 0.38, 0, 0),
				v(31, 2, 18.3),
				rgb(77, 60, 55),
				wood
			)
			for _, dx in { -11, 11 } do
				local from = flank * v(dx, -17, 0)
				local stack = if s > 0 then b else a
				rod(p, from, stack + v(0, -29, 0), 2.3, rust, M.CorrodedMetal)
			end
		end
		-- The main steelwork transfers the weight of the gallery back to the kiln.
		local tower = if s > 0 then b else a
		local base = cf(tower - v(0, 60, 0))
		for _, side in { -1, 1 } do
			local foot = base * v(8 * side, 22, 6 * side)
			local reach = cabin * v(-s * 6, -18, 11 * side)
			rod(p, foot, reach, 4.6, iron, M.Metal)
			rod(p, reach, base * v(7 * side, 50, 5 * side), 2.1, rust, M.CorrodedMetal)
		end
		local pipeStart = cabin * v(0, -17, 0)
		local finish = tower - v(0, 30, 0)
		local pipe = CFrame.lookAt((pipeStart + finish) * 0.5, finish) * rot(math.pi / 2, 0, 0)
		local distance = (pipeStart - finish).Magnitude
		drum(p, pipe, 9, distance, rust, M.CorrodedMetal)
		for i = -2, 2 do
			drum(p, pipe * cf(0, i * distance / 5, 0), 10.4, 1.2, iron, M.Metal)
		end
		local f = cabin * cf(0, 25, 0)
		drum(p, f, 9, 7, iron, M.Metal)
		drum(p, f * cf(0, 3, 0), 10, 1.75, brass, M.Metal)
	end
end

-- Original hoist and open pulley headgear above the first research crossing.
local function windingHouse(p: Instance)
	local o = cf(580.5, 99, -560)
	local wood = rgb(114, 72, 61)
	for _, s in { -1, 1 } do
		local frame = o * cf(s * 16, 0, 0)
		for _, side in { -1, 1 } do
			local e = frame * cf(0, 0, side * 10)
			rod(p, e.Position, o * v(s * 8, 21, side * 10), 2.1, wood, M.Wood)
			rod(p, e.Position, o * v(-s * 8, 21, side * 10), 1.2, brass, M.Metal)
		end
		local roof = o * cf(s * 7, 24, 0) * rot(0, 0, -s * 0.36)
		part(p, "Tin roof", roof, v(16.1, 1.7, 28), iron, M.CorrodedMetal)
		part(p, "Copper eave", roof * cf(s * 7.4, -0.36, 0), v(1.34, 2, 28.6), brass, M.Metal)
		local post = o * cf(24 * s, 1, 0)
		part(p, "Cabin", post * cf(0, 4, 0), v(13, 11, 24), wood, M.WoodPlanks)
		part(p, "Awning", post * cf(0, 10, 0), v(15, 1.2, 26), indigo, M.Slate)
		for _, side in { -1, 1 } do
			local screen = post * cf(0, 4, side * 12.2)
			part(p, "Fanlight", screen, v(10, 6, 0.46), amber, M.Neon)
			part(p, "Band", screen * cf(0, 0, side * 0.3), v(10.3, 0.6, 0.38), iron, M.Metal)
			for j = -1, 1 do
				part(p, "Mullion", screen * cf(j * 3, 0, side * 0.3), v(0.63, 6.6, 0.53), iron, M.Metal)
			end
		end
	end
	local wheel = o * cf(0, 11, 0)
	drum(p, wheel * rot(math.pi / 2, 0, 0), 3.7, 27, brass, M.Metal)
	for _, s in { -1, 1 } do
		local face = wheel * cf(0, 0, 10 * s)
		K.rim(p, face * rot(math.pi / 2, 0, 0), 8.9, 1.9, 1.21, 16, brass, M.Metal)
		for i = 0, 7 do
			local f = face * rot(0, 0, i * math.pi / 4)
			rod(p, f.Position, f * v(0, 8.9, 0), 0.81, rust, M.Metal)
		end
	end
	-- Inclined hauling cable runs from the mine to the shelf above the arch.
	local a, b = wheel * v(0, 7, 7), v(383, 147, -751)
	for _, s in { -1, 1 } do
		local offset = v(0, 0, 2.1 * s)
		rod(p, a + offset, b + offset, 0.46, iron, M.Metal)
		rod(p, b + offset, v(384 + s * 4, 99, -752), 1.48, iron, M.Metal)
	end
	for j = 1, 3 do
		local basket = cf(a:Lerp(b, j / 4)) * rot(0, 0.76, 0)
		for _, s in { -1, 1 } do
			rod(p, basket * v(0, -6, s * 3), basket.Position, 0.52, iron, M.Metal)
		end
		part(p, "Skip", basket * cf(0, -8, 0), v(8, 5.2, 7), wood, M.WoodPlanks)
		part(p, "Band", basket * cf(0, -6.2, 0), v(8.5, 0.94, 7.4), brass, M.Metal)
		for i = -1, 1 do
			part(p, "Cargo", basket * cf(1.9 * i, -5, 0) * rot(0.18, i, 0.45 * i), v(1.9, 4, 2.3), lilac, M.Glass)
		end
	end
end

-- Narrow gardens follow the rims of the two trenches and stop at every crossing.
local function faultGardens(p: Instance)
	local rng = Random.new(7587)
	for _, line in { { 580, -560, -330, -80 }, { 750, -480, -220, 10 } } do
		for i = 0, 28 do
			local z = -623 + 22 * i
			local gap = math.min(abs(z - line[2]), abs(z - line[3]), abs(z - line[4]))
			if gap < 26 then
				continue
			end
			local s = if i % 3 == 0 then 1 else -1
			local x = line[1] + s * 12
			local o = cf(x, 64.7, z)
			for j = 0, 2 do
				local offset = rng:NextNumber(-2, 3)
				local f = o * cf(offset, 0, 6 * j - 5) * rot(0.17, 0.14 * j, -s * 0.32)
				local h = rng:NextNumber(4, 8)
				part(p, "Fracture", f * cf(0, -2, 0), v(5.2, h, 7.8), indigo:Lerp(iron, j / 4), M.Basalt)
				part(
					p,
					"Rim moss",
					f * cf(0, h / 2 - 2, 0),
					v(5.3, 1.2, 7.9),
					rgb(115, 76, 142):Lerp(rgb(181, 110, 184), i % 4 / 4),
					M.Grass
				)
			end
			if i % 2 == 0 then
				for j = 1, 3 do
					local flower = o * cf(rng:NextNumber(-1, 2), 1.2, 3 * j - 6) * rot(0, 1.1 * j, 0)
					local h = rng:NextNumber(2.2, 4.6)
					rod(p, flower.Position, flower * v(0, h, 1), 0.23, rgb(81, 111, 85), M.Grass)
					for k = 0, 2 do
						local petal = flower * cf(0, h, 1) * rot(0, 2.1 * k, 0) * cf(0, 0, 0.61) * rot(0.37, 0, 0)
						local bloom = part(
							p,
							"Violet petals",
							petal,
							v(1, 0.68, 1.5),
							if j == 2 then rgb(244, 178, 229) else lilac,
							M.SmoothPlastic
						)
						bloom.Shape = Enum.PartType.Ball
					end
				end
			end
		end
	end
end

-- Clusters grow out of the side cliffs, leaving the fords and west climb clear.
local function cliffFace(side: number, y: number, z: number): number?
	local x0 = if side > 0 then 376 else -432
	local y0, z0 = math.floor(y / 4) * 4, math.floor(z / 4) * 4
	local _, fill = workspace.Terrain:ReadVoxels(Region3.new(v(x0, y0, z0), v(x0 + 56, y0 + 4, z0 + 4)), 4)
	for n = 1, 14 do
		local i = if side > 0 then n else 15 - n
		local depth = fill[i][1][1]
		if depth > 0.3 then
			return x0 + 4 * i - 2 - side * (depth - 0.5) * 4
		end
	end
	return nil
end

local function ledgeGardens(p: Instance)
	local rng = Random.new(2459)
	for _, s in { -1, 1 } do
		for i = 0, 26 do
			local z = -599 + i * 23
			if abs(z + 382) < 39 or s < 0 and (abs(z + 96) < 72 or abs(z + 540) < 72) then
				continue
			end
			local y = rng:NextNumber(36, 54) + 5 * math.sin(z / 81)
			if z < -422 then
				y = math.max(45, y)
			end
			local face = cliffFace(s, y - 5, z)
			if not face then
				continue
			end
			local f = cf(face + s * 1.2, y, z) * rot(0, -s * math.pi / 2, 0)
			local ledge = f * rot(-0.15, 0.18 * math.cos(i), 0.17 * math.sin(i * 1.8))
			local w = rng:NextNumber(13, 25)
			local d = rng:NextNumber(15, 24)
			local tone = if s < 0 then rgb(129, 91, 67) else rgb(95, 83, 115)
			part(p, "Cleavage", ledge * cf(0, -6, 1), v(w, 13, d), tone:Lerp(iron, 0.32), M.Rock)
			K.wedge(p, ledge * cf(0, -14, 1) * rot(math.pi, 0, 0), v(w * 0.91, 19, d), tone, M.Slate)
			local chip = ledge * cf(w * 0.26, -6, d * 0.39) * rot(0.35, i * 0.38, 0.29)
			part(p, "Rock spur", chip, v(w * 0.63, 9, 7), tone, M.Rock)
			part(p, "Lichen", chip * cf(0, 4.6, 0), v(w * 0.64, 1.21, 7.3), rgb(115, 152, 52), M.Grass)
			part(p, "Fern bank", ledge * cf(0, 0.44, 1), v(w + 0.3, 1.6, d + 0.45), rgb(95, 139, 56), M.Grass)
			local root = ledge * cf(-1, 0.7, d * 0.33)
			if i % 3 == 0 then
				Flora.fir(p, cf(root.Position), rng:NextNumber(14, 24))
			elseif s > 0 and i % 3 == 1 then
				for q = -1, 1 do
					local axis = root * cf(q * 2, 0, 0) * rot(0, 0, -q * 0.42)
					local h = if q == 0 then 12 else 7
					part(p, "Fluorite", axis * cf(0, h / 2, 0), v(2.4, h, 2.4), lilac:Lerp(indigo, 0.35), M.Glass)
					K.wedge(p, axis * cf(0, h + 1, 0), v(2.4, 2, 2.4), lilac, M.Glass)
				end
			else
				Flora.tuft(p, root, 4.2, i, i % 2 == 0)
			end
			if i % 2 == 0 then
				Flora.vine(p, ledge * cf(3, 0.9, d / 2 + 1.4), 2.6)
			end
		end
	end
end

function Highlands.dress(parent: Instance)
	local p = K.group(parent, "Mountain crossings")
	ledgeGardens(K.group(p, "Valley escarpments"))
	railCut(K.group(p, "Ore gallery"))
	verge(K.group(p, "Roadside banks"))
	viaduct(K.group(p, "Mineral portals"))
	thaw(K.group(p, "Glacier pass"))
	cascades(K.group(p, "Spillway"), workspace.Terrain)
	cornices(K.group(p, "Hanging snowfields"))
	cataract(K.group(p, "River steps"))
	abutments(K.group(p, "Observatory foundations"))
	highShelves(K.group(p, "Traverse shelves"))
	oreWorks(K.group(p, "Conveyor"))
	windingHouse(K.group(p, "Cable mine"))
	faultGardens(K.group(p, "Fault gardens"))
end
return Highlands
