-- Backpack rules: capacities, purchases, equipping, repair, multi-capsule carrying.
local BackpackLogic = require("../src/shared/Logic/BackpackLogic")
local CapsuleLedger = require("../src/shared/Logic/CapsuleLedger")
local EquipmentConfig = require("../src/shared/Config/EquipmentConfig")

local function data(overrides: any?): any
	local d = {
		Coins = 0,
		Level = 1,
		DefeatedBosses = {},
		Equipment = { OwnedBackpacks = { T1_Pouch = true }, EquippedBackpack = "T1_Pouch" },
	}
	for k, v in overrides or {} do
		d[k] = v
	end
	return d
end

local SAFE = { CarriedCount = 0, InCombat = false, InSafeZone = true }

return function(t)
	t.describe("Backpacks", function()
		t.it("the starter backpack has exactly one slot and is free", function()
			local starter = EquipmentConfig.Backpacks[EquipmentConfig.StarterBackpack]
			t.expect(starter.Capacity).toBe(1)
			t.expect(starter.Cost).toBe(0)
			t.expect(starter.Grade).toBe("Standard")
			t.expect(BackpackLogic.getCapacity(data(), EquipmentConfig)).toBe(1)
		end)
		t.it("standard capacities per tier match the design (1-3, 3-5, 6-8, 8-10)", function()
			local expected = { [1] = { 1, 2, 3 }, [2] = { 3, 4, 5 }, [3] = { 6, 7, 8 }, [4] = { 8, 9, 10 } }
			for tier, capacities in expected do
				local found = {}
				for _, id in EquipmentConfig.BackpackOrder do
					local info = EquipmentConfig.Backpacks[id]
					if info.Tier == tier and info.Grade == "Standard" then
						table.insert(found, info.Capacity)
					end
				end
				table.sort(found)
				t.expect(#found).toBe(#capacities)
				for i, c in capacities do
					t.expect(found[i]).toBe(c)
				end
			end
		end)
		t.it("elite capacities are 4 / 6 / 9 and none above the maximum of 10", function()
			local elite = {}
			for _, info in EquipmentConfig.Backpacks do
				t.expect(info.Capacity <= EquipmentConfig.MaxBackpackCapacity).toBeTruthy()
				t.expect(info.Capacity >= 1).toBeTruthy()
				if info.Grade == "Elite" then
					elite[info.Tier] = info.Capacity
				end
			end
			t.expect(elite[1]).toBe(4)
			t.expect(elite[2]).toBe(6)
			t.expect(elite[3]).toBe(9)
			t.expect(EquipmentConfig.MaxBackpackCapacity).toBe(10)
		end)
		t.it("elite backpacks cost much more than the best standard backpack of their tier", function()
			for _, info in EquipmentConfig.Backpacks do
				if info.Grade == "Elite" then
					for _, other in EquipmentConfig.Backpacks do
						if other.Tier == info.Tier and other.Grade == "Standard" then
							t.expect(info.Cost >= other.Cost * 5).toBeTruthy()
						end
					end
				end
			end
		end)
		t.it("backpacks have no stat fields (stats only come from enchantments)", function()
			local allowed = {
				DisplayName = true,
				Tier = true,
				Grade = true,
				Capacity = true,
				EnchantSlots = true,
				Cost = true,
				Requirements = true,
				Color = true,
			}
			for id, info in EquipmentConfig.Backpacks do
				for key in info do
					if not allowed[key] then
						error(id .. " has a non-capacity field: " .. key)
					end
				end
				t.expect(info.EnchantSlots).toBe(1)
			end
		end)
		t.it("BackpackOrder lists every backpack exactly once", function()
			local seen = {}
			for _, id in EquipmentConfig.BackpackOrder do
				t.expect(EquipmentConfig.Backpacks[id] ~= nil).toBeTruthy()
				t.expect(seen[id]).toBeNil()
				seen[id] = true
			end
			for id in EquipmentConfig.Backpacks do
				t.expect(seen[id]).toBe(true)
			end
		end)
		t.it("capacity follows the equipped backpack, falls back to the starter if invalid", function()
			local d = data({
				Equipment = {
					OwnedBackpacks = { T1_Pouch = true, T1_Rucksack = true },
					EquippedBackpack = "T1_Rucksack",
				},
			})
			t.expect(BackpackLogic.getCapacity(d, EquipmentConfig)).toBe(3)
			d.Equipment.EquippedBackpack = "T4_Singularity" -- not owned
			t.expect(BackpackLogic.getCapacity(d, EquipmentConfig)).toBe(1)
			d.Equipment.EquippedBackpack = "Hacked"
			t.expect(BackpackLogic.getCapacity(d, EquipmentConfig)).toBe(1)
		end)
		t.it("purchases check ownership, level, boss key and coins", function()
			t.expect(select(2, BackpackLogic.canBuy(data({ Coins = 1e9 }), "T1_Pouch", EquipmentConfig)))
				.toBe("AlreadyOwned")
			t.expect(select(2, BackpackLogic.canBuy(data({ Coins = 1e9 }), "Nope", EquipmentConfig))).toBe("Unknown")
			t.expect(select(2, BackpackLogic.canBuy(data({ Coins = 1e9, Level = 1 }), "T1_Satchel", EquipmentConfig)))
				.toBe("Level")
			t.expect(select(2, BackpackLogic.canBuy(data({ Coins = 10, Level = 2 }), "T1_Satchel", EquipmentConfig)))
				.toBe("Coins")
			t.expect((BackpackLogic.canBuy(data({ Coins = 1500, Level = 2 }), "T1_Satchel", EquipmentConfig)))
				.toBeTruthy()
			-- Elite needs the Tier 1 boss even with infinite coins and a high level
			t.expect(
				select(2, BackpackLogic.canBuy(data({ Coins = 1e12, Level = 40 }), "T1_EliteHauler", EquipmentConfig))
			)
				.toBe("Boss")
			local withBoss = data({ Coins = 1e12, Level = 40, DefeatedBosses = { Tier1Boss = true } })
			t.expect((BackpackLogic.canBuy(withBoss, "T1_EliteHauler", EquipmentConfig))).toBeTruthy()
		end)
		t.it("requirements (used by every acquisition path) cannot be skipped with coins", function()
			local rich = data({ Coins = 1e15, Level = 1 })
			for id, info in EquipmentConfig.Backpacks do
				if info.Requirements.MinLevel > 1 then
					t.expect((BackpackLogic.meetsRequirements(rich, id, EquipmentConfig))).toBeFalsy()
				end
			end
		end)
		t.it("equipping: owned, safe zone, out of combat, enough slots for carried capsules", function()
			local d = data({
				Equipment = {
					OwnedBackpacks = { T1_Pouch = true, T1_Rucksack = true },
					EquippedBackpack = "T1_Rucksack",
				},
			})
			t.expect(select(2, BackpackLogic.canEquip(d, "T1_Satchel", SAFE, EquipmentConfig))).toBe("NotOwned")
			t.expect(select(2, BackpackLogic.canEquip(d, "T1_Rucksack", SAFE, EquipmentConfig))).toBe("AlreadyEquipped")
			t.expect(
				select(
					2,
					BackpackLogic.canEquip(
						d,
						"T1_Pouch",
						{ CarriedCount = 0, InCombat = true, InSafeZone = true },
						EquipmentConfig
					)
				)
			).toBe("InCombat")
			t.expect(
				select(
					2,
					BackpackLogic.canEquip(
						d,
						"T1_Pouch",
						{ CarriedCount = 0, InCombat = false, InSafeZone = false },
						EquipmentConfig
					)
				)
			).toBe("NotSafeZone")
			-- Carrying 2 capsules: the 1-slot pouch is too small
			t.expect(
				select(
					2,
					BackpackLogic.canEquip(
						d,
						"T1_Pouch",
						{ CarriedCount = 2, InCombat = false, InSafeZone = true },
						EquipmentConfig
					)
				)
			).toBe("TooSmall")
			t.expect(
				(
					BackpackLogic.canEquip(
						d,
						"T1_Pouch",
						{ CarriedCount = 1, InCombat = false, InSafeZone = true },
						EquipmentConfig
					)
				)
			).toBeTruthy()
		end)
		t.it("repair keeps owned backpacks, restores the starter, fixes the equipped one", function()
			local d = data({
				Equipment = {
					OwnedBackpacks = { T1_Rucksack = true, Removed = true, T1_Satchel = "yes" },
					EquippedBackpack = "Removed",
				},
			})
			local fixes = BackpackLogic.repair(d, EquipmentConfig)
			t.expect(fixes > 0).toBeTruthy()
			t.expect(d.Equipment.OwnedBackpacks.T1_Rucksack).toBe(true)
			t.expect(d.Equipment.OwnedBackpacks.T1_Pouch).toBe(true)
			t.expect(d.Equipment.OwnedBackpacks.Removed).toBeNil()
			t.expect(d.Equipment.OwnedBackpacks.T1_Satchel).toBeNil()
			t.expect(d.Equipment.EquippedBackpack).toBe("T1_Pouch")
			t.expect(BackpackLogic.repair(d, EquipmentConfig)).toBe(0) -- already clean
		end)
	end)

	t.describe("Carrying several capsules (ledger + backpack capacity)", function()
		t.it("rejects pickup when the backpack is full", function()
			local ledger = CapsuleLedger.new(1)
			for i = 1, 4 do
				ledger:create("c" .. i, "Common", 1, 0)
			end
			for i = 1, 3 do
				t.expect((ledger:tryPickup("c" .. i, 7, 0, 3))).toBeTruthy()
			end
			local ok, reason = ledger:tryPickup("c4", 7, 0, 3)
			t.expect(ok).toBeFalsy()
			t.expect(reason).toBe("BackpackFull")
			t.expect(ledger:get("c4").State).toBe("WORLD")
			t.expect(ledger:countCarried(7)).toBe(3)
		end)
		t.it("every capsule uses exactly one slot whatever its rarity or tier", function()
			local ledger = CapsuleLedger.new(1)
			ledger:create("a", "Exotic", 4, 0)
			ledger:create("b", "Common", 1, 0)
			t.expect((ledger:tryPickup("a", 1, 0, 2))).toBeTruthy()
			t.expect((ledger:tryPickup("b", 1, 0, 2))).toBeTruthy()
			t.expect(ledger:countCarried(1)).toBe(2)
		end)
		t.it("picks up several capsules and keeps pickup order", function()
			local ledger = CapsuleLedger.new(1)
			for i = 1, 3 do
				ledger:create("c" .. i, "Rare", 1, 0, i)
				ledger:tryPickup("c" .. i, 1, i, 10)
			end
			local carried = ledger:getCarried(1)
			t.expect(#carried).toBe(3)
			t.expect(carried[1].Id).toBe("c1")
			t.expect(carried[3].Id).toBe("c3")
			for i = 1, 3 do
				t.expect(ledger:isSpawnPointOccupied(i)).toBeFalsy()
			end
		end)
		t.it("duplicate pickup attempts of the same capsule fail (same player or another player)", function()
			local ledger = CapsuleLedger.new(1)
			ledger:create("c1", "Epic", 1, 0)
			t.expect((ledger:tryPickup("c1", 1, 0, 5))).toBeTruthy()
			t.expect(select(2, ledger:tryPickup("c1", 1, 0, 5))).toBe("NotInWorld")
			t.expect(select(2, ledger:tryPickup("c1", 2, 0, 5))).toBe("NotInWorld")
			t.expect(ledger:countCarried(1)).toBe(1)
			t.expect(ledger:countCarried(2)).toBe(0)
		end)
		t.it("voluntary drop removes the most recent capsule, or a chosen one", function()
			local ledger = CapsuleLedger.new(1)
			for i = 1, 3 do
				ledger:create("c" .. i, "Common", 1, 0)
				ledger:tryPickup("c" .. i, 1, 0, 3)
			end
			t.expect(ledger:drop(1, 1, 2).Id).toBe("c3")
			t.expect(ledger:drop(1, 1, 2, "c1").Id).toBe("c1")
			t.expect(ledger:drop(1, 1, 2, "c1")).toBeNil() -- not carried any more
			t.expect(ledger:drop(1, 1, 2, "nope")).toBeNil()
			t.expect(ledger:getCarried(1)[1].Id).toBe("c2")
			t.expect(ledger:get("c1").State).toBe("WORLD")
		end)
		t.it("dropMany only drops capsules this player really carries", function()
			local ledger = CapsuleLedger.new(1)
			for i = 1, 3 do
				ledger:create("c" .. i, "Common", 1, 0)
			end
			ledger:tryPickup("c1", 1, 0, 3)
			ledger:tryPickup("c2", 1, 0, 3)
			ledger:tryPickup("c3", 2, 0, 3)
			local dropped = ledger:dropMany(1, { "c1", "c3", "c1" }, 5, nil)
			t.expect(#dropped).toBe(1)
			t.expect(dropped[1].Id).toBe("c1")
			t.expect(ledger:get("c3").CarrierId).toBe(2)
			t.expect(#ledger:dropAll(1, 6, nil)).toBe(1)
			t.expect(ledger:isCarrying(1)).toBeFalsy()
		end)
		t.it("deposits several capsules one by one; each id can be stored only once", function()
			local ledger = CapsuleLedger.new(1)
			for i = 1, 4 do
				ledger:create("c" .. i, "Common", 1, 0)
				ledger:tryPickup("c" .. i, 1, 0, 4)
			end
			local stored = {}
			for _, record in ledger:getCarried(1) do
				local ok, _, rec = ledger:tryDeposit(record.Id, 1)
				t.expect(ok).toBeTruthy()
				t.expect(stored[rec.Id]).toBeNil()
				stored[rec.Id] = true
			end
			t.expect(ledger:isCarrying(1)).toBeFalsy()
			for id in stored do
				t.expect(select(2, ledger:tryDeposit(id, 1))).toBe("NoSuchCapsule")
				t.expect(select(2, ledger:create(id, "Common", 1, 0))).toBe("DuplicateId")
			end
		end)
		t.it("cannot deposit a capsule carried by someone else", function()
			local ledger = CapsuleLedger.new(1)
			ledger:create("c1", "Rare", 1, 0)
			ledger:create("c2", "Rare", 1, 0)
			ledger:tryPickup("c1", 1, 0, 2)
			ledger:tryPickup("c2", 2, 0, 2)
			t.expect(select(2, ledger:tryDeposit("c1", 2))).toBe("NotYourCapsule")
			t.expect(ledger:get("c1").CarrierId).toBe(1)
		end)
	end)
end
