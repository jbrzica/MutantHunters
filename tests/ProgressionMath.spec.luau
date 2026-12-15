local ProgressionMath = require("../src/shared/Logic/ProgressionMath")
local ProgressionConfig = require("../src/shared/Config/ProgressionConfig")
local BiomeConfig = require("../src/shared/Config/BiomeConfig")

return function(t)
	t.describe("ProgressionMath", function()
		t.it("xp curve grows every level and stops at max level", function()
			for level = 1, ProgressionConfig.MaxLevel - 2 do
				t.expect(
					ProgressionMath.xpToNext(level + 1, ProgressionConfig)
						> ProgressionMath.xpToNext(level, ProgressionConfig)
				).toBeTruthy()
			end
			t.expect(ProgressionMath.xpToNext(ProgressionConfig.MaxLevel, ProgressionConfig)).toBe(math.huge)
		end)
		t.it("old-style configs (no Bands) still use XpBase * level ^ XpExponent", function()
			local old = { MaxLevel = 60, XpBase = 100, XpExponent = 1.5 }
			t.expect(ProgressionMath.xpToNext(1, old)).toBe(100)
			t.expect(ProgressionMath.xpToNext(4, old)).toBe(800)
		end)
		t.it("handles multiple level ups in one gain", function()
			local a = ProgressionMath.xpToNext(1, ProgressionConfig)
			local b = ProgressionMath.xpToNext(2, ProgressionConfig)
			local level, xp, gained = ProgressionMath.addXp(1, 0, a + b + 50, ProgressionConfig)
			t.expect(level).toBe(3)
			t.expect(gained).toBe(2)
			t.expect(xp).toBe(50)
		end)
		t.it("ignores negative, NaN and infinite xp", function()
			for _, bad in { -10, 0 / 0, math.huge, 0 } do
				local level, xp, gained = ProgressionMath.addXp(3, 7, bad, ProgressionConfig)
				t.expect(level).toBe(3)
				t.expect(xp).toBe(7)
				t.expect(gained).toBe(0)
			end
		end)
		t.it("stops at max level", function()
			local level, xp = ProgressionMath.addXp(1, 0, 1e12, ProgressionConfig)
			t.expect(level).toBe(ProgressionConfig.MaxLevel)
			t.expect(xp).toBe(0)
		end)
		t.it("tier unlocks need level AND previous boss", function()
			t.expect((ProgressionMath.canEnterTier(1, 1, {}, BiomeConfig))).toBeTruthy()
			-- Tier 2 isn't built yet, so it's always NotImplemented in the prototype
			t.expect(select(2, ProgressionMath.canEnterTier(2, 99, { Tier1Boss = true }, BiomeConfig)))
				.toBe("NotImplemented")
			-- Pretend tier 2 is implemented to check the real rules
			local fake = { Tiers = { [2] = { MinLevel = 11, RequiredBossKey = "Tier1Boss", Implemented = true } } }
			t.expect(select(2, ProgressionMath.canEnterTier(2, 10, { Tier1Boss = true }, fake))).toBe("Level")
			t.expect(select(2, ProgressionMath.canEnterTier(2, 11, {}, fake))).toBe("Boss")
			t.expect((ProgressionMath.canEnterTier(2, 11, { Tier1Boss = true }, fake))).toBeTruthy()
			t.expect(select(2, ProgressionMath.canEnterTier(9, 99, {}, BiomeConfig))).toBe("UnknownTier")
		end)
	end)
end
