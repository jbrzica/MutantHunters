local DataSchema = require("../src/server/Data/DataSchema")

local STARTER = {
	StartingCoins = 100,
	StarterScientistRarity = "Common",
	StarterWeapons = { "ToxicMachete", "SporeBlaster" },
	StarterConsumables = { Medkit = 2 },
}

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
		t.it("sanitize clamps corrupted numbers", function()
			local d = { Coins = 0 / 0, Level = -3, Xp = "lots" }
			DataSchema.sanitize(d)
			t.expect(d.Coins).toBe(0)
			t.expect(d.Level).toBe(1)
			t.expect(d.Xp).toBe(0)
		end)
	end)
end
