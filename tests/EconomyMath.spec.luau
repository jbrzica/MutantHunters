local EconomyMath = require("../src/shared/Logic/EconomyMath")
local ScientistConfig = require("../src/shared/Config/ScientistConfig")
local CombatConfig = require("../src/shared/Config/CombatConfig")
local EconomyConfig = require("../src/shared/Config/EconomyConfig")

return function(t)
	t.describe("EconomyMath", function()
		t.it("scientist upgrade cost grows with level and rarity", function()
			t.expect(EconomyMath.scientistUpgradeCost("Common", 1, ScientistConfig)).toBe(100)
			t.expect(EconomyMath.scientistUpgradeCost("Common", 2, ScientistConfig)).toBe(135)
			t.expect(EconomyMath.scientistUpgradeCost("Rare", 1, ScientistConfig)).toBe(170)
			t.expect(EconomyMath.scientistUpgradeCost("Common", ScientistConfig.MaxLevel, ScientistConfig)).toBeNil()
		end)
		t.it("hire cost scales and stops at the maximum", function()
			t.expect(EconomyMath.hireCost(1, ScientistConfig)).toBe(2500)
			t.expect(EconomyMath.hireCost(2, ScientistConfig)).toBe(7500)
			t.expect(EconomyMath.hireCost(3, ScientistConfig)).toBeNil()
		end)
		t.it("weapon upgrade cost", function()
			local w = CombatConfig.Weapons.ToxicMachete
			t.expect(EconomyMath.weaponUpgradeCost(w, 1)).toBe(250)
			t.expect(EconomyMath.weaponUpgradeCost(w, 2)).toBe(400)
			t.expect(EconomyMath.weaponUpgradeCost(w, w.MaxLevel)).toBeNil()
		end)
		t.it("loot value ignores unknown items and negative counts", function()
			local v = EconomyMath.lootValue(
				{ MutantGoo = 3, SporeGland = 1, Fake = 100, RotKingCrown = -5 },
				EconomyConfig.LootItems
			)
			t.expect(v).toBe(3 * 8 + 25)
		end)
		t.it("accumulates fractional income without losing coins", function()
			local total, remainder = 0, 0
			for _ = 1, 10 do
				local whole
				whole, remainder = EconomyMath.accumulate(remainder, 2.5, 1)
				total += whole
			end
			t.expect(total).toBe(25)
			t.expect(remainder).toBeNear(0, 1e-9)
			local w, r = EconomyMath.accumulate(0, -5, 1)
			t.expect(w).toBe(0)
			t.expect(r).toBe(0)
		end)
	end)
end
