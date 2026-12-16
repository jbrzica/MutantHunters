--!strict
--[[
	LootTables
	==========
	Capsule RARITY weights per reward source and difficulty region (A = Outer, B = Inner, C = Deep).
	Every table lists all SEVEN rarities (Exotic included): every rarity stays possible everywhere.
	Weights are percentages and must add up to 100 (tests/WorldLogic.spec checks every table).

	Region tables already contain the "deeper = better" improvement, so world capsules use Luck = 1.
	Bosses may still add Luck on top (CombatConfig CapsuleLuck) because they are separate sources.

	"Exiled" is a FAMILY (origin), not a rarity: Exiled Eggs roll these same seven rarities.
	All values are PROVISIONAL (ZONE_BALANCE.md). Pure data: no Roblox APIs, no require.
]]

export type Weights = { [string]: number }

local LootTables = {}

LootTables.Order = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Exotic" } :: { string }

-- Ordinary natural capsules in the world (the brief's table).
LootTables.WorldCapsule = {
	A = { Common = 55, Uncommon = 27, Rare = 12, Epic = 4.5, Legendary = 1.2, Mythic = 0.27, Exotic = 0.03 },
	B = { Common = 40, Uncommon = 29, Rare = 20, Epic = 8, Legendary = 2.4, Mythic = 0.5, Exotic = 0.1 },
	C = { Common = 25, Uncommon = 28, Rare = 28, Epic = 13, Legendary = 4.8, Mythic = 1, Exotic = 0.2 },
} :: { [string]: Weights }

-- Capsules dropped by regular enemies: a bit worse than world capsules of the same region
-- (enemies are farmable; world capsules need exploring).
LootTables.EnemyDrop = {
	A = { Common = 60, Uncommon = 26, Rare = 10, Epic = 3, Legendary = 0.8, Mythic = 0.17, Exotic = 0.03 },
	B = { Common = 46, Uncommon = 29, Rare = 17, Epic = 6, Legendary = 1.6, Mythic = 0.33, Exotic = 0.07 },
	C = { Common = 32, Uncommon = 29, Rare = 25, Epic = 10, Legendary = 3.2, Mythic = 0.67, Exotic = 0.13 },
} :: { [string]: Weights }

-- The one capsule a guardian protects: better than the region's world capsules.
LootTables.Guardian = {
	A = { Common = 35, Uncommon = 30, Rare = 22, Epic = 9, Legendary = 3.2, Mythic = 0.65, Exotic = 0.15 },
	B = { Common = 22, Uncommon = 28, Rare = 28, Epic = 14, Legendary = 6, Mythic = 1.6, Exotic = 0.4 },
	C = { Common = 12, Uncommon = 24, Rare = 32, Epic = 20, Legendary = 9, Mythic = 2.4, Exotic = 0.6 },
} :: { [string]: Weights }

-- Mini-bosses (one table, they are not region-scaled).
LootTables.MiniBoss =
	{ Common = 15, Uncommon = 27, Rare = 30, Epic = 18, Legendary = 7.5, Mythic = 2, Exotic = 0.5 } :: Weights
-- Tier final bosses.
LootTables.Boss =
	{ Common = 8, Uncommon = 22, Rare = 32, Epic = 24, Legendary = 10.5, Mythic = 2.8, Exotic = 0.7 } :: Weights
-- Quest rewards that give a capsule (none in this version: quests give eggs/items; kept for future).
LootTables.Quest =
	{ Common = 30, Uncommon = 30, Rare = 25, Epic = 11, Legendary = 3.2, Mythic = 0.65, Exotic = 0.15 } :: Weights
-- Quest-linked parkour rewards (future: capsules at course ends).
LootTables.QuestParkour =
	{ Common = 25, Uncommon = 30, Rare = 28, Epic = 12, Legendary = 4, Mythic = 0.8, Exotic = 0.2 } :: Weights
-- Hidden exploration rewards (secret chambers).
LootTables.Hidden =
	{ Common = 20, Uncommon = 28, Rare = 30, Epic = 15, Legendary = 5.5, Mythic = 1.2, Exotic = 0.3 } :: Weights
-- World events (Experimental Capsule Crash, prepared): never a guaranteed Exotic.
LootTables.Event =
	{ Common = 30, Uncommon = 30, Rare = 24, Epic = 11, Legendary = 4, Mythic = 0.85, Exotic = 0.15 } :: Weights

-- Egg tables are in EggConfig (each egg type has its own rarity weights).

return LootTables
