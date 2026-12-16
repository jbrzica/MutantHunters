-- Persistence tests: session locking, retries, never overwriting on error, duplicate prevention.
local ProfileStore = require("../src/server/Data/ProfileStore")
local MockStore = require("../src/server/Data/MockStore")
local DataSchema = require("../src/server/Data/DataSchema")

local CONFIG = {
	SessionLockTimeoutSeconds = 300,
	LoadAttempts = 4,
	LoadRetryDelaySeconds = 5,
	SaveAttempts = 3,
}

local STARTER = {
	StartingCoins = 100,
	StarterScientistRarity = "Common",
	StarterWeapons = { "ToxicMachete" },
	StarterBackpack = "T1_Pouch",
	StarterCarrier = "C1_Clip",
	StarterConsumables = {},
}

-- A fake clock that advances when the store "waits".
local function makeServer(adapter, jobId, clock, ids)
	return ProfileStore.new({
		adapter = adapter,
		jobId = jobId,
		now = function()
			return clock.t
		end,
		wait = function(seconds)
			clock.t += seconds
		end,
		config = CONFIG,
		createDefault = function()
			return DataSchema.createDefault(STARTER, ids, clock.t)
		end,
		prepare = function(d)
			DataSchema.migrate(d)
			return d
		end,
		log = function() end,
	})
end

return function(t)
	t.describe("ProfileStore", function()
		t.it("lock evaluation: free, ours, stale, locked", function()
			t.expect(ProfileStore.evaluateLock(nil, "A", 100, 300)).toBe("Free")
			t.expect(ProfileStore.evaluateLock({ JobId = "A", Time = 0 }, "A", 100, 300)).toBe("Ours")
			t.expect(ProfileStore.evaluateLock({ JobId = "B", Time = 50 }, "A", 100, 300)).toBe("LockedByOther")
			t.expect(ProfileStore.evaluateLock({ JobId = "B", Time = 0 }, "A", 400, 300)).toBe("Stale")
			t.expect(ProfileStore.canSave(nil, "A")).toBeFalsy()
			t.expect(ProfileStore.canSave({ JobId = "B" }, "A")).toBeFalsy()
			t.expect(ProfileStore.canSave({ JobId = "A" }, "A")).toBeTruthy()
		end)

		t.it("creates default data for a new player and takes the lock", function()
			local mock = MockStore.new()
			local clock = { t = 1000 }
			local server = makeServer(mock, "A", clock, t.idMaker())
			local ok, data = server:load("Player_1")
			t.expect(ok).toBeTruthy()
			t.expect(data.Coins).toBe(100)
			t.expect(mock.records.Player_1.Lock.JobId).toBe("A")
		end)

		t.it("saves, releases and reloads the same data", function()
			local mock = MockStore.new()
			local clock = { t = 0 }
			local a = makeServer(mock, "A", clock, t.idMaker())
			local _, data = a:load("Player_1")
			data.Coins = 777
			t.expect((a:save("Player_1", data, true))).toBeTruthy()
			t.expect(mock.records.Player_1.Lock).toBeNil()
			local b = makeServer(mock, "B", clock, t.idMaker())
			local ok, again = b:load("Player_1")
			t.expect(ok).toBeTruthy()
			t.expect(again.Coins).toBe(777)
		end)

		t.it("waits for another server's fresh lock, then steals on the final attempt", function()
			local mock = MockStore.new()
			local clock = { t = 0 }
			local a = makeServer(mock, "A", clock, t.idMaker())
			a:load("Player_1")
			local b = makeServer(mock, "B", clock, t.idMaker())
			local ok, data = b:load("Player_1")
			t.expect(ok).toBeTruthy() -- stole on the last attempt
			t.expect(mock.records.Player_1.Lock.JobId).toBe("B")
			t.expect(clock.t).toBe(15) -- waited 3 x 5 s first
			t.expect(data ~= nil).toBeTruthy()
		end)

		t.it("takes a stale lock immediately (crashed server)", function()
			local mock = MockStore.new()
			local clock = { t = 0 }
			makeServer(mock, "A", clock, t.idMaker()):load("Player_1")
			clock.t = 1000
			local b = makeServer(mock, "B", clock, t.idMaker())
			local before = clock.t
			t.expect((b:load("Player_1"))).toBeTruthy()
			t.expect(clock.t).toBe(before) -- no waiting
		end)

		t.it("DUPLICATION TEST: old server cannot save after another server took the data", function()
			local mock = MockStore.new()
			local clock = { t = 0 }
			local a = makeServer(mock, "A", clock, t.idMaker())
			local _, dataA = a:load("Player_1")
			dataA.Mutants.rare = { Id = "rare" }
			a:save("Player_1", dataA, false) -- autosave on A
			-- Player rejoins on server B while A is still holding the session (B steals the lock)
			local b = makeServer(mock, "B", clock, t.idMaker())
			local _, dataB = b:load("Player_1")
			t.expect(dataB.Mutants.rare ~= nil).toBeTruthy()
			-- Server B spends the mutant (e.g. sells it) and saves
			dataB.Mutants.rare = nil
			dataB.Coins += 5000
			t.expect((b:save("Player_1", dataB, false))).toBeTruthy()
			-- Server A tries to save its stale copy (which still has the mutant) -> rejected
			local okA, reasonA = a:save("Player_1", dataA, true)
			t.expect(okA).toBeFalsy()
			t.expect(reasonA).toBe("LockLost")
			t.expect(mock.records.Player_1.Data.Mutants.rare).toBeNil() -- no duplicate
			t.expect(mock.records.Player_1.Data.Coins).toBe(5100)
		end)

		t.it("never returns default data when the store keeps failing", function()
			local mock = MockStore.new()
			local clock = { t = 0 }
			local a = makeServer(mock, "A", clock, t.idMaker())
			local _, data = a:load("Player_1")
			data.Coins = 99999
			a:save("Player_1", data, true)
			mock.failNext = 100
			local b = makeServer(mock, "B", clock, t.idMaker())
			local ok, reason = b:load("Player_1")
			t.expect(ok).toBeFalsy()
			t.expect(reason).toBe("Error")
			mock.failNext = 0
			t.expect(mock.records.Player_1.Data.Coins).toBe(99999) -- untouched
		end)

		t.it("retries temporary failures on load and save", function()
			local mock = MockStore.new()
			local clock = { t = 0 }
			local a = makeServer(mock, "A", clock, t.idMaker())
			mock.failNext = 2
			local ok, data = a:load("Player_1")
			t.expect(ok).toBeTruthy()
			mock.failNext = 2
			data.Coins = 5
			t.expect((a:save("Player_1", data, false))).toBeTruthy()
			t.expect(mock.records.Player_1.Data.Coins).toBe(5)
		end)

		t.it("save fails with Error (not data loss) when every attempt fails", function()
			local mock = MockStore.new()
			local clock = { t = 0 }
			local a = makeServer(mock, "A", clock, t.idMaker())
			local _, data = a:load("Player_1")
			mock.failNext = 10
			local ok, reason = a:save("Player_1", data, false)
			t.expect(ok).toBeFalsy()
			t.expect(reason).toBe("Error")
		end)

		t.it("stored data is a copy: later changes to live data are not saved until the next save", function()
			local mock = MockStore.new()
			local clock = { t = 0 }
			local a = makeServer(mock, "A", clock, t.idMaker())
			local _, data = a:load("Player_1")
			data.Coins = 1
			a:save("Player_1", data, false)
			data.Coins = 2
			t.expect(mock.records.Player_1.Data.Coins).toBe(1)
		end)
	end)
end
