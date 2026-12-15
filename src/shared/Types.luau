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
	Consumables: { [string]: number },
	Loot: { [string]: number },
	DefeatedBosses: { [string]: boolean },
	HireCost: number?,
	Rating: number,
}

return {}
