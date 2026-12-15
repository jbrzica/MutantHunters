--!strict
--[[
	RemoteService
	=============
	Creates all RemoteEvents (see Shared/Util/Net) and wraps every incoming client request with:
	  - player type check
	  - per-player, per-remote RATE LIMITING (stops spam)
	  - error protection (a bug in one handler can't break the server)
	It also sends notifications ("toasts") to clients.

	Usage from other services:
	  RemoteService:OnEvent("SellMutant", function(player, mutantId) ... end)
	  RemoteService:Notify(player, "Not enough coins", "Error")
	  RemoteService:Fire("DataSync", player, snapshot)

	IMPORTANT: handlers still have to validate their arguments with Shared/Util/Validate.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Util.Net)
local RateLimiter = require(Shared.Logic.RateLimiter)
local GameConfig = require(Shared.Config.GameConfig)

local RemoteService = {}

local remotes: { [string]: RemoteEvent } = {}
local limiters: { [string]: RateLimiter.Limiter } = {}
local registered: { [string]: boolean } = {}

function RemoteService:Init()
	local folder = Net.createAll()
	for _, child in folder:GetChildren() do
		if child:IsA("RemoteEvent") then
			remotes[child.Name] = child
		end
	end
end

function RemoteService:Start()
	Players.PlayerRemoving:Connect(function(player)
		for _, limiter in limiters do
			limiter:reset(player)
		end
	end)
end

local function getRemote(name: string): RemoteEvent
	local remote = remotes[name]
	assert(remote, "Unknown remote: " .. name)
	return remote
end

-- Registers the server handler for a client -> server remote.
function RemoteService:OnEvent(name: string, handler: (Player, ...any) -> ())
	assert(table.find(Net.ToServer, name), "Not a ToServer remote: " .. name)
	assert(not registered[name], "Remote already has a handler: " .. name)
	registered[name] = true
	local limits = GameConfig.RateLimits[name] or GameConfig.RateLimits.Default
	local limiter = RateLimiter.new(limits.Capacity, limits.PerSecond)
	limiters[name] = limiter
	getRemote(name).OnServerEvent:Connect(function(player: Player, ...: any)
		if typeof(player) ~= "Instance" or not player:IsA("Player") or player.Parent ~= Players then
			return
		end
		if not limiter:allow(player, os.clock()) then
			RemoteService:Reject(player, name, "rate limited")
			return
		end
		local ok, err = xpcall(handler :: any, debug.traceback, player, ...)
		if not ok then
			warn(string.format("[RemoteService] %s handler error for %s: %s", name, player.Name, tostring(err)))
		end
	end)
end

-- Logs a rejected request (only when GameConfig.Debug.LogRemoteRejections is on).
function RemoteService:Reject(player: Player, action: string, reason: string)
	if GameConfig.Debug.LogRemoteRejections then
		print(string.format("[Rejected] %s %s: %s", player.Name, action, reason))
	end
end

function RemoteService:Fire(name: string, player: Player, ...: any)
	getRemote(name):FireClient(player, ...)
end

function RemoteService:FireAll(name: string, ...: any)
	getRemote(name):FireAllClients(...)
end

-- Shows a short message on the player's screen. kind: "Info" | "Success" | "Warning" | "Error"
function RemoteService:Notify(player: Player, message: string, kind: string?)
	if player.Parent == Players then
		getRemote("Notify"):FireClient(player, message, kind or "Info")
	end
end

return RemoteService
