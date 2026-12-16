--!strict
--[[
	DevService
	==========
	Developer test commands for Studio play tests. **Only works in Studio while PlayerDataService
	uses the in-memory mock store** (MonetizationService:DevToolsAllowed), so it can never change a
	real save or run in a live server. There is no user-id allowlist for live servers on purpose:
	a live allowlist would also need separate data, which this project does not have yet.

	Remote "DevCommand"(command, arg):
	  StartEvent <EventId>  run a server event next (EventService:ForceNext)
	  GiveCoins             +10,000 coins
	  GiveXp                +5,000 XP
	The client shows the dev panel only when the server sets the player attribute "DevTools".
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EventConfig = require(Shared.Config.EventConfig)

local PlayerDataService = require(script.Parent.PlayerDataService)
local RemoteService = require(script.Parent.RemoteService)
local EconomyService = require(script.Parent.EconomyService)
local ProgressionService = require(script.Parent.ProgressionService)
local EventService = require(script.Parent.EventService)
local MonetizationService = require(script.Parent.MonetizationService)

local DevService = {}

function DevService:Init() end

function DevService:Start()
	local allowed = MonetizationService:DevToolsAllowed()
	if allowed then
		print("[DevService] Studio + mock store: developer commands enabled for this test session.")
	end
	PlayerDataService.PlayerReady:Connect(function(player: Player)
		if allowed then
			player:SetAttribute("DevTools", true)
		end
	end)

	RemoteService:OnEvent("DevCommand", function(player: Player, command: any, arg: any)
		if not allowed then
			RemoteService:Reject(player, "DevCommand", "dev tools are Studio + mock store only")
			return
		end
		if not PlayerDataService:GetData(player) or type(command) ~= "string" then
			return
		end
		if command == "StartEvent" then
			if type(arg) == "string" and EventConfig.Events[arg] and EventService:ForceNext(arg) then
				RemoteService:Notify(player, "[TEST] " .. arg .. " will start shortly.", "Info")
			else
				RemoteService:Notify(player, "[TEST] Can't start that event now.", "Warning")
			end
		elseif command == "GiveCoins" then
			EconomyService:AddCoins(player, 10000, "DevTest")
			RemoteService:Notify(player, "[TEST] +10,000 coins (not saved)", "Info")
		elseif command == "GiveXp" then
			ProgressionService:AddXp(player, 5000, "DevTest")
		end
	end)
end

return DevService
