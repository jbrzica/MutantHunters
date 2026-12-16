local MutantLogic = require("../src/shared/Logic/MutantLogic")
local RarityConfig = require("../src/shared/Config/RarityConfig")
local BiomeConfig = require("../src/shared/Config/BiomeConfig")
local MutantConfig = require("../src/shared/Config/MutantConfig")

local configs = { Rarity = RarityConfig, Biome = BiomeConfig, Mutant = MutantConfig }

return function(t)
	t.describe("MutantLogic", function()
		t.it("rolls a mutant with the capsule's rarity and tier-scaled base income", function()
			local rng = t.rng(1)
			local m = MutantLogic.roll({ Rarity = "Rare", Tier = 3 }, 1, rng, configs, "id1", 50)
			t.expect(m.Rarity).toBe("Rare")
			t.expect(m.Tier).toBe(3)
			t.expect(m.BaseIncome).toBeNear(RarityConfig.Rarities.Rare.BaseIncome * 5, 1e-12)
			t.expect(MutantConfig.Mutations[m.Mutation] ~= nil).toBeTruthy()
			t.expect(m.Placed).toBeFalsy()
		end)
		t.it("income = base income * mutation multiplier", function()
			local m = { Id = "x", BaseIncome = 25, Mutation = "Void", Placed = true }
			t.expect(MutantLogic.getIncome(m, MutantConfig)).toBe(62.5)
			m.Mutation = "Celestial"
			t.expect(MutantLogic.getIncome(m, MutantConfig)).toBe(75)
		end)
		t.it("total income only counts placed mutants", function()
			local mutants = {
				a = { Id = "a", BaseIncome = 1, Mutation = "Normal", Placed = true },
				b = { Id = "b", BaseIncome = 3, Mutation = "Golden", Placed = true },
				c = { Id = "c", BaseIncome = 100, Mutation = "Normal", Placed = false },
			}
			t.expect(MutantLogic.getTotalIncome(mutants, MutantConfig)).toBe(4.75)
		end)
		t.it("mutation distribution is ~80% Normal with luck 1 and shifts rarer with luck", function()
			local function share(luck)
				local rng = t.rng(42)
				local counts = {}
				local n = 200000
				for i = 1, n do
					local m = MutantLogic.roll({ Rarity = "Common", Tier = 1 }, luck, rng, configs, "m" .. i, 0)
					counts[m.Mutation] = (counts[m.Mutation] or 0) + 1
				end
				return counts, n
			end
			local base, n = share(1)
			t.expect(base.Normal / n).toBeNear(0.8, 0.01)
			local lucky = share(1.6)
			t.expect(lucky.Normal / n).toBeLessThan(base.Normal / n)
			t.expect((lucky.Celestial or 0)).toBeGreaterThan(base.Celestial or 0)
		end)
		t.it("places mutants into the lowest free slot and respects the slot limit", function()
			local mutants = {
				a = { Id = "a", Placed = false },
				b = { Id = "b", Placed = false },
				c = { Id = "c", Placed = false },
			}
			local ok1, s1 = MutantLogic.place(mutants, "a", 2)
			local ok2, s2 = MutantLogic.place(mutants, "b", 2)
			local ok3, r3 = MutantLogic.place(mutants, "c", 2)
			t.expect(ok1 and s1 == 1).toBeTruthy()
			t.expect(ok2 and s2 == 2).toBeTruthy()
			t.expect(ok3).toBeFalsy()
			t.expect(r3).toBe("NoFreeSlot")
			MutantLogic.unplace(mutants, "a")
			local ok4, s4 = MutantLogic.place(mutants, "c", 2)
			t.expect(ok4 and s4 == 1).toBeTruthy()
			local ok5, r5 = MutantLogic.place(mutants, "c", 2)
			t.expect(ok5).toBeFalsy()
			t.expect(r5).toBe("AlreadyPlaced")
			local ok6, r6 = MutantLogic.place(mutants, "nope", 2)
			t.expect(ok6).toBeFalsy()
			t.expect(r6).toBe("NoSuchMutant")
		end)
		t.it("repairSlots fixes duplicates and out-of-range slots without deleting mutants", function()
			local mutants = {
				a = { Id = "a", Placed = true, Slot = 1 },
				b = { Id = "b", Placed = true, Slot = 1 },
				c = { Id = "c", Placed = true, Slot = 99 },
				d = { Id = "d", Placed = true, Slot = nil },
			}
			MutantLogic.repairSlots(mutants, 3)
			local used = {}
			local placed = 0
			for _, m in mutants do
				if m.Placed then
					placed += 1
					t.expect(used[m.Slot]).toBeNil()
					t.expect(m.Slot >= 1 and m.Slot <= 3).toBeTruthy()
					used[m.Slot] = true
				end
			end
			t.expect(placed).toBe(3)
			t.expect(mutants.d.Placed).toBeFalsy() -- 4th mutant unplaced, not deleted
		end)
		t.it("sell value = income * seconds", function()
			local m = { Id = "a", BaseIncome = 3, Mutation = "Toxic", Placed = false }
			t.expect(MutantLogic.getSellValue(m, MutantConfig, 300)).toBe(1350)
		end)
		t.it("falls back to Tier 1 species for tiers without species yet", function()
			local list = MutantLogic.getSpeciesList(4, "Epic", MutantConfig)
			t.expect(#list).toBeGreaterThan(0)
		end)
	end)
end
