--!strict
--[[
	PvPRules (pure logic)
	=====================
	Decides whether one player may attack another. PvPService builds a PvPState for each player and
	asks canAttack(). Keeping the rules here (with no Roblox code) means they are covered by tests.

	A player can only be attacked when ALL of these are true:
	  1. Both players are alive and outside safe zones (hub + labs are always safe).
	  2. Both players are at least PvPConfig.MinLevel.
	  3. The attacker has no safe-zone exit protection.
	  4. The victim has no exit protection and no post-death protection.
	  5. The victim is VULNERABLE: carrying a capsule, carried one in the last 60 s, recently fought
	     a boss, or is combat-tagged from a valid PvP fight.
	  6. Combat ratings are close: stronger / weaker <= PvPConfig.MaxRatingRatio (1.5).
	  7. The attacker did not kill this victim in the last 300 s (anti-farming).
]]

export type PvPState = {
	UserId: number,
	Alive: boolean,
	InSafeZone: boolean,
	Level: number,
	Rating: number,
	ExitProtectedUntil: number,
	PostDeathProtectedUntil: number,
	Carrying: boolean,
	LastCarryTime: number, -- last moment they were carrying (0 = never)
	CombatTagUntil: number,
	BossTagUntil: number,
	KillCooldowns: { [number]: number }, -- victim UserId -> time until which this player may not attack them
}

local PvPRules = {}

-- Human readable messages for each rejection reason (shown to the attacker).
PvPRules.Messages = {
	Self = "You cannot attack yourself.",
	AttackerDead = "You are dead.",
	TargetDead = "Target is already down.",
	AttackerInSafeZone = "PvP is disabled in safe zones.",
	TargetInSafeZone = "Target is in a safe zone.",
	AttackerLowLevel = "You must be level %d to fight players.",
	TargetLowLevel = "Target is below level %d and protected.",
	AttackerProtected = "You can't attack during safe-zone exit protection.",
	TargetExitProtected = "Target just left the safe zone and is protected.",
	TargetDeathProtected = "Target recently died and is protected.",
	TargetNotVulnerable = "Target is not carrying a capsule or in combat.",
	RatingGap = "Combat ratings are too far apart for a fair fight.",
	SameTargetCooldown = "You defeated this player recently. Find another target.",
} :: { [string]: string }

function PvPRules.ratingRatio(a: number, b: number): number
	local high = math.max(a, b)
	local low = math.min(a, b)
	if low <= 0 then
		return math.huge
	end
	return high / low
end

-- Returns (true, kind) if the player is protected right now. kind = "Exit" | "Death".
function PvPRules.isProtected(state: PvPState, now: number): (boolean, string?)
	if now < state.ExitProtectedUntil then
		return true, "Exit"
	end
	if now < state.PostDeathProtectedUntil then
		return true, "Death"
	end
	return false, nil
end

-- Returns (true, reason) if the player can be attacked by an eligible opponent.
function PvPRules.isVulnerable(state: PvPState, now: number, config: any): (boolean, string?)
	if state.Carrying then
		return true, "Carrying"
	end
	if state.LastCarryTime > 0 and now - state.LastCarryTime < config.CarryVulnerabilitySeconds then
		return true, "RecentlyCarried"
	end
	if now < state.BossTagUntil then
		return true, "BossCombat"
	end
	if now < state.CombatTagUntil then
		return true, "CombatTagged"
	end
	return false, nil
end

function PvPRules.canAttack(attacker: PvPState, victim: PvPState, now: number, config: any): (boolean, string)
	if attacker.UserId == victim.UserId then
		return false, "Self"
	end
	if not attacker.Alive then
		return false, "AttackerDead"
	end
	if not victim.Alive then
		return false, "TargetDead"
	end
	if attacker.InSafeZone then
		return false, "AttackerInSafeZone"
	end
	if victim.InSafeZone then
		return false, "TargetInSafeZone"
	end
	if attacker.Level < config.MinLevel then
		return false, "AttackerLowLevel"
	end
	if victim.Level < config.MinLevel then
		return false, "TargetLowLevel"
	end
	if now < attacker.ExitProtectedUntil then
		return false, "AttackerProtected"
	end
	if now < victim.ExitProtectedUntil then
		return false, "TargetExitProtected"
	end
	if now < victim.PostDeathProtectedUntil then
		return false, "TargetDeathProtected"
	end
	if not PvPRules.isVulnerable(victim, now, config) then
		return false, "TargetNotVulnerable"
	end
	if PvPRules.ratingRatio(attacker.Rating, victim.Rating) > config.MaxRatingRatio then
		return false, "RatingGap"
	end
	local cooldown = attacker.KillCooldowns[victim.UserId]
	if cooldown and now < cooldown then
		return false, "SameTargetCooldown"
	end
	return true, "Ok"
end

-- Exit protection blocks capsule pickup (so protection can't be used to loot safely).
function PvPRules.canCollectCapsule(state: PvPState, now: number): (boolean, string)
	if now < state.ExitProtectedUntil then
		return false, "ExitProtected"
	end
	return true, "Ok"
end

--[[
	Post-death protection length. If the player has died SpawnCampDeathThreshold or more times in the
	last SpawnCampWindowSeconds (including this death), they get extra protection.
	`deathTimes` must already include the current death.
]]
function PvPRules.postDeathProtectionSeconds(deathTimes: { number }, now: number, config: any): number
	local recent = 0
	for _, t in deathTimes do
		if now - t <= config.SpawnCampWindowSeconds then
			recent += 1
		end
	end
	local seconds = config.PostDeathProtectionSeconds
	if recent >= config.SpawnCampDeathThreshold then
		seconds += config.SpawnCampExtraProtectionSeconds
	end
	return seconds
end

return PvPRules
