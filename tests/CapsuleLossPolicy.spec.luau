-- Death capsule-loss policies (PROVISIONAL design; see PvPConfig.DeathCapsuleLoss).
local CapsuleLossPolicy = require("../src/shared/Logic/CapsuleLossPolicy")
local PvPConfig = require("../src/shared/Config/PvPConfig")

local IDS = { "a", "b", "c", "d", "e", "f", "g" }

return function(t)
	t.describe("CapsuleLossPolicy", function()
		t.it("the temporary default drops exactly one random capsule", function()
			t.expect(PvPConfig.DeathCapsuleLoss.Policy).toBe("OneRandom")
			local rng = t.rng(5)
			local seen = {}
			for _ = 1, 200 do
				local chosen = CapsuleLossPolicy.select(IDS, PvPConfig.DeathCapsuleLoss, rng)
				t.expect(#chosen).toBe(1)
				seen[chosen[1]] = true
			end
			for _, id in IDS do
				t.expect(seen[id]).toBe(true) -- every capsule can be the one that drops
			end
		end)
		t.it("nothing carried means nothing dropped, under every policy", function()
			for _, policy in CapsuleLossPolicy.Policies do
				t.expect(#CapsuleLossPolicy.select({}, { Policy = policy, Percent = 1, MinimumDrop = 1 }, t.rng(1)))
					.toBe(0)
			end
		end)
		t.it("All drops every carried capsule", function()
			local chosen = CapsuleLossPolicy.select(IDS, { Policy = "All" }, t.rng(2))
			t.expect(#chosen).toBe(#IDS)
		end)
		t.it("Percentage rounds as configured and respects the minimum", function()
			local function count(n: number, percent: number, rounding: string, minimum: number): number
				return CapsuleLossPolicy.countToDrop(
					n,
					{ Policy = "Percentage", Percent = percent, Rounding = rounding, MinimumDrop = minimum }
				)
			end
			t.expect(count(7, 0.5, "Up", 0)).toBe(4)
			t.expect(count(7, 0.5, "Down", 0)).toBe(3)
			t.expect(count(7, 0.5, "Nearest", 0)).toBe(4)
			t.expect(count(4, 0.5, "Up", 0)).toBe(2)
			t.expect(count(3, 0.1, "Down", 1)).toBe(1) -- minimum 1
			t.expect(count(3, 0.1, "Down", 0)).toBe(0)
			t.expect(count(2, 5, "Up", 0)).toBe(2) -- percent above 100% is capped
			t.expect(count(2, 0.5, "Up", 9)).toBe(2) -- never more than carried
		end)
		t.it("selected capsules are unique and come from the carried list", function()
			local chosen =
				CapsuleLossPolicy.select(IDS, { Policy = "Percentage", Percent = 0.6, Rounding = "Up" }, t.rng(9))
			t.expect(#chosen).toBe(5)
			local seen = {}
			for _, id in chosen do
				t.expect(table.find(IDS, id) ~= nil).toBeTruthy()
				t.expect(seen[id]).toBeNil()
				seen[id] = true
			end
		end)
		t.it("does not modify the carried list", function()
			local list = { "x", "y" }
			CapsuleLossPolicy.select(list, { Policy = "All" }, t.rng(3))
			t.expect(#list).toBe(2)
		end)
		t.it("unknown policies fall back to one capsule", function()
			t.expect(CapsuleLossPolicy.countToDrop(5, { Policy = "Typo" })).toBe(1)
		end)
		t.it("a death without recent damage uses the unattributed policy (reset exploit)", function()
			local cfg = { Policy = "OneRandom", UnattributedDeathPolicy = "All", RecentDamageSeconds = 15 }
			t.expect(CapsuleLossPolicy.forDeath(cfg, 3).Policy).toBe("OneRandom")
			t.expect(CapsuleLossPolicy.forDeath(cfg, 15).Policy).toBe("OneRandom")
			t.expect(CapsuleLossPolicy.forDeath(cfg, 16).Policy).toBe("All")
			t.expect(CapsuleLossPolicy.forDeath(cfg, math.huge).Policy).toBe("All")
			t.expect(cfg.Policy).toBe("OneRandom") -- config is not modified
			local reset = CapsuleLossPolicy.select(IDS, CapsuleLossPolicy.forDeath(cfg, math.huge), t.rng(1))
			t.expect(#reset).toBe(#IDS)
		end)
		t.it("without an unattributed policy every death uses the normal policy", function()
			t.expect(CapsuleLossPolicy.forDeath({ Policy = "OneRandom" }, math.huge).Policy).toBe("OneRandom")
		end)
	end)
end
