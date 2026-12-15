--[[
	Health (StarterCharacterScripts)

	Roblox automatically adds a script called "Health" to every character that
	slowly regenerates health. Because this script has the SAME NAME, Roblox uses
	this empty version instead, which disables the default regeneration.

	Health regeneration is handled by CombatService on the server instead
	(only inside safe zones, only when not in combat). See CombatConfig.SafeZoneRegenPerSecond.
]]
