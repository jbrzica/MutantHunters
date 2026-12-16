--!strict
--[[
	EnchantmentConfig
	=================
	Enchantments are separate inventory items that add a stat bonus to the backpack they are
	applied to. They never change backpack CAPACITY (that only comes from the backpack itself).

	Rules (confirmed by the developers):
	  - One enchantment slot per backpack for now (EquipmentConfig backpacks: EnchantSlots = 1).
	  - Only the CURRENTLY EQUIPPED backpack's enchantments are active.
	  - Enchantments can be moved between backpacks, only in a safe zone and out of combat.
	  - Obtained through gameplay (enemy and boss drops). Robux purchases are prepared but OFF.

	All numbers below are PROVISIONAL balance values.

	Each enchantment type:
	  DisplayName  - shown in the UI ("Swiftness II")
	  Stat         - which stat it changes (see EnchantLogic.Stats)
	  Values       - bonus for level I, II, III
	  Format       - "Percent" (0.05 = +5%) or "Flat" (+10 HP) or "PerSecond" (+1 HP/s)
	  DropWeight   - how likely this type is when an enchantment drops (relative)
	  RatingWeight - how much 1 unit of this bonus raises PvP combat rating (see CombatMath).
	                 MaxHealth and Armor are counted directly in effective health instead.

	This module must stay "pure": no Roblox APIs, no require() calls.
]]

export type EnchantTypeInfo = {
	DisplayName: string,
	Stat: string,
	Values: { number }, -- [1] = level I, [2] = level II, [3] = level III
	Format: "Percent" | "Flat" | "PerSecond",
	Description: string,
	DropWeight: number,
	RatingWeight: number,
	Color: { number },
}

export type DropTable = {
	Chance: number, -- 0..1 chance per kill (bosses: per rewarded participant)
	LevelWeights: { number }, -- relative weights for level I, II, III
}

local EnchantmentConfig = {}

EnchantmentConfig.MaxLevel = 3
EnchantmentConfig.LevelNames = { "I", "II", "III" }

-- Hard cap on owned enchantment items (keeps saves small; extra drops are converted to coins).
EnchantmentConfig.MaxOwned = 60
-- Coins paid instead when a drop happens but the inventory is full.
EnchantmentConfig.OverflowCoins = { 150, 600, 2500 }

-- Caps so stacking future sources can never break the game.
EnchantmentConfig.MaxBonusArmor = 0.15 -- extra damage reduction from enchantments (total armor is still capped at 0.9)
EnchantmentConfig.MaxBonusMoveSpeed = 0.15

EnchantmentConfig.Types = {
	Regeneration = {
		DisplayName = "Regeneration",
		Stat = "HealthRegen",
		Values = { 0.5, 1, 2 },
		Format = "PerSecond",
		Description = "Regenerate health everywhere (paused in PvP combat).",
		DropWeight = 10,
		RatingWeight = 0.03, -- +1 HP/s = +3% rating
		Color = { 90, 220, 120 },
	},
	Swiftness = {
		DisplayName = "Swiftness",
		Stat = "MoveSpeed",
		Values = { 0.03, 0.06, 0.10 },
		Format = "Percent",
		Description = "Move faster.",
		DropWeight = 10,
		RatingWeight = 0.5, -- +10% speed = +5% rating
		Color = { 120, 200, 255 },
	},
	Plating = {
		DisplayName = "Plating",
		Stat = "Armor",
		Values = { 0.02, 0.04, 0.07 },
		Format = "Percent",
		Description = "Take less damage.",
		DropWeight = 10,
		RatingWeight = 0, -- counted in effective health
		Color = { 180, 180, 200 },
	},
	Vitality = {
		DisplayName = "Vitality",
		Stat = "MaxHealth",
		Values = { 10, 20, 35 },
		Format = "Flat",
		Description = "More maximum health.",
		DropWeight = 10,
		RatingWeight = 0, -- counted in effective health
		Color = { 240, 80, 80 },
	},
	Haggler = {
		DisplayName = "Haggler",
		Stat = "LootValue",
		Values = { 0.10, 0.20, 0.35 },
		Format = "Percent",
		Description = "Loot sells for more.",
		DropWeight = 10,
		RatingWeight = 0,
		Color = { 240, 200, 60 },
	},
	Scholar = {
		DisplayName = "Scholar",
		Stat = "XpGain",
		Values = { 0.05, 0.10, 0.20 },
		Format = "Percent",
		Description = "Gain more XP.",
		DropWeight = 10,
		RatingWeight = 0,
		Color = { 120, 140, 255 },
	},
	Hunter = {
		DisplayName = "Hunter",
		Stat = "PvEDamage",
		Values = { 0.05, 0.10, 0.18 },
		Format = "Percent",
		Description = "More damage to enemies and bosses (not players).",
		DropWeight = 10,
		RatingWeight = 0, -- does not affect PvP
		Color = { 255, 140, 60 },
	},
	Medic = {
		DisplayName = "Medic",
		Stat = "Healing",
		Values = { 0.10, 0.20, 0.35 },
		Format = "Percent",
		Description = "Medkits and serums heal more.",
		DropWeight = 10,
		RatingWeight = 0.1, -- +35% healing = +3.5% rating
		Color = { 255, 120, 200 },
	},
	Investor = {
		DisplayName = "Investor",
		Stat = "MutantIncome",
		Values = { 0.03, 0.06, 0.10 },
		Format = "Percent",
		Description = "Your mutants earn more coins.",
		DropWeight = 6,
		RatingWeight = 0,
		Color = { 80, 230, 200 },
	},
} :: { [string]: EnchantTypeInfo }

-- UI order
EnchantmentConfig.TypeOrder = {
	"Regeneration",
	"Swiftness",
	"Plating",
	"Vitality",
	"Haggler",
	"Scholar",
	"Hunter",
	"Medic",
	"Investor",
} :: { string }

-- Which equipment slot each enchantment fits. Only backpacks have enchant slots in this version.
EnchantmentConfig.CompatibleSlots = { Backpack = true } :: { [string]: boolean }

--[[
	Drop tables, keyed by enemy id or boss key (CombatConfig.Enemies / CombatConfig.Bosses).
	Enemies: one roll for the player who gets kill credit.
	Bosses: one roll for EVERY rewarded participant.
]]
EnchantmentConfig.Drops = {
	-- Regular enemies (keyed by enemy id). Deeper regions use stronger enemy types with better odds.
	SludgeCrawler = { Chance = 0.02, LevelWeights = { 85, 14, 1 } },
	ToxicSlime = { Chance = 0.01, LevelWeights = { 90, 10, 0 } },
	MutantRat = { Chance = 0.01, LevelWeights = { 90, 10, 0 } },
	SporeCreature = { Chance = 0.015, LevelWeights = { 88, 12, 0 } },
	SporeBeast = { Chance = 0.025, LevelWeights = { 82, 16, 2 } },
	RadioactiveStalker = { Chance = 0.025, LevelWeights = { 82, 16, 2 } },
	MutatedWolf = { Chance = 0.035, LevelWeights = { 75, 22, 3 } },
	EliteSporeBeast = { Chance = 0.04, LevelWeights = { 72, 24, 4 } },
	ExperimentalGolem = { Chance = 0.05, LevelWeights = { 70, 25, 5 } },
	TunnelLurker = { Chance = 0.03, LevelWeights = { 80, 18, 2 } },
	ExiledHusk = { Chance = 0.04, LevelWeights = { 74, 23, 3 } },
	-- Guardians (their main reward is the guarded capsule)
	CapsuleGuardian = { Chance = 0.08, LevelWeights = { 75, 22, 3 } },
	CorruptedGuardian = { Chance = 0.12, LevelWeights = { 65, 30, 5 } },
	ContainmentGuardian = { Chance = 0.12, LevelWeights = { 65, 30, 5 } },
	-- Bosses (keyed by BossKey)
	Tier1Boss = { Chance = 0.6, LevelWeights = { 55, 37, 8 } },
	MiniBoss_SporeMatriarch = { Chance = 0.3, LevelWeights = { 65, 30, 5 } },
	MiniBoss_ContainmentSentinel = { Chance = 0.35, LevelWeights = { 62, 32, 6 } },
	CaveBoss_ExiledWarden = { Chance = 0.5, LevelWeights = { 55, 37, 8 } },
	-- Tiers 2-4 (Stage E): better level odds the higher the tier
	PipeCrawler = { Chance = 0.025, LevelWeights = { 70, 26, 4 } },
	SlagHound = { Chance = 0.03, LevelWeights = { 70, 26, 4 } },
	AcidSpitter = { Chance = 0.03, LevelWeights = { 70, 26, 4 } },
	VentBrute = { Chance = 0.06, LevelWeights = { 60, 33, 7 } },
	FurnaceSentry = { Chance = 0.14, LevelWeights = { 55, 37, 8 } },
	ShardSkitter = { Chance = 0.03, LevelWeights = { 60, 33, 7 } },
	GeodeRam = { Chance = 0.035, LevelWeights = { 60, 33, 7 } },
	PrismSniper = { Chance = 0.035, LevelWeights = { 60, 33, 7 } },
	LatticeKnight = { Chance = 0.07, LevelWeights = { 50, 40, 10 } },
	CrystalWarden = { Chance = 0.16, LevelWeights = { 45, 42, 13 } },
	SummitHusk = { Chance = 0.035, LevelWeights = { 50, 40, 10 } },
	FrostRaptor = { Chance = 0.04, LevelWeights = { 50, 40, 10 } },
	StormCaster = { Chance = 0.04, LevelWeights = { 50, 40, 10 } },
	ZeroProwler = { Chance = 0.08, LevelWeights = { 40, 45, 15 } },
	ApexSentinel = { Chance = 0.18, LevelWeights = { 35, 47, 18 } },
	Tier2Boss = { Chance = 0.65, LevelWeights = { 45, 42, 13 } },
	Tier3Boss = { Chance = 0.7, LevelWeights = { 35, 47, 18 } },
	Tier4Boss = { Chance = 0.75, LevelWeights = { 25, 50, 25 } },
	MiniBoss_SlagMatron = { Chance = 0.35, LevelWeights = { 58, 34, 8 } },
	MiniBoss_CorrosionEngine = { Chance = 0.35, LevelWeights = { 58, 34, 8 } },
	MiniBoss_FacetStalker = { Chance = 0.4, LevelWeights = { 48, 40, 12 } },
	MiniBoss_ResonantColossus = { Chance = 0.4, LevelWeights = { 48, 40, 12 } },
	MiniBoss_RimeclawAlpha = { Chance = 0.45, LevelWeights = { 38, 46, 16 } },
	MiniBoss_DesignatePrototype = { Chance = 0.45, LevelWeights = { 38, 46, 16 } },
} :: { [string]: DropTable }

--[[
	Robux purchases: PREPARED BUT DISABLED. Do not enable without:
	  - a MonetizationService with idempotent ProcessReceipt handling saved in player data,
	  - the owners' approval of prices,
	  - checking that no product bypasses progression gates.
]]
EnchantmentConfig.RobuxPurchasesEnabled = false
EnchantmentConfig.RobuxProducts = {} :: { [string]: { ProductId: number, Type: string, Level: number } }

return EnchantmentConfig
