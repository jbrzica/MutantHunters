--!strict
-- Riverside timber mill. Only its decorative wheel moves, on nearby clients.
local Flora = require(script.Parent.CampusFlora)
local K = require(script.Parent.CampusParts)

local Mill = {}

local TIM = Color3.fromRGB(176, 120, 58)
local PLA = Color3.fromRGB(232, 222, 200)
local ROOF = Color3.fromRGB(92, 63, 53)
local ROOF2 = Color3.fromRGB(63, 46, 44)
local STO = Color3.fromRGB(128, 124, 118)
local DRK = Color3.fromRGB(94, 62, 38)
local GLS = Color3.fromRGB(180, 112, 60)
local WHL = Color3.fromRGB(150, 100, 55)
local WD, WP = Enum.Material.Wood, Enum.Material.WoodPlanks
local V, CF, A = Vector3.new, CFrame.new, CFrame.Angles

function Mill.build(parent: Instance, o: CFrame): Model
	local m = K.group(parent, "WatermillLandmark")
	local function P(n: string, cf: CFrame, s: Vector3, c: Color3, mat: Enum.Material?): Part
		return K.part(m, n, o * cf, s, c, mat)
	end
	local pi = math.pi
	local copper = Color3.fromRGB(164, 102, 58)
	local iron = Color3.fromRGB(65, 64, 65)
	local function beam(a: Vector3, b: Vector3, w: number, tone: Color3)
		K.rod(m, o * a, o * b, w, tone, WD)
	end

	-- base and walls
	P("Foundation", CF(0, -2.35, 0), V(29, 6.7, 19), STO, Enum.Material.Cobblestone)
	P("PlasterWalls", CF(0, 5, 0), V(28, 8, 18), PLA, Enum.Material.Concrete)

	-- timber frame
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			P("CornerPost", CF(sx * 14, 5, sz * 9), V(0.8, 8.2, 0.8), TIM, WD)
			local th = -sx * 0.785
			P("BraceFB", CF(sx * 12.6, 7.3, sz * 9.12) * A(0, 0, th), V(0.35, 2.9, 0.35), TIM, WD)
			P("BraceSide", CF(sx * 14.12, 7.3, sz * 7.4) * A(sz * 0.785, 0, 0), V(0.35, 2.9, 0.35), TIM, WD)
		end
		for _, y in { 1.3, 8.7 } do
			P("PlateFB", CF(0, y, sx * 9.12), V(28.2, 0.6, 0.4), TIM, WD)
			P("PlateSide", CF(sx * 14.12, y, 0), V(0.4, 0.6, 18.2), TIM, WD)
		end
		for _, z in { -5.5, 5.5 } do
			P("StudSide", CF(sx * 14.12, 5, z), V(0.4, 7.4, 0.4), TIM, WD)
		end
		for _, x in (if sx > 0 then { -6.5, 0.5, 5, 10 } else { -12, -4, 1, 10.5 }) do
			P("StudFB", CF(x, 5, sx * 9.12), V(0.4, 7.4, 0.4), TIM, WD)
		end
	end

	-- Diagonal wind bracing and a stone plinth on the two ends.
	for _, s in { -1, 1 } do
		for _, z in { -1, 1 } do
			beam(V(s * 14.19, 1.3, z * 5.4), V(s * 14.19, 8.6, z * 8.9), 0.38, DRK)
			beam(V(s * 14.25, 9, z * 8.7), V(s * 14.25, 17.4, 0), 0.51, DRK)
		end
		P("Stone course", CF(s * 14.21, 1.54, 0), V(0.58, 1.4, 18.55), STO, Enum.Material.Cobblestone)
	end
	-- gable ends (stepped plaster fill)
	for _, sx in { -1, 1 } do
		for i, w in { 15, 11, 6, 2 } do
			P("GableFill", CF(sx * 13.8, 8 + 2 * i, 0), V(0.6, 2, w), PLA, Enum.Material.Concrete)
		end
	end
	P("KingPost", CF(14.1, 13, 0), V(0.4, 8, 0.4), TIM, WD)
	P("CollarBeam", CF(14.1, 12, 0), V(0.4, 0.4, 7), TIM, WD)

	-- steep shingle roof
	local ang, len = math.atan2(9, 10), math.sqrt(181) + 1.4
	for _, sz in { -1, 1 } do
		local rc = CF(0, 13.5, sz * 5) * A(sz * ang, 0, 0)
		K.part(m, "RoofSlab", o * rc, V(30.4, 0.7, len), ROOF, Enum.Material.Slate)
		for _, x in { -1, 1 } do
			P("Verge", rc * CF(x * 15.18, 0.12, 0), V(0.55, 0.91, len + 0.3), TIM, WD)
		end
		P("Fascia", rc * CF(0, -0.05, sz * len / 2), V(31, 0.78, 0.58), DRK, WD)
		for k = 1, 3 do
			K.part(
				m,
				"ShingleCourse",
				o * rc * CF(0, 0.4, -len / 2 + k * len / 4),
				V(30.5, 0.25, 0.35),
				ROOF2,
				Enum.Material.Slate
			)
		end
	end
	P("RidgeBeam", CF(0, 18.2, 0), V(30.6, 0.5, 1.1), TIM, WD)

	-- A projecting grain loft with a pair of roof slopes and a hoist.
	local loft = CF(-6.3, 12.9, 6.1)
	P("Hay loft", loft, V(7, 6.5, 6.8), TIM, WP)
	P("Loft shadow", loft * CF(0, 0.28, 3.52), V(4.5, 4.7, 0.25), DRK, WD)
	P("Loft light", loft * CF(0, 0.28, 3.69), V(3.84, 4.02, 0.14), GLS, Enum.Material.Neon)
	for _, s in { -1, 1 } do
		P(
			"Loft rafter",
			loft * CF(s * 2.15, 4.75, -0.32) * A(0, 0, -s * 0.56),
			V(5.5, 0.6, 9.3),
			ROOF2,
			Enum.Material.Slate
		)
		P("Gable board", loft * CF(s * 2.15, 4.75, 4.28) * A(0, 0, -s * 0.56), V(5.6, 0.47, 0.51), TIM, WD)
		K.wedge(m, o * loft * CF(s * 1.75, 4.57, 0) * A(0, -s * pi / 2, 0), V(6.76, 2.7, 3.5), TIM, WP)
		P("Shutter", loft * CF(2.71 * s, 0.25, 3.69), V(1.09, 4.55, 0.36), DRK, WP)
		P("Loft stile", loft * CF(s * 0.68, 0.28, 3.81), V(0.21, 4.01, 0.18), DRK, WD)
		P("Loft rail", loft * CF(0, 0.3 + 0.65 * s, 3.83), V(3.94, 0.2, 0.16), DRK, WD)
	end
	P("Hoist", loft * CF(0, 5.04, 5.4), V(0.48, 0.56, 4.7), DRK, WD)
	P("Chain", loft * CF(0, 3.6, 7.36), V(0.09, 2.48, 0.09), iron, Enum.Material.Metal)
	P("Hoist lamp", loft * CF(0, 1.99, 7.36), V(0.7, 0.92, 0.7), Color3.fromRGB(209, 143, 72), Enum.Material.Neon)
	P("Lamp hat", loft * CF(0, 2.58, 7.36), V(1.06, 0.23, 1.06), copper, Enum.Material.Metal)

	-- chimney
	P("Chimney", CF(-8, 15, -4), V(2.6, 12, 2.6), STO, Enum.Material.Brick)
	P("ChimneyCap", CF(-8, 21.25, -4), V(3.2, 0.5, 3.2), STO, Enum.Material.Cobblestone)
	P("Flue", CF(-8, 21.55, -4), V(1.6, 0.2, 1.6), ROOF2, Enum.Material.Slate)

	-- door
	P("DoorPanel", CF(-3, 4, 9.05), V(3.2, 6, 0.3), DRK, WP)
	P("DoorSeam", CF(-3, 4, 9.25), V(0.12, 5.8, 0.1), ROOF2, WD)
	for _, dx in { -1.8, 1.8 } do
		P("DoorPost", CF(-3 + dx, 4, 9.2), V(0.4, 6.2, 0.45), TIM, WD)
	end
	P("DoorLintel", CF(-3, 7.2, 9.2), V(4.2, 0.5, 0.5), TIM, WD)
	P("DoorHandle", CF(-2.2, 3.8, 9.3), V(0.25, 0.25, 0.2), Color3.fromRGB(200, 160, 70), Enum.Material.Metal)
	P("DoorStep", CF(-3, 1.2, 9.9), V(4.6, 0.4, 1.4), STO, Enum.Material.Cobblestone)

	-- small-paned windows
	local function win(cf: CFrame)
		P("WinFrame", cf, V(2.9, 3.4, 0.25), TIM, WD)
		P("WinGlass", cf * CF(0, 0, 0.1), V(2.4, 2.9, 0.2), GLS, Enum.Material.Neon)
		P("WinMullion", cf * CF(0, 0, 0.22), V(0.15, 2.9, 0.1), TIM, WD)
		for _, t in { -0.48, 0.48 } do
			P("WinMuntin", cf * CF(0, t, 0.22), V(2.4, 0.15, 0.1), TIM, WD)
		end
		P("WinSill", cf * CF(0, -1.8, 0.2), V(3.4, 0.25, 0.6), TIM, WD)
	end
	win(CF(-9.5, 5.5, 9.1))
	win(CF(-8, 5.5, -9.1) * A(0, pi, 0))
	win(CF(6, 5.5, -9.1) * A(0, pi, 0))
	win(CF(-14.1, 5.5, 0) * A(0, -pi / 2, 0))
	win(CF(14.1, 5.5, 0) * A(0, pi / 2, 0))
	win(CF(-14.2, 13, 0) * A(0, -pi / 2, 0))

	-- Narrow loading apron over the bank. All props are non-interactive.
	P("Apron", CF(-9.45, 0.62, 11.44), V(11.5, 0.78, 5.2), WHL, WP)
	for _, x in { -14.6, -8.8, -4.1 } do
		P("Pier", CF(x, -2, 13.4), V(0.83, 6.75, 0.9), DRK, WD)
		beam(V(x, -2, 10), V(x, 0.56, 13.2), 0.5, TIM)
	end
	for j = 0, 2 do
		local base = CF(-14.6 + j * 3.1, 1.55, 13.62)
		P("Railing", base * CF(0, 0.55, 0), V(0.33, 2.4, 0.34), DRK, WD)
		P("Peg", base * CF(0, 1.84, 0), V(0.55, 0.25, 0.55), TIM, WD)
	end
	P("Handrail", CF(-11.5, 3.08, 13.62), V(6.62, 0.3, 0.38), TIM, WD)
	P("Sill box", CF(-9.5, 3.19, 9.86), V(4.38, 0.84, 1.4), DRK, WP)
	for i = -1, 1 do
		Flora.tuft(m, o * CF(-9.5 + 1.24 * i, 3.5, 9.9), 1.26, i + 1, i ~= 0)
	end
	for _, x in { -14, -12.7, 12.8 } do
		Flora.vine(m, o * CF(x, 9.45, 10.43), if x < 0 then 1.48 else 0.97)
	end
	-- wheel supports
	-- River surface is 9.15 studs below the axle. Paddle tips dip just
	-- beneath it. The outer rim clears the bridge on the right.
	local x, y, z = 5.8, 6, 12.95
	local radius = 8.96
	local front = z + 2.49
	P("WallBracket", CF(x, y, 9.3), V(2.4, 2.4, 0.6), DRK, WD)
	P("WheelPost", CF(x, 1, front), V(0.87, 11.4, 0.86), DRK, WD)
	P("Bearing", CF(x, y, front), V(2.64, 2.64, 0.65), iron, Enum.Material.Metal)
	for _, side in { -1, 1 } do
		beam(V(x, y, front), V(x + side * 4.82, -4, front), 0.52, DRK)
	end
	local wc = o * CF(x, y, z)
	local wheel = K.group(m, "MillWheel")
	wheel.WorldPivot = wc
	local function W(n: string, cf: CFrame, s: Vector3, c: Color3, mat: Enum.Material?): Part
		return K.part(wheel, n, wc * cf, s, c, mat)
	end
	W("Axle", CF(0, 0, -0.25) * A(0, pi / 2, 0), V(7.7, 1.4, 1.4), TIM, WD).Shape = Enum.PartType.Cylinder
	local sectors = 16
	local chord = 2 * radius * math.tan(pi / sectors)
	for _, side in { -1, 1 } do
		local rim = CF(0, 0, side * 1.43)
		W("Hub", rim * A(0, pi / 2, 0), V(0.92, 3.85, 3.85), copper, Enum.Material.Metal).Shape = Enum.PartType.Cylinder
		for k = 0, 3 do
			W("Spoke", rim * A(0, 0, k * pi / 4), V(radius * 2, 0.64, 0.58), TIM, WD)
		end
		for i = 0, sectors - 1 do
			local edge = rim * A(0, 0, i * 2 * pi / sectors) * CF(0, radius, 0)
			W("Rim", edge, V(chord + 0.12, 0.86, 0.64), if i % 2 == 0 then WHL else TIM, WD)
			if i % 2 == 0 and side == 1 then
				W("Clasp", edge * CF(0, 0, 0.35), V(0.48, 0.96, 0.11), iron, Enum.Material.Metal)
			end
		end
	end
	for i = 0, sectors - 1 do
		local paddle = A(0, 0, (i + 0.5) * 2 * pi / sectors) * CF(0, radius - 0.1, 0) * A(0, 0, 0.19)
		W("Paddle", paddle, V(0.46, 1.43, 3.04), WHL, WP)
	end
	return m
end

return Mill
