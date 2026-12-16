--!strict
--[[
	BiomeConfig
	===========
	The four progression tiers (biomes). All four are built (Stage E); Implemented = false would close a tier.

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
		Name = "Mutant Forest",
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
		Implemented = true,
		MaxWorldCapsules = 14,
		CapsuleSpawnInterval = 6,
		ZoneName = "Tier2",
		Color = { 200, 220, 40 },
	},
	[3] = {
		Tier = 3,
		Name = "Crystal Expanse",
		ValueMultiplier = 5,
		ResearchTimeMultiplier = 1.5,
		MinLevel = 21,
		RequiredBossKey = "Tier2Boss",
		BossKey = "Tier3Boss",
		Implemented = true,
		MaxWorldCapsules = 14,
		CapsuleSpawnInterval = 6,
		ZoneName = "Tier3",
		Color = { 150, 150, 170 },
	},
	[4] = {
		Tier = 4,
		Name = "Forbidden Summit",
		ValueMultiplier = 10,
		ResearchTimeMultiplier = 2,
		MinLevel = 31,
		RequiredBossKey = "Tier3Boss",
		BossKey = "Tier4Boss",
		Implemented = true,
		MaxWorldCapsules = 14,
		CapsuleSpawnInterval = 6,
		ZoneName = "Tier4",
		Color = { 90, 30, 140 },
	},
} :: { [number]: TierInfo }

BiomeConfig.MaxTier = 4

--[[
	Content per tier (Stage E). Every id here exists in CombatConfig (Config.spec checks it).
	Every rarity (Common ... Exotic) can appear in every tier; value scales with ValueMultiplier.

	  RegularEnemies   - ordinary enemies (at least three archetypes with different behaviours)
	  StrongEnemies    - elites
	  CapsuleGuardians - enemies that guard one reserved capsule each
	  RareCapsuleSpawns- number of special spawn points with extra luck (RareSpawnLuck)
	  ParkourChallenges- number of parkour routes in the tier
	  MiniBosses       - optional bosses (never needed for tier unlocks)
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
		Built = true,
		RegularEnemies = {
			"ToxicSlime",
			"MutantRat",
			"SporeCreature",
			"SporeBeast",
			"RadioactiveStalker",
			"MutatedWolf",
		},
		StrongEnemies = { "EliteSporeBeast", "ExperimentalGolem" },
		CapsuleGuardians = { "CapsuleGuardian", "CorruptedGuardian" },
		RareCapsuleSpawns = 1, -- the radio tower summit (luck 2.5)
		RareSpawnLuck = 2.5,
		ParkourChallenges = 1,
		MiniBosses = { "SporeMatriarch", "ContainmentSentinel" },
		FinalBoss = "Tier1Boss",
	},
	[2] = {
		Built = true,
		RegularEnemies = { "PipeCrawler", "SlagHound", "AcidSpitter" },
		StrongEnemies = { "VentBrute" },
		CapsuleGuardians = { "FurnaceSentry" },
		RareCapsuleSpawns = 1,
		RareSpawnLuck = 2.5,
		ParkourChallenges = 1,
		MiniBosses = { "SlagMatron", "CorrosionEngine" },
		FinalBoss = "Tier2Boss",
	},
	[3] = {
		Built = true,
		RegularEnemies = { "ShardSkitter", "GeodeRam", "PrismSniper" },
		StrongEnemies = { "LatticeKnight" },
		CapsuleGuardians = { "CrystalWarden" },
		RareCapsuleSpawns = 1,
		RareSpawnLuck = 2.75,
		ParkourChallenges = 1,
		MiniBosses = { "FacetStalker", "ResonantColossus" },
		FinalBoss = "Tier3Boss",
	},
	[4] = {
		Built = true,
		RegularEnemies = { "SummitHusk", "FrostRaptor", "StormCaster" },
		StrongEnemies = { "ZeroProwler" },
		CapsuleGuardians = { "ApexSentinel" },
		RareCapsuleSpawns = 1,
		RareSpawnLuck = 3,
		ParkourChallenges = 1,
		MiniBosses = { "RimeclawAlpha", "DesignatePrototype" },
		FinalBoss = "Tier4Boss",
	},
} :: { [number]: TierContent }

return BiomeConfig
