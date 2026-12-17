--!strict
-- Every combat profile needs one visual path, including intentionally unchanged objectives.
local Wildlife = require("../src/shared/Config/WildlifeConfig")
local Combat = require("../src/shared/Config/CombatConfig")
local Species = require("../src/shared/Config/SpeciesConfig")
return function(t)
	t.describe("Wild encounter visuals", function()
		t.it("covers all encounters with a single visual path", function()
			for _, group in { Combat.Enemies, Combat.Bosses } do
				for id in group do
					local paths = 0
					for _, map in { Wildlife.Original, Wildlife.Rig, Wildlife.Objectives } do
						if map[id] then
							paths += 1
						end
					end
					t.expect(paths).toBe(1)
				end
			end
		end)
		t.it("uses only existing rigs and active profiles", function()
			for id, species in Wildlife.Rig do
				t.expect(Species.Species[species] ~= nil).toBeTruthy()
				t.expect((Combat.Enemies[id] or Combat.Bosses[id]) ~= nil).toBeTruthy()
			end
		end)
		t.it("limits full rigs near the camera and extends range for bosses", function()
			t.expect(Wildlife.Limit > 0 and Wildlife.Limit <= 12).toBeTruthy()
			t.expect(Wildlife.DetailRange < Wildlife.Range and Wildlife.Range < Wildlife.BossRange).toBeTruthy()
		end)
	end)
end
