--!strict
-- Human scale paths, shadow-line planting beds and observation galleries.
local Flora = require(script.Parent.CampusFlora)
local MapLayout = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config.MapLayout)
local A = require(script.Parent.CampusParts)
local part, rod, group = A.part, A.rod, A.group
local slate, steel, ivory, aqua, gold = A.slate, A.steel, A.ivory, A.aqua, A.gold
local v, cf, rot = Vector3.new, CFrame.new, CFrame.Angles
local rgb = Color3.fromRGB
local neon, metal = Enum.Material.Neon, Enum.Material.Metal
local Grounds = {}

function Grounds.sides(p: Instance, o: CFrame)
	for _, angle in { math.pi / 2, math.pi, -math.pi / 2 } do
		local side = o * rot(0, angle, 0)
		local face = side * cf(0, 0, 18.55)
		part(p, "Skirt", face * cf(0, 1.66, 0), v(36, 3.3, 0.24), steel, metal)
		part(p, "Gallery", face * cf(0, 8, 0), v(28, 6, 0.22), slate)
		part(p, "RibbonGlass", face * cf(0, 8, 0.15), v(26, 4.7, 0.18), rgb(38, 99, 117), Enum.Material.Glass)
		part(p, "Louvre", face * cf(0, 10.8, 0.65), v(29, 0.51, 1.6), steel)
		part(p, "Ribbon", face * cf(0, 10, 0.34), v(25, 0.12, 0.1), aqua, neon)
		part(p, "Clerestory", side * cf(0, 20, 14.18), v(21, 3.6, 0.6), slate, metal)
		for _, s in { -1, 1 } do
			part(p, "Pilaster", face * cf(s * 15, 7, 0), v(1.7, 14, 1.1), steel)
			part(p, "Joint", face * cf(s * 15, 3, 0.32), v(1.9, 1, 1.3), gold)
			part(p, "Mullion", face * cf(s * 5, 8, 0.33), v(0.42, 6, 0.3), slate)
		end
	end
end

local function bed(p: Instance, o: CFrame, length: number, side: number?)
	part(p, "Bed", o * cf(0, 0.84, 0), v(4.6, 1.28, length), steel, metal, true)
	part(p, "Coping", o * cf(0, 1.47, 0), v(4.85, 0.27, length + 0.25), ivory)
	part(p, "Ground", o * cf(0, 1.62, 0), v(4.2, 0.15, length - 0.5), rgb(60, 106, 65), Enum.Material.Grass)
	part(p, "Marker", o * cf(-2.33, 0.84, 0), v(0.13, 0.25, length * 0.43), aqua, neon)
	if side then
		Flora.border(p, o, side)
		if side == 1 then
			for i = -1, 1 do
				local post = o * cf(-2.18, 2.45, i * 4.78)
				part(p, "Post", post, v(0.28, 1.93, 0.33), steel, metal)
				part(p, "Ferrule", post * cf(0, -0.62, 0), v(0.41, 0.37, 0.44), slate)
			end
			for _, y in { 2.16, 3.35 } do
				part(p, "Rail", o * cf(-2.18, y, 0), v(0.29, 0.18, 9.85), slate, metal)
			end
		end
		return
	end
	for i = 1, math.floor(length / 2) do
		Flora.tuft(p, o * cf(math.sin(i) * 0.75, 1.66, -length / 2 + i * 2 - 1), 1.25 + i % 3 * 0.55, i, i % 2 == 0)
	end
end

local function causeway(p: Instance, a: Vector3, b: Vector3)
	local bridge = CFrame.lookAt((a + b) * 0.5, b)
	local l = (a - b).Magnitude
	part(p, "Skybridge", bridge, v(5, 1.2, l), steel, metal, true)
	part(p, "Spine", bridge * cf(0, -0.8, 0), v(3, 0.55, l), slate)
	for _, s in { -1, 1 } do
		part(p, "Edge", bridge * cf(2.4 * s, 0, 0), v(0.32, 0.23, l), aqua, neon)
		part(p, "Rail", bridge * cf(2.4 * s, 2.4, 0), v(0.28, 0.18, l), slate)
		for i = 0, 6 do
			part(p, "Post", bridge * cf(2.4 * s, 1.45, l * (i / 6 - 0.5)), v(0.22, 2, 0.22), ivory)
		end
	end
	for i = 1, 2 do
		local pos = a:Lerp(b, i / 3)
		local base = cf(pos.X, 0, pos.Z)
		part(p, "Pier", base * cf(0, pos.Y / 2, 0), v(2.6, pos.Y, 2.6), slate, metal, true)
		part(p, "Cap", base * cf(0, pos.Y - 2, 0), v(4.5, 2, 4.5), ivory)
		part(p, "Band", base * cf(0, 4, 0), v(2.9, 0.56, 2.9), gold)
		for _, s in { -1, 1 } do
			rod(p, pos - v(0, 6, 0), pos + bridge.LookVector * (s * 6) - v(0, 1, 0), 1.6, steel)
		end
	end
end

local function ranger(p: Instance, o: CFrame, coat: Color3)
	local npc = group(p, "FieldResearcher")
	local skin = rgb(172, 109, 76)
	local hair = rgb(53, 42, 38)
	part(npc, "Coat", o * cf(0, 3.35, 0), v(2, 2.43, 1.03), coat)
	part(npc, "Collar", o * cf(0, 4.35, 0), v(2.1, 0.42, 1.08), slate)
	part(npc, "Placket", o * cf(0, 3.32, 0.56), v(0.31, 2, 0.1), steel)
	part(npc, "Badge", o * cf(-0.58, 3.8, 0.56), v(0.46, 0.22, 0.11), aqua, neon)
	local head = o * cf(0, 5.25, 0)
	A.drum(npc, head, 1.38, 1.45, skin)
	A.drum(npc, head * cf(0, 0.57, 0), 1.56, 0.54, hair)
	for i = 1, 5 do
		part(npc, "Tuft", head * cf((i - 3) * 0.28, 0.6, 0.4) * rot(0.5, 0.2, -0.54), v(0.42, 0.7, 0.62), hair)
	end
	for _, s in { -1, 1 } do
		part(npc, "Lens", head * cf(s * 0.31, 0.06, 0.65), v(0.52, 0.38, 0.16), slate)
		part(npc, "Glint", head * cf(s * 0.31, 0.08, 0.75), v(0.28, 0.08, 0.05), aqua)
		part(npc, "Trouser", o * cf(0.48 * s, 1.45, 0), v(0.87, 2.2, 0.88), slate)
		part(npc, "Boot", o * cf(0.48 * s, 0.47, 0.12), v(0.93, 0.54, 1.2), steel)
		part(npc, "Sleeve", o * cf(1.25 * s, 3.54, 0.12) * rot(-0.17, 0, 0.2 * s), v(0.64, 1.68, 0.78), coat)
		part(npc, "Hand", o * cf(1.11 * s, 2.93, 0.75), v(0.59, 0.53, 0.74), skin)
	end
	part(npc, "Tablet", o * cf(0.18, 3.2, 1) * rot(0.48, 0, 0), v(1.89, 1.25, 0.25), slate)
	part(npc, "Signal", o * cf(0.18, 3.15, 1.14) * rot(0.48, 0, 0), v(1.2, 0.16, 0.09), aqua, neon)
end

function Grounds.plant(parent: Instance)
	local p = group(parent, "Research Gardens")
	for _, s in { -1, 1 } do
		bed(p, cf(s * 13, 0, 42) * rot(0, if s == 1 then 0 else math.pi, 0), 10, s)
		bed(p, cf(s * 13, 0, -10) * rot(0, if s == 1 then 0 else math.pi, 0), 8)
		for _, z in { 37, 47 } do
			local f = cf(s * 12.1, 0, z)
			part(p, "Bollard", f * cf(0, 1.85, 0), v(0.55, 3.2, 0.55), slate)
			part(p, "Beacon", f * cf(0, 3.22, 0), v(0.61, 0.44, 0.61), aqua, neon)
		end
		for i = 0, 2 do
			local f = cf(s * (24 + i * 12), 0, if s < 0 then -81 - i * 2 else -71 + (i % 2) * 4)
			Flora.tree(p, f, 18 + i * 2, rgb(93, 143, 54))
		end
	end
	Flora.tree(p, cf(-21, 0, 45), 17, rgb(104, 145, 54), 13.5)
	Flora.tree(p, cf(24, 0, 47), 21, rgb(69, 135, 75), 15)
	Flora.arbor(p)
	causeway(p, v(-61, 20, -90), v(96, 20, -90))

	ranger(p, cf(14, 0, 14) * rot(0, -0.65, 0), ivory)
	ranger(p, cf(-18, 0, 8) * rot(0, 1.35, 0), rgb(230, 144, 46))
end
-- Clip the generated garden canopy against the lab shells, including slanted branches.
-- This runs once before any gameplay models are created and never on an authored map.
function Grounds.trim(parent: Instance)
	for _, garden in parent:GetChildren() do
		if garden.Name ~= "ShadeTree" and garden.Name ~= "Research Gardens" then
			continue
		end
		for _, node in garden:GetChildren() do
			if not node:IsA("BasePart") or node.CanCollide then
				continue
			end
			if node.Material ~= Enum.Material.Wood and node.Material ~= Enum.Material.Grass then
				continue
			end
			local f, r = node.CFrame, node.Size * 0.5
			local edge = f.XVector:Abs() * r.X + f.YVector:Abs() * r.Y + f.ZVector:Abs() * r.Z
			for i = 1, MapLayout.Lab.Count do
				local center = MapLayout.GetLabPlacement(i)
				local delta = f.Position - v(center[1], center[2], center[3])
				local half = MapLayout.Lab.Size * 0.5
				if
					math.abs(delta.X) < half + edge.X
					and math.abs(delta.Z) < half + edge.Z
					and delta.Y - edge.Y < MapLayout.Lab.WallHeight + 1
					and delta.Y + edge.Y > 0
				then
					node:Destroy()
					break
				end
			end
		end
	end
end
return Grounds
