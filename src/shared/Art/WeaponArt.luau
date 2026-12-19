--!strict
--[[
	WeaponArt
	=========
	Builds a hunter weapon as a Roblox Tool with an archetype-specific silhouette (original designs):

	  Blade     long edge with a cross guard and a glowing fuller
	  Striker   short twin claws on a knuckle grip (fast weapon)
	  Maul      long shaft with a heavy block head and spikes (slow, heavy)
	  Rapid     compact gun body, short barrel and a drum magazine
	  Bolter    crossbow-style specimen launcher: stock, wide limbs and a glowing bolt
	  Launcher  wide tube with a grip and a glowing pod in the breech

	The "Handle" part is the one the hand holds (Tool.RequiresHandle). Every other part is welded to it
	(WeldConstraint), Massless and non-colliding, so weapons never push players or block corridors.
	Tier changes the base material (T1 wood, T2 corroded metal, T3 glass, T4 metal); the weapon's
	Color is the accent (neon) colour.

	The default hand holds ranged tools along -Z. Melee heads extend along +Z in the
	handle's frame, tilted up for blades and mauls or turned forward for claws.
	Use tools/studio_gear_check.luau to inspect the equipped axes in Studio.
]]

local WeaponArt = {}

local TIER_MATERIAL = { Enum.Material.Wood, Enum.Material.CorrodedMetal, Enum.Material.Glass, Enum.Material.Metal }
local DARK = Color3.fromRGB(45, 50, 58)

local function part(name: string, size: Vector3, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material
	p.Shape = shape or Enum.PartType.Block
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	return p
end

-- Adds a piece at `offset` (handle space) and welds it to the handle.
local function attach(tool: Tool, handle: BasePart, piece: BasePart, offset: CFrame)
	piece.CFrame = handle.CFrame * offset
	piece.Parent = tool
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = piece
	weld.Parent = piece
end

-- Spore Blaster: an original field-lab prop with floating bioluminescent spores in a capsule.
-- Uses the existing tool coordinate space. All pieces are cosmetic.
local function sporeArt(tool: Tool, handle: BasePart)
	local v, cf, rot = Vector3.new, CFrame.new, CFrame.Angles
	local rgb = Color3.fromRGB
	local aqua, teal, white, gold = rgb(56, 255, 219), rgb(23, 125, 124), rgb(193, 219, 215), rgb(246, 164, 45)
	local metal, neon = Enum.Material.Metal, Enum.Material.Neon
	local function piece(n: string, c: CFrame, sz: Vector3, col: Color3, m: Enum.Material?, shape: Enum.PartType?): Part
		local b = part(n, sz, col, m or metal, shape)
		attach(tool, handle, b, c)
		return b
	end
	handle.Color = DARK
	handle.Material = metal
	handle.Size = v(0.45, 0.65, 1.93)
	piece("Shell", cf(0, 0.15, -0.06), v(0.64, 0.65, 1.67), teal)
	piece("Spine", cf(0, 0.46, 0.03), v(0.5, 0.14, 1.89), DARK)
	-- Split stock and a recessed field sight. The original handle and grip
	-- stay in place so the new silhouette follows either rig's existing pose.
	piece("Tail", cf(0, 0.26, 1.12) * rot(0.13, 0, 0), v(0.46, 0.27, 0.99), teal)
	piece("Brace", cf(0, -0.09, 1.14) * rot(0.29, 0, 0), v(0.31, 0.12, 0.94), white)
	piece("Heel", cf(0, 0.01, 1.58) * rot(0.15, 0, 0), v(0.52, 0.86, 0.24), DARK)
	piece("Crest", cf(0, 0.58, 0.33), v(0.39, 0.14, 0.63), white)
	piece("GripCap", cf(0, -1.03, 0.52) * rot(-0.15, 0, 0), v(0.46, 0.17, 0.54), teal)
	piece("Reticle", cf(0, 0.83, 0.21), v(0.33, 0.32, 0.07), aqua, Enum.Material.Glass).Transparency = 0.46
	piece("Visor", cf(0, 1.02, 0.21), v(0.51, 0.09, 0.31), teal)
	local cell = cf(0, -0.63, -0.36) * rot(0.31, 0, 0)
	piece("Chamber", cell, v(0.48, 0.89, 0.55), teal)
	piece("ChamberBand", cell * cf(0, -0.38, 0), v(0.54, 0.14, 0.61), DARK)
	for _, s in { -1, 1 } do
		piece("Sight post", cf(0.208 * s, 0.806, 0.21), v(0.087, 0.37, 0.26), DARK)
		piece("Charge", cell * cf(0.249 * s, -0.01, 0), v(0.035, 0.48, 0.17), aqua, neon)
		piece("Flank", cf(0.333 * s, 0.14, 0.08) * rot(-0.18, 0, 0), v(0.12, 0.4, 1.34), DARK)
		piece("Ribbon", cf(0.405 * s, 0.13, 0.06) * rot(-0.18, 0, 0), v(0.047, 0.089, 1.13), aqua, neon)
		piece("Badge", cf(0.416 * s, 0.13, 0.26), v(0.075, 0.35, 0.35), DARK, metal, Enum.PartType.Cylinder)
		piece("Seal", cf(0.46 * s, 0.13, 0.26), v(0.05, 0.21, 0.21), gold, neon, Enum.PartType.Cylinder)
		piece("Petal", cf(0.31 * s, 0.42, -1.28) * rot(0.12, 0, s * 0.32), v(0.14, 0.28, 1.05), teal)
		piece("Fin", cf(0.31 * s, -0.11, -1.35) * rot(-0.18, 0, -s * 0.32), v(0.14, 0.31, 0.89), DARK)
	end
	local function disc(zPos: number, d: number, len: number, col: Color3, m: Enum.Material): Part
		return piece(
			"Orbital",
			cf(0, 0.14, zPos) * rot(0, math.pi / 2, 0),
			v(len, d, d),
			col,
			m,
			Enum.PartType.Cylinder
		)
	end
	disc(-0.86, 0.87, 0.27, DARK, metal)
	disc(-1, 0.8, 0.075, gold, metal)
	disc(-1.39, 0.68, 0.77, aqua, Enum.Material.Glass).Transparency = 0.51
	for i = 0, 4 do
		piece(
			"Spore",
			cf(0.13 * math.cos(i * 2.7), 0.14 + 0.12 * math.sin(i * 2.7), -1.11 - 0.14 * i),
			v(0.18, 0.18, 0.18),
			aqua,
			neon,
			Enum.PartType.Ball
		)
	end
	disc(-1.81, 0.86, 0.22, white, metal)
	disc(-1.96, 0.79, 0.095, aqua, neon)
	disc(-2.38, 0.41, 0.79, DARK, metal)
	disc(-2.42, 0.47, 0.35, teal, metal)
	disc(-2.86, 0.56, 0.39, DARK, metal)
	disc(-3.02, 0.58, 0.07, gold, metal)
	disc(-3.07, 0.38, 0.07, teal, metal)
	disc(-3.11, 0.23, 0.055, aqua, neon)
end

local function buildBody(tool: Tool, handle: BasePart, family: string, base: Color3, accent: Color3, mat: Enum.Material)
	local v, cf, rot = Vector3.new, CFrame.new, CFrame.Angles
	local neon, metal = Enum.Material.Neon, Enum.Material.Metal
	local silver = Color3.fromRGB(191, 211, 217)
	local function detail(
		name: string,
		frame: CFrame,
		size: Vector3,
		color: Color3,
		material: Enum.Material?,
		shape: Enum.PartType?
	)
		attach(tool, handle, part(name, size, color, material or metal, shape), frame)
	end
	if family == "Blade" then
		-- Leave the hand between the two caps, below the guard.
		detail("Guard", cf(0, 0, 0.61), v(1.19, 0.38, 0.21), base, mat)
		detail("Socket", cf(0, 0, 0.8), v(0.39, 0.48, 0.37), DARK)
		detail("Pommel", cf(0, 0, -0.72), v(0.42, 0.42, 0.24), DARK)
		detail("Pulse", cf(0, 0, -0.84), v(0.32, 0.32, 0.08), accent, neon)
		detail("Edge", cf(0, 0, 1.93), v(0.16, 0.54, 2.24), silver)
		detail("Spine", cf(0, -0.08, 1.97), v(0.18, 0.37, 2.2), DARK)
		detail("Fuller", cf(0, -0.04, 1.96), v(0.205, 0.09, 1.94), accent, neon)
		detail("Tip", cf(0, 0, 3.36) * rot(0, math.pi, 0), v(0.16, 0.54, 0.66), silver, metal, Enum.PartType.Wedge)
		for _, s in { -1, 1 } do
			detail("GuardCap", cf(s * 0.52, 0, 0.64) * rot(0, s * 0.35, 0), v(0.23, 0.4, 0.31), DARK)
			detail("Inlay", cf(s * 0.53, 0, 0.64), v(0.26, 0.14, 0.15), accent, neon)
		end
	elseif family == "Striker" then
		detail("Knuckle", cf(0, 0, 0.51), v(1.06, 0.57, 0.32), base, mat)
		detail("Insignia", cf(0, 0.3, 0.52), v(0.41, 0.09, 0.23), accent, neon)
		for _, s in { -1, 1 } do
			local f = cf(s * 0.31, 0.06, 1.29) * rot(0, s * 0.095, 0)
			detail("Claw", f, v(0.185, 0.31, 1.42), DARK)
			detail("ClawGlow", f * cf(0, 0.14, 0), v(0.2, 0.07, 1.33), accent, neon)
			detail(
				"Tooth",
				f * cf(0, 0, 0.9) * rot(0, math.pi, 0),
				v(0.18, 0.31, 0.41),
				silver,
				metal,
				Enum.PartType.Wedge
			)
			detail("Socket", f * cf(0, 0, -0.57), v(0.32, 0.45, 0.18), silver)
		end
	elseif family == "Maul" then
		detail("Head", cf(0, 0, 1.78), v(1.65, 1.07, 1.05), base, mat)
		detail("Band", cf(0, 0, 1.78), v(1.69, 0.21, 1.08), accent, neon)
		detail("Collar", cf(0, 0, 1.16), v(0.54, 0.56, 0.32), DARK)
		detail("Pommel", cf(0, 0, -1.92), v(0.44, 0.44, 0.24), silver)
		for _, s in { -1, 1 } do
			detail("Plate", cf(s * 0.78, 0, 1.78), v(0.22, 1.12, 1.12), DARK)
			detail("Spike", cf(s * 0.98, 0, 1.78), v(0.29, 0.69, 0.69), silver, metal, Enum.PartType.Cylinder)
			detail("Seal", cf(s * 1.14, 0, 1.78), v(0.07, 0.46, 0.46), accent, neon, Enum.PartType.Cylinder)
		end
	elseif family == "Rapid" then
		detail("Barrel", cf(0, 0.2, -1.6), v(0.38, 0.38, 1.1), DARK)
		detail("Ring", cf(0, 0.2, -2.02), v(0.5, 0.5, 0.09), accent, neon)
		detail("Drum", cf(0, -0.45, -0.2), v(0.75, 0.78, 0.78), base, mat, Enum.PartType.Cylinder)
		detail("Sight", cf(0, 0.5, -0.4), v(0.19, 0.12, 0.8), accent, neon)
		for _, s in { -1, 1 } do
			detail("Rail", cf(0.34 * s, 0.16, 0), v(0.12, 0.38, 1.85), DARK)
			detail("Stripe", cf(0.41 * s, 0.17, -0.18), v(0.045, 0.1, 1.4), accent, neon)
			detail("Seal", cf(0.39 * s, -0.45, -0.2), v(0.07, 0.44, 0.44), silver, metal, Enum.PartType.Cylinder)
		end
	elseif family == "Bolter" then
		detail("Limbs", cf(0, 0.22, -1.1), v(2.56, 0.21, 0.36), base, mat)
		detail("String", cf(0, 0.25, -0.59), v(3.21, 0.045, 0.045), accent, neon)
		detail("Bolt", cf(0, 0.5, -0.76), v(0.13, 0.13, 2.12), accent, neon)
		for _, s in { -1, 1 } do
			detail("Wing", cf(s * 1.39, 0.22, -0.84) * rot(0, 0.77 * s, 0), v(0.25, 0.29, 0.87), silver)
			detail("EndCap", cf(s * 1.65, 0.23, -0.56), v(0.16, 0.32, 0.24), DARK)
			detail("Runner", cf(s * 0.17, 0.47, -0.2), v(0.15, 0.17, 1.74), DARK)
		end
	elseif family == "Launcher" then
		local axis = rot(0, math.pi / 2, 0)
		detail("Tube", cf(0, 0.35, -0.4) * axis, v(2.8, 1.05, 1.05), base, mat, Enum.PartType.Cylinder)
		detail("Pod", cf(0, 0.35, 0.98), v(0.74, 0.74, 0.74), accent, neon, Enum.PartType.Ball)
		detail("Muzzle", cf(0, 0.35, -1.83) * axis, v(0.29, 1.18, 1.18), DARK, metal, Enum.PartType.Cylinder)
		detail("Pulse", cf(0, 0.35, -2) * axis, v(0.09, 0.78, 0.78), accent, neon, Enum.PartType.Cylinder)
		for _, z in { -1.43, 0.63 } do
			detail("Band", cf(0, 0.35, z) * axis, v(0.18, 1.15, 1.15), silver, metal, Enum.PartType.Cylinder)
		end
		for _, s in { -1, 1 } do
			detail("Gauge", cf(0.52 * s, 0.36, -0.4), v(0.065, 0.16, 1.63), accent, neon)
		end
	end
end

--[[
	weapon = a CombatConfig.Weapons entry. Returns a Tool with WeaponId set by the caller.
]]
function WeaponArt.build(weapon: any): Tool
	local tool = Instance.new("Tool")
	tool.Name = weapon.DisplayName
	tool.ToolTip = string.format("%s (T%d %s)", weapon.DisplayName, weapon.Tier or 1, weapon.Archetype or weapon.Kind)
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	local accent = Color3.fromRGB(weapon.Color[1], weapon.Color[2], weapon.Color[3])
	local mat = TIER_MATERIAL[weapon.Tier or 1] or Enum.Material.Metal
	local base = accent:Lerp(DARK, 0.55)
	local handle: Part
	if weapon.Kind == "Melee" then
		local length = if weapon.Archetype == "Maul" then 4 elseif weapon.Archetype == "Striker" then 1.1 else 1.4
		handle = part("Handle", Vector3.new(0.32, 0.32, length), base, mat)
		if weapon.Archetype == "Striker" then
			tool.Grip = CFrame.Angles(0, math.pi, 0)
		else
			local hold = if weapon.Archetype == "Maul" then -0.96 else -0.05
			tool.Grip = CFrame.new(0, 0, hold) * CFrame.Angles(math.rad(112), 0, 0)
		end
	else
		handle = part("Handle", Vector3.new(0.6, 0.9, 2.2), base, mat)
		tool.Grip = CFrame.new(0, -0.54, 0.43)
		attach(
			tool,
			handle,
			part("Palm", Vector3.new(0.37, 0.74, 0.43), DARK, Enum.Material.Metal),
			CFrame.new(0, -0.65, 0.45) * CFrame.Angles(-0.15, 0, 0)
		)
	end
	handle.Parent = tool
	if weapon.Archetype == "Rapid" and weapon.Tier == 1 then
		sporeArt(tool, handle)
		return tool
	end
	buildBody(
		tool,
		handle,
		weapon.Archetype or (if weapon.Kind == "Melee" then "Blade" else "Rapid"),
		base,
		accent,
		mat
	)
	return tool
end

return WeaponArt
