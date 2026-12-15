--!strict
--[[
	PvPService
	==========
	Decides who may attack whom, using the pure rules in Shared/Logic/PvPRules.luau.

	Tracks per player (in server memory):
	  - safe-zone exit protection (10 s after leaving the hub)
	  - general post-death protection (60 s, longer if spawn-camped): nobody can attack you and you
	    cannot attack anybody
	  - killer protection (120 s): the player who killed you cannot attack you. Starts at the same
	    moment as the general protection; both run at the same time.
	  - how many capsules the player carries / when they last carried one (vulnerable)
	  - combat tags (60 s, after valid PvP hits for BOTH players, or after dropping your last capsule)
	    and boss-combat tags
	  - combat rating snapshot taken when leaving the safe zone (equipment + enchantments)

	Timers are stored by UserId, so leaving and rejoining THE SAME server does not reset them.

	Anti-exploit notes:
	  - Equipment, backpacks and enchantments can only be changed in safe zones and never while
	    combat-tagged, so a rating cannot change during an excursion. We still use
	    max(snapshot at exit, current) to be safe.
	  - Picking up a capsule cancels your post-death protection (no untouchable carriers).
	  - If a victim attacks their killer, the killer protection between them ends (you can't
	    attack someone who is forbidden to hit back).

	For the HUD the player gets attributes (times are server time, compare with
	workspace:GetServerTimeNow()): "PvPStatus" (text), "Vulnerable" (bool), "ProtectedUntil",
	"CombatTagUntil", "KillerProtectedUntil" + "KillerName" (protection from your last killer).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PvPConfig = require(Shared.Config.PvPConfig)
local PvPRules = require(Shared.Logic.PvPRules)

local Loadout = require(script.Parent.Parent.Util.Loadout)
local PlayerDataService = require(script.Parent.PlayerDataService)
local ZoneService = require(script.Parent.ZoneService)

local PvPService = {}

type Timers = {
	ExitProtectedUntil: number,
	PostDeathProtectedUntil: number,
	CarriedCount: number,
	LastCarryTime: number,
	CombatTagUntil: number,
	BossTagUntil: number,
	DeathTimes: { number },
	RatingSnapshot: number,
	-- Protection from the player who last killed you (display only; the rule itself is the killer's
	-- entry in killCooldowns).
	KilledByUserId: number,
	KilledByName: string,
	LastDamagedAt: number, -- last damage from an enemy or player (decides the death capsule policy)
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
			CarriedCount = 0,
			LastCarryTime = 0,
			CombatTagUntil = 0,
			BossTagUntil = 0,
			DeathTimes = {},
			RatingSnapshot = 0,
			KilledByUserId = 0,
			KilledByName = "",
			LastDamagedAt = 0,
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
	local current = Loadout.rating(data)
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
		Carrying = t.CarriedCount > 0,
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

-- Call after a hit that passed CanAttack. Both players are combat-tagged for 60 s.
function PvPService:OnValidHit(attacker: Player, victim: Player)
	local t = now()
	local a, v = getTimers(attacker), getTimers(victim)
	a.CombatTagUntil = t + PvPConfig.CombatTagSeconds
	v.CombatTagUntil = t + PvPConfig.CombatTagSeconds
	-- The attacker re-engaged the player who killed them: that killer may now fight back.
	local victimKills = killCooldowns[victim.UserId]
	if victimKills and victimKills[attacker.UserId] then
		victimKills[attacker.UserId] = nil
		if a.KilledByUserId == victim.UserId then
			a.KilledByUserId = 0
			a.KilledByName = ""
		end
	end
end

-- Starts killer protection: `killer` may not attack `victim` for KillerProtectionSeconds.
-- The general post-death protection is started by the victim's own death handler (onDied).
function PvPService:RecordKill(killer: Player, victim: Player)
	local n = now()
	-- Copy only unexpired entries, so the table never grows with old kills.
	local fresh: { [number]: number } = {}
	for victimId, untilTime in killCooldowns[killer.UserId] or {} do
		if untilTime > n then
			fresh[victimId] = untilTime
		end
	end
	fresh[victim.UserId] = n + PvPConfig.KillerProtectionSeconds
	killCooldowns[killer.UserId] = fresh
	local v = getTimers(victim)
	v.KilledByUserId = killer.UserId
	v.KilledByName = killer.DisplayName
end

--[[
	CapsuleService reports how many capsules the player carries after every change.
	reason: "pickup" | "drop" | "death" | "deposit" | "disconnect" | "cheat" | "respawn"
	  - picking up ends post-death protection (no untouchable carriers)
	  - dropping your LAST capsule (voluntarily or by the anti-cheat) combat-tags you for 60 s
	  - depositing in your own lab does not start the "recently carried" timer
]]
function PvPService:SetCarriedCount(player: Player, count: number, reason: string)
	local t = getTimers(player)
	local before = t.CarriedCount
	t.CarriedCount = math.max(0, count)
	local n = now()
	if t.CarriedCount > 0 then
		t.LastCarryTime = n
		if reason == "pickup" then
			t.PostDeathProtectedUntil = 0
		end
	elseif before > 0 then
		if reason == "deposit" then
			t.LastCarryTime = 0
		else
			t.LastCarryTime = n
			if reason == "drop" or reason == "cheat" then
				t.CombatTagUntil = math.max(t.CombatTagUntil, n + PvPConfig.CombatTagSeconds)
			end
		end
	end
end

-- CombatService calls this whenever an enemy or player damages this player.
function PvPService:NoteDamageTaken(player: Player)
	getTimers(player).LastDamagedAt = now()
end

-- Seconds since the player last took damage from an enemy or player (math.huge if never).
function PvPService:SecondsSinceDamage(player: Player): number
	local last = getTimers(player).LastDamagedAt
	return if last > 0 then now() - last else math.huge
end

function PvPService:GetCarriedCount(player: Player): number
	return getTimers(player).CarriedCount
end

function PvPService:CanCollectCapsule(player: Player): (boolean, number)
	local t = getTimers(player)
	local ok = PvPRules.canCollectCapsule(PvPService:BuildState(player), now())
	return ok, math.max(0, t.ExitProtectedUntil - now())
end

function PvPService:TagBossCombat(player: Player)
	getTimers(player).BossTagUntil = now() + PvPConfig.BossCombatTagSeconds
end

-- True while PvP combat-tagged (not boss). Pauses enchantment regeneration.
function PvPService:IsCombatTagged(player: Player): boolean
	return now() < getTimers(player).CombatTagUntil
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
	-- General protection starts now. Killer protection (same start time) is set by RecordKill.
	local postDeathUntil = PvPRules.deathTimers(recent, n, PvPConfig)
	t.PostDeathProtectedUntil = postDeathUntil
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
			Carrying = "VULNERABLE: carrying capsules",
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
				t.RatingSnapshot = Loadout.rating(data)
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
					local t = getTimers(player)
					player:SetAttribute("CombatTagUntil", t.CombatTagUntil)
					-- Killer protection is stored on the killer; read it back for the victim's HUD.
					local killerUntil = 0
					local killerKills = killCooldowns[t.KilledByUserId]
					if t.KilledByUserId ~= 0 and killerKills then
						killerUntil = killerKills[player.UserId] or 0
					end
					if killerUntil <= now() then
						killerUntil = 0
					end
					player:SetAttribute("KillerProtectedUntil", killerUntil)
					player:SetAttribute("KillerName", if killerUntil > 0 then t.KilledByName else "")
				end
			end
		end
	end)
end

return PvPService
