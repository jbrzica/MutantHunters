--!strict
-- Client distance policy is independent of streaming events and engine types.
local Visibility = require("../src/shared/Logic/LabVisibility")
local function lab(id: number, distance: number, shown: boolean?): Visibility.Candidate
	return { id = id, distance = distance, shown = shown == true }
end
return function(t)
	t.describe("Nearby laboratories", function()
		t.it("uses different entry and exit distances", function()
			local ids = Visibility.nearest({ lab(1, 45.99), lab(2, 46), lab(3, 55.99, true), lab(4, 56, true) })
			t.expect(table.concat(ids, ",")).toBe("1,3")
		end)
		t.it("keeps the existing room until the next is three studs closer", function()
			local first, old = lab(1, 7), lab(2, 30, true)
			t.expect(Visibility.nearest({ first, old, lab(3, 27.1) })[2]).toBe(2)
			t.expect(Visibility.nearest({ old, lab(3, 27), first })[2]).toBe(3)
		end)
		t.it("breaks ties consistently even if streaming order changes", function()
			for _, order in { { 3, 2, 1 }, { 1, 3, 2 }, { 2, 1, 3 } } do
				local items = {}
				for _, id in order do
					table.insert(items, lab(id, 14))
				end
				t.expect(table.concat(Visibility.nearest(items), ",")).toBe("1,2")
			end
		end)
		t.it("retires invalid or unloaded entries", function()
			t.expect(#Visibility.nearest({ lab(1, 0 / 0), lab(2, -4), lab(3, math.huge) })).toBe(0)
			t.expect(#Visibility.nearest({})).toBe(0)
		end)
	end)
end
