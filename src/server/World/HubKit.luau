--!strict
-- Architectural kit for the generated campus. Decorative parts never intercept prompts or rays.
local Build = require(script.Parent.Build)
local Kit = {}
local v, cf, rot = Vector3.new, CFrame.new, CFrame.Angles
local rgb = Color3.fromRGB
local slate, steel, ivory = rgb(33, 48, 67), rgb(83, 103, 127), rgb(209, 222, 228)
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
local function reactor(p: Instance)
	local o = cf(0, 0, -32)
	drum(p, o * cf(0, 2, 0), 27, 3.6, slate, metal, true)
	drum(p, o * cf(0, 3.8, 0), 26, 0.45, gold, neon)
	drum(p, o * cf(0, 25, 0), 18, 42, aqua, Enum.Material.Glass, true).Transparency = 0.78
	for _, y in { 5, 44 } do
		drum(p, o * cf(0, y, 0), 24, 2.1, steel, metal)
		drum(p, o * cf(0, y + 1.15, 0), 22, 0.35, aqua, neon)
	end
	drum(p, o * cf(0, 47, 0), 15, 4, slate, metal)
	drum(p, o * cf(0, 50, 0), 9, 2, ivory)
	for i = 0, 5 do
		local f = o * rot(0, (i + 0.5) * math.pi / 3, 0)
		local a, b, c, d = f * v(0, 1, 15), f * v(0, 11, 11), f * v(0, 36, 11), f * v(0, 44, 8)
		rod(p, a, b, 3.1, steel, metal)
		rod(p, b, c, 2.6, slate, metal)
		rod(p, c, d, 3, steel, metal)
		part(p, "Fin", f * cf(0, 23, 12.35), v(1, 21, 0.2), ivory)
		part(p, "Collar", f * cf(0, 35, 11), v(3, 1, 3), gold)
	end
	local function dna(i: number, side: number): Vector3
		return o * v(5 * side * math.cos(i * 0.32), 7 + i * 0.88, 5 * side * math.sin(i * 0.32))
	end
	for i = 0, 39 do
		for _, side in { -1, 1 } do
			rod(p, dna(i, side), dna(i + 1, side), 0.65, aqua, neon)
		end
		if i % 2 == 0 then
			rod(p, dna(i, 1), dna(i, -1), 0.29, ivory, neon)
		end
	end
	Build.sign("Institute", o * v(0, 13, 13), v(0, 0, 1), Vector2.new(21, 4), "MUTANT  HUNTERS", p, aqua)
end
local function portal(p: Instance)
	local o = cf(39, 0, -66) * rot(0, -0.55, 0)
	for i = -3, 3 do
		local f = o * cf(0, 9, 0) * rot(0, 0, i * math.pi / 4)
		part(p, "Arch", f * cf(0, 10, 0), v(9, 3, 6), slate, metal, true)
		part(p, "Trim", f * cf(0, 10, 3.1), v(8.4, 0.6, 0.3), gold)
		part(p, "Field", f * cf(0, 8.35, 1), v(7.1, 0.42, 3), blue, neon)
	end
	local pad = drum(p, o * cf(0, 0.35, 0), 17, 0.25, blue, neon)
	local prompt = Build.prompt(pad, "Open Arena", "Mutant Arena", 0, 11)
	prompt.Name = "MH_ArenaPortal"
	Build.sign("Arena", o * v(0, 21, 3.3), o.ZVector, Vector2.new(18, 4), "ARENA", p)
end
local function garden(p: Instance, o: CFrame)
	drum(p, o * cf(0, 1, 0), 14, 1.6, steel, metal, true)
	drum(p, o * cf(0, 1.8, 0), 14.2, 0.25, ivory)
	drum(p, o * cf(0, 2, 0), 13, 0.3, rgb(65, 118, 69))
	for i = 1, 9 do
		local f = o * rot(0, i * 2.4, 0) * cf(0, 2.8, 2 + i % 4)
		part(
			p,
			"Fern",
			f * rot(0.72, 0, 0.4),
			v(2, 3 + i % 3, 0.65),
			if i % 2 == 0 then rgb(105, 173, 62) else rgb(40, 128, 95)
		)
		if i % 3 == 0 then
			part(p, "Bloom", f * cf(0, 1.7, 1), v(1, 0.8, 1), gold)
		end
	end
end
function Kit.plaza(p: Instance)
	for x = -7, 7 do
		for z = -7, 7 do
			local shade = if (x + z) % 2 == 0 then rgb(157, 163, 173) else rgb(166, 170, 178)
			part(
				p,
				"Paver",
				cf(20 * x, 0.22, 20 * z),
				v(19.86, 0.05, 19.86),
				if x == 0 or z == 0 then ivory else shade,
				Enum.Material.Concrete
			)
		end
	end
	for i = 0, 3 do
		local f = rot(0, i * math.pi / 2, 0)
		for _, s in { -1, 1 } do
			part(p, "Lane", f * cf(10 * s, 0.26, 76), v(0.55, 0.05, 134), steel)
			for _, d in { 40, 88 } do
				part(p, "LabRoute", f * cf(s * d, 0.26, 100), v(10, 0.05, 13), ivory)
				part(p, "Threshold", f * cf(s * d, 0.3, 104), v(8, 0.08, 0.6), aqua, neon)
			end
			garden(p, f * cf(77 * s, 0, 53))
			garden(p, f * cf(23 * s, 0, 78))
		end
	end
	reactor(p)
	portal(p)
end
function Kit.lab(p: Instance, o: CFrame, s: number, h: number)
	local r = s / 2
	part(p, "Roof", o * cf(0, h + 0.5, 0), v(s + 2, 1, s + 2), steel, metal, true)
	part(p, "Crown", o * cf(0, h + 1.4, -2), v(s - 3, 1, s - 5), ivory)
	part(p, "Canopy", o * cf(0, h - 0.6, r + 1), v(s + 1, 1, 5), slate, metal)
	part(p, "Guide", o * cf(0, h - 1.2, r + 3.45), v(s - 2, 0.25, 0.25), aqua, neon)
	for _, side in { -1, 1 } do
		local x = side * (r - 1)
		part(p, "Frame", o * cf(x, h / 2, r) * rot(0, 0.785, 0), v(3, h, 3), steel, metal)
		part(p, "Band", o * cf(x, 3, r), v(4.3, 0.65, 4.3), gold)
		part(p, "Jamb", o * cf(side * 5.6, 6, r + 0.6), v(1, 12, 1), slate)
		part(p, "Access", o * cf(side * 5.6, 8, r + 1.15), v(0.25, 6, 0.1), aqua, neon)
		part(p, "Sill", o * cf(side * 11, 3.8, r + 0.6), v(10, 0.5, 1.3), steel)
		part(p, "InteriorLight", o * cf(side * 9, h - 0.1, 0), v(1, 0.2, 25), ivory, neon)
		part(p, "FloorTrack", o * cf(side * 6, 0.29, 10), v(0.25, 0.05, 16), steel)
	end
	local lamp = part(p, "Luminaire", o * cf(0, h - 0.2, 0), v(5, 0.35, 5), aqua, neon)
	local light = Instance.new("PointLight")
	light.Brightness = 1.35
	light.Range = 27
	light.Color = rgb(204, 240, 255)
	light.Parent = lamp
end
function Kit.bench(p: Instance, o: CFrame)
	part(p, "Worktop", o * cf(0, 1.55, 0), v(4.3, 0.3, 6.3), ivory)
	part(p, "Readout", o * cf(1.7, 2.7, 0) * rot(0, 0, -0.18), v(0.3, 2, 4), slate)
	part(p, "Sequence", o * cf(1.5, 2.7, 0) * rot(0, 0, -0.18), v(0.1, 0.45, 3), aqua, neon)
end
function Kit.kiosk(p: Instance, pos: Vector3, title: string, color: Color3)
	local o = cf(pos)
	part(p, "Base", o * cf(0, 0.45, -2), v(16, 0.4, 10), steel)
	part(p, "Back", o * cf(0, 5, -5), v(14, 9, 1), slate, metal, true)
	part(p, "Worktop", o * cf(0, 4, 0), v(15, 0.4, 4.5), ivory)
	part(p, "Fascia", o * cf(0, 2, 2.1), v(13, 2.6, 0.25), slate)
	part(p, "Status", o * cf(0, 2.8, 2.3), v(11, 0.25, 0.2), color, neon)
	for _, s in { -1, 1 } do
		part(p, "Post", o * cf(s * 6.6, 5, -3), v(1.3, 10, 2), steel, metal, true)
		part(p, "Beacon", o * cf(s * 6.6, 7, -1.95), v(0.45, 4, 0.2), color, neon)
		part(p, "Wing", o * cf(s * 7, 10, -1) * rot(0, 0, -s * 0.55), v(4, 1.6, 10), steel)
	end
	part(p, "Roof", o * cf(0, 10.6, -1), v(13, 1.7, 10), ivory)
	part(p, "Awning", o * cf(0, 9.7, 4), v(14, 0.45, 0.4), color, neon)
	Build.sign("Sign", o * v(0, 12, 4.1), v(0, 0, 1), Vector2.new(16, 3), title, p)
	-- A small service robot behind the counter.
	part(p, "Body", o * cf(0, 4, -3), v(2.6, 3, 1.6), ivory)
	part(p, "Head", o * cf(0, 6.6, -3), v(3.2, 2.3, 2), steel)
	part(p, "Visor", o * cf(0, 6.6, -1.95), v(2.8, 1.5, 0.2), slate)
	for _, s in { -1, 1 } do
		part(p, "Optic", o * cf(s * 0.6, 6.6, -1.8), v(0.36, 0.7, 0.15), aqua, neon)
		part(p, "Arm", o * cf(s * 1.65, 4.8, -2) * rot(-0.8, 0, 0), v(0.8, 0.9, 2), color)
	end
end
return Kit
