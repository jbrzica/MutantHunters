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

	Studio check needed: the hold angle (Tool.Grip) is copied from the old single-part weapons and has
	NOT been looked at in Studio. The business end points toward TIP (+Z/-Z): flip TIP if weapons are
	held backwards.
]]

local WeaponArt = {}

local TIP = 1 -- +1 = decorations toward +Z of the handle (flip to -1 if held backwards in Studio)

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

local function z(v: number): number
	return v * TIP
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
	piece("Tail", cf(0, 0.15, 1.05) * rot(0.15, 0, 0), v(0.57, 0.53, 0.73), white)
	piece("Heel", cf(0, 0.12, 1.4) * rot(0.15, 0, 0), v(0.62, 0.67, 0.24), DARK)
	piece("Crest", cf(0, 0.58, 0.4), v(0.38, 0.16, 0.51), white)
	for _, s in { -1, 1 } do
		piece("Flank", cf(0.333 * s, 0.14, 0.08) * rot(-0.18, 0, 0), v(0.12, 0.38, 1.34), white)
		piece("Ribbon", cf(0.405 * s, 0.13, 0.06) * rot(-0.18, 0, 0), v(0.047, 0.14, 1.13), aqua, neon)
		piece("Badge", cf(0.416 * s, 0.13, 0.26), v(0.075, 0.35, 0.35), DARK, metal, Enum.PartType.Cylinder)
		piece("Seal", cf(0.46 * s, 0.13, 0.26), v(0.05, 0.21, 0.21), gold, neon, Enum.PartType.Cylinder)
		piece("Petal", cf(0.31 * s, 0.4, -1.28) * rot(0.26, 0, s * 0.32), v(0.14, 0.37, 1.05), teal)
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
	disc(-2.11, 0.69, 0.22, DARK, metal)
	disc(-2.23, 0.43, 0.075, teal, metal)
	disc(-2.27, 0.26, 0.055, aqua, neon)
end

type Builder = (tool: Tool, handle: BasePart, base: Color3, accent: Color3, mat: Enum.Material) -> ()

local BUILDERS: { [string]: Builder } = {
	Blade = function(tool, handle, base, accent, mat)
		attach(tool, handle, part("Guard", Vector3.new(1.3, 0.25, 0.3), base, mat), CFrame.new(0, 0, z(-0.5)))
		attach(
			tool,
			handle,
			part("Edge", Vector3.new(0.12, 0.55, 2.6), DARK, Enum.Material.Metal),
			CFrame.new(0, 0.05, z(0.9))
		)
		attach(
			tool,
			handle,
			part("Fuller", Vector3.new(0.14, 0.16, 2.3), accent, Enum.Material.Neon),
			CFrame.new(0, 0.05, z(0.85))
		)
		attach(
			tool,
			handle,
			part("Pommel", Vector3.new(0.4, 0.4, 0.4), accent, Enum.Material.Neon, Enum.PartType.Ball),
			CFrame.new(0, 0, z(-1.95))
		)
	end,
	Striker = function(tool, handle, base, accent, mat)
		attach(tool, handle, part("Knuckle", Vector3.new(0.9, 0.5, 0.4), base, mat), CFrame.new(0, 0, z(-0.3)))
		for _, side in { -1, 1 } do
			attach(
				tool,
				handle,
				part("Claw", Vector3.new(0.1, 0.25, 1.4), DARK, Enum.Material.Metal),
				CFrame.new(side * 0.28, 0.05, z(0.5)) * CFrame.Angles(0, math.rad(side * -8), 0)
			)
			attach(
				tool,
				handle,
				part("ClawGlow", Vector3.new(0.12, 0.08, 1.2), accent, Enum.Material.Neon),
				CFrame.new(side * 0.28, 0.2, z(0.45)) * CFrame.Angles(0, math.rad(side * -8), 0)
			)
		end
	end,
	Maul = function(tool, handle, base, accent, mat)
		attach(tool, handle, part("Head", Vector3.new(1.5, 1.1, 1.0), base, mat), CFrame.new(0, 0, z(1.9)))
		attach(
			tool,
			handle,
			part("Band", Vector3.new(1.55, 0.25, 1.05), accent, Enum.Material.Neon),
			CFrame.new(0, 0, z(1.9))
		)
		for _, side in { -1, 1 } do
			attach(
				tool,
				handle,
				part("Spike", Vector3.new(0.3, 0.3, 0.6), DARK, Enum.Material.Metal),
				CFrame.new(side * 0.95, 0, z(1.9)) * CFrame.Angles(0, math.rad(90), 0)
			)
		end
	end,
	Rapid = function(tool, handle, base, accent, mat)
		attach(
			tool,
			handle,
			part("Barrel", Vector3.new(0.25, 0.25, 1.1), DARK, Enum.Material.Metal),
			CFrame.new(0, 0.2, z(-1.6))
		)
		attach(
			tool,
			handle,
			part("Drum", Vector3.new(0.4, 0.7, 0.7), base, mat, Enum.PartType.Cylinder),
			CFrame.new(0, -0.45, z(-0.2))
		)
		attach(
			tool,
			handle,
			part("Sight", Vector3.new(0.12, 0.12, 0.8), accent, Enum.Material.Neon),
			CFrame.new(0, 0.5, z(-0.4))
		)
	end,
	Bolter = function(tool, handle, base, accent, mat)
		attach(tool, handle, part("Limbs", Vector3.new(2.6, 0.18, 0.3), base, mat), CFrame.new(0, 0.25, z(-1.1)))
		attach(
			tool,
			handle,
			part("String", Vector3.new(2.4, 0.04, 0.04), accent, Enum.Material.Neon),
			CFrame.new(0, 0.25, z(-0.8))
		)
		attach(
			tool,
			handle,
			part("Bolt", Vector3.new(0.08, 0.08, 1.8), accent, Enum.Material.Neon),
			CFrame.new(0, 0.38, z(-0.9))
		)
	end,
	Launcher = function(tool, handle, base, accent, mat)
		attach(
			tool,
			handle,
			part("Tube", Vector3.new(2.8, 0.9, 0.9), base, mat, Enum.PartType.Cylinder),
			CFrame.new(0, 0.35, z(-0.4)) * CFrame.Angles(0, math.rad(90), 0)
		)
		attach(
			tool,
			handle,
			part("Pod", Vector3.new(0.6, 0.6, 0.6), accent, Enum.Material.Neon, Enum.PartType.Ball),
			CFrame.new(0, 0.35, z(0.9))
		)
		attach(
			tool,
			handle,
			part("Muzzle", Vector3.new(1.05, 1.05, 0.2), DARK, Enum.Material.Metal),
			CFrame.new(0, 0.35, z(-1.8))
		)
	end,
}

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
		tool.Grip = CFrame.new(0, 0, -length * 0.35) * CFrame.Angles(math.rad(-90), 0, 0)
	else
		handle = part("Handle", Vector3.new(0.6, 0.9, 2.2), base, mat)
		tool.Grip = CFrame.new(0, -0.2, 0.4)
	end
	handle.Parent = tool
	if weapon.Archetype == "Rapid" and weapon.Tier == 1 then
		sporeArt(tool, handle)
		return tool
	end
	local builder = BUILDERS[weapon.Archetype] or BUILDERS.Blade
	builder(tool, handle, base, accent, mat)
	return tool
end

return WeaponArt
