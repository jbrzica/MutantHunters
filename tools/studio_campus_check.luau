--!strict
-- Paste in Studio's Server command bar during a solo Play test of the generated map.
-- This read-only check measures geometric reachability, not the player's unlock state.
local Pathfinding = game:GetService("PathfindingService")
local world = workspace:FindFirstChild("World")
assert(world and world:GetAttribute("MH_Generated"), "Expected the generated campus in Play mode")
local runtime = workspace:WaitForChild("Runtime")
local labs = runtime:WaitForChild("PlayerBases")
local layout = require(game:GetService("ReplicatedStorage").Shared.Config.MapLayout)
local v = Vector3.new
local origin = v(layout.Hub.SpawnPosition[1] - 1.5, layout.Hub.SpawnPosition[2] + 3.2, layout.Hub.SpawnPosition[3])
local failures = {}
local count = 0
local function check(label: string, a: Vector3, b: Vector3)
	local path = Pathfinding:CreatePath({ AgentRadius = 2, AgentHeight = 5, AgentCanJump = false })
	local ok, err = pcall(function()
		path:ComputeAsync(a, b)
	end)
	count += 1
	if not ok or path.Status ~= Enum.PathStatus.Success then
		table.insert(failures, label .. " " .. tostring(err or path.Status))
	end
	path:Destroy()
end
for i = 1, layout.MaxPlayers do
	local lab = labs:FindFirstChild("Lab_" .. i)
	assert(lab and lab:FindFirstChild("Roof"), "Incomplete lab " .. i)
	local door = lab:FindFirstChild("Door")
	assert(door and door:IsA("BasePart"), "Missing lab door " .. i)
	check("Lab " .. i, origin, door.CFrame * v(0, -3, 4))
end
local shops = world:WaitForChild("SafeHub"):WaitForChild("Shops")
assert(#shops:GetChildren() == 5, "Expected five functional stations")
for _, model in shops:GetChildren() do
	local counter = model:FindFirstChild("Counter")
	assert(counter and counter:IsA("BasePart"), model.Name)
	check(model.Name, origin, counter.CFrame * v(0, 1, 6))
end
for k, goal in
	{ Trail = v(-163, 4, 235), West = v(-161, 4, 0), East = v(161, 4, 0), North = v(0, 4, -164), Arena = v(40, 5, -42) }
do
	check(k, origin, goal)
end
for _, x in { -32, 32 } do
	check("Quay " .. x, origin, v(x, 5, 264))
end
check("Pier", origin, v(0, 5, 351))
check("Watermill", v(0, 5, -406), v(129, 5, -413))
check("Mill footbridge", v(154, 6, -357), v(154, 6, -410))
check("Foundry rail", v(-480, 45, -540), v(-466, 45, -690))
check("West gate", v(-314, 21, -540), v(-481, 45, -540))
check("River crossing", v(0, 5, -168), v(0, 21, -475))
check("Ridge", v(-470, 45, -690), v(490, 69, -690))
check("Forest to foundry", v(0, 21, -468), v(-337, 21, -540))
check("Crystal landing", v(490, 69, -690), v(562, 69, -560))
check("Summit switchback", v(490, 85, -891), v(143, 125, -1135))
check("Smelter approach", v(-553, 45, -434), v(-715, 83, -414))
check("Smelter descent", v(-715, 83, -414), v(-731, 45, -609))
check("Amethyst gantry", v(549, 69, -560), v(611, 69, -560))
check("Ridge lookout", v(-346, 85, -878), v(-366, 206, -1208))
check("Lookout descent", v(-366, 206, -1208), v(-346, 85, -878))
check("Smelter loading track", v(-468, 45, -540), v(-553, 45, -434))
check("Eastern works", v(611, 69, -560), v(777, 69, -480))
check("Observatory lower", v(300, 125, -1127), v(103, 189, -1176))
check("Observatory middle", v(103, 189, -1176), v(328, 264, -1227))
check("Observatory upper", v(328, 264, -1227), v(84, 338, -1228))
check("Observatory complete", v(300, 125, -1127), v(84, 338, -1228))
check("Observatory descent", v(84, 338, -1228), v(300, 125, -1127))
-- Check each portal and connector independently, including the uphill direction.
check("Forest gallery", v(-329, 21, -540), v(-485, 45, -540))
check("Forest return", v(-485, 45, -540), v(-329, 21, -540))
check("Iron portal", v(-414, 45, -690), v(-329, 48, -690))
check("Amethyst arch", v(300, 65, -690), v(453, 69, -690))
check("Glacial throat", v(490, 69, -706), v(490, 85, -849))
check("Glacial descent", v(490, 85, -849), v(490, 69, -706))
check("Ridge return", v(490, 69, -690), v(-470, 45, -690))
-- Test the seam separately so that a path around the bridge cannot mask a blocked deck.
check("Viaduct midpoint", v(-54, 56, -690), v(54, 59, -690))
check("Summit trail", v(490, 69, -690), v(490, 85, -902))
for _, x in { -320, -120, 120, 320 } do
	check("A" .. x, v(x, 85, -913), v(x, 105, -989))
end
for _, x in { -150, 150 } do
	check("B" .. x, v(x, 105, -1063), v(x, 125, -1132))
end
for _, x in { 580, 750 } do
	check("Canyon" .. x, v(x, 55, 42), v(x - 25, 69, 87))
end
-- The summit entrance is wider than its upper terraces. A successful route
-- through the centre cannot detect a missing floor beside those terraces.
local summit = require(game.ReplicatedStorage.Shared.Config.WorldConfig).Tiers[4]
local lower = summit.Regions.A[1]
local upper = summit.Regions.B[1]
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = { workspace.Terrain, world.Biomes }
params.RespectCanCollide = true
local supports = 0
for _, x in { upper.Max[1] + 4, (upper.Max[1] + lower.Max[1]) / 2, lower.Max[1] - 4 } do
	for _, z in { lower.Min[3] - 4, upper.Min[3] + 8, upper.Min[3] - 8, summit.Bounds.Min[3] + 4 } do
		local surface = workspace:Raycast(v(x, 350, z), v(0, -300, 0), params)
		assert(surface and surface.Position.Y >= summit.Surface.A, "Open summit edge at " .. x .. ", " .. z)
		supports += 1
	end
end
print("Summit edge supported", supports)
-- A new outcrop can hide a capsule without blocking any of the route tests.
-- Cast only against terrain so a bridge overhead cannot hide the actual floor.
local surfaceOnly = RaycastParams.new()
surfaceOnly.FilterType = Enum.RaycastFilterType.Include
surfaceOnly.FilterDescendantsInstances = { workspace.Terrain }
local ridges = world.Biomes:FindFirstChild("Mountain crossings")
if ridges then
	local shelves = ridges:FindFirstChild("Hanging snowfields")
	assert(shelves and (shelves:GetAttribute("AttachedLedges") or 0) > 25, "Missing cliff detail during startup")
	for _, name in { "Ore gallery", "Mineral portals", "Glacier pass", "Cable mine", "Conveyor" } do
		local crossing = ridges:FindFirstChild(name)
		assert(crossing and #crossing:GetChildren() > 0, "Missing scenery " .. name)
	end
end
local examined = 0
for _, marker in world.Biomes:GetDescendants() do
	if not marker:IsA("BasePart") then
		continue
	end
	if
		marker.Name:match("Spawn")
		or marker.Name:match("^HiddenCapsule")
		or marker:GetAttribute("EnemyId")
		or marker:GetAttribute("ObjectId")
		or marker:GetAttribute("NpcId")
	then
		examined += 1
		local a = marker.Position
		local surface = workspace:Raycast(a + v(0, 125, 0), v(0, -242, 0), surfaceOnly)
		if not surface or surface.Material == Enum.Material.Water or surface.Position.Y > a.Y + 3 then
			table.insert(failures, marker.Name .. " has no clear ground at " .. tostring(a))
		end
	end
end
assert(examined > 0, "Expected generated gameplay markers")
print("Terrain checks", examined)
assert(#failures == 0, table.concat(failures, ", "))
print("Walkable routes without jumping", count)
return count
