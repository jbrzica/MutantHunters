-- Sanity checks on config files: catches typos that would break the game at runtime.
local RarityConfig = require("../src/shared/Config/RarityConfig")
local BiomeConfig = require("../src/shared/Config/BiomeConfig")
local MutantConfig = require("../src/shared/Config/MutantConfig")
local ScientistConfig = require("../src/shared/Config/ScientistConfig")
local CombatConfig = require("../src/shared/Config/CombatConfig")
local EconomyConfig = require("../src/shared/Config/EconomyConfig")
local MapLayout = require("../src/shared/Config/MapLayout")

return function(t)
	t.describe("Config", function()
		t.it("has seven rarities in order with matching indexes", function()
			t.expect(#RarityConfig.Order).toBe(7)
			for i, id in RarityConfig.Order do
				local info = RarityConfig.Rarities[id]
				t.expect(info ~= nil).toBeTruthy()
				t.expect(info.Index).toBe(i)
			end
		end)
		t.it("rarity spawn weights add up to 100%", function()
			local total = 0
			for _, id in RarityConfig.Order do
				total += RarityConfig.Rarities[id].Weight
			end
			t.expect(total).toBeNear(100, 1e-9)
		end)
		t.it("tier value multipliers match the design (1, 2.2, 5, 10)", function()
			t.expect(BiomeConfig.Tiers[1].ValueMultiplier).toBe(1)
			t.expect(BiomeConfig.Tiers[2].ValueMultiplier).toBe(2.2)
			t.expect(BiomeConfig.Tiers[3].ValueMultiplier).toBe(5)
			t.expect(BiomeConfig.Tiers[4].ValueMultiplier).toBe(10)
		end)
		t.it("mutation multipliers match the design", function()
			local expected = { Normal = 1, Golden = 2, Toxic = 3, Frozen = 4, Glitch = 6, Void = 10, Celestial = 20 }
			for id, mult in expected do
				t.expect(MutantConfig.Mutations[id].IncomeMultiplier).toBe(mult)
			end
			for i, id in MutantConfig.MutationOrder do
				t.expect(MutantConfig.Mutations[id].Index).toBe(i)
			end
		end)
		t.it("every rarity has at least one Tier 1 species", function()
			for _, id in RarityConfig.Order do
				local list = MutantConfig.Species[1][id]
				t.expect(list ~= nil and #list > 0).toBeTruthy()
			end
		end)
		t.it("every scientist rarity exists in RarityConfig and starter rarity is valid", function()
			for id in ScientistConfig.Rarities do
				t.expect(RarityConfig.Rarities[id] ~= nil).toBeTruthy()
			end
			t.expect(ScientistConfig.Rarities[ScientistConfig.StarterRarity] ~= nil).toBeTruthy()
		end)
		t.it("starter weapons and loot items exist", function()
			for _, w in CombatConfig.StarterWeapons do
				t.expect(CombatConfig.Weapons[w] ~= nil).toBeTruthy()
			end
			for _, enemy in CombatConfig.Enemies do
				for _, drop in enemy.Loot do
					t.expect(EconomyConfig.LootItems[drop.ItemId] ~= nil).toBeTruthy()
				end
			end
			for _, boss in CombatConfig.Bosses do
				for _, drop in boss.Loot do
					t.expect(EconomyConfig.LootItems[drop.ItemId] ~= nil).toBeTruthy()
				end
			end
		end)
		t.it("bosses unlock the next tier", function()
			for tier = 2, BiomeConfig.MaxTier do
				local required = BiomeConfig.Tiers[tier].RequiredBossKey
				t.expect(required).toBe(BiomeConfig.Tiers[tier - 1].BossKey)
			end
		end)
		t.it("builds 12 non-overlapping labs inside the hub", function()
			t.expect(MapLayout.Lab.Count).toBe(12)
			local hub = MapLayout.ZoneOrder[1]
			t.expect(hub.Name).toBe("Hub")
			local zones = {}
			for i = 1, MapLayout.Lab.Count do
				local z = MapLayout.GetLabZone(i)
				t.expect(z.Min[1] >= hub.Min[1] and z.Max[1] <= hub.Max[1]).toBeTruthy()
				t.expect(z.Min[3] >= hub.Min[3] and z.Max[3] <= hub.Max[3]).toBeTruthy()
				for _, other in zones do
					local overlapX = z.Min[1] < other.Max[1] and z.Max[1] > other.Min[1]
					local overlapZ = z.Min[3] < other.Max[3] and z.Max[3] > other.Min[3]
					t.expect(overlapX and overlapZ).toBeFalsy()
				end
				table.insert(zones, z)
			end
		end)
		t.it("capsule spawn points are inside the Tier 1 zone", function()
			local tier1
			for _, z in MapLayout.ZoneOrder do
				if z.Name == "Tier1" then
					tier1 = z
				end
			end
			for _, sp in MapLayout.Tier1.CapsuleSpawns do
				local p = sp.Position
				t.expect(
					p[1] >= tier1.Min[1] and p[1] <= tier1.Max[1] and p[3] >= tier1.Min[3] and p[3] <= tier1.Max[3]
				)
					.toBeTruthy()
			end
		end)
	end)
end
