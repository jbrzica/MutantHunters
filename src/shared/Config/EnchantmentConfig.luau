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
-- Health regeneration enchantments pause while you are PvP combat-tagged (stops "unkillable" regen fights).
EnchantmentConfig.RegenPausedInPvPCombat = true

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
	SludgeCrawler = { Chance = 0.02, LevelWeights = { 85, 14, 1 } },
	Tier1Boss = { Chance = 0.6, LevelWeights = { 55, 37, 8 } },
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
