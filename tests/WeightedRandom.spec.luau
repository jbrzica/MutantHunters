local WeightedRandom = require("../src/shared/Logic/WeightedRandom")
local RarityConfig = require("../src/shared/Config/RarityConfig")

local function rarityWeights()
	local w = {}
	for _, id in RarityConfig.Order do
		w[id] = RarityConfig.Rarities[id].Weight
	end
	return w
end

return function(t)
	t.describe("WeightedRandom", function()
		t.it("probabilities equal the design table exactly", function()
			local p = WeightedRandom.probabilities(RarityConfig.Order, rarityWeights())
			t.expect(p.Common).toBeNear(0.55, 1e-12)
			t.expect(p.Uncommon).toBeNear(0.27, 1e-12)
			t.expect(p.Rare).toBeNear(0.12, 1e-12)
			t.expect(p.Epic).toBeNear(0.045, 1e-12)
			t.expect(p.Legendary).toBeNear(0.012, 1e-12)
			t.expect(p.Mythic).toBeNear(0.0025, 1e-12)
			t.expect(p.Exotic).toBeNear(0.0005, 1e-12)
		end)
		t.it("pick maps r boundaries correctly", function()
			local w = rarityWeights()
			t.expect(WeightedRandom.pick(RarityConfig.Order, w, 0)).toBe("Common")
			t.expect(WeightedRandom.pick(RarityConfig.Order, w, 0.5499)).toBe("Common")
			t.expect(WeightedRandom.pick(RarityConfig.Order, w, 0.5501)).toBe("Uncommon")
			t.expect(WeightedRandom.pick(RarityConfig.Order, w, 0.9999)).toBe("Exotic")
			t.expect(WeightedRandom.pick(RarityConfig.Order, w, 1)).toBe("Exotic") -- clamped
			t.expect(WeightedRandom.pick(RarityConfig.Order, w, -5)).toBe("Common") -- clamped
		end)
		t.it("simulated 1,000,000 rolls match expected rates", function()
			local rng = t.rng(12345)
			local w = rarityWeights()
			local counts = {}
			local n = 1000000
			for _ = 1, n do
				local id = WeightedRandom.pick(RarityConfig.Order, w, rng())
				counts[id] = (counts[id] or 0) + 1
			end
			t.expect(counts.Common / n).toBeNear(0.55, 0.003)
			t.expect(counts.Uncommon / n).toBeNear(0.27, 0.003)
			t.expect(counts.Rare / n).toBeNear(0.12, 0.002)
			t.expect(counts.Epic / n).toBeNear(0.045, 0.001)
			t.expect(counts.Legendary / n).toBeNear(0.012, 0.0005)
			t.expect(counts.Mythic / n).toBeNear(0.0025, 0.0003)
			t.expect(counts.Exotic / n).toBeNear(0.0005, 0.00015)
		end)
		t.it("never picks zero-weight entries", function()
			local rng = t.rng(7)
			for _ = 1, 10000 do
				t.expect(WeightedRandom.pick({ "A", "B", "C" }, { A = 0, B = 1, C = 0 }, rng())).toBe("B")
			end
		end)
		t.it("returns nil when all weights are zero", function()
			t.expect(WeightedRandom.pick({ "A" }, { A = 0 }, 0.5)).toBeNil()
		end)
		t.it("luck increases rare chances and leaves luck 1 unchanged", function()
			local w = rarityWeights()
			local same = WeightedRandom.applyLuck(RarityConfig.Order, w, 1, RarityConfig.LuckExponentPerStep)
			for id, v in w do
				t.expect(same[id]).toBeNear(v, 1e-12)
			end
			local lucky = WeightedRandom.probabilities(
				RarityConfig.Order,
				WeightedRandom.applyLuck(RarityConfig.Order, w, 2.5, RarityConfig.LuckExponentPerStep)
			)
			local base = WeightedRandom.probabilities(RarityConfig.Order, w)
			t.expect(lucky.Exotic).toBeGreaterThan(base.Exotic)
			t.expect(lucky.Common).toBeLessThan(base.Common)
		end)
		t.it("bad luck values (NaN, below 1) are treated as 1", function()
			local w = rarityWeights()
			local nan = WeightedRandom.applyLuck(RarityConfig.Order, w, 0 / 0, 0.5)
			local low = WeightedRandom.applyLuck(RarityConfig.Order, w, 0.1, 0.5)
			t.expect(nan.Exotic).toBeNear(w.Exotic, 1e-12)
			t.expect(low.Exotic).toBeNear(w.Exotic, 1e-12)
		end)
		t.it("pickFromArray covers the whole array", function()
			local rng = t.rng(99)
			local seen = {}
			for _ = 1, 1000 do
				seen[WeightedRandom.pickFromArray({ "a", "b", "c" }, rng())] = true
			end
			t.expect(seen.a and seen.b and seen.c).toBeTruthy()
			t.expect(WeightedRandom.pickFromArray({}, 0.5)).toBeNil()
		end)
	end)
end
