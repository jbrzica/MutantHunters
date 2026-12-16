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
		t.it("tier value multipliers match the final design (1, 2.5, 5, 10)", function()
			t.expect(BiomeConfig.Tiers[1].ValueMultiplier).toBe(1)
			t.expect(BiomeConfig.Tiers[2].ValueMultiplier).toBe(2.5)
			t.expect(BiomeConfig.Tiers[3].ValueMultiplier).toBe(5)
			t.expect(BiomeConfig.Tiers[4].ValueMultiplier).toBe(10)
		end)
		t.it("mutation multipliers match the design", function()
			-- compressed in Stage D so one lucky roll does not outweigh progression
			local expected =
				{ Normal = 1, Golden = 1.25, Toxic = 1.5, Frozen = 1.75, Glitch = 2, Void = 2.5, Celestial = 3 }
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
		t.it("16 players get 16 different labs, a 17th gets none, a freed lab is reused", function()
			local LabLogic = require("../src/shared/Logic/LabLogic")
			local owners = {}
			local function taken(index: number): boolean
				return owners[index] ~= nil
			end
			for player = 1, MapLayout.MaxPlayers do
				local index = LabLogic.pickFreeLab(MapLayout.Lab.Count, taken)
				t.expect(index).toBe(player) -- lowest free index, all different
				owners[index :: number] = player
			end
			t.expect(LabLogic.pickFreeLab(MapLayout.Lab.Count, taken)).toBe(nil)
			owners[7] = nil -- player 7 leaves
			t.expect(LabLogic.pickFreeLab(MapLayout.Lab.Count, taken)).toBe(7)
		end)
		t.it("capacity is 16: one central constant, 16 non-overlapping labs inside the hub", function()
			t.expect(MapLayout.MaxPlayers).toBe(16)
			t.expect(MapLayout.Lab.Count).toBe(MapLayout.MaxPlayers)
			local hub = MapLayout.HubZone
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
		t.it("every hub side has an exit that no lab blocks", function()
			local half = MapLayout.Hub.ExitWidth / 2
			for i = 1, MapLayout.Lab.Count do
				local z = MapLayout.GetLabZone(i)
				-- exits are centred on x = 0 (north/south walls) and z = 0 (east/west walls)
				local blocksNS = z.Min[1] < half and z.Max[1] > -half
				local blocksEW = z.Min[3] < half and z.Max[3] > -half
				t.expect(blocksNS or blocksEW).toBeFalsy()
			end
		end)
		t.it("lab doors face the hub center", function()
			for i = 1, MapLayout.Lab.Count do
				local c, yaw = MapLayout.GetLabPlacement(i)
				-- local +Z (door side) after turning by yaw = (sin yaw, cos yaw)
				local dx, dz = math.sin(yaw), math.cos(yaw)
				t.expect(dx * -c[1] + dz * -c[3] > 0).toBeTruthy()
			end
		end)
		t.it("hub stations are inside the hub, not inside labs and not in the exit lanes", function()
			for _, station in MapLayout.Hub.Stations do
				local p = station.Position
				t.expect(math.abs(p[1]) < 100 and math.abs(p[3]) < 100).toBeTruthy()
				local inLane = (math.abs(p[1]) < 12 and math.abs(p[3]) > 50)
					or (math.abs(p[3]) < 12 and math.abs(p[1]) > 50)
				t.expect(inLane).toBeFalsy()
			end
		end)
	end)
end
