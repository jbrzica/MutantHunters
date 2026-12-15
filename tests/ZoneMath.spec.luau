local ZoneMath = require("../src/shared/Logic/ZoneMath")
local MapLayout = require("../src/shared/Config/MapLayout")
local WorldConfig = require("../src/shared/Config/WorldConfig")
local CaveConfig = require("../src/shared/Config/CaveConfig")
local WorldLogic = require("../src/shared/Logic/WorldLogic")

-- Same order as ZoneService: labs first, then WorldLogic.buildZones.
local function zoneAt(x, y, z)
	local boxes = {}
	for i = 1, MapLayout.Lab.Count do
		table.insert(boxes, MapLayout.GetLabZone(i))
	end
	for _, b in WorldLogic.buildZones(MapLayout.HubZone, WorldConfig, CaveConfig) do
		table.insert(boxes, b)
	end
	return ZoneMath.findZone(x, y, z, boxes, MapLayout.WildernessZone)
end

return function(t)
	t.describe("ZoneMath", function()
		t.it("hub spawn is a safe zone", function()
			local z = zoneAt(0, 3, 0)
			t.expect(z.Name).toBe("Hub")
			t.expect(z.Safe).toBeTruthy()
		end)
		t.it("lab interiors are detected before the hub", function()
			local center = MapLayout.GetLabPlacement(1)
			local z = zoneAt(center[1], 3, center[3])
			t.expect(z.Name).toBe("Lab1")
			t.expect(z.Safe).toBeTruthy()
			local c16 = MapLayout.GetLabPlacement(16)
			t.expect(zoneAt(c16[1], 3, c16[3]).Name).toBe("Lab16")
		end)
		t.it("forest is dangerous and the boss arena has its own zone", function()
			t.expect(zoneAt(200, 3, 0).Name).toBe("Tier1A")
			t.expect(zoneAt(200, 3, 0).Safe).toBeFalsy()
			local arena = WorldConfig.BossArenas[1]
			t.expect(arena.BossId).toBe("Tier1Boss")
			local zone = zoneAt(arena.Center[1], arena.Center[2] + 3, arena.Center[3])
			t.expect(zone.Name).toBe("Tier1BossArena")
			t.expect(zone.Tier).toBe(1)
			t.expect(zone.Region).toBe("C")
		end)
		t.it("outside every zone is wilderness (not safe)", function()
			local z = zoneAt(5000, 3, 5000)
			t.expect(z.Name).toBe("Wilderness")
			t.expect(z.Safe).toBeFalsy()
		end)
		t.it("horizontal distance ignores height", function()
			t.expect(ZoneMath.horizontalDistance(0, 0, 3, 4)).toBe(5)
		end)
	end)
end
