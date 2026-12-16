--!strict
--[[
	PlayerMetaService
	=================
	Player-facing meta systems that are not gameplay:

	  * Tutorial: a persistent, skippable first-run objective tracker (TutorialConfig/TutorialLogic).
	    The server re-checks the current step every TutorialConfig.TickSeconds from saved data and
	    the live zone, and publishes the player attribute "TutorialStep" (0 = finished or skipped).
	    Remote "TutorialAction" ("Skip" | "Restart").
	  * Settings: remote "SaveSettings" stores SettingsLogic.Schema keys only (type checked, clamped).
	    The client applies them; the snapshot carries them back after a rejoin.

	Nothing here grants rewards, so skipping or restarting the tutorial cannot be farmed.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TutorialConfig = require(Shared.Config.TutorialConfig)
local TutorialLogic = require(Shared.Logic.TutorialLogic)
local SettingsLogic = require(Shared.Logic.SettingsLogic)

local PlayerDataService = require(script.Parent.PlayerDataService)
local RemoteService = require(script.Parent.RemoteService)
local ZoneService = require(script.Parent.ZoneService)

local PlayerMetaService = {}

local function count(map: any): number
	local n = 0
	if type(map) == "table" then
		for _ in map do
			n += 1
		end
	end
	return n
end

-- Facts for TutorialConfig steps, from saved data and the live zone (never from the client).
local function facts(player: Player, data: any): { [string]: number }
	return {
		InField = if ZoneService:IsInSafeZone(player) then 0 else 1,
		EnemiesKilled = data.Stats.EnemiesKilled or 0,
		CapsulesDeposited = data.Stats.CapsulesDeposited or 0,
		TeamSize = #data.Team,
		NpcsMet = count(data.Story.Npcs),
		Level = data.Level,
	}
end

local function publishStep(player: Player, data: any)
	local step = if data.Tutorial.Done then 0 else data.Tutorial.Step
	if player:GetAttribute("TutorialStep") ~= step then
		player:SetAttribute("TutorialStep", step)
	end
end

local function checkTutorial(player: Player)
	local data = PlayerDataService:GetData(player)
	if not data or data.Tutorial.Done then
		return
	end
	local completed = TutorialLogic.advance(data.Tutorial, TutorialConfig.Steps, facts(player, data))
	if #completed > 0 then
		PlayerDataService:MarkDirty(player)
		if data.Tutorial.Done then
			RemoteService:Notify(player, "Tutorial complete. The world is yours, hunter.", "Success")
		end
	end
	publishStep(player, data)
end

function PlayerMetaService:Init() end

function PlayerMetaService:Start()
	PlayerDataService.PlayerReady:Connect(function(player: Player, data: any)
		publishStep(player, data)
	end)

	RemoteService:OnEvent("TutorialAction", function(player: Player, action: any)
		local data = PlayerDataService:GetData(player)
		if not data or (action ~= "Skip" and action ~= "Restart") then
			return
		end
		if action == "Skip" then
			TutorialLogic.skip(data.Tutorial)
			RemoteService:Notify(player, "Tutorial skipped. Restart it any time in Settings.", "Info")
		else
			TutorialLogic.restart(data.Tutorial)
			RemoteService:Notify(player, "Tutorial restarted.", "Info")
		end
		PlayerDataService:MarkDirty(player)
		publishStep(player, data)
	end)

	RemoteService:OnEvent("SaveSettings", function(player: Player, incoming: any)
		local data = PlayerDataService:GetData(player)
		if not data or type(incoming) ~= "table" then
			return
		end
		if SettingsLogic.apply(data.Settings, incoming) then
			PlayerDataService:MarkDirty(player)
		end
	end)

	task.spawn(function()
		while true do
			task.wait(TutorialConfig.TickSeconds)
			for _, player in PlayerDataService:GetReadyPlayers() do
				checkTutorial(player)
			end
		end
	end)
end

return PlayerMetaService
