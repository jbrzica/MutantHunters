--!strict
-- Fresh solo Play, Server context, before moving the character or starting an event.
-- Check after gravity has settled. A Humanoid can survive after the destruction plane removes every part.
assert(game:GetService("RunService"):IsStudio() and game.PlaceId == 0, "Local Studio test only")
local tags = game:GetService("CollectionService")
local world = workspace:WaitForChild("World", 20)
assert(world and world:GetAttribute("MH_Generated"), "Expected generated world")
local function count(name: string)
	return #tags:GetTagged(name)
end
local expected = count("MH_EnemySpawn") + count("MH_Guardian") + count("MH_BossArena")
assert(expected > 0, "Markers unavailable")
local deadline = os.clock() + 15
while count("Enemy") < expected and os.clock() < deadline do
	task.wait(0.2)
end
task.wait(4)
local lost = {}
local n, forest, deep = 0, 0, 0
local lowest = math.huge
for _, marker in tags:GetTagged("MH_EnemySpawn") do
	if marker:IsA("BasePart") then
		lowest = math.min(lowest, marker.Position.Y)
	end
end
assert(workspace.FallenPartsDestroyHeight < lowest - 16, "The kill plane intersects a playable cave")
for _, model in tags:GetTagged("Enemy") do
	n += 1
	local root = model:FindFirstChild("HumanoidRootPart")
	local id = tostring(model:GetAttribute("EnemyId"))
	if not root or not root:IsA("BasePart") then
		table.insert(lost, id .. " lost its root")
		continue
	end
	local y = root.Position.Y
	if
		id == "ToxicSlime"
		or id == "MutantRat"
		or id == "SporeCreature"
		or id == "MutatedWolf"
		or id == "RadioactiveStalker"
		or id == "SporeBeast"
	then
		forest += 1
		if y < 0 or y > 15 then
			table.insert(lost, id .. " off the surface")
		end
	end
	if id == "ExiledWarden" then
		deep += 1
		if math.abs(y - lowest) > 15 then
			table.insert(lost, id .. " off the cave floor")
		end
	end
end
assert(#lost == 0, table.concat(lost, ", "))
assert(n >= expected and forest > 0 and deep > 0, "Incomplete population")
return { expected = expected, models = n, surface = forest, deepBoss = deep, lost = #lost, limit = workspace.FallenPartsDestroyHeight }
