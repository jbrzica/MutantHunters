--!strict
--[[
	BiomeConfig
	===========
	The four progression tiers (biomes). Only Tier 1 is built in the prototype.

	Tier access (confirmed design): a player needs the tier's MinLevel (11 / 21 / 31, the first level
	of that tier's level band, see ProgressionConfig) AND the previous tier's final boss defeated.
	Equipment (including elite gear) and future Robux purchases never unlock a tier.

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
		ValueMultiplier = 2.5, -- final design: 1x / 2.5x / 5x / 10x
		ResearchTimeMultiplier = 1.25,
		MinLevel = 11,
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
		MinLevel = 21,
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
		MinLevel = 31,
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

--[[
	Planned content per tier (DEFINITIONS ONLY for Tiers 2-4; no worlds are built for them yet).
	Every rarity (Common ... Exotic) can appear in every tier; value scales with ValueMultiplier.
	Ids that do not exist in CombatConfig yet are placeholders (Built = false).

	  RegularEnemies   - common enemies
	  StrongEnemies    - tougher enemies
	  CapsuleGuardians - enemies that guard rare capsule spawns
	  RareCapsuleSpawns- number of special spawn points with extra luck (RareSpawnLuck)
	  ParkourChallenges- number of parkour routes with a reward capsule at the top
	  MiniBosses       - optional bosses
	  FinalBoss        - boss key required for the NEXT tier (matches Tiers[t].BossKey)
]]
export type TierContent = {
	Built: boolean,
	RegularEnemies: { string },
	StrongEnemies: { string },
	CapsuleGuardians: { string },
	RareCapsuleSpawns: number,
	RareSpawnLuck: number,
	ParkourChallenges: number,
	MiniBosses: { string },
	FinalBoss: string,
}

BiomeConfig.Content = {
	[1] = {
		Built = true, -- regular enemies, one parkour summit and the final boss exist; the rest is planned
		RegularEnemies = { "SludgeCrawler" },
		StrongEnemies = { "SporeBrute" }, -- planned
		CapsuleGuardians = { "MossWarden" }, -- planned
		RareCapsuleSpawns = 1, -- the parkour summit (luck 2.5)
		RareSpawnLuck = 2.5,
		ParkourChallenges = 1,
		MiniBosses = { "BloatQueen" }, -- planned
		FinalBoss = "Tier1Boss",
	},
	[2] = {
		Built = false,
		RegularEnemies = { "AcidSlug", "WastelandRat" },
		StrongEnemies = { "ToxicHulk" },
		CapsuleGuardians = { "BarrelGolem" },
		RareCapsuleSpawns = 3,
		RareSpawnLuck = 2.5,
		ParkourChallenges = 2,
		MiniBosses = { "SludgeTwins" },
		FinalBoss = "Tier2Boss",
	},
	[3] = {
		Built = false,
		RegularEnemies = { "LabDrone", "FailedSpecimen" },
		StrongEnemies = { "SecurityMech" },
		CapsuleGuardians = { "ContainmentWarden" },
		RareCapsuleSpawns = 3,
		RareSpawnLuck = 2.75,
		ParkourChallenges = 2,
		MiniBosses = { "ChiefScientistX" },
		FinalBoss = "Tier3Boss",
	},
	[4] = {
		Built = false,
		RegularEnemies = { "VoidWisp", "RiftStalker" },
		StrongEnemies = { "VoidColossus" },
		CapsuleGuardians = { "SingularityKeeper" },
		RareCapsuleSpawns = 4,
		RareSpawnLuck = 3,
		ParkourChallenges = 3,
		MiniBosses = { "EchoOfTheRotKing" },
		FinalBoss = "Tier4Boss",
	},
} :: { [number]: TierContent }

return BiomeConfig
