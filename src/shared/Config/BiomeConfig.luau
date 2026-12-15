--!strict
--[[
	BiomeConfig
	===========
	The four progression tiers (biomes). Only Tier 1 is built in the prototype.

	To ADD a new tier later:
	  1. Set Implemented = true for that tier.
	  2. Add its area + zone box in src/server/World/MapBuilder.luau and Config/MapLayout.luau.
	  3. Add species for that tier in MutantConfig.Species.
	  4. Add a boss in CombatConfig.Bosses with RequiredForTier pointing at the next tier.
	Nothing else needs to be rewritten: capsules, research and income all read ValueMultiplier from here.
]]

export type TierInfo = {
	Tier: number,
	Name: string,
	ValueMultiplier: number, -- multiplies mutant base income for capsules from this tier
	ResearchTimeMultiplier: number, -- higher tiers take longer to research
	MinLevel: number, -- player level needed to enter
	RequiredBossKey: string?, -- boss that must be defeated first (nil = none)
	BossKey: string?, -- this tier's boss
	Implemented: boolean,
	MaxWorldCapsules: number, -- natural capsules alive at once in this tier
	CapsuleSpawnInterval: number, -- seconds between spawn attempts
	ZoneName: string, -- must match a zone in MapLayout
	Color: { number }, -- UI color
}

local BiomeConfig = {}

BiomeConfig.Tiers = {
	[1] = {
		Tier = 1,
		Name = "Contaminated Forest",
		ValueMultiplier = 1,
		ResearchTimeMultiplier = 1,
		MinLevel = 1,
		RequiredBossKey = nil,
		BossKey = "Tier1Boss",
		Implemented = true,
		MaxWorldCapsules = 14,
		CapsuleSpawnInterval = 6,
		ZoneName = "Tier1",
		Color = { 120, 200, 60 },
	},
	[2] = {
		Tier = 2,
		Name = "Toxic Wasteland",
		ValueMultiplier = 2.2,
		ResearchTimeMultiplier = 1.25,
		MinLevel = 10,
		RequiredBossKey = "Tier1Boss",
		BossKey = "Tier2Boss",
		Implemented = false,
		MaxWorldCapsules = 14,
		CapsuleSpawnInterval = 6,
		ZoneName = "Tier2",
		Color = { 200, 220, 40 },
	},
	[3] = {
		Tier = 3,
		Name = "Underground Facility",
		ValueMultiplier = 5,
		ResearchTimeMultiplier = 1.5,
		MinLevel = 25,
		RequiredBossKey = "Tier2Boss",
		BossKey = "Tier3Boss",
		Implemented = false,
		MaxWorldCapsules = 14,
		CapsuleSpawnInterval = 6,
		ZoneName = "Tier3",
		Color = { 150, 150, 170 },
	},
	[4] = {
		Tier = 4,
		Name = "The Void",
		ValueMultiplier = 10,
		ResearchTimeMultiplier = 2,
		MinLevel = 45,
		RequiredBossKey = "Tier3Boss",
		BossKey = "Tier4Boss",
		Implemented = false,
		MaxWorldCapsules = 14,
		CapsuleSpawnInterval = 6,
		ZoneName = "Tier4",
		Color = { 90, 30, 140 },
	},
} :: { [number]: TierInfo }

BiomeConfig.MaxTier = 4

return BiomeConfig
