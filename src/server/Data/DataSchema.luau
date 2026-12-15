--!strict
--[[
	DataSchema (pure logic)
	=======================
	The shape of a player's SAVED data, the default values for new players, and migrations for
	when the shape changes in a future update.

	HOW TO ADD A NEW SAVED FIELD
	  1. Add it to createDefault() below.
	  2. That's it for simple fields: reconcile() copies missing fields from the default into old saves.
	HOW TO RENAME / RESTRUCTURE A FIELD
	  1. Increase CURRENT_VERSION by 1.
	  2. Add a function to MIGRATIONS[newVersion] that converts the old shape to the new one.
	  Migrations run in order, so a very old save is upgraded step by step.

	Only plain data (strings, numbers, booleans, tables) can be saved. No Instances or Vector3s.
]]

export type PlayerData = {
	SchemaVersion: number,
	Coins: number,
	Level: number,
	Xp: number,
	Scientists: { [string]: any },
	Mutants: { [string]: any },
	StoredCapsules: { [string]: any },
	Equipment: {
		OwnedArmor: { [string]: boolean },
		EquippedArmor: string,
		WeaponLevels: { [string]: number },
		OwnedBackpacks: { [string]: boolean }, -- v2
		EquippedBackpack: string, -- v2
	},
	Inventory: { Consumables: { [string]: number }, Loot: { [string]: number } },
	Enchantments: { [string]: any }, -- v2: id -> { Id, Type, Level, AppliedTo, ObtainedAt, Source }
	Lab: { UpgradeLevel: number }, -- v2
	Progression: { HighestTierUnlocked: number }, -- v2 (tier unlock notification shown once)
	DefeatedBosses: { [string]: boolean },
	Quests: {
		Active: { [string]: any },
		Claimed: { [string]: boolean },
		LastClaimAt: { [string]: number },
		Completions: { [string]: number },
	}, -- v3
	Story: { [string]: { [string]: boolean } }, -- v3: Npcs, Clues, Chapters, Flags, Shortcuts, Titles, Discoveries
	Collection: { Eggs: { [string]: any }, Index: { [string]: number } }, -- v3: unopened eggs + hatch index
	Stats: { [string]: number },
	CreatedAt: number,
}

local DataSchema = {}

--[[
	Version history
	  1: v0.1 prototype
	  2: v0.2 backpacks (OwnedBackpacks, EquippedBackpack), Enchantments, Lab.UpgradeLevel,
	     Progression.HighestTierUnlocked, Stats.EnchantmentsFound
	  3: v0.3 world/cave storyline: Quests (Active, Claimed, LastClaimAt, Completions),
	     Story (Npcs, Clues, Chapters, Flags, Shortcuts, Titles, Discoveries),
	     Collection (Eggs, Index), Stats.QuestsCompleted, Stats.EggsHatched
]]
DataSchema.CURRENT_VERSION = 3

--[[
	Creates data for a brand new player.
	`starter` = { StartingCoins, StarterScientistRarity, StarterWeapons = {...}, StarterConsumables = {...},
	              StarterBackpack }
	`makeId` returns a unique string id (HttpService:GenerateGUID on the server).
]]
function DataSchema.createDefault(starter: any, makeId: () -> string, now: number): PlayerData
	local scientistId = makeId()
	local weaponLevels: { [string]: number } = {}
	for _, weaponId in starter.StarterWeapons do
		weaponLevels[weaponId] = 1
	end
	return {
		SchemaVersion = DataSchema.CURRENT_VERSION,
		Coins = starter.StartingCoins,
		Level = 1,
		Xp = 0,
		Scientists = {
			[scientistId] = { Id = scientistId, Rarity = starter.StarterScientistRarity, Level = 1, HiredAt = now },
		},
		Mutants = {},
		StoredCapsules = {},
		Equipment = {
			OwnedArmor = { None = true },
			EquippedArmor = "None",
			WeaponLevels = weaponLevels,
			OwnedBackpacks = { [starter.StarterBackpack] = true },
			EquippedBackpack = starter.StarterBackpack,
		},
		Inventory = {
			Consumables = table.clone(starter.StarterConsumables or {}),
			Loot = {},
		},
		Enchantments = {},
		Lab = { UpgradeLevel = 1 },
		Progression = { HighestTierUnlocked = 1 },
		DefeatedBosses = {},
		Quests = { Active = {}, Claimed = {}, LastClaimAt = {}, Completions = {} },
		Story = {
			Npcs = {},
			Clues = {},
			Chapters = { CH1 = true },
			Flags = {},
			Shortcuts = {},
			Titles = {},
			Discoveries = {},
		},
		Collection = { Eggs = {}, Index = {} },
		Stats = {
			CapsulesDeposited = 0,
			ResearchCompleted = 0,
			EnemiesKilled = 0,
			BossesKilled = 0,
			PlayerKills = 0,
			Deaths = 0,
			CapsulesLost = 0,
			EnchantmentsFound = 0,
			QuestsCompleted = 0,
			EggsHatched = 0,
		},
		CreatedAt = now,
	}
end

--[[
	Migrations: MIGRATIONS[n] upgrades data from version n-1 to version n.
	Example for a future version 2:
	  MIGRATIONS[2] = function(data)
	      data.Gems = 0
	  end
]]
local MIGRATIONS: { [number]: (any) -> () } = {}

--[[
	v1 -> v2 (backpacks, enchantments, lab level, progression info).
	Only creates the new containers. It never changes coins, level, XP, mutants, scientists, capsules
	or owned gear. The starter backpack itself is added by BackpackLogic.repair (which runs on every
	load), and EquippedBackpack is filled in by reconcile from the default data.
	Levels above the new MaxLevel (40) are lowered to 40 by ProgressionMath.clampProgress on load;
	nobody could reach that in the prototype.
]]
MIGRATIONS[2] = function(data: any)
	if type(data.Equipment) ~= "table" then
		data.Equipment = {}
	end
	if type(data.Equipment.OwnedBackpacks) ~= "table" then
		data.Equipment.OwnedBackpacks = {}
	end
	if type(data.Enchantments) ~= "table" then
		data.Enchantments = {}
	end
	if type(data.Lab) ~= "table" then
		data.Lab = { UpgradeLevel = 1 }
	end
	if type(data.Progression) ~= "table" then
		data.Progression = { HighestTierUnlocked = 1 }
	end
end

--[[
	v2 -> v3 (world + cave storyline). Only ADDS empty containers: no existing value is changed.
	Chapter 1 is unlocked by QuestLogic.repair (runs on every load), which also fixes broken entries.
]]
MIGRATIONS[3] = function(data: any)
	if type(data.Quests) ~= "table" then
		data.Quests = { Active = {}, Claimed = {}, LastClaimAt = {}, Completions = {} }
	end
	if type(data.Story) ~= "table" then
		data.Story = { Npcs = {}, Clues = {}, Chapters = {}, Flags = {}, Shortcuts = {}, Titles = {}, Discoveries = {} }
	end
	if type(data.Collection) ~= "table" then
		data.Collection = { Eggs = {}, Index = {} }
	end
end

-- Runs every needed migration. Returns (data, migratedFromVersion).
function DataSchema.migrate(data: any): (any, number)
	local from = tonumber(data.SchemaVersion) or 0
	local version = from
	while version < DataSchema.CURRENT_VERSION do
		version += 1
		local step = MIGRATIONS[version]
		if step then
			step(data)
		end
		data.SchemaVersion = version
	end
	return data, from
end

--[[
	Copies any field that exists in `default` but is missing in `data`.
	"Record" tables (Equipment, Inventory, Stats) are filled in recursively.
	Id-keyed maps (Mutants, Scientists, StoredCapsules, OwnedArmor, ...) are only copied when the whole
	map is missing; we never add default entries into an existing map, so items are never invented.
]]
local ID_MAPS = {
	Scientists = true,
	Mutants = true,
	StoredCapsules = true,
	OwnedArmor = true,
	OwnedBackpacks = true,
	Enchantments = true,
	DefeatedBosses = true,
	Consumables = true,
	Loot = true,
	WeaponLevels = true,
	-- v3 (quests / story / eggs): never invent entries in these maps
	Active = true,
	Claimed = true,
	LastClaimAt = true,
	Completions = true,
	Npcs = true,
	Clues = true,
	Chapters = true,
	Flags = true,
	Shortcuts = true,
	Titles = true,
	Discoveries = true,
	Eggs = true,
	Index = true,
}

local function deepClone(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for k, v in value do
		copy[k] = deepClone(v)
	end
	return copy
end
DataSchema.deepClone = deepClone

local function reconcileTable(target: any, default: any)
	for key, defaultValue in default do
		local current = target[key]
		if current == nil then
			target[key] = deepClone(defaultValue)
		elseif type(current) == "table" and type(defaultValue) == "table" and not ID_MAPS[key] then
			reconcileTable(current, defaultValue)
		end
	end
end

function DataSchema.reconcile(data: any, default: any): any
	reconcileTable(data, default)
	-- Starter weapons must always exist (players never lose permanent equipment).
	for weaponId, level in default.Equipment.WeaponLevels do
		if data.Equipment.WeaponLevels[weaponId] == nil then
			data.Equipment.WeaponLevels[weaponId] = level
		end
	end
	if not data.Equipment.OwnedArmor.None then
		data.Equipment.OwnedArmor.None = true
	end
	if not data.Equipment.OwnedArmor[data.Equipment.EquippedArmor] then
		data.Equipment.EquippedArmor = "None"
	end
	return data
end

-- Basic sanity limits for numbers loaded from storage (protects against corrupted values).
function DataSchema.sanitize(data: any)
	local function cleanNumber(value: any, fallback: number, min: number, max: number): number
		if type(value) ~= "number" or value ~= value then
			return fallback
		end
		return math.clamp(value, min, max)
	end
	data.Coins = math.floor(cleanNumber(data.Coins, 0, 0, 1e15))
	data.Level = math.floor(cleanNumber(data.Level, 1, 1, 1000))
	data.Xp = math.floor(cleanNumber(data.Xp, 0, 0, 1e12))
	if type(data.Lab) == "table" then
		data.Lab.UpgradeLevel = math.floor(cleanNumber(data.Lab.UpgradeLevel, 1, 1, 4))
	end
	if type(data.Progression) == "table" then
		data.Progression.HighestTierUnlocked = math.floor(cleanNumber(data.Progression.HighestTierUnlocked, 1, 1, 4))
	end
	if type(data.Equipment) == "table" and type(data.Equipment.EquippedBackpack) ~= "string" then
		data.Equipment.EquippedBackpack = nil -- BackpackLogic.repair sets the starter
	end
end

return DataSchema
