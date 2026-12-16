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
	local builder = BUILDERS[weapon.Archetype] or BUILDERS.Blade
	builder(tool, handle, base, accent, mat)
	return tool
end

return WeaponArt
