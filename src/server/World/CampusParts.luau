--!strict
-- Architectural kit for the generated campus. Decorative parts never intercept prompts or rays.
local Build = require(script.Parent.Build)

local v, cf, rot = Vector3.new, CFrame.new, CFrame.Angles
local rgb = Color3.fromRGB
local slate, steel, ivory = rgb(35, 44, 60), rgb(84, 98, 117), rgb(204, 207, 204)
local aqua, gold, blue = rgb(47, 250, 222), rgb(255, 176, 49), rgb(57, 152, 255)
local neon, metal = Enum.Material.Neon, Enum.Material.Metal
local function part(
	p: Instance,
	n: string,
	c: CFrame,
	s: Vector3,
	col: Color3,
	m: Enum.Material?,
	solid: boolean?
): Part
	local b = Build.part({
		Parent = p,
		Name = n,
		CFrame = c,
		Size = s,
		Color = col,
		Material = m,
		CanCollide = solid == true,
		CanTouch = false,
		CanQuery = solid == true,
	})
	b.CastShadow = m ~= neon
	return b
end
local function drum(p: Instance, c: CFrame, d: number, h: number, col: Color3, m: Enum.Material?, solid: boolean?): Part
	local b = part(p, "Ring", c * rot(0, 0, math.pi / 2), v(h, d, d), col, m, solid)
	b.Shape = Enum.PartType.Cylinder
	return b
end
local function rod(p: Instance, a: Vector3, b: Vector3, w: number, col: Color3, m: Enum.Material?)
	part(p, "Strut", CFrame.lookAt((a + b) / 2, b), v(w, w, (b - a).Magnitude + 0.12), col, m)
end

-- Angled end caps, folded leaves and distant ridges use the same lightweight wedge primitive.
local function wedge(p: Instance, c: CFrame, size: Vector3, color: Color3, material: Enum.Material?): Part
	local b = part(p, "Facet", c, size, color, material)
	b.Shape = Enum.PartType.Wedge
	return b
end
local function group(p: Instance, name: string): Model
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = p
	return model
end
-- radius measured to the centre of each tangent segment
local function rim(
	p: Instance,
	o: CFrame,
	r: number,
	h: number,
	depth: number,
	count: number,
	color: Color3,
	m: Enum.Material?
)
	for i = 1, count do
		local f = o * rot(0, i * 2 * math.pi / count, 0) * cf(0, 0, r)
		part(p, "Rim", f, v(2 * (r + depth / 2) * math.tan(math.pi / count) + 0.03, h, depth), color, m)
	end
end
local function badge(p: Instance, o: CFrame, size: Vector2, text: string, color: Color3?, bg: Color3?): TextLabel
	return Build.sign("Plaque", o.Position, o.ZVector, size, text, p, color, bg or slate)
end
return {
	part = part,
	drum = drum,
	rod = rod,
	wedge = wedge,
	group = group,
	rim = rim,
	badge = badge,
	slate = slate,
	steel = steel,
	ivory = ivory,
	aqua = aqua,
	gold = gold,
	blue = blue,
	metal = metal,
}
