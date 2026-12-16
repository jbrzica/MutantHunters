local CapsuleLedger = require("../src/shared/Logic/CapsuleLedger")

return function(t)
	t.describe("CapsuleLedger", function()
		t.it("allows only the designed transitions", function()
			local allowed = {
				{ "WORLD", "CARRIED" },
				{ "CARRIED", "WORLD" },
				{ "CARRIED", "STORED" },
				{ "STORED", "RESEARCHING" },
				{ "RESEARCHING", "CONSUMED" },
			}
			for _, pair in allowed do
				t.expect(CapsuleLedger.canTransition(pair[1], pair[2])).toBeTruthy()
			end
			local denied = {
				{ "WORLD", "STORED" },
				{ "WORLD", "CONSUMED" },
				{ "STORED", "WORLD" },
				{ "STORED", "CARRIED" },
				{ "RESEARCHING", "STORED" },
				{ "CONSUMED", "WORLD" },
				{ "CONSUMED", "STORED" },
				{ "BOGUS", "WORLD" },
			}
			for _, pair in denied do
				t.expect(CapsuleLedger.canTransition(pair[1], pair[2])).toBeFalsy()
			end
		end)

		t.it("runs the full happy path WORLD -> CARRIED -> STORED", function()
			local ledger = CapsuleLedger.new(1)
			local rec = ledger:create("c1", "Rare", 1, 0, 5)
			t.expect(rec.State).toBe("WORLD")
			t.expect(ledger:isSpawnPointOccupied(5)).toBeTruthy()
			local ok = ledger:tryPickup("c1", 100, 1)
			t.expect(ok).toBeTruthy()
			t.expect(ledger:get("c1").State).toBe("CARRIED")
			t.expect(ledger:getCarried(100)[1].Id).toBe("c1")
			t.expect(ledger:isSpawnPointOccupied(5)).toBeFalsy()
			local deposited, reason, stored = ledger:tryDeposit("c1", 100)
			t.expect(deposited).toBeTruthy()
			t.expect(reason).toBe("Ok")
			t.expect(stored.State).toBe("STORED")
			t.expect(ledger:get("c1")).toBeNil()
			t.expect(#ledger:getCarried(100)).toBe(0)
			t.expect(ledger:isCarrying(100)).toBeFalsy()
		end)

		t.it("prevents two players picking up the same capsule", function()
			local ledger = CapsuleLedger.new(1)
			ledger:create("c1", "Common", 1, 0)
			local a = ledger:tryPickup("c1", 1, 0)
			local b, reason = ledger:tryPickup("c1", 2, 0)
			t.expect(a).toBeTruthy()
			t.expect(b).toBeFalsy()
			t.expect(reason).toBe("NotInWorld")
			t.expect(ledger:get("c1").CarrierId).toBe(1)
		end)

		t.it("default capacity 1 (starter backpack) limits each player to one carried capsule", function()
			local ledger = CapsuleLedger.new(1)
			ledger:create("c1", "Common", 1, 0)
			ledger:create("c2", "Common", 1, 0)
			t.expect(ledger:tryPickup("c1", 1, 0)).toBeTruthy()
			local ok, reason = ledger:tryPickup("c2", 1, 0)
			t.expect(ok).toBeFalsy()
			t.expect(reason).toBe("BackpackFull")
		end)

		t.it("drop returns the capsule to WORLD and applies a pickup cooldown only to the dropper", function()
			local ledger = CapsuleLedger.new(1)
			ledger:create("c1", "Epic", 1, 0)
			ledger:tryPickup("c1", 1, 0)
			local dropped = ledger:drop(1, 10, 2)
			t.expect(dropped.State).toBe("WORLD")
			t.expect(dropped.Dropped).toBeTruthy()
			local again, reason = ledger:tryPickup("c1", 1, 11)
			t.expect(again).toBeFalsy()
			t.expect(reason).toBe("PickupCooldown")
			t.expect(ledger:tryPickup("c1", 2, 11)).toBeTruthy() -- another player can steal it
		end)

		t.it("death drop (no cooldown) lets the killer pick it up immediately", function()
			local ledger = CapsuleLedger.new(1)
			ledger:create("c1", "Legendary", 1, 0)
			ledger:tryPickup("c1", 1, 0)
			ledger:drop(1, 5, nil)
			t.expect(ledger:tryPickup("c1", 2, 5)).toBeTruthy()
		end)

		t.it("drop with nothing carried does nothing", function()
			local ledger = CapsuleLedger.new(1)
			t.expect(ledger:drop(1, 0, 2)).toBeNil()
		end)

		t.it("rejects deposits from non-carriers and repeated deposits", function()
			local ledger = CapsuleLedger.new(1)
			ledger:create("c1", "Rare", 1, 0)
			local ok1, r1 = ledger:tryDeposit("c1", 1)
			t.expect(ok1).toBeFalsy()
			t.expect(r1).toBe("NotCarried")
			ledger:tryPickup("c1", 1, 0)
			local ok2, r2 = ledger:tryDeposit("c1", 2)
			t.expect(ok2).toBeFalsy()
			t.expect(r2).toBe("NotYourCapsule")
			t.expect(ledger:tryDeposit("c1", 1)).toBeTruthy()
			local ok3, r3 = ledger:tryDeposit("c1", 1)
			t.expect(ok3).toBeFalsy()
			t.expect(r3).toBe("NoSuchCapsule")
		end)

		t.it("never recreates a deposited (consumed) id or a duplicate id", function()
			local ledger = CapsuleLedger.new(1)
			ledger:create("c1", "Rare", 1, 0)
			local _, dup = ledger:create("c1", "Rare", 1, 0)
			t.expect(dup).toBe("DuplicateId")
			ledger:tryPickup("c1", 1, 0)
			ledger:tryDeposit("c1", 1)
			local rec, reason = ledger:create("c1", "Mythic", 1, 1)
			t.expect(rec).toBeNil()
			t.expect(reason).toBe("DuplicateId")
			local _, bad = ledger:create("", "Rare", 1, 0)
			t.expect(bad).toBe("InvalidId")
		end)

		t.it("remove only works on WORLD capsules", function()
			local ledger = CapsuleLedger.new(1)
			ledger:create("c1", "Common", 1, 0)
			ledger:create("c2", "Common", 1, 0)
			ledger:tryPickup("c2", 1, 0)
			t.expect(ledger:remove("c2")).toBeFalsy()
			t.expect(ledger:remove("c1")).toBeTruthy()
			t.expect(ledger:remove("c1")).toBeFalsy()
		end)

		t.it("counts natural world capsules per tier (dropped ones excluded)", function()
			local ledger = CapsuleLedger.new(1)
			ledger:create("a", "Common", 1, 0, 1)
			ledger:create("b", "Common", 1, 0, 2)
			ledger:create("c", "Common", 2, 0, 3)
			t.expect(ledger:countWorld(1)).toBe(2)
			ledger:tryPickup("a", 1, 0)
			t.expect(ledger:countWorld(1)).toBe(1)
			ledger:drop(1, 1, nil)
			t.expect(ledger:countWorld(1)).toBe(1) -- dropped capsules don't count toward natural spawns
			t.expect(ledger:countWorld()).toBe(3)
		end)

		t.it("stress: 1000 random operations never break invariants", function()
			local rng = t.rng(2024)
			local ledger = CapsuleLedger.new(1)
			local players = { 1, 2, 3, 4, 5 }
			local capacities = { [1] = 1, [2] = 2, [3] = 4, [4] = 10, [5] = 3 }
			local stored = {}
			local created = 0
			for step = 1, 1000 do
				local r = rng()
				local player = players[math.floor(rng() * #players) + 1]
				if r < 0.2 then
					created += 1
					ledger:create("cap" .. created, "Common", 1, step)
				elseif r < 0.55 then
					local id = "cap" .. (math.floor(rng() * math.max(1, created)) + 1)
					ledger:tryPickup(id, player, step, capacities[player])
				elseif r < 0.75 then
					ledger:drop(player, step, 2)
				else
					local carried = ledger:getCarried(player)[1]
					if carried then
						local ok, _, rec = ledger:tryDeposit(carried.Id, player)
						if ok then
							t.expect(stored[rec.Id]).toBeNil() -- never stored twice
							stored[rec.Id] = true
						end
					end
				end
				-- Invariants: carriedBy lists and records agree; each capsule is listed exactly once;
				-- nobody carries more than their capacity.
				local listed = {}
				for userId, list in ledger.carriedBy do
					t.expect(#list > 0).toBeTruthy()
					t.expect(#list <= capacities[userId]).toBeTruthy()
					for _, id in list do
						t.expect(listed[id]).toBeNil()
						listed[id] = true
						t.expect(ledger.records[id].CarrierId).toBe(userId)
					end
				end
				for id, rec in ledger.records do
					t.expect(stored[id]).toBeNil() -- stored capsules are gone from the world
					if rec.State == "CARRIED" then
						t.expect(listed[id]).toBe(true)
					else
						t.expect(rec.State).toBe("WORLD")
						t.expect(listed[id]).toBeNil()
					end
				end
			end
		end)

		t.it("v4: disconnect releases carried capsules without dropping them", function()
			local ledger = CapsuleLedger.new(1)
			ledger:create("a", "Rare", 1, 0, nil)
			ledger:create("b", "Epic", 2, 0, nil)
			ledger:tryPickup("a", 7, 0, 5)
			ledger:tryPickup("b", 7, 0, 5)
			local released = ledger:releaseCarried(7)
			t.expect(#released).toBe(2)
			t.expect(ledger:get("a")).toBeNil() -- gone from this server, not on the ground
			t.expect(ledger:countWorld(nil)).toBe(0)
			t.expect(ledger:isCarrying(7)).toBeFalsy()
			t.expect(#ledger:releaseCarried(7)).toBe(0) -- second call is a no-op
		end)

		t.it("v4: join restores in-flight capsules exactly once", function()
			local ledger = CapsuleLedger.new(1)
			local entries = { { Id = "a", Rarity = "Rare", Tier = 1 }, { Id = "b", Rarity = "Epic", Tier = 2 } }
			t.expect(ledger:restoreCarried(7, entries, 0)).toBe(2)
			t.expect(ledger:countCarried(7)).toBe(2)
			t.expect(ledger:get("a").State).toBe("CARRIED")
			-- the same entries again (double join event) create nothing
			t.expect(ledger:restoreCarried(7, entries, 0)).toBe(0)
			t.expect(ledger:countCarried(7)).toBe(2)
			-- a restored capsule deposits normally, and a consumed id can never come back
			local ok = ledger:tryDeposit("a", 7)
			t.expect(ok).toBeTruthy()
			t.expect(ledger:restoreCarried(9, { { Id = "a", Rarity = "Rare", Tier = 1 } }, 0)).toBe(0)
		end)

		t.it("v4: restore skips ids that already exist on this server", function()
			local ledger = CapsuleLedger.new(1)
			ledger:create("a", "Rare", 1, 0, nil) -- someone else's world capsule with the same id
			t.expect(ledger:restoreCarried(7, { { Id = "a", Rarity = "Rare", Tier = 1 } }, 0)).toBe(0)
			t.expect(ledger:get("a").State).toBe("WORLD")
		end)
	end)
end
