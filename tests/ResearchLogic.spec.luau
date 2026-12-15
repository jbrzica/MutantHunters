local ResearchLogic = require("../src/shared/Logic/ResearchLogic")
local RarityConfig = require("../src/shared/Config/RarityConfig")
local BiomeConfig = require("../src/shared/Config/BiomeConfig")
local ScientistConfig = require("../src/shared/Config/ScientistConfig")

local configs = { Rarity = RarityConfig, Biome = BiomeConfig, Scientist = ScientistConfig }

local function makeData()
	return {
		Scientists = { s1 = { Id = "s1", Rarity = "Common", Level = 1, HiredAt = 0 } },
		StoredCapsules = {},
		Mutants = {},
	}
end

local function store(data, id, rarity, storedAt, tier)
	data.StoredCapsules[id] = { Id = id, Rarity = rarity, Tier = tier or 1, State = "STORED", StoredAt = storedAt }
end

local function mutantMaker()
	local n = 0
	return function(capsule)
		n += 1
		return { Id = "m" .. n, Rarity = capsule.Rarity, FromCapsule = capsule.Id }
	end
end

return function(t)
	t.describe("ResearchLogic", function()
		t.it("Common scientist level 1 researches a Common T1 capsule in 30 s", function()
			local d =
				ResearchLogic.getDuration("Common", 1, { Id = "s", Rarity = "Common", Level = 1, HiredAt = 0 }, configs)
			t.expect(d).toBe(30)
		end)
		t.it("faster scientists and higher levels research faster; higher tiers slower", function()
			local base =
				ResearchLogic.getDuration("Rare", 1, { Id = "s", Rarity = "Common", Level = 1, HiredAt = 0 }, configs)
			local epicSci =
				ResearchLogic.getDuration("Rare", 1, { Id = "s", Rarity = "Epic", Level = 1, HiredAt = 0 }, configs)
			local leveled =
				ResearchLogic.getDuration("Rare", 1, { Id = "s", Rarity = "Common", Level = 10, HiredAt = 0 }, configs)
			local tier3 =
				ResearchLogic.getDuration("Rare", 3, { Id = "s", Rarity = "Common", Level = 1, HiredAt = 0 }, configs)
			t.expect(base).toBe(120)
			t.expect(epicSci).toBe(75) -- 120 / 1.6
			t.expect(leveled).toBeLessThan(base)
			t.expect(tier3).toBe(180) -- 120 * 1.5
		end)
		t.it("scientist stats grow per level", function()
			local s = ResearchLogic.getScientistStats(
				{ Id = "s", Rarity = "Common", Level = 5, HiredAt = 0 },
				ScientistConfig
			)
			t.expect(s.Speed).toBeNear(1.2, 1e-9)
			t.expect(s.Luck).toBeNear(1.04, 1e-9)
			t.expect(s.Efficiency).toBeNear(1.12, 1e-9)
		end)
		t.it("assigns the oldest stored capsule to an idle scientist only once", function()
			local data = makeData()
			store(data, "b", "Common", 20)
			store(data, "a", "Rare", 10)
			local started = ResearchLogic.assignIdle(data, 100, configs)
			t.expect(#started).toBe(1)
			t.expect(started[1]).toBe("a")
			t.expect(data.StoredCapsules.a.State).toBe("RESEARCHING")
			t.expect(data.StoredCapsules.a.FinishAt).toBe(220)
			t.expect(data.StoredCapsules.b.State).toBe("STORED")
			t.expect(#ResearchLogic.assignIdle(data, 101, configs)).toBe(0) -- scientist busy
		end)
		t.it("multiple scientists work in parallel", function()
			local data = makeData()
			data.Scientists.s2 = { Id = "s2", Rarity = "Rare", Level = 1, HiredAt = 5 }
			store(data, "a", "Common", 1)
			store(data, "b", "Common", 2)
			store(data, "c", "Common", 3)
			local started = ResearchLogic.assignIdle(data, 0, configs)
			t.expect(#started).toBe(2)
			t.expect(data.StoredCapsules.a.ScientistId).toBe("s1")
			t.expect(data.StoredCapsules.b.ScientistId).toBe("s2")
		end)
		t.it("completes finished research exactly once and atomically swaps capsule for mutant", function()
			local data = makeData()
			store(data, "a", "Common", 0)
			ResearchLogic.assignIdle(data, 0, configs)
			local make = mutantMaker()
			t.expect(#ResearchLogic.completeFinished(data, 29, 100, make)).toBe(0) -- not yet
			local done = ResearchLogic.completeFinished(data, 30, 100, make)
			t.expect(#done).toBe(1)
			t.expect(data.StoredCapsules.a).toBeNil()
			t.expect(data.Mutants.m1.FromCapsule).toBe("a")
			t.expect(#ResearchLogic.completeFinished(data, 31, 100, make)).toBe(0) -- never again
			local count = 0
			for _ in data.Mutants do
				count += 1
			end
			t.expect(count).toBe(1)
		end)
		t.it("waits instead of completing when the mutant collection is full", function()
			local data = makeData()
			data.Mutants.existing = { Id = "existing" }
			store(data, "a", "Common", 0)
			ResearchLogic.assignIdle(data, 0, configs)
			local done = ResearchLogic.completeFinished(data, 100, 1, mutantMaker())
			t.expect(#done).toBe(0)
			t.expect(data.StoredCapsules.a.State).toBe("RESEARCHING")
			t.expect(data.StoredCapsules.a.Blocked).toBe("MutantsFull")
		end)
		t.it("pauses timers while offline and resumes with the same remaining time", function()
			local data = makeData()
			store(data, "a", "Common", 0)
			ResearchLogic.assignIdle(data, 0, configs) -- finishes at 30
			ResearchLogic.pauseAll(data, 10) -- 20 s left
			t.expect(data.StoredCapsules.a.FinishAt).toBeNil()
			t.expect(data.StoredCapsules.a.RemainingSeconds).toBe(20)
			t.expect(#ResearchLogic.completeFinished(data, 99999, 100, mutantMaker())).toBe(0) -- paused never completes
			ResearchLogic.resumeAll(data, 1000)
			t.expect(data.StoredCapsules.a.FinishAt).toBe(1020)
		end)
		t.it("repair fixes bad scientist links and deletes consumed capsules", function()
			local data = makeData()
			data.StoredCapsules.a = {
				Id = "a",
				Rarity = "Common",
				Tier = 1,
				State = "RESEARCHING",
				StoredAt = 1,
				ScientistId = "s1",
				FinishAt = 50,
			}
			data.StoredCapsules.b = {
				Id = "b",
				Rarity = "Common",
				Tier = 1,
				State = "RESEARCHING",
				StoredAt = 2,
				ScientistId = "s1",
				FinishAt = 50,
			}
			data.StoredCapsules.c = {
				Id = "c",
				Rarity = "Common",
				Tier = 1,
				State = "RESEARCHING",
				StoredAt = 3,
				ScientistId = "ghost",
				FinishAt = 50,
			}
			data.StoredCapsules.d = { Id = "d", Rarity = "Common", Tier = 1, State = "CONSUMED", StoredAt = 4 }
			local fixes = ResearchLogic.repair(data)
			t.expect(fixes).toBe(3)
			t.expect(data.StoredCapsules.a.State).toBe("RESEARCHING")
			t.expect(data.StoredCapsules.b.State).toBe("STORED")
			t.expect(data.StoredCapsules.c.State).toBe("STORED")
			t.expect(data.StoredCapsules.d).toBeNil() -- consumed capsules are deleted, never revived
		end)
	end)
end
