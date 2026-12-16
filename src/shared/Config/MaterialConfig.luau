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

return MaterialConfig
