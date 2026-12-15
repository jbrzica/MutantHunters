--!strict
--[[
	LabConfig
	=========
	Laboratory upgrade levels (PREPARED, not purchasable yet).

	Every player's lab has a saved UpgradeLevel (1-4, starts at 1). Level 1 matches the values the
	game used before v0.2, so nothing changes for existing players.

	Currently USED by the game:  CapsuleStorage (deposit limit).
	Prepared for later (needs map changes to build extra pedestals/benches/rooms):
	  MutantDisplaySlots, ScientistSlots, Space.

	Other players can visit a lab only when the owner opens the door, and can never take anything
	from it (all lab contents live in the owner's saved data, not in the world).

	All level 2-4 numbers are PROVISIONAL.
	This module must stay "pure": no Roblox APIs, no require() calls.
]]

export type LabLevelInfo = {
	DisplayName: string,
	MutantDisplaySlots: number, -- pedestals that earn income
	ScientistSlots: number, -- research benches / max scientists
	CapsuleStorage: number, -- capsules waiting for research
	Space: number, -- floor size multiplier for a future bigger lab model (1 = current)
	UpgradeCost: number?, -- coins to reach this level from the previous one (nil for level 1)
	Requirements: { MinLevel: number, BossKey: string? },
}

local LabConfig = {}

LabConfig.MaxLevel = 4
-- Upgrades are not sold yet (no map support for extra pedestals). Flip only after MapBuilder supports it.
LabConfig.UpgradesEnabled = false

LabConfig.Levels = {
	[1] = {
		DisplayName = "Field Lab",
		MutantDisplaySlots = 8,
		ScientistSlots = 3,
		CapsuleStorage = 6,
		Space = 1,
		UpgradeCost = nil,
		Requirements = { MinLevel = 1 },
	},
	[2] = {
		DisplayName = "Research Lab",
		MutantDisplaySlots = 10,
		ScientistSlots = 4,
		CapsuleStorage = 10,
		Space = 1.25,
		UpgradeCost = 50000,
		Requirements = { MinLevel = 11, BossKey = "Tier1Boss" },
	},
	[3] = {
		DisplayName = "Advanced Lab",
		MutantDisplaySlots = 12,
		ScientistSlots = 5,
		CapsuleStorage = 14,
		Space = 1.5,
		UpgradeCost = 2000000,
		Requirements = { MinLevel = 21, BossKey = "Tier2Boss" },
	},
	[4] = {
		DisplayName = "Mega Lab",
		MutantDisplaySlots = 15,
		ScientistSlots = 6,
		CapsuleStorage = 20,
		Space = 2,
		UpgradeCost = 50000000,
		Requirements = { MinLevel = 31, BossKey = "Tier3Boss" },
	},
} :: { [number]: LabLevelInfo }

return LabConfig
