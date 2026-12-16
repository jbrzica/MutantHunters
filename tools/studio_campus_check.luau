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
check("East gate", v(314, 21, -540), v(481, 45, -540))
check("River crossing", v(0, 5, -168), v(0, 21, -475))
check("Ridge", v(470, 45, -690), v(-490, 69, -690))
check("Summit trail", v(-490, 69, -690), v(-490, 85, -902))
for _, x in { -320, -120, 120, 320 } do
	check("A" .. x, v(x, 85, -913), v(x, 105, -989))
end
for _, x in { -150, 150 } do
	check("B" .. x, v(x, 105, -1063), v(x, 125, -1132))
end
for _, x in { -580, -750 } do
	check("Canyon" .. x, v(x, 55, 42), v(x + 25, 69, 87))
end
assert(#failures == 0, table.concat(failures, ", "))
print("Walkable routes without jumping", count)
return count
