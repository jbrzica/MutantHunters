-- Gear catalog (weapons, armor, consumables) and GearLogic: gates, upgrades, selling, load repair.
local GearLogic = require("../src/shared/Logic/GearLogic")
local CombatMath = require("../src/shared/Logic/CombatMath")
local CombatConfig = require("../src/shared/Config/CombatConfig")
local MaterialConfig = require("../src/shared/Config/MaterialConfig")

local function data(level: number, coins: number, bosses: { [string]: boolean }?): any
	return {
		Level = level,
		Coins = coins,
		DefeatedBosses = bosses or {},
		Equipment = {
			WeaponLevels = { ToxicMachete = 1, SporeBlaster = 1 },
			EquippedMelee = "ToxicMachete",
			EquippedRanged = "SporeBlaster",
			OwnedArmor = { None = true },
			EquippedArmor = "None",
		},
	}
end

local function bestDps(tier: number, kind: string, level: number): number
	local best = 0
	for id, w in CombatConfig.Weapons do
		if w.Tier == tier and w.Kind == kind and w.Grade == "Standard" then
			best = math.max(best, CombatMath.weaponDps(id, level, CombatConfig))
		end
	end
	return best
end

return function(t)
	t.describe("Gear catalog", function()
		t.it("every tier has all three melee and all three ranged archetypes", function()
			for tier = 1, 4 do
				local seen = {}
				for _, w in CombatConfig.Weapons do
					if w.Tier == tier and w.Grade == "Standard" then
						seen[w.Archetype] = true
					end
				end
				for _, archetype in { "Blade", "Striker", "Maul", "Rapid", "Bolter", "Launcher" } do
					if not seen[archetype] then
						error(string.format("tier %d has no %s", tier, archetype))
					end
				end
			end
		end)
		t.it("every tier has light, balanced and heavy armor", function()
			for tier = 1, 4 do
				local seen = {}
				for id, a in CombatConfig.Armor do
					if id ~= "None" and a.Tier == tier and a.Grade == "Standard" then
						seen[a.Style] = true
					end
				end
				t.expect(seen.Light and seen.Balanced and seen.Heavy).toBeTruthy()
			end
		end)
		t.it("a maxed weapon never beats the next tier's best standard weapon at level 1", function()
			for tier = 1, 3 do
				for _, kind in { "Melee", "Ranged" } do
					local maxed = bestDps(tier, kind, 5)
					local nextBase = bestDps(tier + 1, kind, 1)
					if maxed > nextBase then
						error(
							string.format(
								"tier %d %s maxed %.1f > tier %d base %.1f",
								tier,
								kind,
								maxed,
								tier + 1,
								nextBase
							)
						)
					end
				end
			end
		end)
		t.it("only starter weapons are free; tier 2+ gear needs the right boss", function()
			for id, w in CombatConfig.Weapons do
				if w.Cost == 0 then
					t.expect(table.find(CombatConfig.StarterWeapons, id) ~= nil).toBeTruthy()
				end
				-- standard gear: previous tier's boss; elite gear: its own tier's boss
				if w.Grade == "Elite" then
					t.expect(w.Requirements.BossKey).toBe("Tier" .. w.Tier .. "Boss")
				elseif w.Tier >= 2 then
					t.expect(w.Requirements.BossKey).toBe("Tier" .. (w.Tier - 1) .. "Boss")
				end
				t.expect(w.Damage > 0 and w.Cooldown > 0 and w.Range > 0).toBeTruthy()
			end
			for id, a in CombatConfig.Armor do
				if a.Grade == "Elite" then
					t.expect(a.BossKey).toBe("Tier" .. a.Tier .. "Boss")
				elseif a.Tier >= 2 then
					t.expect(a.BossKey).toBe("Tier" .. (a.Tier - 1) .. "Boss")
				end
				t.expect(a.DamageReduction >= 0 and a.DamageReduction < 1).toBeTruthy()
				t.expect(id == "None" or a.Cost > 0).toBeTruthy()
			end
		end)
		t.it("every elite item has a next-tier standard item that is at least as strong and costs less", function()
			local EquipmentProgression = require("../src/shared/Logic/EquipmentProgression")
			local function cost(id: string): number
				local w = CombatConfig.Weapons[id]
				return if w then w.Cost else CombatConfig.Armor[id].Cost
			end
			for _, entries in
				{
					EquipmentProgression.weaponEntries(CombatConfig, "Melee"),
					EquipmentProgression.weaponEntries(CombatConfig, "Ranged"),
					EquipmentProgression.armorEntries(CombatConfig),
				}
			do
				for _, elite in entries do
					if elite.Grade == "Elite" and elite.Tier < 4 then
						local found = false
						for _, e in entries do
							if e.Tier == elite.Tier + 1 and e.Grade == "Standard" then
								if e.Power >= elite.Power and cost(e.Id) <= cost(elite.Id) then
									found = true
								end
							end
						end
						if not found then
							error(elite.Id .. ": no cheaper, equally strong next-tier item")
						end
					end
				end
			end
		end)
		t.it("defense uses damage * 100 / (100 + defense) and the total is capped", function()
			t.expect(CombatConfig.Armor.HazmatSuit.DamageReduction).toBeNear(0.2, 1e-9)
			t.expect(CombatMath.damageAfterArmor(50, "HazmatSuit", CombatConfig)).toBe(40)
			t.expect(CombatMath.totalReduction("SummitAegis", CombatConfig, 0.5)).toBe(CombatConfig.MaxDamageReduction)
			t.expect(CombatMath.damageAfterArmor(0.2, "SummitAegis", CombatConfig)).toBe(CombatConfig.MinDamage)
		end)
		t.it("upgrade materials and consumables point at real items", function()
			for _, id in CombatConfig.UpgradeMaterial do
				t.expect(MaterialConfig.Materials[id] ~= nil).toBeTruthy()
			end
			for _, id in CombatConfig.ConsumableOrder do
				local c = CombatConfig.Consumables[id]
				t.expect(c ~= nil and c.Cost > 0 and c.Cooldown > 0).toBeTruthy()
				if c.Boost then
					t.expect((c.BoostAmount or 0) > 0 and (c.BoostAmount or 1) <= 0.5).toBeTruthy()
				end
			end
		end)
	end)

	t.describe("GearLogic", function()
		t.it("buying is gated by level, boss and coins", function()
			t.expect(select(2, GearLogic.canBuyWeapon(data(1, 99999), "BarkMaul", CombatConfig))).toBe("Level")
			t.expect(select(2, GearLogic.canBuyWeapon(data(12, 99999), "SlagCutter", CombatConfig))).toBe("Boss")
			t.expect(select(2, GearLogic.canBuyWeapon(data(6, 10), "BarkMaul", CombatConfig))).toBe("Coins")
			t.expect((GearLogic.canBuyWeapon(data(6, 5000), "BarkMaul", CombatConfig))).toBeTruthy()
			t.expect(select(2, GearLogic.canBuyWeapon(data(6, 5000), "ToxicMachete", CombatConfig))).toBe("Owned")
			local veteran = data(12, 99999, { Tier1Boss = true })
			t.expect((GearLogic.canBuyWeapon(veteran, "SlagCutter", CombatConfig))).toBeTruthy()
			t.expect(select(2, GearLogic.canBuyArmor(data(1, 99999), "BarkPlate", CombatConfig))).toBe("Level")
			t.expect(select(2, GearLogic.canBuyArmor(data(1, 99999), "None", CombatConfig))).toBe("Unknown")
		end)
		t.it("upgrade cost needs the tier material from level 3 (twice for elite)", function()
			local w = CombatConfig.Weapons.ToxicMachete
			local coins, mat, count = GearLogic.upgradeCost(w, 1, CombatConfig)
			t.expect(coins).toBe(150)
			t.expect(mat).toBeNil()
			t.expect(count).toBe(0)
			coins, mat, count = GearLogic.upgradeCost(w, 2, CombatConfig)
			t.expect(mat).toBe("BarkResin")
			t.expect(count).toBe(1)
			local _, eliteMat, eliteCount = GearLogic.upgradeCost(CombatConfig.Weapons.MawSplitter, 4, CombatConfig)
			t.expect(eliteMat).toBe("SlagPlate")
			t.expect(eliteCount).toBe(6)
			t.expect((GearLogic.upgradeCost(w, w.MaxLevel, CombatConfig))).toBeNil()
		end)
		t.it("starter and equipped gear cannot be sold", function()
			local d = data(10, 0)
			d.Equipment.WeaponLevels.BarkMaul = 2
			d.Equipment.OwnedArmor.ScrapVest = true
			d.Equipment.EquippedArmor = "ScrapVest"
			t.expect(select(2, GearLogic.canSellWeapon(d, "ToxicMachete", CombatConfig))).toBe("Starter")
			t.expect((GearLogic.canSellWeapon(d, "BarkMaul", CombatConfig))).toBeTruthy()
			d.Equipment.EquippedMelee = "BarkMaul"
			t.expect(select(2, GearLogic.canSellWeapon(d, "BarkMaul", CombatConfig))).toBe("Equipped")
			t.expect(select(2, GearLogic.canSellArmor(d, "ScrapVest", CombatConfig))).toBe("Equipped")
			t.expect(select(2, GearLogic.canSellArmor(d, "None", CombatConfig))).toBe("NotOwned")
			t.expect(GearLogic.sellPrice(2200, CombatConfig)).toBe(880)
		end)
		t.it("equip picks the slot by weapon kind", function()
			local d = data(10, 0)
			d.Equipment.WeaponLevels.PodLauncher = 1
			t.expect(select(2, GearLogic.canEquipWeapon(d, "PodLauncher", CombatConfig))).toBe("EquippedRanged")
			t.expect((GearLogic.canEquipWeapon(d, "BarkMaul", CombatConfig))).toBe(false)
		end)
		t.it("repair clamps old level-10 weapons with a refund and fixes slots", function()
			local d = data(10, 0)
			d.Equipment.WeaponLevels.ToxicMachete = 10
			d.Equipment.WeaponLevels.OldRemovedGun = 3
			d.Equipment.EquippedMelee = "SporeBlaster" -- wrong kind
			d.Equipment.EquippedRanged = "OldRemovedGun"
			d.Equipment.OwnedArmor.GhostArmor = true
			d.Equipment.EquippedArmor = "GhostArmor"
			local fixes = GearLogic.repair(d, CombatConfig)
			t.expect(fixes >= 5).toBeTruthy()
			t.expect(d.Equipment.WeaponLevels.ToxicMachete).toBe(5)
			t.expect(d.Coins > 0).toBeTruthy()
			t.expect(d.Equipment.WeaponLevels.OldRemovedGun).toBeNil()
			t.expect(d.Equipment.EquippedMelee).toBe("ToxicMachete")
			t.expect(d.Equipment.EquippedRanged).toBe("SporeBlaster")
			t.expect(d.Equipment.EquippedArmor).toBe("None")
			t.expect(GearLogic.repair(d, CombatConfig)).toBe(0) -- idempotent
		end)
	end)
end
