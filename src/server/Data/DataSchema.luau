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
		WeaponLevels: { [string]: number }, -- owned weapons -> upgrade level (1-5)
		EquippedMelee: string?, -- v4 weapon slots (GearLogic.repair keeps them valid)
		EquippedRanged: string?,
		OwnedBackpacks: { [string]: boolean }, -- v2 (v4: backpack = mutant team loadout)
		EquippedBackpack: string, -- v2
		OwnedCarriers: { [string]: boolean }, -- v4 capsule carriers
		EquippedCarrier: string, -- v4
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
	-- v4 (final design)
	Carrier: { InFlight: { [string]: any } }, -- capsules being carried (restored after a crash/rejoin)
	Team: { string }, -- mutant ids in the backpack combat team (TeamLogic)
	Materials: { [string]: number }, -- evolution catalysts and crafting materials
	Tutorial: { Step: number, Done: boolean, Skipped: boolean },
	Settings: { [string]: any },
	Arena: { [string]: any }, -- ranked arena (RankLogic)
	Purchases: {
		Receipts: { [string]: number }, -- purchase id -> os.time() granted (receipt idempotency)
		Passes: { [string]: boolean }, -- cached game pass ownership (Roblox is the source of truth)
		Boosts: { Xp: number, Coins: number }, -- os.time() when each paid boost ends (0 = none)
	},
	PendingV4: boolean?, -- set by MIGRATIONS[4], cleared by the load pipeline after config-based upgrades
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
	4: final design: capsule carriers (OwnedCarriers, EquippedCarrier, Carrier.InFlight), backpack =
	     mutant Team, mutant SpeciesId/Level/Xp/Stage/Favorite/Origin/Production, Materials,
	     Tutorial, Settings, Arena, Purchases, Lab.LastIncomeAt, Collection.Index keyed by species id
]]
DataSchema.CURRENT_VERSION = 4

--[[
	Creates data for a brand new player.
	`starter` = { StartingCoins, StarterScientistRarity, StarterWeapons = {...}, StarterConsumables = {...},
	              StarterBackpack, StarterCarrier }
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
			EquippedMelee = starter.StarterWeapons[1],
			EquippedRanged = starter.StarterWeapons[2],
			OwnedBackpacks = { [starter.StarterBackpack] = true },
			EquippedBackpack = starter.StarterBackpack,
			OwnedCarriers = { [starter.StarterCarrier] = true },
			EquippedCarrier = starter.StarterCarrier,
		},
		Inventory = {
			Consumables = table.clone(starter.StarterConsumables or {}),
			Loot = {},
		},
		Enchantments = {},
		Lab = { UpgradeLevel = 1, LastIncomeAt = now },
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
		Carrier = { InFlight = {} },
		Team = {},
		Materials = {},
		Tutorial = { Step = 1, Done = false, Skipped = false },
		Settings = {
			ReducedMotion = false,
			MusicVolume = 0.5,
			SfxVolume = 0.8,
			CameraShake = true,
			DamageNumbers = true,
		},
		Arena = {
			Season = 1,
			Rp = 0,
			Mmr = 1000,
			PeakRp = 0,
			Wins = 0,
			Losses = 0,
			Draws = 0,
			Streak = 0,
			SeasonMatches = 0,
			Processed = {}, -- match id -> time applied (each result is applied exactly once)
			Recent = {}, -- { {Opponent = userId, At = time} } for anti-farming
			History = {}, -- archived seasons
			ClaimedRewards = {}, -- "season:title" -> true (cosmetic season titles, once each)
		},
		Purchases = { Receipts = {}, Passes = {}, Boosts = { Xp = 0, Coins = 0 } },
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

--[[
	v3 -> v4 (final design). Only ADDS containers and a flag. It never removes or changes coins,
	levels, mutants, scientists, stored capsules or owned gear.
	The parts that need config (carrier matching the old backpack capacity, mutant species ids,
	collection index by species id) run in the load pipeline when PendingV4 is true
	(see PlayerDataService.prepare / tests/DataSchema.spec.luau), then the flag is cleared.
]]
MIGRATIONS[4] = function(data: any)
	if type(data.Equipment) ~= "table" then
		data.Equipment = {}
	end
	data.PendingV4 = true
	if type(data.Team) ~= "table" then
		data.Team = {}
	end
	if type(data.Carrier) ~= "table" then
		data.Carrier = { InFlight = {} }
	end
	if type(data.Materials) ~= "table" then
		data.Materials = {}
	end
	if type(data.Lab) == "table" and type(data.Lab.LastIncomeAt) ~= "number" then
		data.Lab.LastIncomeAt = 0 -- 0 = no offline income for the time before this update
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
	-- v4
	OwnedCarriers = true,
	InFlight = true,
	Materials = true,
	Processed = true,
	ClaimedRewards = true,
	Receipts = true,
	Passes = true,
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
	if type(data.Equipment) == "table" and type(data.Equipment.EquippedCarrier) ~= "string" then
		data.Equipment.EquippedCarrier = nil -- CarrierLogic.repair sets the starter
	end
	if type(data.Lab) == "table" then
		data.Lab.LastIncomeAt = cleanNumber(data.Lab.LastIncomeAt, 0, 0, 1e12)
	end
	if type(data.Materials) == "table" then
		for id, count in data.Materials do
			if type(id) ~= "string" or type(count) ~= "number" or count ~= count or count <= 0 then
				data.Materials[id] = nil
			else
				data.Materials[id] = math.floor(math.min(count, 1e9))
			end
		end
	end
	if type(data.Arena) == "table" then
		local arena = data.Arena
		arena.Rp = math.floor(cleanNumber(arena.Rp, 0, 0, 1e7))
		arena.Mmr = cleanNumber(arena.Mmr, 1000, 0, 5000)
		arena.PeakRp = math.floor(cleanNumber(arena.PeakRp, arena.Rp, 0, 1e7))
		for _, field in { "Wins", "Losses", "Draws" } do
			arena[field] = math.floor(cleanNumber(arena[field], 0, 0, 1e7))
		end
		arena.Streak = math.floor(cleanNumber(arena.Streak, 0, -1e4, 1e4))
		arena.Season = math.floor(cleanNumber(arena.Season, 1, 1, 1e4))
		arena.SeasonMatches = math.floor(cleanNumber(arena.SeasonMatches, 0, 0, 1e7))
		for _, field in { "Processed", "History", "ClaimedRewards" } do
			if type(arena[field]) ~= "table" then
				arena[field] = {}
			end
		end
		-- Recent must be a clean array of { Opponent, At }
		local recent = {}
		if type(arena.Recent) == "table" then
			for _, entry: any in ipairs(arena.Recent) do
				if type(entry) == "table" and type(entry.Opponent) == "number" and type(entry.At) == "number" then
					table.insert(recent, { Opponent = entry.Opponent, At = entry.At })
				end
			end
		end
		arena.Recent = recent
	end
	if type(data.Settings) == "table" then
		data.Settings.MusicVolume = cleanNumber(data.Settings.MusicVolume, 0.5, 0, 1)
		data.Settings.SfxVolume = cleanNumber(data.Settings.SfxVolume, 0.8, 0, 1)
		for _, flag in { "ReducedMotion", "CameraShake", "DamageNumbers" } do
			if type(data.Settings[flag]) ~= "boolean" then
				data.Settings[flag] = flag ~= "ReducedMotion"
			end
		end
	end
	if type(data.Purchases) == "table" and type(data.Purchases.Boosts) == "table" then
		data.Purchases.Boosts.Xp = math.floor(cleanNumber(data.Purchases.Boosts.Xp, 0, 0, 1e10))
		data.Purchases.Boosts.Coins = math.floor(cleanNumber(data.Purchases.Boosts.Coins, 0, 0, 1e10))
	end
	if type(data.Tutorial) == "table" then
		data.Tutorial.Step = math.floor(cleanNumber(data.Tutorial.Step, 1, 1, 100))
		data.Tutorial.Done = data.Tutorial.Done == true
		data.Tutorial.Skipped = data.Tutorial.Skipped == true
	end
end

return DataSchema
