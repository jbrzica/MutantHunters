--!strict
--[[
	PvPConfig
	=========
	Rules for who may attack whom. Read by the pure PvPRules module (src/shared/Logic/PvPRules.luau).
	PvP is ALWAYS off in safe zones (the hub and all laboratories), regardless of these numbers.
]]

local PvPConfig = {}

PvPConfig.MinLevel = 5 -- both players must be at least this level
PvPConfig.MaxRatingRatio = 1.5 -- stronger / weaker combat rating must be <= this
PvPConfig.PostDeathProtectionSeconds = 180 -- cannot be attacked after dying
PvPConfig.SameTargetCooldownSeconds = 300 -- after killing someone you cannot attack them again for this long
PvPConfig.SafeZoneExitProtectionSeconds = 10 -- after leaving the hub: cannot attack, collect capsules, or be attacked
PvPConfig.CarryVulnerabilitySeconds = 60 -- still vulnerable this long after you stop carrying
PvPConfig.CombatTagSeconds = 15 -- after a valid PvP hit, both players stay vulnerable this long
PvPConfig.BossCombatTagSeconds = 20 -- after damaging a boss you are vulnerable this long

-- Spawn-camping protection: if a player dies this many times in the window, they get extra protection.
PvPConfig.SpawnCampDeathThreshold = 3
PvPConfig.SpawnCampWindowSeconds = 600
PvPConfig.SpawnCampExtraProtectionSeconds = 120

return PvPConfig
