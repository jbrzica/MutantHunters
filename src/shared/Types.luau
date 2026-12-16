--!strict
--[[
	Types
	=====
	Shared type definitions for data the server sends to the client (the "snapshot").
	The saved data shape lives in src/server/Data/DataSchema.luau.

	The client only ever receives a COPY of its own data for display. Changing it on the client
	does nothing: the server keeps the real data.
]]

export type ScientistView = {
	Id: string,
	Rarity: string,
	Level: number,
	Speed: number,
	Luck: number,
	Efficiency: number,
	UpgradeCost: number?, -- nil = max level
	ResearchingCapsuleId: string?,
}

export type MutantView = {
	Id: string,
	Species: string,
	Rarity: string,
	Tier: number,
	Mutation: string,
	Income: number,
	Placed: boolean,
	Slot: number?,
	SellValue: number,
	Family: string?, -- "Mystery" / "Exiled" for egg creatures (an origin, NOT a rarity)
	-- v4 (final design)
	SpeciesId: string,
	StageName: string, -- name of the current evolution form
	Role: string,
	Origin: string, -- "Standard" / "Exiled" (an origin tag, not a rarity)
	Level: number,
	Xp: number,
	XpToNext: number, -- 0 at max level
	Stage: number, -- 1..3
	Favorite: boolean,
	InTeam: boolean,
	TrainCost: number?, -- nil at max level
	EvolveText: string?, -- e.g. "Lv 8 + 3 Adaptation Gel + 1,500 coins"; nil when fully evolved
	EvolveReady: boolean,
}

export type CarrierView = {
	Id: string,
	DisplayName: string,
	Tier: number,
	Capacity: number,
	Cost: number,
	MinLevel: number,
	BossKey: string?,
	Owned: boolean,
	Equipped: boolean,
	BuyBlock: string?, -- why it can't be bought (nil = can buy)
}

export type IndexEntry = {
	SpeciesId: string,
	Discovered: boolean, -- false: shown as a silhouette, name hidden
	Name: string?, -- nil until discovered
	Role: string?,
	HomeTier: number,
	Origin: string, -- Exiled entries are listed as "???" until discovered
	Count: number,
}

-- v0.3 quest journal
export type QuestLineView = { Text: string, Done: boolean, Progress: number, Goal: number }
export type QuestView = {
	Id: string,
	Name: string,
	Summary: string,
	GiverName: string?,
	Ready: boolean, -- all objectives done: return to the giver
	Lines: { QuestLineView },
}
export type EggView = { Id: string, Type: string, Name: string, Family: string }
export type JournalView = {
	Quests: { QuestView },
	Completed: { string }, -- names of claimed story quests (never secrets)
	Clues: { string },
	Chapters: { string },
	Titles: { string },
	Eggs: { EggView },
	MaxEggs: number,
	SpeciesHatched: number, -- different egg creatures ever hatched (collection)
}

export type CapsuleView = {
	Id: string,
	Rarity: string,
	Tier: number,
	State: string,
	ScientistId: string?,
	FinishAt: number?, -- compare with workspace:GetServerTimeNow() on the client
	RemainingSeconds: number?,
	Blocked: string?,
}

-- v0.2: one entry per backpack in EquipmentConfig.BackpackOrder (owned or not, for the shop list).
export type BackpackView = {
	Id: string,
	DisplayName: string,
	Tier: number,
	Grade: string, -- "Standard" | "Elite"
	Capacity: number,
	EnchantSlots: number,
	Cost: number,
	MinLevel: number,
	BossKey: string?,
	Owned: boolean,
	Equipped: boolean,
	-- Why it can't be bought right now: nil (can buy) | "AlreadyOwned" | "Level" | "Boss" | "Coins"
	BuyBlock: string?,
	AppliedEnchantments: { string }, -- enchantment ids on this backpack
}

export type EnchantmentView = {
	Id: string,
	Type: string,
	Level: number,
	Name: string, -- "Swiftness II"
	Effect: string, -- "+6% move speed"
	AppliedTo: string?, -- backpack id or nil
}

export type TierView = {
	Tier: number,
	Name: string,
	MinLevel: number,
	RequiredBossKey: string?,
	LevelMet: boolean,
	BossMet: boolean,
	Implemented: boolean,
}

export type Snapshot = {
	Coins: number,
	Level: number,
	Xp: number,
	XpToNext: number,
	IncomePerSecond: number,
	MutantSlots: number,
	MaxStoredCapsules: number,
	MaxMutants: number,
	Scientists: { ScientistView },
	Mutants: { MutantView },
	StoredCapsules: { CapsuleView },
	EquippedArmor: string,
	OwnedArmor: { [string]: boolean },
	WeaponLevels: { [string]: number },
	EquippedMelee: string?,
	EquippedRanged: string?,
	Consumables: { [string]: number },
	Loot: { [string]: number },
	DefeatedBosses: { [string]: boolean },
	HireCost: number?,
	Rating: number, -- includes active enchantments
	-- v0.2 progression
	Tier: number, -- tier band of the current level (1-4)
	MaxLevel: number,
	Tiers: { TierView },
	-- v0.2 backpacks and enchantments
	EquippedBackpack: string,
	CarryCapacity: number,
	Backpacks: { BackpackView },
	Enchantments: { EnchantmentView },
	MaxEnchantments: number,
	ActiveBonuses: { string }, -- readable lines, e.g. "+6% move speed"
	-- v0.3 cave storyline
	Journal: JournalView,
	-- v4 (final design): mutant team, capsule carrier, materials, collection index
	Team: { string }, -- ordered mutant ids
	TeamCapacity: number, -- from the equipped backpack
	EquippedCarrier: string,
	Carriers: { CarrierView },
	Materials: { [string]: number },
	OfflineIncomeCapSeconds: number,
	Index: { IndexEntry },
	Settings: { [string]: any }, -- SettingsLogic.Schema keys
	Tutorial: { Step: number, Done: boolean, Skipped: boolean },
	Boosts: { Xp: number, Coins: number }, -- os.time() when each paid boost ends (0 = none)
	SnapshotTime: number, -- server os.time() when this snapshot was built (for boost countdowns)
	Passes: { [string]: boolean }, -- owned game passes (MonetizationConfig.Passes keys)
}

return {}
