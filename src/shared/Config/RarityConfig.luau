--!strict
--[[
	RarityConfig
	============
	The seven capsule / mutant rarities.

	EDIT HERE to change:
	  - how often each rarity spawns in the world (Weight)
	  - how much income a mutant of that rarity makes (BaseIncome, coins per second, before multipliers)
	  - how long research takes (ResearchSeconds, before scientist speed)
	  - how much XP research gives (ResearchXp)

	Weights do NOT need to add up to 100. They are relative: chance = weight / sum of all weights.
	They currently add up to 100 so they read as percentages.

	Colors are {R, G, B} from 0 to 255 (plain numbers so automated tests can read this file).
	This module must stay "pure": no Roblox APIs, no require() calls.
]]

export type RarityId = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary" | "Mythic" | "Exotic"

export type RarityInfo = {
	Index: number, -- 1 = most common, 7 = rarest
	DisplayName: string,
	Weight: number, -- world spawn weight (percent)
	Color: { number },
	BaseIncome: number, -- coins per SECOND for a Normal Lv1 mutant from a Tier 1 capsule (UI shows per minute)
	ResearchSeconds: number, -- base research time with a 1.0 speed scientist
	ResearchXp: number, -- XP for finishing research
	CapsuleSize: number, -- size of the capsule part in studs
}

local RarityConfig = {}

-- Order from most common to rarest. Code loops over this list so the order is stable.
RarityConfig.Order = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Exotic" } :: { string }

RarityConfig.Rarities = {
	Common = {
		Index = 1,
		DisplayName = "Common",
		Weight = 55,
		Color = { 148, 160, 172 }, -- slate
		BaseIncome = 0.015,
		ResearchSeconds = 30,
		ResearchXp = 10,
		CapsuleSize = 1.6,
	},
	Uncommon = {
		Index = 2,
		DisplayName = "Uncommon",
		Weight = 27,
		Color = { 80, 210, 100 }, -- green
		BaseIncome = 0.025,
		ResearchSeconds = 60,
		ResearchXp = 20,
		CapsuleSize = 1.7,
	},
	Rare = {
		Index = 3,
		DisplayName = "Rare",
		Weight = 12,
		Color = { 60, 140, 255 }, -- blue
		BaseIncome = 0.045,
		ResearchSeconds = 120,
		ResearchXp = 45,
		CapsuleSize = 1.8,
	},
	Epic = {
		Index = 4,
		DisplayName = "Epic",
		Weight = 4.5,
		Color = { 160, 80, 240 }, -- purple
		BaseIncome = 0.08,
		ResearchSeconds = 240,
		ResearchXp = 100,
		CapsuleSize = 1.9,
	},
	Legendary = {
		Index = 5,
		DisplayName = "Legendary",
		Weight = 1.2,
		Color = { 255, 178, 40 }, -- amber
		BaseIncome = 0.15,
		ResearchSeconds = 480,
		ResearchXp = 250,
		CapsuleSize = 2.0,
	},
	Mythic = {
		Index = 6,
		DisplayName = "Mythic",
		Weight = 0.27,
		Color = { 215, 35, 55 }, -- crimson
		BaseIncome = 0.28,
		ResearchSeconds = 900,
		ResearchXp = 700,
		CapsuleSize = 2.2,
	},
	Exotic = {
		Index = 7,
		DisplayName = "Exotic",
		Weight = 0.03,
		Color = { 235, 60, 220 }, -- magenta (iridescent effect in UI/VFX)
		BaseIncome = 0.5,
		ResearchSeconds = 1800,
		ResearchXp = 2000,
		CapsuleSize = 2.4,
	},
} :: { [string]: RarityInfo }

--[[
	Luck makes rare results more likely.
	Each rarity's weight is multiplied by: luck ^ ((Index - 1) * LuckExponentPerStep)
	  luck = 1   -> no change
	  luck = 2   -> Exotic weight x ~8, Common weight unchanged
	See BALANCE.md for a worked example.
]]
RarityConfig.LuckExponentPerStep = 0.5

return RarityConfig
