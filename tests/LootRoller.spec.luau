local LootRoller = require("../src/shared/Logic/LootRoller")

return function(t)
	t.describe("LootRoller", function()
		t.it("guaranteed drops always drop within min..max", function()
			local rng = t.rng(5)
			for _ = 1, 1000 do
				local loot = LootRoller.roll({ { ItemId = "A", Chance = 1, Min = 2, Max = 4 } }, rng)
				t.expect(loot.A >= 2 and loot.A <= 4).toBeTruthy()
			end
		end)
		t.it("chance 0 never drops; chance 0.25 drops about 25% of the time", function()
			local rng = t.rng(6)
			local hits = 0
			for _ = 1, 100000 do
				local loot = LootRoller.roll({
					{ ItemId = "N", Chance = 0, Min = 1, Max = 1 },
					{ ItemId = "Q", Chance = 0.25, Min = 1, Max = 1 },
				}, rng)
				t.expect(loot.N).toBeNil()
				if loot.Q then
					hits += 1
				end
			end
			t.expect(hits / 100000).toBeNear(0.25, 0.01)
		end)
	end)
end
