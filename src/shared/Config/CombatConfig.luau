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
	},
} :: { [string]: BossInfo }

-- How many of each enemy exist per tier (uses the enemy spawn points from the map)
CombatConfig.TierEnemies = {
	[1] = { EnemyId = "SludgeCrawler", Count = 8 },
}

return CombatConfig
