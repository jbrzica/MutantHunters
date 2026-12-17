--!strict
-- Edit command bar on an unpublished Rojo build, with mock data enabled.
-- Run twice. Set earlyLeave to true for a disconnect before the first turn resolves.
-- The local probes only exist during the StudioTestService run.
local earlyLeave = false
local srv = game:GetService("ServerScriptService")
local starter = game:GetService("StarterPlayer").StarterPlayerScripts
local runService = game:GetService("RunService")
assert(game.PlaceId == 0 and runService:IsStudio() and not runService:IsRunning())
assert(not srv:FindFirstChild("ArenaProbe") and not starter:FindFirstChild("ArenaProbe"))
local s = Instance.new("Script")
local c = Instance.new("LocalScript")
s.Name = "ArenaProbe"
c.Name = "ArenaProbe"
s.Source = [==[
local test = game:GetService("StudioTestService")
local mode = test:GetTestArgs()
if game.PlaceId ~= 0 or not game:GetService("RunService"):IsStudio() or (mode ~= "Early" and mode ~= "Played") then return end
local players = game:GetService("Players")
local flags, reports = {}, {}
local ended = false
local result = { mode = mode, checks = flags }
local function finish(message)
	if not ended then
		ended = true
		result.status = message
		test:EndTest(game:GetService("HttpService"):JSONEncode(result))
	end
end
task.delay(65, function() finish("timeout") end)
local function await(name, condition, timeout)
	local deadline = os.clock() + (timeout or 7)
	repeat
		if condition() then table.insert(flags, name) return end
		task.wait(0.1)
	until os.clock() > deadline
	error("failed: "..name)
end
local function run()
	local remote = Instance.new("RemoteEvent")
	remote.Name = "ArenaProbe"
	remote.OnServerEvent:Connect(function(player, key, value)
		reports[player] = reports[player] or {}
		reports[player][key] = value
	end)
	remote.Parent = game:GetService("ReplicatedStorage")
	local services = game:GetService("ServerScriptService"):WaitForChild("Server").Services
	local profiles = require(services.PlayerDataService)
	local arena = require(services.ArenaService)
	await("two clients in the Hub with HUD and accounts", function()
		local ps = players:GetPlayers()
		if #ps ~= 2 then return false end
		for _, p in ps do
			if not (reports[p] and reports[p].ready and profiles:GetData(p) and p:GetAttribute("Zone") == "Hub") then return false end
		end
		return true
	end,40)
	assert(profiles:IsUsingMockStore(),"No live data")
	local ps = players:GetPlayers()
	local a,b = ps[1],ps[2]
	local name = a.DisplayName
	local left, stayed = profiles:GetData(a).Arena, profiles:GetData(b).Arena
	profiles.PlayerLeaving:Connect(function(p,d)
		if p==a then result.atRelease = {matches = d.Arena.SeasonMatches, losses=d.Arena.Losses, same=d.Arena==left} end
	end)
	assert(left.SeasonMatches == 0 and stayed.SeasonMatches == 0)
	remote:FireAllClients("queue")
	await("ranked match on both clients with 3D rivals", function()
		return arena:IsInMatch(a) and arena:IsInMatch(b) and reports[a].duel and reports[b].duel
	end)
	if mode == "Played" then
		remote:FireClient(a,"move")
		await("only readiness revealed to opponent", function() return reports[b].readyOnly end)
		remote:FireClient(b,"move")
		await("both clients enter turn two", function() return reports[a].turn == 2 and reports[b].turn == 2 end)
		remote:FireClient(a,"stale")
		await("stale action keeps second turn unlocked",function() return reports[a].unlocked end)
	end
	remote:FireClient(a,"leave")
	await("match cleaned up after one disconnect", function()
		return #players:GetPlayers()==1 and not arena:IsInMatch(a) and not arena:IsInMatch(b) and reports[b].result
	end, 10)
	local expected = if mode == "Early" then "Aborted" else "Win"
	assert(reports[b].rival == name,"result lost the rival name")
	assert(reports[b].result == expected,"survivor result "..tostring(reports[b].result))
	remote:FireClient(b,"repeat")
	task.wait(0.7)
	result.rp = stayed.Rp
	result.left = {matches=left.SeasonMatches, losses=left.Losses}
	result.stayed = {matches=stayed.SeasonMatches, wins=stayed.Wins}
	if mode == "Early" then
		assert(left.SeasonMatches == 0 and stayed.SeasonMatches == 0 and left.Rp == 0 and stayed.Rp == 0)
		table.insert(flags,"aborted without rank changes")
	else
		assert(result.atRelease and result.atRelease.losses == 1,"loss missing before profile save")
		assert(left.SeasonMatches == 1 and left.Losses == 1 and stayed.SeasonMatches == 1 and stayed.Wins == 1)
		assert(stayed.Rp > 0 and stayed.Rp == reports[b].delta,"wrong RP")
		table.insert(flags,"one loss and one win with a single RP award")
	end
end
local ok, err = pcall(run)
finish(if ok then "passed" else tostring(err))
]==]
c.Source = [==[
local player = game:GetService("Players").LocalPlayer
if game.PlaceId ~= 0 or not game:GetService("RunService"):IsStudio() then return end
local storage = game:GetService("ReplicatedStorage")
local remote = storage:WaitForChild("ArenaProbe",45)
local net = storage:WaitForChild("Remotes",45)
local view
net:WaitForChild("ArenaUpdate").OnClientEvent:Connect(function(v)
	if v.Mode ~= "Ranked" then return end
	view = v
	if v.Over then
		remote:FireServer("rival",v.OpponentName)
		remote:FireServer("delta",v.RpDelta)
		remote:FireServer("result",v.Result)
		return
	end
	remote:FireServer("turn",v.Turn)
	if v.Turn == 1 and v.Foe.Locked and not v.Foe.Pending and not v.Me.Locked then
		remote:FireServer("readyOnly",true)
	end
	task.defer(function()
		local panel = player.PlayerGui.MutantHuntersUI.Arena
		local vp = panel.Content:FindFirstChild("Duel")
		if vp and panel.Visible then
			local count = 0
			for _, child in vp:GetChildren() do if child:IsA("Model") then count+=1 end end
			if count == 2 then remote:FireServer("duel",true) end
		end
	end)
end)
remote.OnClientEvent:Connect(function(cmd)
	if cmd == "queue" then
		net.ArenaQueue:FireServer("Ranked", {"VOLTKIT","LUMIFIN","PEBBLEHORN"})
	elseif cmd == "move" then
		local unit = view.Me.Units[view.Me.Active]
		net.ArenaAction:FireServer(view.Id,view.Turn,"Move",unit.Moves[1])
	elseif cmd == "stale" then
		net.ArenaAction:FireServer(view.Id,1,"Pass")
		task.wait(0.4)
		remote:FireServer("unlocked",view.Turn == 2 and not view.Me.Locked)
	elseif cmd == "leave" then
		local test = game:GetService("StudioTestService")
		if test:CanLeaveTest() then test:LeaveTest() end
	elseif cmd == "repeat" then
		net.ArenaForfeit:FireServer(view.Id)
	end
end)
local gui = player:WaitForChild("PlayerGui")
gui:WaitForChild("HunterHUD",40):WaitForChild("Menu",10)
gui:WaitForChild("MutantHuntersUI",10):WaitForChild("Arena",10)
remote:FireServer("ready",true)
]==]
s.Parent = srv
c.Parent = starter
local ok, res = pcall(function()
	return game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(2, if earlyLeave then "Early" else "Played")
end)
s:Destroy()
c:Destroy()
return { ok = ok, report = tostring(res) }
