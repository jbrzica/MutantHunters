--!strict
--[[
	PvPService
	==========
	Decides who may attack whom, using the pure rules in Shared/Logic/PvPRules.luau.

	Tracks per player (in server memory):
	  - safe-zone exit protection (10 s after leaving the hub)
	  - post-death protection (180 s, longer if spawn-camped)
	  - capsule carrying / recently carried (vulnerable)
	  - combat tags (after valid PvP hits) and boss-combat tags
	  - same-target kill cooldowns (300 s)
	  - combat rating snapshot taken when leaving the safe zone

	Timers are stored by UserId, so leaving and rejoining THE SAME server does not reset them.

	Anti-exploit notes:
	  - Equipment can only be changed in safe zones (InventoryService), so a player's rating cannot
	    change during an excursion. We still use max(snapshot at exit, current) to be safe.
	  - Picking up a capsule cancels post-death protection (you can't be an untouchable carrier).
	  - Attacking another player cancels your own post-death protection.

	For the HUD the player gets attributes: "PvPStatus" (text), "Vulnerable" (bool),
	"ProtectedUntil" (server time, compare with workspace:GetServerTimeNow()).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PvPConfig = require(Shared.Config.PvPConfig)
local CombatConfig = require(Shared.Config.CombatConfig)
local PvPRules = require(Shared.Logic.PvPRules)
local CombatMath = require(Shared.Logic.CombatMath)

local PlayerDataService = require(script.Parent.PlayerDataService)
local ZoneService = require(script.Parent.ZoneService)

local PvPService = {}

type Timers = {
	ExitProtectedUntil: number,
	PostDeathProtectedUntil: number,
	Carrying: boolean,
	LastCarryTime: number,
	CombatTagUntil: number,
	BossTagUntil: number,
	DeathTimes: { number },
	RatingSnapshot: number,
}

local timers: { [number]: Timers } = {}
local killCooldowns: { [number]: { [number]: number } } = {} -- killer UserId -> victim UserId -> until

local function now(): number
	return workspace:GetServerTimeNow()
end

local function getTimers(player: Player): Timers
	local t = timers[player.UserId]
	if not t then
		t = {
			ExitProtectedUntil = 0,
			PostDeathProtectedUntil = 0,
			Carrying = false,
			LastCarryTime = 0,
			CombatTagUntil = 0,
			BossTagUntil = 0,
			DeathTimes = {},
			RatingSnapshot = 0,
		}
		timers[player.UserId] = t
	end
	return t
end

local function isAlive(player: Player): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

function PvPService:GetRating(player: Player): number
	local data = PlayerDataService:GetData(player)
	if not data then
		return 0
	end
	local current = CombatMath.ratingFromLoadout(data.Level, data.Equipment, CombatConfig)
	if ZoneService:IsInSafeZone(player) then
		return current
	end
	return math.max(current, getTimers(player).RatingSnapshot)
end

function PvPService:BuildState(player: Player): PvPRules.PvPState
	local t = getTimers(player)
	local data = PlayerDataService:GetData(player)
	return {
		UserId = player.UserId,
		Alive = isAlive(player) and data ~= nil,
		InSafeZone = ZoneService:IsInSafeZone(player),
		Level = if data then data.Level else 1,
		Rating = PvPService:GetRating(player),
		ExitProtectedUntil = t.ExitProtectedUntil,
		PostDeathProtectedUntil = t.PostDeathProtectedUntil,
		Carrying = t.Carrying,
		LastCarryTime = t.LastCarryTime,
		CombatTagUntil = t.CombatTagUntil,
		BossTagUntil = t.BossTagUntil,
		KillCooldowns = killCooldowns[player.UserId] or {},
	}
end

-- Returns (allowed, reasonCode, message for the attacker).
function PvPService:CanAttack(attacker: Player, victim: Player): (boolean, string, string)
	local ok, reason =
		PvPRules.canAttack(PvPService:BuildState(attacker), PvPService:BuildState(victim), now(), PvPConfig)
	local message = PvPRules.Messages[reason] or reason
	if reason == "AttackerLowLevel" or reason == "TargetLowLevel" then
		message = string.format(message, PvPConfig.MinLevel)
	end
	return ok, reason, message
end

-- Call after a hit that passed CanAttack.
function PvPService:OnValidHit(attacker: Player, victim: Player)
	local t = now()
	local a, v = getTimers(attacker), getTimers(victim)
	a.CombatTagUntil = t + PvPConfig.CombatTagSeconds
	v.CombatTagUntil = t + PvPConfig.CombatTagSeconds
	a.PostDeathProtectedUntil = 0 -- attacking ends your own respawn protection
end

function PvPService:RecordKill(killer: Player, victim: Player)
	local list = killCooldowns[killer.UserId]
	if not list then
		list = {}
		killCooldowns[killer.UserId] = list
	end
	list[victim.UserId] = now() + PvPConfig.SameTargetCooldownSeconds
end

function PvPService:SetCarrying(player: Player, carrying: boolean)
	local t = getTimers(player)
	t.Carrying = carrying
	t.LastCarryTime = now()
	if carrying then
		t.PostDeathProtectedUntil = 0
	end
end

function PvPService:CanCollectCapsule(player: Player): (boolean, number)
	local t = getTimers(player)
	local ok = PvPRules.canCollectCapsule(PvPService:BuildState(player), now())
	return ok, math.max(0, t.ExitProtectedUntil - now())
end

function PvPService:TagBossCombat(player: Player)
	getTimers(player).BossTagUntil = now() + PvPConfig.BossCombatTagSeconds
end

-- True while combat- or boss-tagged (used to lock the loadout).
function PvPService:IsInCombat(player: Player): boolean
	local t = getTimers(player)
	local n = now()
	return n < t.CombatTagUntil or n < t.BossTagUntil
end

function PvPService:IsExitProtected(player: Player): boolean
	return now() < getTimers(player).ExitProtectedUntil
end

local function onDied(player: Player)
	local t = getTimers(player)
	local n = now()
	table.insert(t.DeathTimes, n)
	-- keep only recent deaths
	local recent = {}
	for _, time in t.DeathTimes do
		if n - time <= PvPConfig.SpawnCampWindowSeconds then
			table.insert(recent, time)
		end
	end
	t.DeathTimes = recent
	t.PostDeathProtectedUntil = n + PvPRules.postDeathProtectionSeconds(recent, n, PvPConfig)
	t.CombatTagUntil = 0
	t.BossTagUntil = 0
end

local function statusText(player: Player): (string, boolean, number)
	local state = PvPService:BuildState(player)
	local n = now()
	if state.InSafeZone then
		return "SAFE ZONE", false, 0
	end
	local protected, kind = PvPRules.isProtected(state, n)
	if protected then
		local untilTime = if kind == "Exit" then state.ExitProtectedUntil else state.PostDeathProtectedUntil
		local label = if kind == "Exit" then "Exit protection" else "Respawn protection"
		return label, false, untilTime
	end
	if state.Level < PvPConfig.MinLevel then
		return string.format("PvP-protected until level %d", PvPConfig.MinLevel), false, 0
	end
	local vulnerable, why = PvPRules.isVulnerable(state, n, PvPConfig)
	if vulnerable then
		local reasons = {
			Carrying = "VULNERABLE: carrying capsule",
			RecentlyCarried = "VULNERABLE: recently carried",
			BossCombat = "VULNERABLE: boss fight",
			CombatTagged = "VULNERABLE: in combat",
		}
		return reasons[why or ""] or "VULNERABLE", true, 0
	end
	return "Not a target (no capsule)", false, 0
end

function PvPService:Start()
	ZoneService.ZoneChanged:Connect(function(player: Player, newZone: any, oldZone: any)
		local leftSafety = (oldZone == nil or oldZone.Safe) and not newZone.Safe
		if leftSafety then
			local t = getTimers(player)
			t.ExitProtectedUntil = now() + PvPConfig.SafeZoneExitProtectionSeconds
			local data = PlayerDataService:GetData(player)
			if data then
				t.RatingSnapshot = CombatMath.ratingFromLoadout(data.Level, data.Equipment, CombatConfig)
			end
		end
	end)

	local function hookCharacter(player: Player, character: Model)
		local humanoid = character:WaitForChild("Humanoid", 10)
		if humanoid and humanoid:IsA("Humanoid") then
			humanoid.Died:Connect(function()
				onDied(player)
			end)
		end
	end
	PlayerDataService.PlayerReady:Connect(function(player: Player)
		player.CharacterAdded:Connect(function(character)
			hookCharacter(player, character)
		end)
	end)

	-- HUD status attributes
	task.spawn(function()
		while true do
			task.wait(0.5)
			for _, player in Players:GetPlayers() do
				if PlayerDataService:GetData(player) then
					local text, vulnerable, protectedUntil = statusText(player)
					player:SetAttribute("PvPStatus", text)
					player:SetAttribute("Vulnerable", vulnerable)
					player:SetAttribute("ProtectedUntil", protectedUntil)
				end
			end
		end
	end)
end

return PvPService
