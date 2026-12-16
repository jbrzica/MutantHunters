local DataSchema = require("../src/server/Data/DataSchema")
local BackpackLogic = require("../src/shared/Logic/BackpackLogic")
local EnchantLogic = require("../src/shared/Logic/EnchantLogic")
local ProgressionMath = require("../src/shared/Logic/ProgressionMath")
local EquipmentConfig = require("../src/shared/Config/EquipmentConfig")
local EnchantmentConfig = require("../src/shared/Config/EnchantmentConfig")
local ProgressionConfig = require("../src/shared/Config/ProgressionConfig")
local ResearchLogic = require("../src/shared/Logic/ResearchLogic")
local MutantLogic = require("../src/shared/Logic/MutantLogic")
local QuestLogic = require("../src/shared/Logic/QuestLogic")
local EggLogic = require("../src/shared/Logic/EggLogic")
local EconomyConfig = require("../src/shared/Config/EconomyConfig")
local QuestConfig = require("../src/shared/Config/QuestConfig")
local EggConfig = require("../src/shared/Config/EggConfig")
local MutantConfig = require("../src/shared/Config/MutantConfig")
local SpeciesConfig = require("../src/shared/Config/SpeciesConfig")
local CarrierLogic = require("../src/shared/Logic/CarrierLogic")
local TeamLogic = require("../src/shared/Logic/TeamLogic")
local GearLogic = require("../src/shared/Logic/GearLogic")
local RarityConfig = require("../src/shared/Config/RarityConfig")
local BiomeConfig = require("../src/shared/Config/BiomeConfig")
local CombatConfig = require("../src/shared/Config/CombatConfig")
local LoadPipeline = require("../src/server/Data/LoadPipeline")

local STARTER = {
	StartingCoins = 100,
	StarterScientistRarity = "Common",
	StarterWeapons = { "ToxicMachete", "SporeBlaster" },
	StarterConsumables = { Medkit = 2 },
	StarterBackpack = "T1_Pouch",
	StarterCarrier = "C1_Clip",
}

local DEPS = {
	DataSchema = DataSchema,
	BackpackLogic = BackpackLogic,
	CarrierLogic = CarrierLogic,
	EnchantLogic = EnchantLogic,
	ProgressionMath = ProgressionMath,
	ResearchLogic = ResearchLogic,
	MutantLogic = MutantLogic,
	QuestLogic = QuestLogic,
	EggLogic = EggLogic,
	TeamLogic = TeamLogic,
	GearLogic = GearLogic,
	RarityConfig = RarityConfig,
	BiomeConfig = BiomeConfig,
	CombatConfig = CombatConfig,
	EquipmentConfig = EquipmentConfig,
	EnchantmentConfig = EnchantmentConfig,
	ProgressionConfig = ProgressionConfig,
	EconomyConfig = EconomyConfig,
	QuestConfig = QuestConfig,
	EggConfig = EggConfig,
	MutantConfig = MutantConfig,
	SpeciesConfig = SpeciesConfig,
}

-- The REAL load pipeline (Data/LoadPipeline.luau), exactly as PlayerDataService runs it.
local function prepare(t: any, data: any): any
	LoadPipeline.run(data, DEPS, function()
		return DataSchema.createDefault(STARTER, t.idMaker("default"), 0)
	end)
	return data
end

-- A realistic v0.1 (schema version 1) save, exactly as the prototype stored it.
local function v1Save(): any
	return {
		SchemaVersion = 1,
		Coins = 12345,
		Level = 7,
		Xp = 321,
		Scientists = { s1 = { Id = "s1", Rarity = "Rare", Level = 4, HiredAt = 10 } },
		Mutants = {
			m1 = { Id = "m1", Species = "X", Rarity = "Epic", Tier = 1, Mutation = "Golden", Placed = true, Slot = 1 },
		},
		StoredCapsules = { c1 = { Id = "c1", Rarity = "Rare", Tier = 1, State = "STORED", StoredAt = 5 } },
		Equipment = {
			OwnedArmor = { None = true, ScrapVest = true },
			EquippedArmor = "ScrapVest",
			WeaponLevels = { ToxicMachete = 3, SporeBlaster = 2 },
		},
		Inventory = { Consumables = { Medkit = 4 }, Loot = { MutantGoo = 9 } },
		DefeatedBosses = { Tier1Boss = true },
		Stats = { CapsulesDeposited = 30, Deaths = 2 },
		CreatedAt = 1,
	}
end

return function(t)
	t.describe("DataSchema", function()
		t.it("new players get coins, one Common scientist and starter weapons", function()
			local d = DataSchema.createDefault(STARTER, t.idMaker("sci"), 1000)
			t.expect(d.SchemaVersion).toBe(DataSchema.CURRENT_VERSION)
			t.expect(d.Coins).toBe(100)
			local count = 0
			for id, s in d.Scientists do
				count += 1
				t.expect(s.Id).toBe(id)
				t.expect(s.Rarity).toBe("Common")
				t.expect(s.Level).toBe(1)
			end
			t.expect(count).toBe(1)
			t.expect(d.Equipment.WeaponLevels.ToxicMachete).toBe(1)
			t.expect(d.Equipment.EquippedArmor).toBe("None")
			t.expect(d.Inventory.Consumables.Medkit).toBe(2)
		end)
		t.it("reconcile adds missing fields without touching existing items", function()
			local default = DataSchema.createDefault(STARTER, t.idMaker("x"), 0)
			local old = {
				SchemaVersion = 1,
				Coins = 555,
				Level = 4,
				Xp = 10,
				Mutants = { m1 = { Id = "m1" } },
				Scientists = { s9 = { Id = "s9", Rarity = "Rare", Level = 3, HiredAt = 1 } },
			}
			DataSchema.reconcile(old, default)
			t.expect(old.Coins).toBe(555)
			t.expect(old.Mutants.m1.Id).toBe("m1")
			t.expect(old.Scientists.s9.Rarity).toBe("Rare")
			t.expect(old.Scientists.x1).toBeNil() -- no free starter scientist added to existing map
			t.expect(old.Stats.Deaths).toBe(0)
			t.expect(old.Equipment.WeaponLevels.SporeBlaster).toBe(1)
			t.expect(type(old.Inventory.Loot)).toBe("table")
		end)
		t.it("reconcile restores missing starter weapons and fixes invalid equipped armor", function()
			local default = DataSchema.createDefault(STARTER, t.idMaker("x"), 0)
			local old = DataSchema.createDefault(STARTER, t.idMaker("y"), 0)
			old.Equipment.WeaponLevels.SporeBlaster = nil
			old.Equipment.EquippedArmor = "HazmatSuit" -- not owned
			DataSchema.reconcile(old, default)
			t.expect(old.Equipment.WeaponLevels.SporeBlaster).toBe(1)
			t.expect(old.Equipment.EquippedArmor).toBe("None")
		end)
		t.it("reconcile does not share tables with the default", function()
			local default = DataSchema.createDefault(STARTER, t.idMaker("x"), 0)
			local a = { SchemaVersion = 1 }
			DataSchema.reconcile(a, default)
			a.Equipment.WeaponLevels.ToxicMachete = 9
			t.expect(default.Equipment.WeaponLevels.ToxicMachete).toBe(1)
		end)
		t.it("migrate upgrades version-less data to the current version", function()
			local d, from = DataSchema.migrate({ Coins = 5 })
			t.expect(from).toBe(0)
			t.expect(d.SchemaVersion).toBe(DataSchema.CURRENT_VERSION)
		end)
		t.it("schema version is 4 and new players get the starter backpack, carrier and empty enchantments", function()
			t.expect(DataSchema.CURRENT_VERSION).toBe(4)
			t.expect(DataSchema.createDefault(STARTER, t.idMaker("c"), 0).Equipment.EquippedCarrier).toBe("C1_Clip")
			local d = DataSchema.createDefault(STARTER, t.idMaker("n"), 0)
			t.expect(d.Equipment.OwnedBackpacks.T1_Pouch).toBe(true)
			t.expect(d.Equipment.EquippedBackpack).toBe("T1_Pouch")
			t.expect(next(d.Enchantments)).toBeNil()
			t.expect(d.Lab.UpgradeLevel).toBe(1)
			t.expect(d.Progression.HighestTierUnlocked).toBe(1)
		end)
		t.it("migrates a v1 save to the current version without losing or resetting anything", function()
			local d = prepare(t, v1Save())
			t.expect(d.SchemaVersion).toBe(DataSchema.CURRENT_VERSION)
			t.expect(d.Coins).toBe(12345)
			t.expect(d.Level).toBe(7)
			t.expect(d.Xp).toBe(321)
			t.expect(d.Scientists.s1.Level).toBe(4)
			t.expect(d.Mutants.m1.Mutation).toBe("Golden")
			t.expect(d.StoredCapsules.c1.State).toBe("STORED")
			t.expect(d.Equipment.EquippedArmor).toBe("ScrapVest")
			t.expect(d.Equipment.WeaponLevels.ToxicMachete).toBe(3)
			t.expect(d.Inventory.Consumables.Medkit).toBe(4)
			t.expect(d.DefeatedBosses.Tier1Boss).toBe(true)
			t.expect(d.Stats.CapsulesDeposited).toBe(30)
			-- new v2 fields
			t.expect(d.Equipment.OwnedBackpacks.T1_Pouch).toBe(true)
			t.expect(d.Equipment.EquippedBackpack).toBe("T1_Pouch")
			t.expect(BackpackLogic.getCapacity(d, EquipmentConfig)).toBe(1)
			t.expect(type(d.Enchantments)).toBe("table")
			t.expect(d.Lab.UpgradeLevel).toBe(1)
			t.expect(d.Progression.HighestTierUnlocked).toBe(1)
			t.expect(d.Stats.EnchantmentsFound).toBe(0)
		end)
		t.it("migrating twice changes nothing (idempotent)", function()
			local d = prepare(t, v1Save())
			d.Equipment.OwnedBackpacks.T1_Satchel = true
			d.Equipment.EquippedBackpack = "T1_Satchel"
			d.Enchantments.e1 = { Id = "e1", Type = "Swiftness", Level = 2, AppliedTo = "T1_Satchel" }
			prepare(t, d)
			t.expect(d.Equipment.EquippedBackpack).toBe("T1_Satchel")
			t.expect(d.Enchantments.e1.AppliedTo).toBe("T1_Satchel")
			t.expect(d.Coins).toBe(12345)
		end)
		t.it("v0.1 levels above the new max (40) become 40; XP above the next level is capped", function()
			local old = v1Save()
			old.Level = 55
			local d = prepare(t, old)
			t.expect(d.Level).toBe(40)
			local old2 = v1Save()
			old2.Xp = 1e9
			local d2 = prepare(t, old2)
			t.expect(d2.Level).toBe(7) -- never lowered
			t.expect(d2.Xp < ProgressionMath.xpToNext(7, ProgressionConfig)).toBeTruthy()
		end)
		t.it("corrupted v2 backpack/enchant/lab data is repaired, never wiped", function()
			local d = prepare(t, v1Save())
			d.Equipment.OwnedBackpacks = { T1_Rucksack = true, Fake = true }
			d.Equipment.EquippedBackpack = 42
			d.Lab.UpgradeLevel = "max"
			d.Enchantments.x = { Id = "x", Type = "Plating", Level = 2, AppliedTo = "Fake" }
			prepare(t, d)
			t.expect(d.Equipment.OwnedBackpacks.T1_Rucksack).toBe(true)
			t.expect(d.Equipment.OwnedBackpacks.T1_Pouch).toBe(true)
			t.expect(d.Equipment.OwnedBackpacks.Fake).toBeNil()
			t.expect(d.Equipment.EquippedBackpack).toBe("T1_Pouch")
			t.expect(d.Lab.UpgradeLevel).toBe(1)
			t.expect(d.Enchantments.x.AppliedTo).toBeNil()
			t.expect(d.Enchantments.x.Level).toBe(2)
		end)
		t.it("sanitize clamps corrupted numbers", function()
			local d = { Coins = 0 / 0, Level = -3, Xp = "lots" }
			DataSchema.sanitize(d)
			t.expect(d.Coins).toBe(0)
			t.expect(d.Level).toBe(1)
			t.expect(d.Xp).toBe(0)
		end)
		t.it("paid boost end times are repaired, and old v4 saves get the Boosts record", function()
			local d = DataSchema.createDefault(STARTER, t.idMaker("b"), 0)
			t.expect(d.Purchases.Boosts.Xp).toBe(0)
			d.Purchases.Boosts = nil
			DataSchema.reconcile(d, DataSchema.createDefault(STARTER, t.idMaker("c"), 0))
			t.expect(d.Purchases.Boosts.Coins).toBe(0)
			d.Purchases.Boosts.Xp = 0 / 0
			d.Purchases.Boosts.Coins = -5
			DataSchema.sanitize(d)
			t.expect(d.Purchases.Boosts.Xp).toBe(0)
			t.expect(d.Purchases.Boosts.Coins).toBe(0)
		end)
		t.it("migrates a v2 save to v3: adds empty quest/story/egg data, keeps everything else", function()
			local d = prepare(t, v1Save())
			d.SchemaVersion = 2
			d.Quests, d.Story, d.Collection = nil, nil, nil
			d.Coins = 777
			prepare(t, d)
			t.expect(d.SchemaVersion).toBe(DataSchema.CURRENT_VERSION)
			t.expect(d.Coins).toBe(777)
			t.expect(next(d.Quests.Active)).toBeNil()
			t.expect(next(d.Quests.Claimed)).toBeNil()
			t.expect(d.Story.Chapters.CH1).toBe(true) -- chapter 1 always unlocked
			t.expect(next(d.Collection.Eggs)).toBeNil()
			t.expect(d.Stats.QuestsCompleted).toBe(0)
		end)
		t.it("v3 quest data survives a reload and broken quest entries are repaired, not wiped", function()
			local d = prepare(t, v1Save())
			d.Quests.Claimed.Q1_ScatteredNotes = true
			d.Quests.Active.Q2_DeadTerminals = { AcceptedAt = 5, Progress = { 1, 99 }, Marks = {} }
			d.Quests.Active.Q_DoesNotExist = { AcceptedAt = 1, Progress = { 1 } }
			d.Story.Shortcuts.SC_ServiceLift = true
			d.Collection.Eggs.e1 = { Type = "EGG_MYSTERY_STARTER", ObtainedAt = 1 }
			d.Collection.Eggs.e2 = { Type = "EGG_REMOVED_TYPE", ObtainedAt = 1 }
			prepare(t, d)
			t.expect(d.Quests.Claimed.Q1_ScatteredNotes).toBe(true)
			t.expect(d.Quests.Active.Q2_DeadTerminals.Progress[1]).toBe(1)
			t.expect(d.Quests.Active.Q2_DeadTerminals.Progress[2]).toBe(3) -- clamped to the 3-step sequence
			t.expect(d.Quests.Active.Q_DoesNotExist).toBeNil()
			t.expect(d.Story.Shortcuts.SC_ServiceLift).toBe(true)
			t.expect(d.Collection.Eggs.e1.Type).toBe("EGG_MYSTERY_STARTER")
			t.expect(d.Collection.Eggs.e2).toBeNil()
		end)
	end)
end
