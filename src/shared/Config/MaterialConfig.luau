--!strict
--[[
	MaterialConfig
	==============
	The small set of earned crafting materials (final design: "a small set of earned materials and
	catalysts with clear uses, no 15 arbitrary currencies"). Saved in data.Materials[id] = count.

	  AdaptationGel  stage 1 -> 2 evolution (MutantConfig.Growth.Evolution[2])
	  ApexCore       stage 2 -> 3 evolution (MutantConfig.Growth.Evolution[3])

	Drops (rolled per rewarded player with LootRoller, same format as enemy Loot):
	  Normal - any regular enemy (small chance)
	  Elite  - enemies with Elite = true, and capsule guardians
	  Boss   - bosses and mini-bosses
	All of it is earned by playing; nothing here can be bought with Robux.
]]

local MaterialConfig = {}

MaterialConfig.Materials =
	{
		AdaptationGel = {
			DisplayName = "Adaptation Gel",
			Description = "Evolves a mutant to stage 2 (needs level 8).",
			MaxStack = 999,
			Color = { 90, 220, 170 },
		},
		ApexCore = {
			DisplayName = "Apex Core",
			Description = "Evolves a mutant to stage 3 (needs level 16).",
			MaxStack = 999,
			Color = { 255, 178, 40 },
		},
		-- Weapon upgrade materials, one per tier (CombatConfig.UpgradeMaterial). They drop in that tier's zone.
		BarkResin = {
			DisplayName = "Bark Resin",
			Description = "Upgrades Tier 1 weapons to level 3+.",
			MaxStack = 999,
			Color = { 160, 110, 60 },
		},
		SlagPlate = {
			DisplayName = "Slag Plate",
			Description = "Upgrades Tier 2 weapons to level 3+.",
			MaxStack = 999,
			Color = { 220, 120, 50 },
		},
		PrismShard = {
			DisplayName = "Prism Shard",
			Description = "Upgrades Tier 3 weapons to level 3+.",
			MaxStack = 999,
			Color = { 150, 200, 255 },
		},
		ZeroIsotope = {
			DisplayName = "Zero Isotope",
			Description = "Upgrades Tier 4 weapons to level 3+.",
			MaxStack = 999,
			Color = { 240, 90, 220 },
		},
	} :: { [string]: { DisplayName: string, Description: string, MaxStack: number, Color: { number } } }

MaterialConfig.Drops = {
	Normal = { { ItemId = "AdaptationGel", Chance = 0.04, Min = 1, Max = 1 } },
	Elite = {
		{ ItemId = "AdaptationGel", Chance = 0.4, Min = 1, Max = 1 },
		{ ItemId = "ApexCore", Chance = 0.03, Min = 1, Max = 1 },
	},
	Boss = {
		{ ItemId = "AdaptationGel", Chance = 1, Min = 2, Max = 3 },
		{ ItemId = "ApexCore", Chance = 0.5, Min = 1, Max = 1 },
	},
} :: { [string]: { { ItemId: string, Chance: number, Min: number, Max: number } } }

-- Weapon upgrade material drops: the material of the enemy's tier (CombatConfig.UpgradeMaterial[tier]).
MaterialConfig.TierDrops = {
	Normal = { Chance = 0.08, Min = 1, Max = 1 },
	Elite = { Chance = 0.5, Min = 1, Max = 2 },
	Boss = { Chance = 1, Min = 3, Max = 5 },
} :: { [string]: { Chance: number, Min: number, Max: number } }

return MaterialConfig
