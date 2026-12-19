--!strict
-- The expedition outfit is a set of cosmetic shells fitted to the current rig. No replacement
-- Humanoid or changes to the avatar's face, hair, joints, collisions, inventory or stats.
local Suit = {}
local v, cf, rot = Vector3.new, CFrame.new, CFrame.Angles
local rgb = Color3.fromRGB
local cloth, trim, graphite = rgb(30, 66, 61), rgb(77, 102, 110), rgb(31, 37, 47)
local silver, cyan, gold = rgb(194, 204, 205), rgb(54, 245, 218), rgb(255, 172, 46)
local neon, metal = Enum.Material.Neon, Enum.Material.Metal

local function segment(character: Model, name: string, classic: string): BasePart?
	local b = character:FindFirstChild(name) or character:FindFirstChild(classic)
	return if b and b:IsA("BasePart") then b else nil
end

function Suit.fit(character: Model)
	local chest = segment(character, "UpperTorso", "Torso")
	if not chest then
		return
	end
	local old = character:FindFirstChild("MH_FieldSuit")
	if old then
		old:Destroy()
	end
	local suit = Instance.new("Model")
	suit.Name = "MH_FieldSuit"
	local scale = math.clamp(chest.Size.X / 2, 0.72, 1.35)
	local function shell(
		base: BasePart,
		name: string,
		offset: CFrame,
		sz: Vector3,
		color: Color3,
		material: Enum.Material?,
		shape: Enum.PartType?
	): Part
		local b = Instance.new("Part")
		b.Name = name
		b.Size = sz
		b.CFrame = base.CFrame * offset
		b.Color = color
		b.Material = material or Enum.Material.SmoothPlastic
		b.Shape = shape or Enum.PartType.Block
		b.CanCollide = false
		b.CanQuery = false
		b.CanTouch = false
		b.Massless = true
		b.CastShadow = false
		b.Parent = suit
		local joint = Instance.new("WeldConstraint")
		joint.Part0 = base
		joint.Part1 = b
		joint.Parent = b
		return b
	end
	local cs = chest.Size
	local waist = segment(character, "LowerTorso", "Torso") or chest
	local belt = cf(0, -waist.Size.Y * 0.35, 0)
	shell(chest, "Vest", cf(), cs + v(0.06, 0.03, 0.08), cloth)
	shell(
		chest,
		"Chestplate",
		cf(0, cs.Y * 0.075, -cs.Z * 0.5 - 0.08),
		v(cs.X * 0.75, cs.Y * 0.58, 0.18),
		graphite,
		metal
	)
	shell(chest, "ID", cf(0.18 * cs.X, 0.19 * cs.Y, -cs.Z * 0.5 - 0.19), v(0.41, 0.1, 0.06) * scale, cyan, neon)
	-- Shallow panels leave room for accessories on non-standard body scales.
	local panel = cf(0, 0, -cs.Z * 0.5 - 0.18)
	for i = 0, 2 do
		shell(
			chest,
			"Vent",
			panel * cf(0, cs.Y * (0.032 - 0.078 * i), 0),
			v(cs.X * (0.43 - i * 0.055), cs.Y * 0.037, 0.06),
			trim,
			metal
		)
	end
	shell(
		chest,
		"Insignia",
		panel * cf(-0.15 * cs.X, cs.Y * 0.2, 0) * rot(0, 0, math.pi / 4),
		v(0.21, 0.21, 0.05) * scale,
		gold,
		metal
	)
	shell(waist, "Belt", belt, v(waist.Size.X + 0.14, 0.29 * scale, waist.Size.Z + 0.14), graphite)
	shell(waist, "Buckle", belt * cf(0, 0, -waist.Size.Z * 0.5 - 0.09), v(0.44, 0.3, 0.1) * scale, trim, metal)
	for _, s in { -1, 1 } do
		local name = if s == -1 then "Left" else "Right"
		local upper = segment(character, name .. "UpperArm", name .. " Arm")
		local forearm = segment(character, name .. "LowerArm", name .. " Arm")
		local leg = segment(character, name .. "UpperLeg", name .. " Leg")
		local shin = segment(character, name .. "LowerLeg", name .. " Leg")
		shell(chest, "Harness", cf(s * cs.X * 0.344, cs.Y * 0.14, 0), v(0.24 * scale, cs.Y * 0.76, cs.Z + 0.27), trim)
		shell(
			chest,
			"Clip",
			cf(s * cs.X * 0.344, cs.Y * 0.1, -cs.Z * 0.5 - 0.15),
			v(0.27, 0.29, 0.12) * scale,
			silver,
			metal
		)
		shell(
			chest,
			"Strap",
			cf(s * cs.X * 0.319, cs.Y * 0.295, -cs.Z * 0.5 - 0.17) * rot(0, 0, -s * 0.22),
			v(0.23 * scale, cs.Y * 0.31, 0.12),
			cloth,
			Enum.Material.Fabric
		)
		local pouch = belt * cf(s * waist.Size.X * 0.343, 0, -waist.Size.Z * 0.5 - 0.155)
		shell(waist, "FieldPouch", pouch, v(0.39, 0.42, 0.25) * scale, cloth, Enum.Material.Fabric)
		shell(waist, "Snap", pouch * cf(0, 0.04, -0.149 * scale), v(0.115, 0.12, 0.071) * scale, gold, metal)
		if upper then
			local q = upper.Size
			local y = q.Y * 0.5 - 0.36 * scale
			shell(upper, "Sleeve", cf(0, y - 0.09, 0), v(q.X + 0.05, 0.86 * scale, q.Z + 0.055), cloth)
			shell(
				upper,
				"Pauldron",
				cf(0.06 * s, y + 0.06, 0) * rot(0, 0, -s * 0.16),
				v(q.X + 0.16, 0.59 * scale, q.Z + 0.17),
				silver,
				metal
			)
			shell(
				upper,
				"Patch",
				cf(s * (q.X * 0.5 + 0.165), y, 0),
				v(0.105, 0.37, 0.38) * scale,
				cloth,
				metal,
				Enum.PartType.Cylinder
			)
			shell(
				upper,
				"Beacon",
				cf(s * (q.X * 0.5 + 0.218), y, 0),
				v(0.054, 0.21, 0.21) * scale,
				cyan,
				neon,
				Enum.PartType.Cylinder
			)
		end
		if forearm then
			local q = forearm.Size
			if s < 0 then
				local watch = cf(-q.X / 2 - 0.094, -q.Y * 0.5 + 0.245 * scale, 0)
				shell(forearm, "Tracker", watch, v(0.18, 0.39, 0.57) * scale, trim, metal)
				shell(forearm, "Display", watch * cf(-0.102 * scale, 0, 0), v(0.05, 0.26, 0.4) * scale, cyan, neon)
			end
			shell(
				forearm,
				"Bracer",
				cf(0, -q.Y * 0.5 + 0.23 * scale, 0),
				v(q.X + 0.07, 0.44 * scale, q.Z + 0.08),
				graphite
			)
		end
		local hand = character:FindFirstChild(name .. "Hand")
		if hand and hand:IsA("BasePart") then
			-- Follow the hand independently from the forearm when a tool is equipped.
			local q = hand.Size
			shell(hand, "Glove", cf(), q * v(1.04, 1.025, 1.04), graphite)
			shell(hand, "KnucklePlate", cf(s * q.X * 0.52, 0, 0), v(0.06, q.Y * 0.53, q.Z * 0.65), trim, metal)
			shell(hand, "GripBand", cf(0, -q.Y * 0.28, 0), v(q.X * 1.065, q.Y * 0.145, q.Z * 1.065), cloth)
		end
		if leg then
			local q = leg.Size
			shell(leg, "FieldTrousers", cf(), q + v(0.04, 0.04, 0.05), graphite, Enum.Material.Fabric)
			shell(leg, "LegBand", cf(0, -q.Y * 0.16, 0), v(q.X + 0.075, 0.16 * scale, q.Z + 0.1), trim)
			shell(leg, "Pocket", cf(s * (q.X * 0.5 + 0.09), 0.12, -0.1), v(0.23, 0.48, 0.56) * scale, cloth)
		end
		local foot = character:FindFirstChild(name .. "Foot")
		if foot and foot:IsA("BasePart") then
			local q = foot.Size
			shell(foot, "Hiker", cf(0, 0.035, 0), q + v(0.05, 0.08, 0.08), graphite)
			shell(foot, "Sole", cf(0, -q.Y * 0.4, 0), v(q.X + 0.07, 0.13 * scale, q.Z + 0.11), trim)
		end
		if shin then
			local q = shin.Size
			local h = if shin == leg then q.Y * 0.35 else q.Y
			shell(shin, "Boot", cf(0, (h - q.Y) * 0.5, 0), v(q.X + 0.065, h, q.Z + 0.085), graphite)
			shell(
				shin,
				"Kneepad",
				cf(0, h * 0.68 - q.Y * 0.5, -q.Z * 0.5 - 0.073),
				v(q.X * 0.69, 0.37 * scale, 0.19),
				cloth,
				metal
			)
			shell(shin, "Cuff", cf(0, h * 0.84 - q.Y * 0.5, 0), v(q.X + 0.1, 0.17 * scale, q.Z + 0.12), trim, metal)
		end
	end

	-- The ampoule motif repeats on the pack, lab and starter tool. It is not a collected capsule.
	local origin = cf(0, cs.Y * 0.5 - 0.82 * scale, cs.Z * 0.5 + 0.42 * scale)
	local function pack(
		name: string,
		c: CFrame,
		sz: Vector3,
		color: Color3,
		mat: Enum.Material?,
		shape: Enum.PartType?
	): Part
		return shell(chest, name, origin * cf(c.Position * scale) * c.Rotation, sz * scale, color, mat, shape)
	end
	pack("Carrier", cf(), v(1.58, 1.71, 0.68), graphite)
	pack("Pack", cf(0, 0.04, 0.18), v(1.39, 1.59, 0.66), rgb(29, 82, 82), Enum.Material.Fabric)
	pack("Hood", cf(0, 0.79, 0.12), v(1.27, 0.28, 0.68), trim, metal)
	pack("Scanner rim", cf(0, 0.22, 0.519), v(0.98, 1.08, 0.115), graphite, metal)
	pack("Scanner", cf(0, 0.22, 0.57), v(0.83, 0.94, 0.083), rgb(15, 103, 105), metal)
	for i = 0, 5 do
		local a = i * 0.96
		for _, s in { -1, 1 } do
			local x, y = math.cos(a) * s * 0.18, 0.58 - i * 0.144
			local dx = math.cos(a + 0.96) * s * 0.18 - x
			pack(
				"Helix",
				cf(x + dx / 2, y - 0.072, 0.63) * rot(0, 0, math.atan2(dx, 0.144)),
				v(0.047, math.sqrt(dx * dx + 0.144 * 0.144) + 0.015, 0.043),
				cyan,
				neon
			)
		end
	end
	for i = 0, 2 do
		pack("Base pair", cf(0, 0.573 - 0.448 * i, 0.629), v(0.32, 0.022, 0.026), cyan, neon)
	end
	for _, s in { -1, 1 } do
		pack("SideWebbing", cf(s * 0.605, 0.04, 0.527), v(0.136, 1.35, 0.085), graphite, Enum.Material.Fabric)
		pack("Guard", cf(s * 0.74, 0.03, 0.36), v(0.15, 1.42, 0.19), trim, metal)
		pack("Pod", cf(s * 0.86, -0.22, 0.12), v(0.26, 0.65, 0.49), trim, metal)
		pack("Clasp", cf(s * 0.68, 0.738, 0.19) * rot(0, 0, -s * 0.71), v(0.21, 0.36, 0.59), silver, metal)
		pack("Gauge", cf(s * 0.74, 0.21, 0.47), v(0.08, 0.27, 0.055), cyan, neon)
		pack("Tab", cf(s * 0.61, 0.66, 0.5), v(0.195, 0.17, 0.14), gold)
	end
	-- The case hangs from a short carry bar, with a clear view of the sample.
	local canister = cf(-0.57, -0.82, 0.82) * rot(0, 0, -0.15)
	local function ring(y: number, h: number, d: number, col: Color3, mat: Enum.Material): Part
		return pack(
			"Sample",
			canister * cf(0, y, 0) * rot(0, 0, math.pi / 2),
			v(h, d, d),
			col,
			mat,
			Enum.PartType.Cylinder
		)
	end
	ring(0, 0.8, 0.74, cyan, Enum.Material.Glass).Transparency = 0.59
	ring(0, 0.66, 0.49, rgb(18, 83, 92), metal)
	pack("Carry bar", canister * cf(0, 0.688, 0), v(0.49, 0.08, 0.095), silver, metal)
	for _, s in { -1, 1 } do
		pack("Hinge", canister * cf(s * 0.201, 0.57, 0), v(0.083, 0.24, 0.09), trim, metal)
	end
	pack(
		"Embryo",
		canister * cf(0, 0.025, 0.26) * rot(0, 0, -0.46),
		v(0.26, 0.32, 0.13),
		cyan,
		neon,
		Enum.PartType.Ball
	)
	for _, s in { -1, 1 } do
		pack(
			"Ear",
			canister * cf(s * 0.1, 0.153, 0.267) * rot(0, 0, -s * 0.48),
			v(0.063, 0.142, 0.065),
			cyan,
			neon,
			Enum.PartType.Wedge
		)
		pack("Eye", canister * cf(s * 0.058, 0.048, 0.326), v(0.039, 0.055, 0.034), graphite)
		pack("Foot", canister * cf(s * 0.063, -0.139, 0.266), v(0.067, 0.132, 0.056), cyan, neon)
	end
	pack("Tail", canister * cf(0.12, -0.119, 0.26) * rot(0, 0, 0.79), v(0.066, 0.23, 0.055), cyan, neon)
	for _, s in { -1, 1 } do
		pack("Latch", cf(s * 0.47, -0.44, 0.535), v(0.2, 0.32, 0.11), trim, metal)
		pack("Grip", cf(s * 0.32, 0.94, 0.23), v(0.11, 0.24, 0.1), graphite, metal)
	end
	pack("Handle", cf(0, 1.05, 0.23), v(0.74, 0.1, 0.1), trim, metal)
	for _, s in { -1, 1 } do
		ring(0.42 * s, 0.17, 0.83, trim, metal)
		ring(0.315 * s, 0.055, 0.78, cyan, neon)
	end
	suit.Parent = character
end
return Suit
