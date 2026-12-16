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

--[[
	Zone atmosphere (client only, AtmosphereController): a local Atmosphere and ColorCorrection that
	fade when you change zone. Index 0 = hub and safe areas. Colours are RGB 0-255.
	Density/Haze follow Roblox's Atmosphere properties; Tint/Saturation/Contrast follow
	ColorCorrectionEffect. Keep values subtle: readability first.
]]
export type AtmosphereInfo = {
	Density: number,
	Haze: number,
	Glare: number,
	Color: { number },
	Decay: { number },
	Tint: { number },
	Saturation: number,
	Contrast: number,
}
BiomeConfig.Atmosphere = {
	[0] = {
		Density = 0.265,
		Haze = 1.36,
		Glare = 0.09,
		Color = { 199, 210, 214 },
		Decay = { 106, 112, 125 },
		Tint = { 255, 249, 246 },
		Saturation = 0.12,
		Contrast = 0.018,
	},
	[1] = {
		Density = 0.33,
		Haze = 1.2,
		Glare = 0,
		Color = { 170, 205, 160 },
		Decay = { 80, 110, 80 },
		Tint = { 240, 255, 236 },
		Saturation = 0.1,
		Contrast = 0.04,
	},
	[2] = {
		Density = 0.4,
		Haze = 2,
		Glare = 0.2,
		Color = { 205, 190, 120 },
		Decay = { 120, 95, 60 },
		Tint = { 255, 246, 220 },
		Saturation = -0.05,
		Contrast = 0.06,
	},
	[3] = {
		Density = 0.3,
		Haze = 0.8,
		Glare = 0.6,
		Color = { 170, 200, 235 },
		Decay = { 110, 120, 170 },
		Tint = { 236, 244, 255 },
		Saturation = 0.08,
		Contrast = 0.05,
	},
	[4] = {
		Density = 0.36,
		Haze = 1.6,
		Glare = 0.3,
		Color = { 200, 210, 230 },
		Decay = { 90, 95, 120 },
		Tint = { 240, 244, 255 },
		Saturation = -0.1,
		Contrast = 0.08,
	},
} :: { [number]: AtmosphereInfo }

return BiomeConfig
