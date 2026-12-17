--!strict
-- Studio integration test, run in the Edit command bar on a fresh local Rojo build.
-- This file lives outside the place. It installs two temporary probes, launches two
-- simulated clients via StudioTestService and removes the probes after EndTest.
-- On a restricted command bar, run this from a Studio plugin with PluginSecurity.
-- Synthetic damage calls exercise server attribution and scaling, not aim or input.
local srv = game:GetService("ServerScriptService")
local starter = game:GetService("StarterPlayer").StarterPlayerScripts
assert(game.PlaceId == 0 and game:GetService("RunService"):IsStudio() and not game:GetService("RunService"):IsRunning())
assert(not srv:FindFirstChild("CampusProbe") and not starter:FindFirstChild("CampusProbe"))
local s = Instance.new("Script")
local c = Instance.new("LocalScript")
s.Name = "CampusProbe"
c.Name = "CampusProbe"
s.Source = [==[--!strict
-- Scripted local server check with two real simulated clients, no external data.
local test = game:GetService("StudioTestService")
if not game:GetService("RunService"):IsStudio() or game.PlaceId ~= 0 or test:GetTestArgs() ~= "CampusQA" then
	return
end
local Players = game:GetService("Players")
local flags = {}
local ready = {}
local done = false
local function finish(message)
	if done then
		return
	end
	done = true
	test:EndTest(game:GetService("HttpService"):JSONEncode({ checks = flags, result = message }))
end
task.delay(70, function()
	finish("timeout")
end)
local function await(name, condition, timeout)
	local deadline = os.clock() + (timeout or 6)
	repeat
		if condition() then
			table.insert(flags, name)
			return
		end
		task.wait(0.15)
	until os.clock() >= deadline
	error("failed: " .. name)
end
local function run()
	local probe = Instance.new("RemoteEvent")
	probe.Name = "CampusProbe"
	probe.OnServerEvent:Connect(function(player, msg)
		if msg == "ready" then
			ready[player] = true
		end
	end)
	probe.Parent = game:GetService("ReplicatedStorage")
	local services = game:GetService("ServerScriptService"):WaitForChild("Server"):WaitForChild("Services")
	local profiles = require(services.PlayerDataService)
	local bases = require(services.BaseService)
	await("both clients have HUD, character, profile and lab", function()
		local ps = Players:GetPlayers()
		if #ps ~= 2 then
			return false
		end
		for _, p in ps do
			if
				not (
					p.Character
					and p.Character.PrimaryPart
					and ready[p]
					and profiles:GetData(p)
					and bases:GetLabRefs(p)
				)
			then
				return false
			end
		end
		return true
	end, 40)
	assert(profiles:IsUsingMockStore(), "No live data")
	local ps = Players:GetPlayers()
	local a, b = ps[1], ps[2]
	local home, other = bases:GetLabRefs(a), bases:GetLabRefs(b)
	local function position(p)
		return p.Character:GetPivot().Position
	end
	await("separate spawn positions", function()
		return (position(a) - position(b)).Magnitude > 2
	end)
	assert(home.Index ~= other.Index and bases:GetOwner(home.Index) == a and bases:GetOwner(other.Index) == b)
	assert(profiles:GetData(a) ~= profiles:GetData(b))
	table.insert(flags, "unique lab owners and profiles")
	local center = home.Spawn.CFrame + Vector3.new(0, 4, 0)
	local function visit()
		b.Character:PivotTo(center)
	end
	local function outside()
		return (position(b) - center.Position).Magnitude > 14
	end
	assert(home.Door:GetAttribute("Open") == false)
	visit()
	task.wait(1.2)
	await("closed lab rejects visitor", outside)
	probe:FireClient(a, "toggle")
	await("owner opens only own door", function()
		return home.Door:GetAttribute("Open") and not other.Door:GetAttribute("Open")
	end)
	visit()
	task.wait(1.8)
	assert(not outside(), "visitor ejected while open")
	table.insert(flags, "open lab admits visitor")
	probe:FireClient(a, "toggle")
	await("closing door ejects visitor", function()
		return not home.Door:GetAttribute("Open") and outside()
	end)
	-- Exercise the existing combat service with deterministic server-side test damage.
	local combat = require(services.CombatService)
	local zone = require(services.ZoneService)
	local progress = require(services.ProgressionService)
	local config = require(game.ReplicatedStorage.Shared.Config.CombatConfig)
	local info = config.Bosses.Tier1Boss
	local boss
	await("warden spawned", function()
		for _, m in game.CollectionService:GetTagged("Boss") do
			if m:GetAttribute("EnemyId") == "Tier1Boss" then
				boss = m
				return true
			end
		end
		return false
	end)
	local hum = boss:FindFirstChildOfClass("Humanoid")
	local base = hum.MaxHealth
	local centerPoint = boss:GetPivot().Position
	for i, p in { a, b } do
		assert(not progress:CanEnterTier(p, 2))
		p.Character:PivotTo(CFrame.new(centerPoint + Vector3.new((i * 2 - 3) * 14, 3, 14)))
	end
	await("both players entered Tier 1", function()
		return zone:GetZone(a).Tier == 1 and zone:GetZone(b).Tier == 1
	end)
	for _, p in { a, b } do
		assert(combat:DamageEnemy(boss, p, base * 0.1) > 0)
	end
	await("health scales for both contributors", function()
		return math.abs((boss:GetAttribute("CoopScale") or 1) - 1 - config.CoopScaling.PerExtraPlayer) < 0.001
			and hum.MaxHealth > base
	end)
	assert(math.abs(hum.Health / hum.MaxHealth - 0.8) < 0.01, "scaling changed health ratio")
	table.insert(flags, "health ratio preserved")
	assert(combat:DamageEnemy(boss, a, hum.MaxHealth * 2) > 0)
	await("both contributors receive boss credit", function()
		return profiles:GetData(a).Stats.BossesKilled == 1 and profiles:GetData(b).Stats.BossesKilled == 1
	end)
	assert(combat:DamageEnemy(boss, b, 1) == 0)
	task.wait(0.35)
	for _, p in { a, b } do
		local data = profiles:GetData(p)
		assert(
			data.Stats.BossesKilled == 1 and data.Coins >= info.Coins and data.DefeatedBosses[info.BossKey],
			"missing or duplicate reward"
		)
		assert(not progress:CanEnterTier(p, 2), "missing level requirement")
	end
	table.insert(flags, "single rewards with level requirement intact")
	probe:FireClient(a, "leave")
	await("departing owner releases lab", function()
		return #Players:GetPlayers() == 1
			and not bases:GetOwner(home.Index)
			and not home.Model:GetAttribute("OwnerUserId")
			and not home.Model:GetAttribute("UpgradeLevel")
	end, 9)
	assert(bases:GetOwner(other.Index) == b)
	table.insert(flags, "other lab unaffected")
end
local ok, msg = pcall(run)
finish(if ok then "passed" else tostring(msg))]==]
c.Source = [==[--!strict
-- A transient client probe for StudioTestService. The server selects a visitor and owner.
local player = game:GetService("Players").LocalPlayer
local storage = game:GetService("ReplicatedStorage")
if not game:GetService("RunService"):IsStudio() or game.PlaceId ~= 0 then
	return
end
local remote = storage:WaitForChild("CampusProbe", 50) :: RemoteEvent
local door = storage:WaitForChild("Remotes", 45):WaitForChild("ToggleLabDoor", 10) :: RemoteEvent
remote.OnClientEvent:Connect(function(command)
	if command == "toggle" then
		door:FireServer()
	elseif command == "leave" then
		local test = game:GetService("StudioTestService")
		if test:CanLeaveTest() then
			test:LeaveTest()
		end
	end
end)
local hud = player:WaitForChild("PlayerGui"):WaitForChild("HunterHUD", 40)
if hud and hud:WaitForChild("Menu", 10) then
	remote:FireServer("ready")
end]==]
s.Parent = srv
c.Parent = starter
local ok, res = pcall(function()
	return game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(2, "CampusQA")
end)
s:Destroy()
c:Destroy()
return { ok = ok, report = tostring(res) }
