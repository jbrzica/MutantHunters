--!strict
--[[
	ClientState
	===========
	Holds the latest data snapshot the server sent (see Shared/Types.luau) and a few client-only
	signals. Every controller reads from here instead of talking to each other directly, which keeps
	the require graph one-directional (no circular requires).

	IMPORTANT: the snapshot is a DISPLAY COPY. Changing it does nothing on the server.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local Signal = require(Shared.Util.Signal)
local Net = require(Shared.Util.Net)
local Types = require(Shared.Types)

local ClientState = {}

ClientState.Snapshot = nil :: Types.Snapshot?
ClientState.Changed = Signal.new() -- (snapshot)
ClientState.PanelRequested = Signal.new() -- (panelName: string) toggles a panel
ClientState.Notified = Signal.new() -- (message: string, kind: string)

function ClientState.Start()
	Net.get("DataSync").OnClientEvent:Connect(function(snapshot: any)
		if type(snapshot) ~= "table" then
			return
		end
		ClientState.Snapshot = snapshot
		ClientState.Changed:Fire(snapshot)
	end)
	Net.get("Notify").OnClientEvent:Connect(function(message: any, kind: any)
		if type(message) == "string" then
			ClientState.Notified:Fire(message, if type(kind) == "string" then kind else "Info")
		end
	end)
	-- Ask for a snapshot in case the first one was sent before we connected.
	Net.get("RequestSync"):FireServer()
end

return ClientState
