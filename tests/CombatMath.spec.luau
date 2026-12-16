local CombatMath = require("../src/shared/Logic/CombatMath")
local CombatConfig = require("../src/shared/Config/CombatConfig")

return function(t)
	t.describe("CombatMath", function()
		t.it("max health includes level and armor", function()
			t.expect(CombatMath.maxHealth(1, "None", CombatConfig)).toBe(100)
			t.expect(CombatMath.maxHealth(6, "HazmatSuit", CombatConfig)).toBe(100 + 5 * 12 + 40)
			t.expect(CombatMath.maxHealth(1, "NotARealArmor", CombatConfig)).toBe(100)
		end)
		t.it("weapon damage scales per level and clamps", function()
			t.expect(CombatMath.weaponDamage("ToxicMachete", 1, CombatConfig)).toBe(18)
			t.expect(CombatMath.weaponDamage("ToxicMachete", 2, CombatConfig)).toBeNear(20.7, 1e-9)
			t.expect(CombatMath.weaponDamage("ToxicMachete", 999, CombatConfig))
				.toBe(CombatMath.weaponDamage("ToxicMachete", 5, CombatConfig))
			t.expect(CombatMath.weaponDamage("FakeGun", 1, CombatConfig)).toBe(0)
		end)
		t.it("armor reduces damage", function()
			t.expect(CombatMath.damageAfterArmor(100, "HazmatSuit", CombatConfig)).toBeNear(80, 1e-9)
			t.expect(CombatMath.damageAfterArmor(-10, "None", CombatConfig)).toBe(0)
		end)
		t.it("combat rating uses health, armor and dps (not level alone)", function()
			local fresh = CombatMath.ratingFromLoadout(5, {
				OwnedArmor = { None = true },
				EquippedArmor = "None",
				WeaponLevels = { ToxicMachete = 1, SporeBlaster = 1 },
			}, CombatConfig)
			local armored = CombatMath.ratingFromLoadout(5, {
				OwnedArmor = { None = true, HazmatSuit = true },
				EquippedArmor = "HazmatSuit",
				WeaponLevels = { ToxicMachete = 1, SporeBlaster = 1 },
			}, CombatConfig)
			local upgraded = CombatMath.ratingFromLoadout(5, {
				OwnedArmor = { None = true },
				EquippedArmor = "None",
				WeaponLevels = { ToxicMachete = 10, SporeBlaster = 1 },
			}, CombatConfig)
			t.expect(armored).toBeGreaterThan(fresh)
			t.expect(upgraded).toBeGreaterThan(fresh)
			-- Same level, very different gear => rating ratio above 1.5
			local maxed = CombatMath.ratingFromLoadout(5, {
				OwnedArmor = { None = true, HazmatSuit = true },
				EquippedArmor = "HazmatSuit",
				WeaponLevels = { ToxicMachete = 10, SporeBlaster = 10 },
			}, CombatConfig)
			t.expect(maxed / fresh).toBeGreaterThan(1.5)
		end)
		t.it("rating formula: sqrt(EHP * DPS)", function()
			local r = CombatMath.combatRating({ MaxHealth = 100, DamageReduction = 0.5, BestDps = 50 })
			t.expect(r).toBeNear(math.sqrt(200 * 50), 1e-9)
		end)
	end)
end
