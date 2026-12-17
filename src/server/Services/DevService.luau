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
	  ToggleSurvey          toggle fast travel on foot for this test session
	  SurveyAccess          unlock the map for this mock profile
	The client shows the dev panel only when the server sets the player attribute "DevTools".
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EventConfig = require(Shared.Config.EventConfig)
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local ProgressionMath = require(Shared.Logic.ProgressionMath)
local BiomeConfig = require(Shared.Config.BiomeConfig)
local CaveConfig = require(Shared.Config.CaveConfig)
local EquipmentService = require(script.Parent.EquipmentService)

local PlayerDataService = require(script.Parent.PlayerDataService)
local RemoteService = require(script.Parent.RemoteService)
local EconomyService = require(script.Parent.EconomyService)
local ProgressionService = require(script.Parent.ProgressionService)
local EventService = require(script.Parent.EventService)
local MonetizationService = require(script.Parent.MonetizationService)

local DevService = {}

-- Uses the normal XP and boss progression services. Only the test profile receives the flags.
local function surveyAccess(player: Player, data: any)
	if data.Level < ProgressionConfig.MaxLevel then
		local xp = ProgressionMath.totalXpToReach(ProgressionConfig.MaxLevel, ProgressionConfig)
		ProgressionService:AddXp(player, xp, "DevTest")
	end
	for _, tier in BiomeConfig.Tiers do
		if tier.RequiredBossKey then
			ProgressionService:MarkBossDefeated(player, tier.RequiredBossKey)
		end
	end
	data.Story.Flags.CH4 = true
	data.Story.Flags.WardenDefeated = true
	for _, route in CaveConfig.Shortcuts do
		data.Story.Shortcuts[route.ShortcutId] = true
	end
	PlayerDataService:MarkDirty(player)
	RemoteService:Notify(player, "[TEST] Map access enabled until Stop.", "Info")
end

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
		if not allowed or not MonetizationService:DevToolsAllowed() then
			RemoteService:Reject(player, "DevCommand", "dev tools are Studio + mock store only")
			return
		end
		local data = PlayerDataService:GetData(player)
		if not data or type(command) ~= "string" then
			return
		end
		if command == "StartEvent" then
			if type(arg) == "string" and EventConfig.Events[arg] and EventService:ForceNext(arg) then
				RemoteService:Notify(player, "[TEST] " .. arg .. " will start shortly.", "Info")
			else
				RemoteService:Notify(player, "[TEST] Can't start that event now.", "Warning")
			end
		elseif command == "ToggleSurvey" then
			local enabled = player:GetAttribute("SurveyMovement") ~= true
			player:SetAttribute("SurveyMovement", enabled)
			EquipmentService:ApplyMovement(player)
			RemoteService:Notify(
				player,
				if enabled then "[TEST] Fast movement and high jump on." else "[TEST] Normal movement restored.",
				"Info"
			)
		elseif command == "SurveyAccess" then
			surveyAccess(player, data)
		elseif command == "GiveCoins" then
			EconomyService:AddCoins(player, 10000, "DevTest")
			RemoteService:Notify(player, "[TEST] +10,000 coins (not saved)", "Info")
		elseif command == "GiveXp" then
			ProgressionService:AddXp(player, 5000, "DevTest")
		end
	end)
end

return DevService
