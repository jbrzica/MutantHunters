local ZoneMath = require("../src/shared/Logic/ZoneMath")
local MapLayout = require("../src/shared/Config/MapLayout")

local function zoneAt(x, y, z)
	local boxes = {}
	for i = 1, MapLayout.Lab.Count do
		table.insert(boxes, MapLayout.GetLabZone(i))
	end
	for _, b in MapLayout.ZoneOrder do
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
			local c12 = MapLayout.GetLabPlacement(12)
			t.expect(zoneAt(c12[1], 3, c12[3]).Name).toBe("Lab12")
		end)
		t.it("forest is dangerous and the boss arena has its own zone", function()
			t.expect(zoneAt(400, 3, 0).Name).toBe("Tier1")
			t.expect(zoneAt(400, 3, 0).Safe).toBeFalsy()
			local arena = MapLayout.Tier1.BossArenaCenter
			t.expect(zoneAt(arena[1], 3, arena[3]).Name).toBe("Tier1Boss")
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
