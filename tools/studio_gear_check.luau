--!strict
-- In a fresh solo Play session, run in the Client context with an idle hunter at spawn.
-- These local display tools have no WeaponId. They never enter a player profile.
local run = game:GetService("RunService")
local players = game:GetService("Players")
assert(run:IsStudio() and run:IsClient() and game.PlaceId == 0, "Local Studio Play only")
local player = players.LocalPlayer
assert(
	#players:GetPlayers() == 1 and player:GetAttribute("DevTools") and player:GetAttribute("Zone") == "Hub",
	"Use a solo mock session in the Hub"
)
local shared = game:GetService("ReplicatedStorage").Shared
local art = require(shared.Art.WeaponArt)
local config = require(shared.Config.CombatConfig)
local character = assert(player.Character)
local human = assert(character:FindFirstChildOfClass("Humanoid"))
local root = assert(human.RootPart)
local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
assert(hand and hand:IsA("BasePart") and human.MoveDirection.Magnitude == 0, "Stand still")
local pack = assert(player:FindFirstChildOfClass("Backpack"))
local original = character:FindFirstChildOfClass("Tool")
local tested, parts = 0, 0
local families: { [string]: number } = {}
local problems: { string } = {}

local function inspect(tool: Tool, family: string, melee: boolean)
	local handle = tool:FindFirstChild("Handle")
	assert(handle and handle:IsA("BasePart") and not tool.CanBeDropped, "Bad handle")
	for _, obj in tool:GetChildren() do
		if obj:IsA("BasePart") then
			assert(
				obj.Massless and not obj.Anchored and not obj.CanCollide and not obj.CanTouch and not obj.CanQuery,
				obj.Name .. " physics"
			)
			if obj ~= handle then
				local w = obj:FindFirstChildOfClass("WeldConstraint")
				assert(w and w.Part0 == handle and w.Part1 == obj, obj.Name .. " detached")
			end
			parts += 1
		end
	end
	tool.Parent = pack
	human:EquipTool(tool)
	task.wait(0.35)
	assert(tool.Parent == character, "Not equipped")
	assert(((handle.CFrame * tool.Grip).Position - hand.Position).Magnitude < 1.1, "Too far from hand")
	local axis = root.CFrame:VectorToObjectSpace(if melee then handle.CFrame.ZVector else handle.CFrame.LookVector)
	if family == "Blade" or family == "Maul" then
		assert(axis.Y > 0.62 and axis.Z < 0.1, "Head is not raised")
		local cap = tool:FindFirstChild("Pommel")
		assert(cap and cap:IsA("BasePart"), "Missing end cap")
		local z = handle.CFrame:PointToObjectSpace(cap.Position).Z
		assert(z < 0 and math.abs(z) <= 0.5 * (handle.Size.Z + cap.Size.Z), "Floating end cap")
	else
		assert(axis.Z < -0.62, "Tool faces away from the target")
	end
	families[family] = (families[family] or 0) + 1
end

for _, id in config.WeaponOrder do
	local info = config.Weapons[id]
	local tool = art.build(info)
	local ok, reason = pcall(inspect, tool, info.Archetype, info.Kind == "Melee")
	tool:Destroy()
	tested += 1
	if not ok then
		table.insert(problems, id .. " " .. tostring(reason))
	end
end
if original and original.Parent == pack then
	human:EquipTool(original)
end
assert(tested > 0 and #problems == 0, table.concat(problems, " | "))
return { rig = human.RigType.Name, tested = tested, parts = parts, families = families }
