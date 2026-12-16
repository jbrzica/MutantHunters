-- Enchantments: granting, applying, removing, transferring, duplication/stacking prevention,
-- active bonuses (only the equipped backpack) and their effect on combat rating.
local EnchantLogic = require("../src/shared/Logic/EnchantLogic")
local BackpackLogic = require("../src/shared/Logic/BackpackLogic")
local CombatMath = require("../src/shared/Logic/CombatMath")
local EnchantmentConfig = require("../src/shared/Config/EnchantmentConfig")
local EquipmentConfig = require("../src/shared/Config/EquipmentConfig")
local CombatConfig = require("../src/shared/Config/CombatConfig")

local SAFE = { InCombat = false, InSafeZone = true }

local function newData(): any
	return {
		Level = 5,
		Coins = 0,
		DefeatedBosses = {},
		Equipment = {
			OwnedArmor = { None = true },
			EquippedArmor = "None",
			WeaponLevels = { ToxicMachete = 1, SporeBlaster = 1 },
			OwnedBackpacks = { T1_Pouch = true, T1_Satchel = true },
			EquippedBackpack = "T1_Pouch",
		},
		Enchantments = {},
	}
end

local function bonusesOf(d: any): any
	return EnchantLogic.getActiveBonuses(
		d,
		BackpackLogic.getEquippedId(d, EquipmentConfig),
		EnchantmentConfig,
		EquipmentConfig
	)
end

return function(t)
	t.describe("Enchantments", function()
		t.it("config: every type has three increasing levels and a known stat", function()
			t.expect(EnchantmentConfig.MaxLevel).toBe(3)
			local stats = {}
			for _, stat in EnchantLogic.Stats do
				stats[stat] = true
			end
			for _, id in EnchantmentConfig.TypeOrder do
				local info = EnchantmentConfig.Types[id]
				t.expect(info ~= nil).toBeTruthy()
				t.expect(stats[info.Stat]).toBe(true)
				t.expect(#info.Values).toBe(3)
				t.expect(info.Values[1] > 0 and info.Values[1] < info.Values[2] and info.Values[2] < info.Values[3])
					.toBeTruthy()
			end
			-- all 9 required effects exist
			local used = {}
			for _, info in EnchantmentConfig.Types do
				used[info.Stat] = true
			end
			for _, stat in EnchantLogic.Stats do
				t.expect(used[stat]).toBe(true)
			end
		end)
		t.it("no enchantment can change backpack capacity", function()
			for _, info in EnchantmentConfig.Types do
				t.expect(info.Stat ~= "Capacity").toBeTruthy()
			end
			local d = newData()
			for _, typeId in EnchantmentConfig.TypeOrder do
				local item = EnchantLogic.grant(d, typeId, 3, t.idMaker(typeId), 0, EnchantmentConfig)
				d.Enchantments[item.Id].AppliedTo = nil
			end
			local before = BackpackLogic.getCapacity(d, EquipmentConfig)
			local first = next(d.Enchantments)
			EnchantLogic.apply(d, first, "T1_Pouch", SAFE, EnchantmentConfig, EquipmentConfig)
			t.expect(BackpackLogic.getCapacity(d, EquipmentConfig)).toBe(before)
		end)
		t.it("grant validates type, level and the inventory cap", function()
			local d = newData()
			local ids = t.idMaker("e")
			t.expect(select(2, EnchantLogic.grant(d, "Fake", 1, ids, 0, EnchantmentConfig))).toBe("UnknownType")
			t.expect(select(2, EnchantLogic.grant(d, "Swiftness", 4, ids, 0, EnchantmentConfig))).toBe("BadLevel")
			t.expect(select(2, EnchantLogic.grant(d, "Swiftness", 1.5, ids, 0, EnchantmentConfig))).toBe("BadLevel")
			for _ = 1, EnchantmentConfig.MaxOwned do
				t.expect(select(2, EnchantLogic.grant(d, "Swiftness", 1, ids, 0, EnchantmentConfig))).toBe("Ok")
			end
			t.expect(select(2, EnchantLogic.grant(d, "Swiftness", 1, ids, 0, EnchantmentConfig))).toBe("InventoryFull")
		end)
		t.it("apply: puts an enchantment on an owned backpack, outside combat, in a safe zone", function()
			local d = newData()
			local item = EnchantLogic.grant(d, "Swiftness", 2, t.idMaker(), 0, EnchantmentConfig)
			t.expect(select(2, EnchantLogic.apply(d, "nope", "T1_Pouch", SAFE, EnchantmentConfig, EquipmentConfig)))
				.toBe("NoSuchEnchant")
			t.expect(select(2, EnchantLogic.apply(d, item.Id, "T2_Duffel", SAFE, EnchantmentConfig, EquipmentConfig)))
				.toBe("BackpackNotOwned")
			t.expect(select(2, EnchantLogic.apply(d, item.Id, "Hacked", SAFE, EnchantmentConfig, EquipmentConfig)))
				.toBe("UnknownBackpack")
			t.expect(
				select(
					2,
					EnchantLogic.apply(
						d,
						item.Id,
						"T1_Pouch",
						{ InCombat = true, InSafeZone = true },
						EnchantmentConfig,
						EquipmentConfig
					)
				)
			).toBe("InCombat")
			t.expect(
				select(
					2,
					EnchantLogic.apply(
						d,
						item.Id,
						"T1_Pouch",
						{ InCombat = false, InSafeZone = false },
						EnchantmentConfig,
						EquipmentConfig
					)
				)
			).toBe("NotSafeZone")
			t.expect((EnchantLogic.apply(d, item.Id, "T1_Pouch", SAFE, EnchantmentConfig, EquipmentConfig)))
				.toBeTruthy()
			t.expect(d.Enchantments[item.Id].AppliedTo).toBe("T1_Pouch")
			t.expect(select(2, EnchantLogic.apply(d, item.Id, "T1_Pouch", SAFE, EnchantmentConfig, EquipmentConfig)))
				.toBe("AlreadyApplied")
		end)
		t.it("one slot per backpack: a second enchantment cannot stack on the same backpack", function()
			local d = newData()
			local ids = t.idMaker()
			local a = EnchantLogic.grant(d, "Vitality", 3, ids, 0, EnchantmentConfig)
			local b = EnchantLogic.grant(d, "Vitality", 3, ids, 0, EnchantmentConfig)
			EnchantLogic.apply(d, a.Id, "T1_Pouch", SAFE, EnchantmentConfig, EquipmentConfig)
			t.expect(select(2, EnchantLogic.apply(d, b.Id, "T1_Pouch", SAFE, EnchantmentConfig, EquipmentConfig)))
				.toBe("SlotFull")
			t.expect(bonusesOf(d).MaxHealth).toBe(35) -- only one Vitality III counts
		end)
		t.it("transfer: applying to another backpack MOVES it (never duplicates)", function()
			local d = newData()
			local item = EnchantLogic.grant(d, "Plating", 1, t.idMaker(), 0, EnchantmentConfig)
			EnchantLogic.apply(d, item.Id, "T1_Pouch", SAFE, EnchantmentConfig, EquipmentConfig)
			t.expect((EnchantLogic.apply(d, item.Id, "T1_Satchel", SAFE, EnchantmentConfig, EquipmentConfig)))
				.toBeTruthy()
			t.expect(#EnchantLogic.appliedTo(d, "T1_Pouch")).toBe(0)
			t.expect(#EnchantLogic.appliedTo(d, "T1_Satchel")).toBe(1)
			local count = 0
			for _ in d.Enchantments do
				count += 1
			end
			t.expect(count).toBe(1)
		end)
		t.it("remove: takes the enchantment off but keeps it in the inventory", function()
			local d = newData()
			local item = EnchantLogic.grant(d, "Scholar", 2, t.idMaker(), 0, EnchantmentConfig)
			t.expect(select(2, EnchantLogic.remove(d, item.Id, SAFE))).toBe("NotApplied")
			EnchantLogic.apply(d, item.Id, "T1_Pouch", SAFE, EnchantmentConfig, EquipmentConfig)
			t.expect(select(2, EnchantLogic.remove(d, item.Id, { InCombat = true, InSafeZone = true })))
				.toBe("InCombat")
			t.expect(select(2, EnchantLogic.remove(d, item.Id, { InCombat = false, InSafeZone = false })))
				.toBe("NotSafeZone")
			t.expect((EnchantLogic.remove(d, item.Id, SAFE))).toBeTruthy()
			t.expect(d.Enchantments[item.Id] ~= nil).toBeTruthy()
			t.expect(d.Enchantments[item.Id].AppliedTo).toBeNil()
			t.expect(select(2, EnchantLogic.remove(d, "ghost", SAFE))).toBe("NoSuchEnchant")
		end)
		t.it("only the equipped backpack's enchantment is active", function()
			local d = newData()
			local ids = t.idMaker()
			local speed = EnchantLogic.grant(d, "Swiftness", 3, ids, 0, EnchantmentConfig)
			local xp = EnchantLogic.grant(d, "Scholar", 1, ids, 0, EnchantmentConfig)
			EnchantLogic.apply(d, speed.Id, "T1_Satchel", SAFE, EnchantmentConfig, EquipmentConfig)
			EnchantLogic.apply(d, xp.Id, "T1_Pouch", SAFE, EnchantmentConfig, EquipmentConfig)
			local b = bonusesOf(d) -- Pouch equipped
			t.expect(b.XpGain).toBeNear(0.05, 1e-9)
			t.expect(b.MoveSpeed).toBe(0)
			d.Equipment.EquippedBackpack = "T1_Satchel"
			b = bonusesOf(d)
			t.expect(b.MoveSpeed).toBeNear(0.10, 1e-9)
			t.expect(b.XpGain).toBe(0)
			-- an unowned "equipped" backpack falls back to the starter
			d.Equipment.EquippedBackpack = "T4_Singularity"
			t.expect(bonusesOf(d).XpGain).toBeNear(0.05, 1e-9)
		end)
		t.it("every stat bonus level is exactly the configured value", function()
			for _, typeId in EnchantmentConfig.TypeOrder do
				for level = 1, 3 do
					local d = newData()
					local item = EnchantLogic.grant(d, typeId, level, t.idMaker(), 0, EnchantmentConfig)
					EnchantLogic.apply(d, item.Id, "T1_Pouch", SAFE, EnchantmentConfig, EquipmentConfig)
					local info = EnchantmentConfig.Types[typeId]
					local expected = info.Values[level]
					if info.Stat == "Armor" then
						expected = math.min(expected, EnchantmentConfig.MaxBonusArmor)
					elseif info.Stat == "MoveSpeed" then
						expected = math.min(expected, EnchantmentConfig.MaxBonusMoveSpeed)
					end
					t.expect(bonusesOf(d)[info.Stat]).toBeNear(expected, 1e-9)
				end
			end
		end)
		t.it("repair removes junk, clamps levels, detaches from unowned backpacks and extra slots", function()
			local d = newData()
			d.Enchantments = {
				a = { Id = "a", Type = "Swiftness", Level = 9, AppliedTo = "T1_Pouch" },
				b = { Id = "b", Type = "Plating", Level = 1, AppliedTo = "T1_Pouch" }, -- 2nd on a 1-slot pack
				c = { Id = "c", Type = "Vitality", Level = 2, AppliedTo = "T3_VaultPack" }, -- not owned
				d = { Id = "d", Type = "DeletedType", Level = 1 },
				e = { Id = "wrongKey", Type = "Medic", Level = 1 },
				f = "junk",
			}
			local fixes = EnchantLogic.repair(d, EnchantmentConfig, EquipmentConfig)
			t.expect(fixes >= 5).toBeTruthy()
			t.expect(d.Enchantments.a.Level).toBe(3)
			t.expect(d.Enchantments.a.AppliedTo).toBe("T1_Pouch")
			t.expect(d.Enchantments.b.AppliedTo).toBeNil() -- kept in inventory, not deleted
			t.expect(d.Enchantments.c.AppliedTo).toBeNil()
			t.expect(d.Enchantments.d).toBeNil()
			t.expect(d.Enchantments.e).toBeNil()
			t.expect(d.Enchantments.f).toBeNil()
			t.expect(EnchantLogic.repair(d, EnchantmentConfig, EquipmentConfig)).toBe(0)
		end)
		t.it("drops: deterministic with a fixed RNG, valid type and level, chance respected", function()
			local rng = t.rng(77)
			local drops = 0
			for _ = 1, 5000 do
				local typeId, level =
					EnchantLogic.rollDrop(EnchantmentConfig.Drops.SludgeCrawler, EnchantmentConfig, rng)
				if typeId then
					drops += 1
					t.expect(EnchantmentConfig.Types[typeId] ~= nil).toBeTruthy()
					t.expect(level >= 1 and level <= 3).toBeTruthy()
				end
			end
			t.expect(drops > 50 and drops < 160).toBeTruthy() -- ~2% of 5000 = 100
			t.expect((EnchantLogic.rollDrop(nil, EnchantmentConfig, rng))).toBeNil()
			t.expect((EnchantLogic.rollDrop({ Chance = 1, LevelWeights = { 0, 0, 1 } }, EnchantmentConfig, rng)))
				.toBeTruthy()
			t.expect(
				select(2, EnchantLogic.rollDrop({ Chance = 1, LevelWeights = { 0, 0, 1 } }, EnchantmentConfig, rng))
			)
				.toBe(3)
		end)
		t.it("Robux purchases are prepared but disabled", function()
			t.expect(EnchantmentConfig.RobuxPurchasesEnabled).toBe(false)
		end)
		t.it("names and effect text for the UI", function()
			t.expect(EnchantLogic.displayName("Swiftness", 2, EnchantmentConfig)).toBe("Swiftness II")
			t.expect(EnchantLogic.effectText("Swiftness", 2, EnchantmentConfig)).toBe("+6% move speed")
			t.expect(EnchantLogic.effectText("Vitality", 3, EnchantmentConfig)).toBe("+35 max health")
			t.expect(EnchantLogic.effectText("Regeneration", 3, EnchantmentConfig)).toBe("+2 HP/s")
		end)
	end)

	t.describe("Combat rating with equipment and enchantments", function()
		local weights = EnchantLogic.getRatingWeights(EnchantmentConfig)
		local function rating(d: any): number
			return CombatMath.ratingFromLoadout(d.Level, d.Equipment, CombatConfig, bonusesOf(d), weights)
		end
		t.it("defensive and PvP-relevant enchantments raise the rating", function()
			local base = rating(newData())
			for _, typeId in { "Vitality", "Plating", "Swiftness", "Regeneration", "Medic" } do
				local d = newData()
				local item = EnchantLogic.grant(d, typeId, 3, t.idMaker(), 0, EnchantmentConfig)
				EnchantLogic.apply(d, item.Id, "T1_Pouch", SAFE, EnchantmentConfig, EquipmentConfig)
				t.expect(rating(d) > base).toBeTruthy()
			end
		end)
		t.it("economy-only and PvE-only enchantments do not change the PvP rating", function()
			local base = rating(newData())
			for _, typeId in { "Haggler", "Scholar", "Investor", "Hunter" } do
				local d = newData()
				local item = EnchantLogic.grant(d, typeId, 3, t.idMaker(), 0, EnchantmentConfig)
				EnchantLogic.apply(d, item.Id, "T1_Pouch", SAFE, EnchantmentConfig, EquipmentConfig)
				t.expect(rating(d)).toBeNear(base, 1e-9)
			end
		end)
		t.it("an enchantment on a NON-equipped backpack does not change the rating", function()
			local d = newData()
			local base = rating(d)
			local item = EnchantLogic.grant(d, "Vitality", 3, t.idMaker(), 0, EnchantmentConfig)
			EnchantLogic.apply(d, item.Id, "T1_Satchel", SAFE, EnchantmentConfig, EquipmentConfig)
			t.expect(rating(d)).toBeNear(base, 1e-9)
		end)
		t.it("Vitality III adds 35 HP into effective health", function()
			local d = newData()
			local item = EnchantLogic.grant(d, "Vitality", 3, t.idMaker(), 0, EnchantmentConfig)
			EnchantLogic.apply(d, item.Id, "T1_Pouch", SAFE, EnchantmentConfig, EquipmentConfig)
			local expected = CombatMath.combatRating({
				MaxHealth = CombatMath.maxHealth(5, "None", CombatConfig) + 35,
				DamageReduction = 0,
				BestDps = 30,
			})
			t.expect(rating(d)).toBeNear(expected, 1e-6)
		end)
		t.it("backpack capacity alone does not change the rating", function()
			local d = newData()
			local base = rating(d)
			d.Equipment.EquippedBackpack = "T1_Satchel"
			t.expect(rating(d)).toBeNear(base, 1e-9)
		end)
		t.it("armor reduction including enchantments is capped at 80%", function()
			t.expect(CombatMath.totalReduction("HazmatSuit", CombatConfig, 5)).toBe(0.8)
			t.expect(CombatMath.damageAfterArmor(100, "HazmatSuit", CombatConfig, 0.07)).toBeNear(73, 1e-9)
		end)
		t.it("walk speed: move bonus and carry slowdown", function()
			t.expect(CombatMath.walkSpeed(16, 0, false, 0.85)).toBe(16)
			t.expect(CombatMath.walkSpeed(16, 0.1, false, 0.85)).toBeNear(17.6, 1e-9)
			t.expect(CombatMath.walkSpeed(16, 0.1, true, 0.85)).toBeNear(14.96, 1e-9)
		end)
		t.it("unowned weapons do not count toward DPS", function()
			local d = newData()
			d.Equipment.WeaponLevels = { SporeBlaster = 1 } -- no machete
			local expected = CombatMath.combatRating({
				MaxHealth = CombatMath.maxHealth(5, "None", CombatConfig),
				DamageReduction = 0,
				BestDps = 22,
			})
			t.expect(CombatMath.ratingFromLoadout(5, d.Equipment, CombatConfig)).toBeNear(expected, 1e-6)
		end)
		t.it("describes active bonuses as readable text", function()
			local bonuses = EnchantLogic.emptyBonuses()
			bonuses.MoveSpeed = 0.06
			bonuses.MaxHealth = 35
			bonuses.HealthRegen = 2
			local lines = EnchantLogic.describeBonuses(bonuses, EnchantmentConfig)
			t.expect(#lines).toBe(3)
			t.expect(table.find(lines, "+6% move speed") ~= nil).toBeTruthy()
			t.expect(table.find(lines, "+35 max health") ~= nil).toBeTruthy()
			t.expect(table.find(lines, "+2 HP/s") ~= nil).toBeTruthy()
			t.expect(#EnchantLogic.describeBonuses(EnchantLogic.emptyBonuses(), EnchantmentConfig)).toBe(0)
		end)
	end)
end
