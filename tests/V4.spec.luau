-- Final-design (schema v4) rules: data migration, capsule carrier, mutant team, growth, species.
local DataSchema = require("../src/server/Data/DataSchema")
local LoadPipeline = require("../src/server/Data/LoadPipeline")
local BackpackLogic = require("../src/shared/Logic/BackpackLogic")
local CarrierLogic = require("../src/shared/Logic/CarrierLogic")
local TeamLogic = require("../src/shared/Logic/TeamLogic")
local GearLogic = require("../src/shared/Logic/GearLogic")
local CombatConfigForGear = require("../src/shared/Config/CombatConfig")
local MutantLogic = require("../src/shared/Logic/MutantLogic")
local MutantGrowth = require("../src/shared/Logic/MutantGrowth")
local EconomyMath = require("../src/shared/Logic/EconomyMath")
local MaterialConfig = require("../src/shared/Config/MaterialConfig")
local EnchantLogic = require("../src/shared/Logic/EnchantLogic")
local ProgressionMath = require("../src/shared/Logic/ProgressionMath")
local ResearchLogic = require("../src/shared/Logic/ResearchLogic")
local QuestLogic = require("../src/shared/Logic/QuestLogic")
local EggLogic = require("../src/shared/Logic/EggLogic")
local EquipmentConfig = require("../src/shared/Config/EquipmentConfig")
local EnchantmentConfig = require("../src/shared/Config/EnchantmentConfig")
local ProgressionConfig = require("../src/shared/Config/ProgressionConfig")
local EconomyConfig = require("../src/shared/Config/EconomyConfig")
local QuestConfig = require("../src/shared/Config/QuestConfig")
local EggConfig = require("../src/shared/Config/EggConfig")
local MutantConfig = require("../src/shared/Config/MutantConfig")
local SpeciesConfig = require("../src/shared/Config/SpeciesConfig")
local RarityConfig = require("../src/shared/Config/RarityConfig")
local BiomeConfig = require("../src/shared/Config/BiomeConfig")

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
	CombatConfig = CombatConfigForGear,
	EquipmentConfig = EquipmentConfig,
	EnchantmentConfig = EnchantmentConfig,
	ProgressionConfig = ProgressionConfig,
	EconomyConfig = EconomyConfig,
	QuestConfig = QuestConfig,
	EggConfig = EggConfig,
	MutantConfig = MutantConfig,
	SpeciesConfig = SpeciesConfig,
}

local function load(t: any, data: any): any
	LoadPipeline.run(data, DEPS, function()
		return DataSchema.createDefault(STARTER, t.idMaker("default"), 0)
	end)
	return data
end

-- A realistic v3 save (before the final design): capsule backpack, name-based species.
local function v3Save(): any
	return {
		SchemaVersion = 3,
		Coins = 50000,
		Level = 14,
		Xp = 10,
		Scientists = { s1 = { Id = "s1", Rarity = "Common", Level = 2, HiredAt = 1 } },
		Mutants = {
			m1 = {
				Id = "m1",
				Species = "Sludge Rat",
				Rarity = "Rare",
				Tier = 1,
				Mutation = "Normal",
				BaseIncome = 8,
				Placed = true,
				Slot = 1,
				CreatedAt = 1,
			},
			m2 = {
				Id = "m2",
				Species = "Exiled Lumenwing",
				Rarity = "Mythic",
				Tier = 1,
				Mutation = "Void",
				BaseIncome = 300,
				Placed = false,
				CreatedAt = 2,
			},
			m3 = {
				Id = "m3",
				Species = "Totally Unknown",
				Rarity = "Common",
				Tier = 2,
				Mutation = "Normal",
				BaseIncome = 2,
				Placed = false,
				CreatedAt = 3,
			},
		},
		StoredCapsules = { c1 = { Id = "c1", Rarity = "Epic", Tier = 1, State = "STORED", StoredAt = 5 } },
		Equipment = {
			OwnedArmor = { None = true },
			EquippedArmor = "None",
			WeaponLevels = { ToxicMachete = 2, SporeBlaster = 1 },
			OwnedBackpacks = { T1_Pouch = true, T1_Rucksack = true, T2_EliteHauler = true },
			EquippedBackpack = "T1_Rucksack",
		},
		Inventory = { Consumables = {}, Loot = {} },
		Enchantments = {},
		Lab = { UpgradeLevel = 2 },
		Progression = { HighestTierUnlocked = 2 },
		DefeatedBosses = { Tier1Boss = true },
		Collection = { Eggs = {}, Index = { ["Sludge Rat"] = 2, ["Acid Newt"] = 1, ["Spore Toad"] = 1 } },
		Stats = { CapsulesDeposited = 4 },
		CreatedAt = 1,
	}
end

return function(t)
	t.describe("V4 migration", function()
		t.it("upgrades a v3 save without losing coins, mutants, capsules or gear", function()
			local d = load(t, v3Save())
			t.expect(d.SchemaVersion).toBe(4)
			t.expect(d.Coins).toBe(50000)
			t.expect(d.Level).toBe(14)
			t.expect(d.StoredCapsules.c1.Rarity).toBe("Epic")
			t.expect(d.Mutants.m1 ~= nil and d.Mutants.m2 ~= nil and d.Mutants.m3 ~= nil).toBeTruthy()
			t.expect(d.Equipment.OwnedBackpacks.T1_Rucksack).toBe(true)
			t.expect(d.Equipment.OwnedBackpacks.T2_EliteHauler).toBe(true)
			t.expect(d.PendingV4).toBeNil()
		end)
		t.it("grants carriers matching the OLD capsule capacity of every owned backpack", function()
			local d = load(t, v3Save())
			-- old T2 elite carried 7 capsules -> a 7-slot carrier, equipped (the biggest)
			t.expect(d.Equipment.EquippedCarrier).toBe("C3_Cradle")
			t.expect(CarrierLogic.getCapacity(d, EquipmentConfig)).toBe(7)
			t.expect(d.Equipment.OwnedCarriers.C1_Rig).toBe(true) -- from the 3-slot Rucksack
			t.expect(d.Equipment.OwnedCarriers.C1_Clip).toBe(true)
		end)
		t.it("maps old species names to species ids and keeps level/stage defaults", function()
			local d = load(t, v3Save())
			t.expect(d.Mutants.m1.SpeciesId).toBe("RIDGECRAWLER")
			t.expect(d.Mutants.m1.LegacyName).toBe("Sludge Rat")
			t.expect(d.Mutants.m1.Species).toBe("Ridgecrawler")
			t.expect(d.Mutants.m2.SpeciesId).toBe("NULLWING")
			t.expect(d.Mutants.m2.Origin).toBe("Exiled")
			t.expect(d.Mutants.m3.SpeciesId).toBe(SpeciesConfig.TierPools[2][1]) -- unknown -> same tier
			for _, m in d.Mutants do
				t.expect(m.Level).toBe(1)
				t.expect(m.Stage).toBe(1)
				t.expect(m.Favorite).toBe(false)
			end
			-- rarity, tier and mutation never change
			t.expect(d.Mutants.m2.Rarity).toBe("Mythic")
			t.expect(d.Mutants.m2.Mutation).toBe("Void")
		end)
		t.it("collection index becomes keyed by species id (counts merged)", function()
			local d = load(t, v3Save())
			t.expect(d.Collection.Index.RIDGECRAWLER).toBe(2)
			t.expect(d.Collection.Index.LUMIFIN).toBe(2) -- Acid Newt + Spore Toad
			t.expect(d.Collection.Index["Sludge Rat"]).toBeNil()
		end)
		t.it("running the pipeline again changes nothing (idempotent)", function()
			local d = load(t, v3Save())
			local before = DataSchema.deepClone(d)
			load(t, d)
			t.expect(d.Equipment.EquippedCarrier).toBe(before.Equipment.EquippedCarrier)
			t.expect(d.Collection.Index.RIDGECRAWLER).toBe(2)
			t.expect(d.Mutants.m1.SpeciesId).toBe("RIDGECRAWLER")
		end)
		t.it("new v4 containers exist and broken values are sanitized", function()
			local d = load(t, v3Save())
			t.expect(type(d.Team)).toBe("table")
			t.expect(type(d.Carrier.InFlight)).toBe("table")
			t.expect(d.Arena.Mmr).toBe(1000)
			t.expect(d.Tutorial.Step).toBe(1)
			d.Arena.Rp = -50
			d.Materials.AdaptationGel = -3
			d.Materials.ApexCore = 2.7
			d.Mutants.m1.Level = 999
			d.Mutants.m1.Stage = 0 / 0
			d.Settings.MusicVolume = 9
			load(t, d)
			t.expect(d.Arena.Rp).toBe(0)
			t.expect(d.Materials.AdaptationGel).toBeNil()
			t.expect(d.Materials.ApexCore).toBe(2)
			t.expect(d.Mutants.m1.Level).toBe(MutantConfig.Growth.MaxLevel)
			t.expect(d.Mutants.m1.Stage).toBe(1)
			t.expect(d.Settings.MusicVolume).toBe(1)
		end)
	end)

	t.describe("Capsule carrier", function()
		t.it("capacities follow the tier ranges and never exceed 10", function()
			local ranges = { { 1, 3 }, { 3, 5 }, { 6, 8 }, { 8, 10 } }
			for _, id in EquipmentConfig.CarrierOrder do
				local info = EquipmentConfig.Carriers[id]
				t.expect(info.Capacity >= ranges[info.Tier][1] and info.Capacity <= ranges[info.Tier][2]).toBeTruthy()
				t.expect(info.Capacity <= EquipmentConfig.MaxCarrierCapacity).toBeTruthy()
			end
			t.expect(EquipmentConfig.Carriers[EquipmentConfig.StarterCarrier].Capacity).toBe(1)
		end)
		t.it("purchases respect level and boss gates even with infinite coins", function()
			local d = DataSchema.createDefault(STARTER, t.idMaker("a"), 0)
			d.Coins = 1e12
			t.expect(select(2, CarrierLogic.canBuy(d, "C1_Rig", EquipmentConfig))).toBe("Level")
			d.Level = 40
			t.expect(select(2, CarrierLogic.canBuy(d, "C2_Harness", EquipmentConfig))).toBe("Boss")
			d.DefeatedBosses.Tier1Boss = true
			t.expect((CarrierLogic.canBuy(d, "C2_Harness", EquipmentConfig))).toBeTruthy()
			t.expect(select(2, CarrierLogic.canBuy(d, "C1_Clip", EquipmentConfig))).toBe("AlreadyOwned")
		end)
		t.it("cannot switch to a carrier smaller than what you carry, in combat or outside safety", function()
			local d = DataSchema.createDefault(STARTER, t.idMaker("b"), 0)
			d.Equipment.OwnedCarriers.C1_Rig = true
			d.Equipment.EquippedCarrier = "C1_Rig"
			local ctx = { CarriedCount = 2, InCombat = false, InSafeZone = true }
			t.expect(select(2, CarrierLogic.canEquip(d, "C1_Clip", ctx, EquipmentConfig))).toBe("TooSmall")
			ctx.CarriedCount = 0
			ctx.InCombat = true
			t.expect(select(2, CarrierLogic.canEquip(d, "C1_Clip", ctx, EquipmentConfig))).toBe("InCombat")
			ctx.InCombat = false
			ctx.InSafeZone = false
			t.expect(select(2, CarrierLogic.canEquip(d, "C1_Clip", ctx, EquipmentConfig))).toBe("NotSafeZone")
			ctx.InSafeZone = true
			t.expect((CarrierLogic.canEquip(d, "C1_Clip", ctx, EquipmentConfig))).toBeTruthy()
		end)
		t.it("repair removes unknown carriers and keeps the starter", function()
			local d = DataSchema.createDefault(STARTER, t.idMaker("c"), 0)
			d.Equipment.OwnedCarriers = { Fake = true, C1_Belt = "yes" }
			d.Equipment.EquippedCarrier = "Fake"
			t.expect(CarrierLogic.repair(d, EquipmentConfig) > 0).toBeTruthy()
			t.expect(d.Equipment.OwnedCarriers.Fake).toBeNil()
			t.expect(d.Equipment.OwnedCarriers.C1_Belt).toBeNil()
			t.expect(d.Equipment.EquippedCarrier).toBe("C1_Clip")
		end)
	end)

	t.describe("Mutant team (backpack loadout)", function()
		local function withMutants(t2: any): any
			local d = DataSchema.createDefault(STARTER, t2.idMaker("d"), 0)
			for i = 1, 4 do
				local id = "m" .. i
				d.Mutants[id] = {
					Id = id,
					Species = "Voltkit",
					SpeciesId = "VOLTKIT",
					Rarity = "Common",
					Tier = 1,
					Mutation = "Normal",
					BaseIncome = 1,
					Placed = false,
					CreatedAt = 0,
				}
			end
			return d
		end
		local SAFE = { InCombat = false, InSafeZone = true }
		t.it("accepts owned, distinct mutants up to capacity", function()
			local d = withMutants(t)
			t.expect((TeamLogic.setTeam(d, { "m1", "m2" }, 2, SAFE))).toBeTruthy()
			t.expect(#d.Team).toBe(2)
			t.expect(TeamLogic.assignment(d, "m1")).toBe("Team")
			t.expect(TeamLogic.assignment(d, "m3")).toBe("Storage")
		end)
		t.it("rejects duplicates, unknown ids, over-capacity and bad lists", function()
			local d = withMutants(t)
			t.expect(select(2, TeamLogic.setTeam(d, { "m1", "m1" }, 3, SAFE))).toBe("Duplicate")
			t.expect(select(2, TeamLogic.setTeam(d, { "m9" }, 3, SAFE))).toBe("NotOwned")
			t.expect(select(2, TeamLogic.setTeam(d, { "m1", "m2", "m3" }, 2, SAFE))).toBe("TooMany")
			t.expect(select(2, TeamLogic.setTeam(d, "m1", 2, SAFE))).toBe("BadList")
			t.expect(select(2, TeamLogic.setTeam(d, { [1] = "m1", [3] = "m2" }, 3, SAFE))).toBe("BadList")
			t.expect(select(2, TeamLogic.setTeam(d, { 5 }, 3, SAFE))).toBe("BadList")
			t.expect(#d.Team).toBe(0) -- nothing applied
		end)
		t.it("a lab income mutant cannot also fight (no double duty)", function()
			local d = withMutants(t)
			d.Mutants.m1.Placed = true
			d.Mutants.m1.Slot = 1
			t.expect(select(2, TeamLogic.setTeam(d, { "m1" }, 3, SAFE))).toBe("InLab")
		end)
		t.it("team changes only in safe zones and out of combat", function()
			local d = withMutants(t)
			t.expect(select(2, TeamLogic.setTeam(d, { "m1" }, 3, { InCombat = true, InSafeZone = true })))
				.toBe("InCombat")
			t.expect(select(2, TeamLogic.setTeam(d, { "m1" }, 3, { InCombat = false, InSafeZone = false })))
				.toBe("NotSafeZone")
		end)
		t.it("repair moves extras back to storage when capacity shrinks, never deletes", function()
			local d = withMutants(t)
			d.Team = { "m1", "m2", "m3", "m1", "ghost" }
			d.Mutants.m2.Placed = true
			TeamLogic.repair(d, 1)
			t.expect(#d.Team).toBe(1)
			t.expect(d.Team[1]).toBe("m1")
			for i = 1, 4 do
				t.expect(d.Mutants["m" .. i] ~= nil).toBeTruthy()
			end
		end)
		t.it("backpack capacity is the team size (starter = 1 slot)", function()
			local d = withMutants(t)
			t.expect(BackpackLogic.getCapacity(d, EquipmentConfig)).toBe(1)
		end)
	end)

	t.describe("Mutant growth", function()
		local growth = MutantConfig.Growth
		t.it("levels 1..20 with a rising XP curve", function()
			t.expect(growth.MaxLevel).toBe(20)
			for l = 1, 18 do
				t.expect(MutantGrowth.xpToNext(l + 1, growth) > MutantGrowth.xpToNext(l, growth)).toBeTruthy()
			end
			t.expect(MutantGrowth.xpToNext(20, growth)).toBe(math.huge)
		end)
		t.it("addXp can gain several levels and stops at the cap", function()
			local m = { Level = 1, Xp = 0 }
			local gained = MutantGrowth.addXp(m, MutantGrowth.totalXpTo(5, growth), growth)
			t.expect(gained).toBe(4)
			t.expect(m.Level).toBe(5)
			MutantGrowth.addXp(m, 1e9, growth)
			t.expect(m.Level).toBe(20)
			t.expect(m.Xp).toBe(0)
			t.expect(MutantGrowth.addXp(m, -5, growth)).toBe(0)
			t.expect(MutantGrowth.addXp({ Level = 1, Xp = 0 }, 0 / 0, growth)).toBe(0)
		end)
		t.it("evolution needs level 8 / 16, catalysts and coins; pays them exactly once", function()
			local data = { Coins = 10000, Materials = { AdaptationGel = 3 } }
			local m = { Level = 7, Xp = 0, Stage = 1 }
			t.expect(select(2, MutantGrowth.evolve(data, m, growth, 1))).toBe("Level")
			m.Level = 8
			t.expect((MutantGrowth.evolve(data, m, growth, 1))).toBeTruthy()
			t.expect(m.Stage).toBe(2)
			t.expect(data.Materials.AdaptationGel).toBeNil()
			t.expect(data.Coins).toBe(10000 - 600)
			t.expect(select(2, MutantGrowth.evolve(data, m, growth, 1))).toBe("Level")
			m.Level = 16
			t.expect(select(2, MutantGrowth.evolve(data, m, growth, 1))).toBe("Materials")
			data.Materials.ApexCore = 3
			data.Coins = 100
			t.expect(select(2, MutantGrowth.evolve(data, m, growth, 1))).toBe("Coins")
			data.Coins = 1e6
			t.expect((MutantGrowth.evolve(data, m, growth, 1))).toBeTruthy()
			t.expect(m.Stage).toBe(3)
			t.expect(select(2, MutantGrowth.evolve(data, m, growth, 1))).toBe("MaxStage")
		end)
		t.it("income growth is bounded (Lv20 stage 3 below x3)", function()
			local top = MutantGrowth.incomeMultiplier({ Level = 20, Stage = 3 }, growth)
			t.expect(top > 2.5 and top < 3).toBeTruthy()
			t.expect(MutantGrowth.incomeMultiplier({ Level = 1, Stage = 1 }, growth)).toBe(1)
			t.expect(MutantGrowth.incomeMultiplier({ Level = 999, Stage = 99 }, growth)).toBe(top)
		end)
	end)

	t.describe("Offline lab income", function()
		local cfg = EconomyConfig
		t.it("pays the gap at the online rate, capped", function()
			local coins, seconds = EconomyMath.offlineIncome(2, 1000, 1000 + 600, cfg)
			t.expect(seconds).toBe(600)
			t.expect(coins).toBe(math.floor(2 * cfg.OfflineIncomeRate * 600))
			local capped, cappedSeconds = EconomyMath.offlineIncome(2, 1000, 1000 + 999999, cfg)
			t.expect(cappedSeconds).toBe(cfg.OfflineIncomeCapSeconds)
			t.expect(capped).toBe(math.floor(2 * cfg.OfflineIncomeRate * cfg.OfflineIncomeCapSeconds))
		end)
		t.it("cap is between 1 and 2 hours", function()
			t.expect(cfg.OfflineIncomeCapSeconds >= 3600 and cfg.OfflineIncomeCapSeconds <= 7200).toBeTruthy()
		end)
		t.it("pays nothing for new profiles, future timestamps, quick rejoins or bad income", function()
			t.expect((EconomyMath.offlineIncome(5, 0, 5000, cfg))).toBe(0) -- never stamped
			t.expect((EconomyMath.offlineIncome(5, nil, 5000, cfg))).toBe(0)
			t.expect((EconomyMath.offlineIncome(5, 9000, 5000, cfg))).toBe(0) -- clock went backwards
			t.expect((EconomyMath.offlineIncome(5, 5000 - 10, 5000, cfg))).toBe(0) -- rejoin loop
			t.expect((EconomyMath.offlineIncome(-5, 1000, 5000, cfg))).toBe(0)
			t.expect((EconomyMath.offlineIncome(0 / 0, 1000, 5000, cfg))).toBe(0)
			t.expect((EconomyMath.offlineIncome(math.huge, 1000, 5000, cfg))).toBe(0)
		end)
	end)

	t.describe("Evolution in two server steps", function()
		t.it("consumeEvolution takes catalysts and raises the stage, coins untouched", function()
			local growth = MutantConfig.Growth
			local req = growth.Evolution[2]
			local materials = { [req.Material] = req.Amount }
			local m = { Level = req.Level, Stage = 1 }
			local ok, _, cost = MutantGrowth.canEvolve(m, materials, 1e9, growth, 2.5)
			t.expect(ok).toBeTruthy()
			t.expect(cost).toBe(math.floor(req.Coins * 2.5))
			MutantGrowth.consumeEvolution(materials, m, growth)
			t.expect(m.Stage).toBe(2)
			t.expect(materials[req.Material]).toBeNil()
			-- the same materials can't pay twice
			t.expect((MutantGrowth.canEvolve(m, materials, 1e9, growth, 1))).toBeFalsy()
		end)
	end)

	t.describe("Materials", function()
		t.it("every evolution catalyst is a real material that drops from bosses", function()
			for stage = 2, 3 do
				local req = MutantConfig.Growth.Evolution[stage]
				t.expect(MaterialConfig.Materials[req.Material] ~= nil).toBeTruthy()
				local drops = false
				for _, entry in MaterialConfig.Drops.Boss do
					drops = drops or (entry.ItemId == req.Material and entry.Chance > 0)
				end
				t.expect(drops).toBeTruthy()
			end
		end)
		t.it("every drop entry names a material and has a valid chance", function()
			for _, list in MaterialConfig.Drops do
				for _, entry in list do
					t.expect(MaterialConfig.Materials[entry.ItemId] ~= nil).toBeTruthy()
					t.expect(entry.Chance > 0 and entry.Chance <= 1).toBeTruthy()
					t.expect(entry.Min <= entry.Max).toBeTruthy()
				end
			end
		end)
	end)

	t.describe("Eggs hatch catalog species", function()
		t.it("Exiled eggs hatch an Exiled species and the index uses species ids", function()
			local data = DataSchema.createDefault(STARTER, t.idMaker("egg"), 0)
			local eggType = nil
			for id, def in EggConfig.Eggs do
				if def.Family == "Exiled" then
					eggType = id
				end
			end
			t.expect(eggType ~= nil).toBeTruthy()
			data.Collection.Eggs.e1 = { Type = eggType, Source = "test", At = 0 }
			local configs = { Egg = EggConfig, Rarity = RarityConfig, Biome = BiomeConfig, Species = SpeciesConfig }
			local mutant = EggLogic.open(data, "e1", configs, function()
				return 0.3
			end, function()
				return "Normal"
			end, "m1", 0)
			t.expect(mutant ~= nil).toBeTruthy()
			local m = mutant :: any
			t.expect(SpeciesConfig.Species[m.SpeciesId].Origin).toBe("Exiled")
			t.expect(m.Stage).toBe(1)
			t.expect(data.Collection.Index[m.SpeciesId]).toBe(1)
		end)
	end)

	t.describe("Species catalog", function()
		t.it("24 base species (6 per tier) + 4 Exiled, every pool id exists", function()
			local count = 0
			for _ in SpeciesConfig.Species do
				count += 1
			end
			t.expect(count).toBe(28)
			for tier = 1, 4 do
				t.expect(#SpeciesConfig.TierPools[tier]).toBe(6)
				for _, id in SpeciesConfig.TierPools[tier] do
					t.expect(SpeciesConfig.Species[id].Origin).toBe("Standard")
				end
			end
			t.expect(#SpeciesConfig.ExiledPool).toBe(4)
			for _, id in SpeciesConfig.ExiledPool do
				t.expect(SpeciesConfig.Species[id].Origin).toBe("Exiled")
			end
		end)
		t.it("battle stat offsets are normalized (sum 0) and production is bounded", function()
			for id, s in SpeciesConfig.Species do
				local b = s.Battle
				t.expect(b.Hp + b.Atk + b.Def + b.Spd).toBe(0)
				t.expect(s.Production >= 0.8 and s.Production <= 1.4).toBeTruthy()
				t.expect(#s.StageNames).toBe(3)
				t.expect(#s.Moves).toBe(4)
				t.expect(type(id)).toBe("string")
			end
		end)
		t.it("every legacy name maps to a real species", function()
			for name, id in SpeciesConfig.LegacyNames do
				t.expect(SpeciesConfig.Species[id] ~= nil).toBeTruthy()
				t.expect(type(name)).toBe("string")
			end
		end)
		t.it("research rolls a species id of the capsule's tier", function()
			local configs =
				{ Rarity = RarityConfig, Biome = BiomeConfig, Mutant = MutantConfig, Species = SpeciesConfig }
			for tier = 1, 4 do
				local m = MutantLogic.roll({ Rarity = "Rare", Tier = tier }, 1, function()
					return 0.5
				end, configs, "id" .. tier, 0)
				t.expect(SpeciesConfig.Species[m.SpeciesId].HomeTier).toBe(tier)
				t.expect(m.Level).toBe(1)
				t.expect(m.Stage).toBe(1)
			end
		end)
		t.it("rarity odds match the final table and sum to 100", function()
			local expected =
				{ Common = 55, Uncommon = 27, Rare = 12, Epic = 4.5, Legendary = 1.2, Mythic = 0.27, Exotic = 0.03 }
			local total = 0
			for id, w in expected do
				t.expect(RarityConfig.Rarities[id].Weight).toBe(w)
				total += w
			end
			t.expect(total).toBeNear(100, 1e-9)
		end)
	end)
end
