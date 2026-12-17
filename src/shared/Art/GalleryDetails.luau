--!strict
-- Extra detail for full-size specimens in the institute plaza and lab windows.
-- Use their existing segment pivots so the crest, scales and limbs follow the idle pose.
local Kit = require(script.Parent.CreatureKit)
local add, at = Kit.add, Kit.cf
local v = Vector3.new
local rgb = Color3.fromRGB
local Gallery = {}
local pearl = rgb(219, 219, 207)
local sea = rgb(38, 192, 185)
local ice = rgb(81, 246, 218)
local gold = rgb(248, 163, 49)
local glow = { Glow = true }

local function storm(ctx: Kit.Ctx)
	-- The two rows of swept pinions fold back on a resting drake.
	add(ctx, "Body", "E", at(0, 1.73, -1.17, 39), v(0.65, 0.64, 1.29), pearl)
	add(ctx, "Head", "E", at(0, 2.1, -1.92, -11), v(0.63, 0.39, 0.94), pearl)
	add(ctx, "Head", "W", at(0, 2.26, -1.9, -8), v(0.67, 0.37, 1.08), "P")
	add(ctx, "Head", "W", at(0, 2.32, -1.86, -5), v(0.26, 0.34, 1.1), sea)
	for _, side in { -1, 1 } do
		local wing = if side < 0 then "WingL" else "WingR"
		for j = 0, 2 do
			local length = 1.44 - j * 0.18
			local f = at(side * (0.32 + j * 0.055), 2.56 - j * 0.18, -1.13, 32 - j * 11, 180 + side * 14, side * 7)
			add(ctx, "Head", "W", f, v(0.21, 0.43, length), if j == 1 then "D" else sea)
			add(ctx, "Head", "W", f * CFrame.new(0, 0.066, -0.09), v(0.215, 0.32, length), if j == 1 then sea else ice)
		end
		local eye = at(side * 0.331, 2.215, -1.978, -28, side * 8)
		add(ctx, "Head", "E", eye, v(0.112, 0.22, 0.42), "D")
		add(ctx, "Head", "E", eye * CFrame.new(0.05 * side, 0, 0), v(0.087, 0.135, 0.33), gold, glow)
		add(ctx, "Head", "E", eye * CFrame.new(0.096 * side, 0, -0.064), v(0.03, 0.11, 0.061), "W")
		for j = 0, 3 do
			local f =
				at(side * (0.62 + j * 0.295), 2.12 - j * 0.035, 0.43 + j * 0.11, 23 + j * 3, 180 + side * 12, side * 14)
			add(ctx, wing, "W", f, v(0.29, 0.46, 1.4 - j * 0.12), if j % 2 == 0 then sea else "P")
			add(ctx, wing, "W", f * CFrame.new(0, 0.11, -0.15), v(0.30, 0.33, 1.36 - j * 0.1), ice)
		end
		for _, front in { true, false } do
			local leg = (if front then "LegF" else "LegB") .. (if side < 0 then "L" else "R")
			local z = if front then -0.75 else 0.75
			add(ctx, leg, "E", at(side * 0.5, 1.13, z, 24), v(0.41, 0.76, 0.56), "P")
			add(ctx, leg, "E", at(side * 0.69, 1.19, z, 24), v(0.075, 0.38, 0.28), sea)
			add(ctx, leg, "E", at(side * 0.71, 1.19, z, 24), v(0.078, 0.21, 0.16), ice, glow)
		end
	end
end

local function shell(ctx: Kit.Ctx)
	local stone = { rgb(135, 116, 104), rgb(104, 95, 96), rgb(159, 136, 119) }
	local seam = rgb(219, 157, 62)
	-- An overlapping carapace with a thin amber border on the leading edge of each tile.
	for row = -2, 2 do
		local a = row * 0.55
		for i = -1, 1 do
			local radius = if i == 0 then 1 else 0.88
			local f = at(
				0.89 * math.sin(a) * radius,
				1 + 0.78 * math.cos(a) * radius,
				i * 0.71 + 0.075 * (row % 2),
				i * 18,
				0,
				-math.deg(a)
			)
			add(ctx, "Body", "B", f, v(0.51, 0.14, 0.74), seam)
			add(
				ctx,
				"Body",
				"B",
				f * CFrame.new(0, 0.072, 0.02),
				v(0.505, 0.31, 0.68),
				stone[1 + (i + row) % 3],
				{ Mat = Enum.Material.Slate }
			)
		end
	end
	add(ctx, "Head", "E", at(0, 0.68, -1.47, -11), v(0.76, 0.43, 0.92), rgb(172, 134, 91))
	add(ctx, "Head", "W", at(0, 0.88, -1.56, -8), v(0.75, 0.38, 0.92), stone[2])
	for _, side in { -1, 1 } do
		local eye = at(side * 0.379, 0.82, -1.612, -25, side * 19)
		add(ctx, "Head", "E", eye, v(0.16, 0.18, 0.28), "D")
		add(ctx, "Head", "E", eye * CFrame.new(side * 0.06, 0, 0), v(0.084, 0.1, 0.18), gold, glow)
		add(ctx, "Head", "W", at(side * 0.385, 1, -1.45, -13, 0, side * -18), v(0.15, 0.17, 0.71), stone[1])
		for i, name in { "LegF", "LegM", "LegB" } do
			local leg = name .. (if side < 0 then "L" else "R")
			local z = (i - 2) * 0.65
			add(ctx, leg, "E", at(side * 0.72, 0.38, z, 12), v(0.5, 0.65, 0.58), stone[2])
			for j = -1, 1 do
				add(ctx, leg, "W", at(side * 0.735 + j * 0.13, 0.105, z - 0.21), v(0.115, 0.172, 0.34), pearl)
			end
		end
	end
end
local function fox(ctx: Kit.Ctx)
	for _, s in { -1, 1 } do
		for i = 0, 2 do
			local f = at(s * (0.39 + i * 0.055), 1.42 - i * 0.097, -1.05, 23 - i * 14, 180 + s * 24, s * 15)
			add(ctx, "Head", "W", f, v(0.23, 0.24, 0.95 - i * 0.09), if i == 1 then sea else pearl)
			local ridge = at(s * 0.39, 1.21, -0.58 + i * 0.46, 33, 180 + s * 9, -s * 12)
			add(ctx, "Body", "W", ridge, v(0.22, 0.32, 0.61), "D")
			add(ctx, "Body", "W", ridge * CFrame.new(0, 0.08, -0.07), v(0.161, 0.26, 0.58), ice, glow)
		end
		add(ctx, "Head", "E", at(0.326 * s, 1.87, -1.21, -22, 0, -s * 15), v(0.14, 0.32, 0.19), sea)
		add(ctx, "Body", "E", at(s * 0.43, 0.91, -0.61, 18), v(0.31, 0.68, 0.53), pearl)
	end
end

local function furnace(ctx: Kit.Ctx)
	for _, s in { -1, 1 } do
		for j = 0, 2 do
			local f = at(s * 0.395, 2.52 - j * 0.132, -0.44, 32 - j * 9, 180 + s * 18, s * 18)
			add(ctx, "Head", "W", f, v(0.23, 0.27, 0.77), "D")
			add(ctx, "Head", "W", f * CFrame.new(0, 0.11, 0), v(0.166, 0.12, 0.72), gold, glow)
		end
		local arm = if s < 0 then "ArmL" else "ArmR"
		add(ctx, arm, "E", at(s * 0.59, 1.94, -0.38, 29), v(0.41, 0.5, 0.49), "S")
		add(ctx, arm, "E", at(s * 0.777, 1.94, -0.38, 29), v(0.088, 0.23, 0.22), gold, glow)
	end
end

-- Warden growths follow the same limb pivots as the forest crab, including the raised claws.
function Gallery.warden(ctx: Kit.Ctx)
	local bark = rgb(89, 55, 47)
	local moss = rgb(91, 150, 56)
	local sap = rgb(252, 193, 51)
	add(ctx, "Body", "E", at(0, 1.05, 0.12), v(2.07, 0.98, 1.68), bark)
	add(ctx, "Body", "E", at(0, 1.31, 0.13), v(1.95, 0.57, 1.49), moss)
	add(ctx, "Head", "E", at(0, 0.866, -0.73), v(0.94, 0.51, 0.44), bark)
	for _, s in { -1, 1 } do
		local suffix = if s < 0 then "L" else "R"
		for i = 1, 3 do
			local leg = "Leg" .. i .. suffix
			local z = (i - 2) * 0.45
			add(ctx, leg, "E", at(s * 0.981, 0.88, z, 0, 0, s * 21), v(0.72, 0.42, 0.39), bark)
			add(ctx, leg, "E", at(s * 1.092, 1.04, z, 0, 0, s * 21), v(0.53, 0.18, 0.38), moss)
			add(ctx, leg, "W", at(s * 1.23, 1.18, z, 0, 90, -s * 28), v(0.23, 0.45, 0.2), sap)
		end
		local arm = "Arm" .. suffix
		add(ctx, arm, "E", at(s * 1.09, 0.94, -1.23, 0, s * 19), v(0.68, 0.56, 0.86), bark)
		add(ctx, arm, "E", at(s * 1.09, 1.14, -1.28, 0, s * 19), v(0.67, 0.186, 0.66), moss)
		add(ctx, arm, "W", at(s * 1.19, 1, -1.64, 12, -s * 15), v(0.25, 0.37, 0.56), sap)
		add(ctx, "Body", "W", at(s * 0.61, 1.61, 0, 9, s * 83, -s * 34), v(0.63, 0.79, 0.41), moss)
		add(ctx, "Head", "E", at(s * 0.25, 1.11, -0.825), v(0.18, 0.17, 0.16), sap, glow)
		add(ctx, "Head", "W", at(s * 0.29, 1.22, -0.81, -18, 0, s * 18), v(0.47, 0.18, 0.38), bark)
	end
end

function Gallery.apply(ctx: Kit.Ctx, species: string)
	if species == "STORMREND" then
		storm(ctx)
	elseif species == "PEBBLEHORN" then
		shell(ctx)
	elseif species == "VOLTKIT" then
		fox(ctx)
	elseif species == "CINDERJAW" then
		furnace(ctx)
	end
end
return Gallery
