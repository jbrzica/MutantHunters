-- Overlapping equipment progression: elite tier T ~ average tier T+1, never better than best tier T+1.
local EquipmentProgression = require("../src/shared/Logic/EquipmentProgression")
local ProgressionMath = require("../src/shared/Logic/ProgressionMath")
local EquipmentConfig = require("../src/shared/Config/EquipmentConfig")
local CombatConfig = require("../src/shared/Config/CombatConfig")
local ScientistConfig = require("../src/shared/Config/ScientistConfig")
local BiomeConfig = require("../src/shared/Config/BiomeConfig")

return function(t)
	t.describe("Overlapping equipment progression", function()
		t.it("backpacks follow the overlap rule", function()
			local violations = EquipmentProgression.checkOverlap(EquipmentProgression.backpackEntries(EquipmentConfig))
			if #violations > 0 then
				error(table.concat(violations, "\n"))
			end
		end)
		for _, category in { "MeleeWeapons", "RangedWeapons", "Armor", "Scientists" } do
			t.it(category .. " follow the overlap rule and every tier has an elite + standard items", function()
				local entries = EquipmentConfig.Catalog[category]
				local violations = EquipmentProgression.checkOverlap(entries)
				if #violations > 0 then
					error(table.concat(violations, "\n"))
				end
				for tier = 1, 4 do
					local standard, elite = 0, 0
					for _, e in entries do
						if e.Tier == tier then
							if e.Grade == "Elite" then
								elite += 1
							else
								standard += 1
							end
						end
					end
					t.expect(standard >= 1).toBeTruthy()
					if tier < 4 then
						t.expect(elite).toBe(1)
					end
				end
			end)
		end
		t.it("the checker catches an elite item that beats the next tier's best", function()
			local bad = {
				{ Id = "a", Tier = 1, Grade = "Standard", Power = 1 },
				{ Id = "b", Tier = 1, Grade = "Elite", Power = 9 },
				{ Id = "c", Tier = 2, Grade = "Standard", Power = 3 },
				{ Id = "d", Tier = 2, Grade = "Standard", Power = 5 },
			}
			local violations = EquipmentProgression.checkOverlap(bad)
			t.expect(#violations).toBe(1)
			t.expect(string.find(violations[1], "EliteOutperformsNextTier", 1, true) ~= nil).toBeTruthy()
		end)
		t.it("the checker catches a useless elite and a weaker next tier", function()
			local bad = {
				{ Id = "a", Tier = 1, Grade = "Standard", Power = 5 },
				{ Id = "b", Tier = 1, Grade = "Elite", Power = 4 },
				{ Id = "c", Tier = 2, Grade = "Standard", Power = 3 },
			}
			local text = table.concat(EquipmentProgression.checkOverlap(bad), "\n")
			t.expect(string.find(text, "EliteNotAboveOwnTier", 1, true) ~= nil).toBeTruthy()
			t.expect(string.find(text, "TierBestDecreases", 1, true) ~= nil).toBeTruthy()
		end)
		t.it("implemented catalog entries match the real game configs", function()
			for _, e in EquipmentConfig.Catalog.MeleeWeapons do
				if e.Implemented then
					local w = CombatConfig.Weapons[e.Id]
					t.expect(w.Kind).toBe("Melee")
					t.expect(e.Power).toBeNear(w.Damage / w.Cooldown, 0.05)
				end
			end
			for _, e in EquipmentConfig.Catalog.RangedWeapons do
				if e.Implemented then
					local w = CombatConfig.Weapons[e.Id]
					t.expect(w.Kind).toBe("Ranged")
					t.expect(e.Power).toBeNear(w.Damage / w.Cooldown, 0.05)
				end
			end
			for _, e in EquipmentConfig.Catalog.Armor do
				if e.Implemented then
					local a = CombatConfig.Armor[e.Id]
					t.expect(e.Power)
						.toBeNear((CombatConfig.BaseHealth + a.BonusHealth) / (1 - a.DamageReduction), 0.05)
				end
			end
			for _, e in EquipmentConfig.Catalog.Scientists do
				if e.Implemented then
					t.expect(e.Power).toBeNear(ScientistConfig.Rarities[e.Id].Speed, 1e-9)
				end
			end
		end)
		t.it("owning elite equipment never unlocks the next biome", function()
			-- Tier access only reads level + defeated bosses; gear is not an input at all.
			local everyBackpack = {}
			for id in EquipmentConfig.Backpacks do
				everyBackpack[id] = true
			end
			t.expect(select(2, ProgressionMath.meetsTierRequirements(2, 5, {}, BiomeConfig))).toBe("Level")
			t.expect(select(2, ProgressionMath.meetsTierRequirements(2, 11, {}, BiomeConfig))).toBe("Boss")
			t.expect(ProgressionMath.highestUnlockedTier(10, {}, BiomeConfig)).toBe(1)
		end)
	end)
end
