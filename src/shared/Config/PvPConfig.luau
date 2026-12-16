--!strict
--[[
	PvPConfig
	=========
	Rules for who may attack whom. Read by the pure PvPRules module (src/shared/Logic/PvPRules.luau).
	PvP is ALWAYS off in safe zones (the hub and all laboratories), regardless of these numbers.

	v0.2 values (confirmed by the developers): min level 3, 60 s general post-death protection,
	120 s protection against your last killer, 60 s combat tag, rating ratio 1.5 (provisionally kept).
]]

local PvPConfig = {}

PvPConfig.MinLevel = 3 -- both players must be at least this level
PvPConfig.MaxRatingRatio = 1.5 -- stronger / weaker combat rating must be <= this (provisional)

-- Both timers start at the moment of death and run at the same time.
PvPConfig.PostDeathProtectionSeconds = 60 -- nobody can attack you, and you cannot attack anybody
PvPConfig.KillerProtectionSeconds = 120 -- the player who killed you cannot attack you

PvPConfig.SafeZoneExitProtectionSeconds = 10 -- after leaving the hub: cannot attack, collect capsules, or be attacked
PvPConfig.CarryVulnerabilitySeconds = 60 -- still vulnerable this long after you stop carrying
PvPConfig.CombatTagSeconds = 60 -- after a valid PvP hit (both players) or dropping your last capsule
PvPConfig.BossCombatTagSeconds = 20 -- after damaging a boss you are vulnerable this long

-- Spawn-camping protection: if a player dies this many times in the window, they get extra protection.
PvPConfig.SpawnCampDeathThreshold = 3
PvPConfig.SpawnCampWindowSeconds = 600
PvPConfig.SpawnCampExtraProtectionSeconds = 120

--[[
	CAPSULE LOSS ON DEATH  --  PROVISIONAL, NOT A FINAL DESIGN DECISION
	------------------------------------------------------------------
	The developers have not decided how many unsecured (carried) capsules drop when you die.
	Supported policies (see Shared/Logic/CapsuleLossPolicy.luau):
	  "OneRandom"  - drop one randomly chosen carried capsule (TEMPORARY DEFAULT, matches v0.1
	                 behaviour where you could only carry one)
	  "Percentage" - drop Percent of the carried capsules, rounded with Rounding ("Up" | "Down" |
	                 "Nearest"); at least MinimumDrop capsules if you carried any
	  "All"        - drop every carried capsule

	KNOWN RISK of "OneRandom" with big backpacks: the capsules you keep stay in your backpack and you
	respawn in your lab, so dying can act as a cheap trip home. See DEVELOPMENT_LOG.md.
	SAFEGUARD: a death with no damage from an enemy or player in the last RecentDamageSeconds
	(reset button, an exploit that kills your own character) uses UnattributedDeathPolicy ("All").
	Disconnecting always drops ALL carried capsules (capsules are never saved).
]]
PvPConfig.DeathCapsuleLoss = {
	Policy = "OneRandom",
	Percent = 0.5,
	Rounding = "Up",
	MinimumDrop = 1,
	UnattributedDeathPolicy = "All",
	RecentDamageSeconds = 15,
}

return PvPConfig
