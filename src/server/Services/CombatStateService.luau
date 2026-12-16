--!strict
--[[
	CombatStateService
	==================
	PvE combat state per player. (Replaces the old open-world PvPService: the open world is PvE
	ONLY. Players can never damage each other outside the separate ranked arena.)

	Tracks in server memory:
	  - "in combat" tag: set when the hunter hits an enemy, an enemy hits the hunter, or a boss fight
	    starts. Ends after CombatConfig.CombatTagSeconds without combat, or at once on entering a safe
	    zone or dying. Used to lock loadout/gear changes and to deploy/recall the mutant team.
	  - when the player last took damage (decides whether a death counts as "attributed")
	  - how many capsules the player carries (CapsuleService reports it)

	Signals (for CompanionService and others):
	  CombatStarted(player)  - the player entered combat
	  CombatEnded(player, reason) - "timeout" | "safezone" | "death" | "leave"

	HUD attributes: "InCombat" (bool), "CombatStatus" (short text).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatConfig = require(Shared.Config.CombatConfig)
local Signal = require(Shared.Util.Signal)

local PlayerDataService = require(script.Parent.PlayerDataService)
local ZoneService = require(script.Parent.ZoneService)

local CombatStateService = {}

CombatStateService.CombatStarted = Signal.new()
CombatStateService.CombatEnded = Signal.new()

type State = {
	CombatUntil: number,
	BossUntil: number,
	InCombat: boolean,
	CarriedCount: number,
	LastDamagedAt: number,
}

local states: { [Player]: State } = {}

local function now(): number
	return workspace:GetServerTimeNow()
end

local function getState(player: Player): State
	local s = states[player]
	if not s then
		s = { CombatUntil = 0, BossUntil = 0, InCombat = false, CarriedCount = 0, LastDamagedAt = 0 }
		states[player] = s
	end
	return s
end

local function setInCombat(player: Player, s: State, value: boolean, reason: string)
	if s.InCombat == value then
		return
	end
	s.InCombat = value
	player:SetAttribute("InCombat", value)
	if value then
		CombatStateService.CombatStarted:Fire(player)
	else
		CombatStateService.CombatEnded:Fire(player, reason)
	end
end

-- Hunter hit an enemy, or an enemy hit the hunter. No effect inside safe zones.
function CombatStateService:TagCombat(player: Player)
	if ZoneService:IsInSafeZone(player) then
		return
	end
	local s = getState(player)
	s.CombatUntil = math.max(s.CombatUntil, now() + CombatConfig.CombatTagSeconds)
	setInCombat(player, s, true, "")
end

function CombatStateService:TagBossCombat(player: Player)
	if ZoneService:IsInSafeZone(player) then
		return
	end
	local s = getState(player)
	s.BossUntil = math.max(s.BossUntil, now() + CombatConfig.BossCombatTagSeconds)
	setInCombat(player, s, true, "")
end

function CombatStateService:IsInCombat(player: Player): boolean
	local s = states[player]
	return s ~= nil and s.InCombat
end

-- Ends combat at once (death, safe zone, parkour start...).
function CombatStateService:EndCombat(player: Player, reason: string)
	local s = states[player]
	if not s then
		return
	end
	s.CombatUntil = 0
	s.BossUntil = 0
	setInCombat(player, s, false, reason)
end

function CombatStateService:NoteDamageTaken(player: Player)
	getState(player).LastDamagedAt = now()
end

-- Seconds since the player last took damage (math.huge if never).
function CombatStateService:SecondsSinceDamage(player: Player): number
	local last = getState(player).LastDamagedAt
	return if last > 0 then now() - last else math.huge
end

function CombatStateService:SetCarriedCount(player: Player, count: number)
	getState(player).CarriedCount = math.max(0, count)
end

function CombatStateService:GetCarriedCount(player: Player): number
	local s = states[player]
	return if s then s.CarriedCount else 0
end

local function statusText(player: Player, s: State): string
	if ZoneService:IsInSafeZone(player) then
		return "SAFE ZONE"
	end
	if s.InCombat then
		return if now() < s.BossUntil then "BOSS FIGHT" else "IN COMBAT"
	end
	return "EXPLORING"
end

function CombatStateService:Start()
	ZoneService.ZoneChanged:Connect(function(player: Player, newZone: any)
		if newZone and newZone.Safe then
			CombatStateService:EndCombat(player, "safezone")
		end
	end)
	PlayerDataService.PlayerReady:Connect(function(player: Player)
		getState(player)
		player.CharacterAdded:Connect(function(character)
			local humanoid = character:WaitForChild("Humanoid", 10)
			if humanoid and humanoid:IsA("Humanoid") then
				humanoid.Died:Connect(function()
					CombatStateService:EndCombat(player, "death")
				end)
			end
		end)
	end)
	local function cleanup(player: Player)
		local s = states[player]
		if s and s.InCombat then
			CombatStateService.CombatEnded:Fire(player, "leave")
		end
		states[player] = nil
	end
	PlayerDataService.PlayerLeaving:Connect(cleanup)
	Players.PlayerRemoving:Connect(cleanup)

	-- Combat timeout + HUD status, 4 times per second for all players (cheap: a few comparisons each).
	task.spawn(function()
		while true do
			task.wait(0.25)
			local t = now()
			for player, s in states do
				if s.InCombat and t >= s.CombatUntil and t >= s.BossUntil then
					setInCombat(player, s, false, "timeout")
				end
				local text = statusText(player, s)
				if player:GetAttribute("CombatStatus") ~= text then
					player:SetAttribute("CombatStatus", text)
				end
			end
		end
	end)
end

return CombatStateService
