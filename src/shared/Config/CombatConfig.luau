--!strict
--[[
	CombatConfig
	============
	Player health, weapons, armor, consumables, enemies and bosses.
	All damage is calculated on the SERVER from these numbers. The client never sends damage.
]]

export type WeaponInfo = {
	DisplayName: string,
	Kind: "Melee" | "Ranged",
	Damage: number,
	Cooldown: number, -- seconds between attacks
	Range: number, -- studs
	Color: { number },
	MaxLevel: number,
	DamagePerLevel: number, -- +12% per level above 1
	UpgradeBaseCost: number,
	UpgradeCostGrowth: number,
}

export type ArmorInfo = {
	DisplayName: string,
	BonusHealth: number,
	DamageReduction: number, -- 0.2 = takes 20% less damage
	Cost: number,
	MinLevel: number,
	Color: { number },
}

export type ConsumableInfo = {
	DisplayName: string,
	Cost: number,
	MaxStack: number,
	Cooldown: number,
	InstantHeal: number,
	HealPerSecond: number,
	HealDuration: number,
}

export type LootDrop = { ItemId: string, Chance: number, Min: number, Max: number }

export type EnemyInfo = {
	DisplayName: string,
	MaxHealth: number,
	Damage: number,
	AttackCooldown: number,
	AttackRange: number,
	AggroRange: number,
	LeashRange: number, -- how far from its spawn it will chase
	WalkSpeed: number,
	Xp: number,
	Coins: number,
	CapsuleDropChance: number,
	CapsuleLuck: number,
	Loot: { LootDrop },
	RespawnSeconds: number,
	Size: { number },
	Color: { number },
	RegionScaling: boolean?, -- false = not scaled by WorldConfig.RegionScaling (guardians/bosses)
	Guardian: boolean?, -- protects one capsule (WorldConfig.Guardians / CaveConfig.Guardians)
	Elite: boolean?, -- elite enemy: better material drops (MaterialConfig.Drops.Elite)
}

export type BossInfo = EnemyInfo & {
	BossKey: string,
	Tier: number,
	SlamDamage: number,
	SlamRadius: number,
	SlamInterval: number,
	SlamWarningSeconds: number,
	CapsuleDrops: number,
	ParticipationFraction: number, -- share of boss max health a player must deal to count as a participant
	Progression: boolean?, -- true = defeating it counts for tier unlocks (only final tier bosses)
	-- Optional second phase: below this health share the boss slams more often and harder.
	Phase2At: number?,
	Phase2SlamInterval: number?,
	Phase2DamageMultiplier: number?,
}

local CombatConfig = {}

CombatConfig.BaseHealth = 100
CombatConfig.HealthPerLevel = 2
CombatConfig.BaseWalkSpeed = 16
CombatConfig.RespawnSeconds = 5
CombatConfig.SafeZoneRegenPerSecond = 8 -- health regained per second in the hub when out of combat
CombatConfig.AttackTolerance = 0.85 -- server accepts attacks after 85% of the cooldown (network jitter)
CombatConfig.MeleeAngleDot = 0.25 -- target must be roughly in front (dot product of facing vs target)
CombatConfig.DamageCreditSeconds = 30 -- how long a hit counts toward kill credit

-- PvE combat state (CombatStateService). The open world has NO player-vs-player damage.
CombatConfig.CombatTagSeconds = 8 -- in combat this long after the last hit given/taken (loadout lock, team deploy)
CombatConfig.BossCombatTagSeconds = 20 -- boss fights keep you in combat longer

CombatConfig.Weapons = {
	ToxicMachete = {
		DisplayName = "Toxic Machete",
		Kind = "Melee",
		Damage = 18,
		Cooldown = 0.6,
		Range = 8,
		Color = { 120, 255, 80 },
		MaxLevel = 10,
		DamagePerLevel = 0.12,
		UpgradeBaseCost = 250,
		UpgradeCostGrowth = 1.6,
	},
	SporeBlaster = {
		DisplayName = "Spore Blaster",
		Kind = "Ranged",
		Damage = 11,
		Cooldown = 0.5,
		Range = 120,
		Color = { 255, 230, 60 },
		MaxLevel = 10,
		DamagePerLevel = 0.12,
		UpgradeBaseCost = 300,
		UpgradeCostGrowth = 1.6,
	},
} :: { [string]: WeaponInfo }

-- Weapons every player always owns (permanent, never lost on death)
CombatConfig.StarterWeapons = { "ToxicMachete", "SporeBlaster" }

CombatConfig.Armor = {
	None = {
		DisplayName = "No Armor",
		BonusHealth = 0,
		DamageReduction = 0,
		Cost = 0,
		MinLevel = 1,
		Color = { 150, 150, 150 },
	},
	ScrapVest = {
		DisplayName = "Scrap Vest",
		BonusHealth = 20,
		DamageReduction = 0.10,
		Cost = 600,
		MinLevel = 2,
		Color = { 140, 110, 80 },
	},
	HazmatSuit = {
		DisplayName = "Hazmat Suit",
		BonusHealth = 50,
		DamageReduction = 0.20,
		Cost = 3000,
		MinLevel = 6,
		Color = { 240, 220, 40 },
	},
} :: { [string]: ArmorInfo }

CombatConfig.ArmorOrder = { "None", "ScrapVest", "HazmatSuit" }

CombatConfig.Consumables = {
	Medkit = {
		DisplayName = "Medkit",
		Cost = 60,
		MaxStack = 10,
		Cooldown = 8,
		InstantHeal = 40,
		HealPerSecond = 0,
		HealDuration = 0,
	},
	RegenSerum = {
		DisplayName = "Regen Serum",
		Cost = 90,
		MaxStack = 10,
		Cooldown = 20,
		InstantHeal = 0,
		HealPerSecond = 5,
		HealDuration = 12,
	},
} :: { [string]: ConsumableInfo }

CombatConfig.ConsumableOrder = { "Medkit", "RegenSerum" }

-- Consumables new players start with
CombatConfig.StarterConsumables = { Medkit = 2 }

CombatConfig.Enemies = {
	-- Base stats are for the OUTER region; WorldLogic.scaleEnemy applies the region multiplier once.
	-- Tier 1 Outer (A)
	ToxicSlime = {
		DisplayName = "Toxic Slime",
		MaxHealth = 40,
		Damage = 5,
		AttackCooldown = 1.3,
		AttackRange = 5,
		AggroRange = 32,
		LeashRange = 60,
		WalkSpeed = 10,
		Xp = 10,
		Coins = 6,
		CapsuleDropChance = 0.18,
		CapsuleLuck = 1,
		Loot = { { ItemId = "MutantGoo", Chance = 0.6, Min = 1, Max = 2 } },
		RespawnSeconds = 18,
		Size = { 3.5, 2.5, 3.5 },
		Color = { 120, 220, 60 },
	},
	MutantRat = {
		DisplayName = "Mutant Rat",
		MaxHealth = 30,
		Damage = 4,
		AttackCooldown = 0.9,
		AttackRange = 4,
		AggroRange = 36,
		LeashRange = 70,
		WalkSpeed = 14,
		Xp = 9,
		Coins = 5,
		CapsuleDropChance = 0.15,
		CapsuleLuck = 1,
		Loot = { { ItemId = "MutantGoo", Chance = 0.5, Min = 1, Max = 1 } },
		RespawnSeconds = 16,
		Size = { 2, 1.6, 3.5 },
		Color = { 130, 110, 100 },
	},
	SporeCreature = {
		DisplayName = "Small Spore Creature",
		MaxHealth = 45,
		Damage = 6,
		AttackCooldown = 1.2,
		AttackRange = 5,
		AggroRange = 30,
		LeashRange = 60,
		WalkSpeed = 10,
		Xp = 11,
		Coins = 7,
		CapsuleDropChance = 0.2,
		CapsuleLuck = 1,
		Loot = {
			{ ItemId = "MutantGoo", Chance = 0.4, Min = 1, Max = 2 },
			{ ItemId = "SporeGland", Chance = 0.08, Min = 1, Max = 1 },
		},
		RespawnSeconds = 18,
		Size = { 3, 3, 3 },
		Color = { 200, 170, 90 },
	},
	-- Tier 1 Inner (B) (x1.8 health, x1.5 damage after region scaling)
	SporeBeast = {
		DisplayName = "Spore Beast",
		MaxHealth = 70,
		Damage = 8,
		AttackCooldown = 1.3,
		AttackRange = 6,
		AggroRange = 38,
		LeashRange = 70,
		WalkSpeed = 11,
		Xp = 14,
		Coins = 9,
		CapsuleDropChance = 0.22,
		CapsuleLuck = 1,
		Loot = {
			{ ItemId = "MutantGoo", Chance = 0.6, Min = 1, Max = 3 },
			{ ItemId = "SporeGland", Chance = 0.15, Min = 1, Max = 1 },
		},
		RespawnSeconds = 22,
		Size = { 4.5, 3.5, 5 },
		Color = { 150, 140, 60 },
	},
	RadioactiveStalker = {
		DisplayName = "Radioactive Stalker",
		MaxHealth = 55,
		Damage = 9,
		AttackCooldown = 1.1,
		AttackRange = 5,
		AggroRange = 44,
		LeashRange = 80,
		WalkSpeed = 13,
		Xp = 14,
		Coins = 9,
		CapsuleDropChance = 0.22,
		CapsuleLuck = 1,
		Loot = { { ItemId = "SporeGland", Chance = 0.18, Min = 1, Max = 1 } },
		RespawnSeconds = 22,
		Size = { 3, 4, 3 },
		Color = { 180, 255, 90 },
	},
	MutatedWolf = {
		DisplayName = "Mutated Wolf",
		MaxHealth = 60,
		Damage = 8,
		AttackCooldown = 1.0,
		AttackRange = 5,
		AggroRange = 42,
		LeashRange = 80,
		WalkSpeed = 15,
		Xp = 14,
		Coins = 9,
		CapsuleDropChance = 0.2,
		CapsuleLuck = 1,
		Loot = { { ItemId = "MutantGoo", Chance = 0.5, Min = 1, Max = 2 } },
		RespawnSeconds = 20,
		Size = { 3, 3, 5 },
		Color = { 110, 120, 90 },
	},
	-- Tier 1 Deep (C) (x3 health, x2.3 damage after region scaling)
	EliteSporeBeast = {
		DisplayName = "Elite Spore Beast",
		Elite = true,
		MaxHealth = 80,
		Damage = 9,
		AttackCooldown = 1.2,
		AttackRange = 7,
		AggroRange = 40,
		LeashRange = 70,
		WalkSpeed = 11,
		Xp = 18,
		Coins = 12,
		CapsuleDropChance = 0.25,
		CapsuleLuck = 1,
		Loot = {
			{ ItemId = "SporeGland", Chance = 0.3, Min = 1, Max = 2 },
			{ ItemId = "MutantGoo", Chance = 0.6, Min = 2, Max = 3 },
		},
		RespawnSeconds = 26,
		Size = { 5.5, 4.5, 6 },
		Color = { 120, 90, 50 },
	},
	ExperimentalGolem = {
		DisplayName = "Experimental Golem",
		MaxHealth = 110,
		Damage = 11,
		AttackCooldown = 1.8,
		AttackRange = 8,
		AggroRange = 34,
		LeashRange = 60,
		WalkSpeed = 9,
		Xp = 22,
		Coins = 15,
		CapsuleDropChance = 0.3,
		CapsuleLuck = 1,
		Loot = { { ItemId = "SporeGland", Chance = 0.35, Min = 1, Max = 2 } },
		RespawnSeconds = 30,
		Size = { 6, 7, 5 },
		Color = { 90, 100, 120 },
	},
	-- Guardians (not region-scaled; each protects one capsule)
	CapsuleGuardian = {
		DisplayName = "Capsule Guardian",
		MaxHealth = 450,
		Damage = 14,
		AttackCooldown = 1.4,
		AttackRange = 8,
		AggroRange = 34,
		LeashRange = 30,
		WalkSpeed = 11,
		Xp = 60,
		Coins = 50,
		CapsuleDropChance = 0, -- its reward is the guarded capsule
		CapsuleLuck = 1,
		Loot = { { ItemId = "SporeGland", Chance = 0.5, Min = 1, Max = 2 } },
		RespawnSeconds = 150,
		Size = { 5, 6, 5 },
		Color = { 60, 160, 200 },
		RegionScaling = false,
		Guardian = true,
	},
	CorruptedGuardian = {
		DisplayName = "Corrupted Guardian",
		MaxHealth = 800,
		Damage = 22,
		AttackCooldown = 1.4,
		AttackRange = 9,
		AggroRange = 36,
		LeashRange = 30,
		WalkSpeed = 11,
		Xp = 120,
		Coins = 100,
		CapsuleDropChance = 0,
		CapsuleLuck = 1,
		Loot = { { ItemId = "SporeGland", Chance = 0.8, Min = 1, Max = 3 } },
		RespawnSeconds = 180,
		Size = { 6, 7, 6 },
		Color = { 120, 40, 140 },
		RegionScaling = false,
		Guardian = true,
	},
	ContainmentGuardian = {
		DisplayName = "Containment Guardian",
		MaxHealth = 600,
		Damage = 16,
		AttackCooldown = 1.4,
		AttackRange = 8,
		AggroRange = 28,
		LeashRange = 22,
		WalkSpeed = 10,
		Xp = 90,
		Coins = 70,
		CapsuleDropChance = 0,
		CapsuleLuck = 1,
		Loot = { { ItemId = "SporeGland", Chance = 0.6, Min = 1, Max = 2 } },
		RespawnSeconds = 120,
		Size = { 5, 6, 5 },
		Color = { 200, 200, 220 },
		RegionScaling = false,
		Guardian = true,
	},
	-- Cave enemies (region comes from the cave layer)
	SludgeCrawler = {
		DisplayName = "Sludge Crawler",
		MaxHealth = 60,
		Damage = 8,
		AttackCooldown = 1.2,
		AttackRange = 6,
		AggroRange = 40,
		LeashRange = 70,
		WalkSpeed = 11,
		Xp = 15,
		Coins = 10,
		CapsuleDropChance = 0.25,
		CapsuleLuck = 1.2,
		Loot = {
			{ ItemId = "MutantGoo", Chance = 0.6, Min = 1, Max = 3 },
			{ ItemId = "SporeGland", Chance = 0.15, Min = 1, Max = 1 },
		},
		RespawnSeconds = 20,
		Size = { 4, 2.5, 5 },
		Color = { 90, 120, 40 },
	},
	TunnelLurker = {
		DisplayName = "Tunnel Lurker",
		MaxHealth = 60,
		Damage = 8,
		AttackCooldown = 1.1,
		AttackRange = 5,
		AggroRange = 30,
		LeashRange = 40,
		WalkSpeed = 13,
		Xp = 14,
		Coins = 9,
		CapsuleDropChance = 0.2,
		CapsuleLuck = 1,
		Loot = { { ItemId = "SporeGland", Chance = 0.2, Min = 1, Max = 1 } },
		RespawnSeconds = 24,
		Size = { 3, 2, 5 },
		Color = { 70, 70, 90 },
	},
	ExiledHusk = {
		DisplayName = "Exiled Husk",
		MaxHealth = 75,
		Damage = 9,
		AttackCooldown = 1.3,
		AttackRange = 6,
		AggroRange = 30,
		LeashRange = 40,
		WalkSpeed = 11,
		Xp = 18,
		Coins = 12,
		CapsuleDropChance = 0.25,
		CapsuleLuck = 1,
		Loot = { { ItemId = "SporeGland", Chance = 0.3, Min = 1, Max = 2 } },
		RespawnSeconds = 26,
		Size = { 3.5, 5, 3.5 },
		Color = { 150, 110, 200 },
	},
} :: { [string]: EnemyInfo }

CombatConfig.Bosses = {
	Tier1Boss = {
		BossKey = "Tier1Boss",
		Tier = 1,
		DisplayName = "The Rot King",
		MaxHealth = 1500,
		Damage = 20,
		AttackCooldown = 1.6,
		AttackRange = 10,
		AggroRange = 60,
		LeashRange = 45,
		WalkSpeed = 9,
		Xp = 400,
		Coins = 300,
		CapsuleDropChance = 1,
		CapsuleLuck = 3,
		Loot = {
			{ ItemId = "RotKingCrown", Chance = 1, Min = 1, Max = 1 },
			{ ItemId = "SporeGland", Chance = 1, Min = 2, Max = 4 },
		},
		RespawnSeconds = 300,
		Size = { 10, 9, 10 },
		Color = { 70, 40, 60 },
		SlamDamage = 30,
		SlamRadius = 16,
		SlamInterval = 8,
		SlamWarningSeconds = 1.5,
		CapsuleDrops = 3,
		ParticipationFraction = 0.05,
		RegionScaling = false,
		Progression = true, -- unlocks Tier 2 (with level 11)
		Phase2At = 0.5,
		Phase2SlamInterval = 5.5,
		Phase2DamageMultiplier = 1.3,
	},
	-- Tier 1 mini-boss (Inner region). Optional: never needed for tier unlocks.
	SporeMatriarch = {
		BossKey = "MiniBoss_SporeMatriarch",
		Tier = 1,
		DisplayName = "Spore Matriarch",
		MaxHealth = 900,
		Damage = 15,
		AttackCooldown = 1.5,
		AttackRange = 9,
		AggroRange = 45,
		LeashRange = 28,
		WalkSpeed = 10,
		Xp = 180,
		Coins = 150,
		CapsuleDropChance = 1,
		CapsuleLuck = 1,
		Loot = { { ItemId = "SporeGland", Chance = 1, Min = 2, Max = 3 } },
		RespawnSeconds = 240,
		Size = { 8, 7, 8 },
		Color = { 200, 120, 60 },
		SlamDamage = 22,
		SlamRadius = 13,
		SlamInterval = 9,
		SlamWarningSeconds = 1.6,
		CapsuleDrops = 2,
		ParticipationFraction = 0.08,
		RegionScaling = false,
		Progression = false,
	},
	-- Cave mini-boss (Forgotten Guardian's quest). Optional.
	ContainmentSentinel = {
		BossKey = "MiniBoss_ContainmentSentinel",
		Tier = 1,
		DisplayName = "Containment Sentinel",
		MaxHealth = 1200,
		Damage = 18,
		AttackCooldown = 1.5,
		AttackRange = 9,
		AggroRange = 40,
		LeashRange = 28,
		WalkSpeed = 10,
		Xp = 260,
		Coins = 220,
		CapsuleDropChance = 1,
		CapsuleLuck = 1,
		Loot = { { ItemId = "SporeGland", Chance = 1, Min = 2, Max = 4 } },
		RespawnSeconds = 240,
		Size = { 7, 9, 7 },
		Color = { 180, 180, 200 },
		SlamDamage = 24,
		SlamRadius = 14,
		SlamInterval = 8,
		SlamWarningSeconds = 1.5,
		CapsuleDrops = 2,
		ParticipationFraction = 0.08,
		RegionScaling = false,
		Progression = false,
		Phase2At = 0.4,
		Phase2SlamInterval = 6,
		Phase2DamageMultiplier = 1.2,
	},
	-- OPTIONAL major cave boss (Exiled Sanctum). Never required for tier unlocks.
	ExiledWarden = {
		BossKey = "CaveBoss_ExiledWarden",
		Tier = 1,
		DisplayName = "The Exiled Warden",
		MaxHealth = 2600,
		Damage = 22,
		AttackCooldown = 1.6,
		AttackRange = 10,
		AggroRange = 55,
		LeashRange = 40,
		WalkSpeed = 10,
		Xp = 600,
		Coins = 500,
		CapsuleDropChance = 1,
		CapsuleLuck = 1,
		Loot = { { ItemId = "SporeGland", Chance = 1, Min = 3, Max = 5 } },
		RespawnSeconds = 420,
		Size = { 10, 11, 10 },
		Color = { 120, 80, 200 },
		SlamDamage = 28,
		SlamRadius = 16,
		SlamInterval = 7,
		SlamWarningSeconds = 1.6,
		CapsuleDrops = 3,
		ParticipationFraction = 0.05,
		RegionScaling = false,
		Progression = false,
		Phase2At = 0.5,
		Phase2SlamInterval = 4.5,
		Phase2DamageMultiplier = 1.35,
	},
} :: { [string]: BossInfo }

-- v0.3: regular enemies spawn from enemy spawn MARKERS (WorldConfig.EnemyGroups / CaveConfig.EnemySpawns
-- in the greybox, tagged parts in an authored map). Each marker says which enemy and which region.

return CombatConfig
