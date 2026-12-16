-- v0.3 world: regions, scaling, world graph and gates, loot tables, reserved areas, cave layout.
local WorldLogic = require("../src/shared/Logic/WorldLogic")
local WorldConfig = require("../src/shared/Config/WorldConfig")
local CaveConfig = require("../src/shared/Config/CaveConfig")
local LootTables = require("../src/shared/Config/LootTables")
local EggConfig = require("../src/shared/Config/EggConfig")
local MapLayout = require("../src/shared/Config/MapLayout")
local BiomeConfig = require("../src/shared/Config/BiomeConfig")
local CombatConfig = require("../src/shared/Config/CombatConfig")
local RarityConfig = require("../src/shared/Config/RarityConfig")
local EnchantmentConfig = require("../src/shared/Config/EnchantmentConfig")

local zones = WorldLogic.buildZones(MapLayout.HubZone, WorldConfig, CaveConfig)
local function zoneAt(p)
	return WorldLogic.findZone(zones, p)
end

-- Every point where the greybox puts gameplay content (spawns, NPCs, objects, courses, shortcuts).
local function allContentPoints(): { { number } }
	local points = {}
	for _, list in { CaveConfig.NpcPlacements, CaveConfig.ObjectPlacements, CaveConfig.LandmarkPlacements } do
		for _, placement in list do
			table.insert(points, WorldLogic.placementPoint(CaveConfig, placement))
		end
	end
	for _, course in CaveConfig.Courses do
		local room = WorldLogic.findRoom(CaveConfig, course.Room)
		for _, cp in course.Checkpoints do
			table.insert(points, WorldLogic.roomPoint(room, cp))
		end
	end
	for _, course in CaveConfig.SurfaceCourses do
		for _, cp in course.Checkpoints do
			table.insert(points, cp)
		end
	end
	for _, shortcut in CaveConfig.Shortcuts do
		table.insert(points, WorldLogic.placementPoint(CaveConfig, shortcut.EndA))
		table.insert(points, WorldLogic.placementPoint(CaveConfig, shortcut.EndB))
	end
	for _, g in WorldConfig.Guardians do
		table.insert(points, g.Position)
	end
	for _, a in WorldConfig.BossArenas do
		table.insert(points, a.Center)
	end
	for _, group in WorldConfig.EnemyGroups do
		table.insert(points, group.Area.Min)
		table.insert(points, group.Area.Max)
	end
	for _, landmark in CaveConfig.SurfaceLandmarks do
		table.insert(points, landmark.Position)
	end
	for _, list in { WorldConfig.SurfaceNpcs, WorldConfig.SurfaceObjects, WorldConfig.HiddenCapsuleSites } do
		for _, item in list do
			table.insert(points, item.Position)
		end
	end
	for _, hazard in WorldConfig.Hazards do
		table.insert(points, hazard.Min)
		table.insert(points, hazard.Max)
	end
	return points
end

return function(t)
	t.describe("World regions and zones", function()
		t.it("southern gardens are safe, the forest arcs from west through north to east", function()
			t.expect(zoneAt({ 0, 3, 0 }).Name).toBe("Hub")
			t.expect(zoneAt({ 0, 3, 200 }).Safe).toBeTruthy()
			t.expect(zoneAt({ 0, 3, 290 }).Safe).toBeTruthy()
			for _, p in { { 0, 3, -200 }, { 200, 3, 0 }, { -180, 3, 235 }, { -200, 3, 0 } } do
				local z = zoneAt(p)
				t.expect(z.Tier).toBe(1)
				t.expect(z.Region).toBe("A")
				t.expect(z.Safe).toBeFalsy()
			end
		end)
		t.it("each station is clear of the lab facades and the street contains no placeholder kiosks", function()
			t.expect(#MapLayout.Hub.Stations).toBe(5)
			for _, station in MapLayout.Hub.Stations do
				for i = 1, 16 do
					local c = MapLayout.GetLabPlacement(i)
					local x = math.abs(c[1] - station.Position[1])
					local z = math.abs(c[3] - station.Position[3])
					t.expect(x >= 28 or z >= 28).toBeTruthy()
				end
			end
		end)
		t.it("display cylinders clear the wall, their neighbours and the research desks", function()
			local right = -MapLayout.Lab.Size / 2 + 0.5
			for i = 0, 3 do
				local x = MapLayout.PedestalX(i, 4, true)
				t.expect(x - 2.45 > right).toBeTruthy()
				right = x + 2.45
			end
			t.expect(right < MapLayout.Lab.Size / 2 - 6).toBeTruthy()
			t.expect(MapLayout.PedestalX(3, 4, false) == 14).toBeTruthy()
		end)
		t.it("each lab has a separate approach from its door down to the road", function()
			for i = 1, 16 do
				local c, yaw = MapLayout.GetLabPlacement(i)
				for step = 19, 26 + math.ceil(c[2] * 2.15) do
					local x, z = c[1] + step * math.sin(yaw), c[3] + step * math.cos(yaw)
					for j = 1, 16 do
						if j ~= i then
							local other = MapLayout.GetLabPlacement(j)
							t.expect(math.abs(other[1] - x) > 22 or math.abs(other[3] - z) > 22).toBeTruthy()
						end
					end
				end
			end
		end)
		t.it("plateau content follows the ascent, including parkour and hazards", function()
			local levels = WorldConfig.Tiers
			t.expect(levels[1].Surface.C < levels[2].Surface.A).toBeTruthy()
			t.expect(levels[2].Surface.C < levels[3].Surface.A).toBeTruthy()
			t.expect(levels[3].Surface.C < levels[4].Surface.A).toBeTruthy()
			for _, list in { WorldConfig.Guardians, WorldConfig.BossArenas, WorldConfig.Hazards } do
				for _, site in list do
					if site.Tier == 2 or site.Tier == 3 then
						local point = site.Position or site.Center or site.Min
						t.expect(point[2]).toBe(levels[site.Tier].Surface.A)
					end
				end
			end
			for _, course in CaveConfig.SurfaceCourses do
				local tier = tonumber(string.match(course.CourseId, "^PK_T(%d)"))
				if tier == 2 or tier == 3 then
					t.expect(course.Checkpoints[1][2] - levels[tier].Surface.B).toBe(4)
					t.expect(course.Checkpoints[#course.Checkpoints][2] - levels[tier].Surface.B).toBe(40)
				end
			end
		end)
		t.it("Tier 1 gets harder going outward/north: A near the hub, B further, C deepest", function()
			t.expect(zoneAt({ 0, 3, -250 }).Region).toBe("A")
			t.expect(zoneAt({ 0, 3, -380 }).Region).toBe("B")
			t.expect(zoneAt({ -380, 3, 0 }).Region).toBe("B")
			t.expect(zoneAt({ 0, 19, -520 }).Region).toBe("C")
		end)
		t.it("Tier 2 is east, Tier 3 is west, Tier 4 is furthest north and highest", function()
			t.expect(zoneAt({ 600, 3, -200 }).Tier).toBe(2)
			t.expect(zoneAt({ -600, 3, -200 }).Tier).toBe(3)
			local t4 = zoneAt({ 0, WorldConfig.Tier4Height, -1000 })
			t.expect(t4.Tier).toBe(4)
			t.expect(WorldConfig.Tiers[4].Bounds.Min[2] > WorldConfig.Tiers[1].Bounds.Min[2]).toBeTruthy()
			t.expect(WorldConfig.Tiers[4].Bounds.Max[3] < WorldConfig.Tiers[1].Bounds.Min[3]).toBeTruthy()
		end)
		t.it("every tier has three regions with recommended level ranges that chain without gaps", function()
			local expected = 1
			for tier = 1, 4 do
				for _, region in WorldConfig.RegionOrder do
					t.expect(#WorldConfig.Tiers[tier].Regions[region] > 0).toBeTruthy()
					local range = WorldConfig.RecommendedLevels[tier][region]
					t.expect(range[1]).toBe(expected)
					expected = range[2] + 1
				end
			end
			t.expect(expected).toBe(41)
		end)
		t.it("the cave is below the surface and every cave layer is Tier 1 (optional, no tier gate)", function()
			for _, layer in CaveConfig.Layers do
				t.expect(layer.Zone.Max[2] <= -18).toBeTruthy()
				local room
				for _, r in CaveConfig.Rooms do
					if r.Layer == layer.Layer then
						room = r
						break
					end
				end
				local z = zoneAt({ room.Center[1], room.Center[2] + 3, room.Center[3] })
				t.expect(z.CaveLayer).toBe(layer.Layer)
				t.expect(z.Tier).toBe(1)
			end
		end)
		t.it("every cave room is inside its own layer zone (or a gated area of that layer)", function()
			for _, room in CaveConfig.Rooms do
				local floor = room.EntryFloor or room.Center[2]
				local z = zoneAt({ room.Center[1], floor + 3, room.Center[3] })
				t.expect(z ~= nil and z.CaveLayer == room.Layer).toBeTruthy()
			end
		end)
	end)

	t.describe("Region scaling", function()
		t.it("matches the brief's table and is applied exactly once", function()
			local base = CombatConfig.Enemies.SporeBeast
			local inner = WorldLogic.scaleEnemy(base, "B", WorldConfig)
			t.expect(inner.MaxHealth).toBe(math.floor(base.MaxHealth * 1.8 + 0.5))
			t.expect(inner.Xp).toBe(math.floor(base.Xp * 1.7 + 0.5))
			local twice = WorldLogic.scaleEnemy(inner, "C", WorldConfig)
			t.expect(twice.MaxHealth).toBe(inner.MaxHealth) -- no double multiplication
			t.expect(base.MaxHealth).toBe(175) -- the config table itself is never changed
			local deep = WorldLogic.scaleEnemy(base, "C", WorldConfig)
			t.expect(deep.MaxHealth).toBe(525)
			t.expect(deep.Damage).toBeNear(base.Damage * 2.3, 0.05)
		end)
		t.it("guardians and bosses are never region-scaled", function()
			local g = WorldLogic.scaleEnemy(CombatConfig.Enemies.CapsuleGuardian, "C", WorldConfig)
			t.expect(g.MaxHealth).toBe(CombatConfig.Enemies.CapsuleGuardian.MaxHealth)
			for _, boss in CombatConfig.Bosses do
				t.expect(boss.RegionScaling).toBe(false)
			end
		end)
		t.it("density raises spawn counts but never below one", function()
			t.expect(WorldLogic.spawnCount(5, "A", WorldConfig)).toBe(5)
			t.expect(WorldLogic.spawnCount(5, "B", WorldConfig)).toBe(6)
			t.expect(WorldLogic.spawnCount(5, "C", WorldConfig)).toBe(7)
			t.expect(WorldLogic.spawnCount(0, "C", WorldConfig)).toBe(1)
		end)
		t.it("every enemy referenced by the world and cave exists", function()
			for _, g in WorldConfig.EnemyGroups do
				t.expect(CombatConfig.Enemies[g.EnemyId] ~= nil).toBeTruthy()
			end
			for _, s in CaveConfig.EnemySpawns do
				t.expect(CombatConfig.Enemies[s.EnemyId] ~= nil).toBeTruthy()
				t.expect(WorldLogic.findRoom(CaveConfig, s.Room) ~= nil).toBeTruthy()
			end
			for _, g in WorldConfig.Guardians do
				t.expect(CombatConfig.Enemies[g.EnemyId].Guardian).toBe(true)
			end
			for _, g in CaveConfig.Guardians do
				t.expect(CombatConfig.Enemies[g.EnemyId].Guardian).toBe(true)
			end
			for _, a in WorldConfig.BossArenas do
				t.expect(CombatConfig.Bosses[a.BossId] ~= nil).toBeTruthy()
			end
			for _, a in CaveConfig.BossArenas do
				t.expect(CombatConfig.Bosses[a.BossId] ~= nil).toBeTruthy()
			end
		end)
		t.it("only the four main tier bosses count for progression (id Tier1Boss kept for saves)", function()
			t.expect(CombatConfig.Bosses.Tier1Boss.DisplayName).toBe("Brambleback Warden")
			t.expect(CombatConfig.Bosses.Tier1Boss.BossKey).toBe(BiomeConfig.Tiers[2].RequiredBossKey)
			local main = {}
			for tier = 1, 4 do
				main[BiomeConfig.Tiers[tier].BossKey] = true
			end
			for id, boss in CombatConfig.Bosses do
				t.expect(boss.Progression == true).toBe(main[id] == true)
				if not main[id] then
					t.expect(main[boss.BossKey] == nil).toBeTruthy()
				end
			end
		end)
		t.it("every enchantment drop key is a real enemy id or boss key, and every boss has one", function()
			local valid = {}
			for id in CombatConfig.Enemies do
				valid[id] = true
			end
			for _, boss in CombatConfig.Bosses do
				valid[boss.BossKey] = true
				t.expect(EnchantmentConfig.Drops[boss.BossKey] ~= nil).toBeTruthy()
			end
			for key, drop in EnchantmentConfig.Drops do
				t.expect(valid[key]).toBe(true)
				t.expect(drop.Chance > 0 and drop.Chance <= 1).toBeTruthy()
			end
		end)
		t.it("shortcut ends are never inside a safe zone (no instant trip home)", function()
			for _, shortcut in CaveConfig.Shortcuts do
				for _, endpoint in { shortcut.EndA, shortcut.EndB } do
					local p = if endpoint.Surface
						then endpoint.Surface
						else WorldLogic.roomPoint(WorldLogic.findRoom(CaveConfig, endpoint.Room), endpoint.Offset)
					local zone = zoneAt(p)
					t.expect(zone == nil or zone.Safe ~= true).toBeTruthy()
				end
			end
		end)
	end)

	t.describe("World graph and gates", function()
		local function conn(id)
			for _, c in WorldConfig.Connections do
				if c.Id == id then
					return c
				end
			end
			error("no connection " .. id)
		end
		t.it("the hub has at least four separate exits into Tier 1", function()
			local exits = 0
			for _, c in WorldConfig.Connections do
				if c.From == "Hub" and c.To == 1 then
					exits += 1
				end
			end
			t.expect(exits >= 4).toBeTruthy()
		end)
		t.it("graph is Hub-T1-T2-T3-T4 with an optional locked T2->T4 alternative", function()
			t.expect(conn("T1_T2_Gate").To).toBe(2)
			t.expect(conn("T2_T3_Ridge").To).toBe(3)
			t.expect(conn("T3_T4_Path").To).toBe(4)
			t.expect(conn("T2_T4_Alt").Kind).toBe("AltGate")
		end)
		t.it("every route checks the destination tier: level AND previous boss", function()
			local biome = table.clone(BiomeConfig)
			biome.Tiers = table.clone(BiomeConfig.Tiers)
			biome.Tiers[2] = table.clone(BiomeConfig.Tiers[2])
			biome.Tiers[2].Implemented = true -- pretend Tier 2 is built
			local gate = conn("T1_T2_Gate")
			t.expect((WorldLogic.canUseConnection(gate, 10, { Tier1Boss = true }, biome))).toBe(false)
			t.expect(select(2, WorldLogic.canUseConnection(gate, 11, {}, biome))).toBe("Boss")
			t.expect((WorldLogic.canUseConnection(gate, 11, { Tier1Boss = true }, biome))).toBe(true)
			-- a cave exit or any alternative into Tier 2 needs exactly the same
			local caveExit = table.clone(conn("Cave_T2_Sealed"))
			caveExit.Future = nil
			t.expect((WorldLogic.canUseConnection(caveExit, 40, {}, biome))).toBe(false)
			t.expect((WorldLogic.canUseConnection(caveExit, 11, { Tier1Boss = true }, biome))).toBe(true)
		end)
		t.it("future and unimplemented routes are closed even for max-level players", function()
			local everything = { Tier1Boss = true, Tier2Boss = true, Tier3Boss = true }
			t.expect((WorldLogic.canUseConnection(conn("T2_T4_Alt"), 40, everything, BiomeConfig))).toBe(false)
			-- built tiers open for players who meet the requirements
			t.expect((WorldLogic.canUseConnection(conn("T1_T2_Gate"), 40, everything, BiomeConfig))).toBe(true)
			t.expect((WorldLogic.canUseConnection(conn("Cave_T2_Sealed"), 40, everything, BiomeConfig))).toBe(false)
			t.expect((WorldLogic.canUseConnection(conn("Cave_T1_Main"), 1, {}, BiomeConfig))).toBe(true)
		end)
		t.it("pushOutside moves a player just past the nearest edge of a locked zone", function()
			local box = { Min = { 0, 0, 0 }, Max = { 100, 50, 100 } }
			local p = WorldLogic.pushOutside(box, { 3, 5, 50 }, 6)
			t.expect(p[1]).toBe(-6)
			t.expect(p[3]).toBe(50)
			t.expect(WorldLogic.contains(box, p[1], p[2], p[3])).toBeFalsy()
		end)
		t.it("Northern Ridge (T2<->T3) requires Tier 2 and is separated from Tier 1", function()
			local ridge = WorldConfig.ExtraZones[1]
			t.expect(ridge.Tier).toBe(2)
			t.expect(ridge.Max[3] < WorldConfig.Tiers[1].Bounds.Min[3]).toBeTruthy()
		end)
	end)

	t.describe("Reserved areas", function()
		t.it("there are exactly four, and they don't overlap any tier or the cave", function()
			t.expect(#WorldConfig.ReservedAreas).toBe(4)
			for _, area in WorldConfig.ReservedAreas do
				for tier = 1, 4 do
					t.expect(WorldLogic.overlaps(area, WorldConfig.Tiers[tier].Bounds)).toBeFalsy()
				end
				for _, layer in CaveConfig.Layers do
					t.expect(WorldLogic.overlaps(area, layer.Zone)).toBeFalsy()
				end
				t.expect(WorldLogic.overlaps(area, MapLayout.HubZone)).toBeFalsy()
			end
		end)
		t.it("contain NO gameplay content (spawns, NPCs, objects, courses, shortcuts, arenas)", function()
			for _, p in allContentPoints() do
				t.expect(WorldLogic.reservedAreaAt(WorldConfig.ReservedAreas, p)).toBeNil()
			end
		end)
		t.it("a position inside one is detected as reserved and not safe", function()
			local z = zoneAt({ -1000, 3, -300 })
			t.expect(z.Reserved).toBe(true)
			t.expect(z.Safe).toBeFalsy()
		end)
	end)

	t.describe("Loot tables", function()
		local function check(name, weights)
			local ok, total, problem = WorldLogic.validateWeights(weights, RarityConfig.Order)
			if not ok then
				error(name .. ": " .. tostring(problem) .. " (" .. total .. ")")
			end
		end
		t.it("every source and region table lists all 7 rarities and totals 100", function()
			for _, source in { "WorldCapsule", "EnemyDrop", "Guardian" } do
				for _, region in WorldConfig.RegionOrder do
					check(source .. region, LootTables[source][region])
				end
			end
			for _, source in { "MiniBoss", "Boss", "Quest", "QuestParkour", "Hidden", "Event" } do
				check(source, LootTables[source])
			end
			for id, egg in EggConfig.Eggs do
				check(id, egg.Weights)
			end
		end)
		t.it("world capsule table matches the final master prompt exactly", function()
			local a = LootTables.WorldCapsule.A
			t.expect(a.Common).toBe(55)
			t.expect(a.Mythic).toBe(0.27)
			t.expect(a.Exotic).toBe(0.03)
			t.expect(LootTables.WorldCapsule.C.Legendary).toBe(4.8)
		end)
		t.it("deeper regions have better average rarity, and events never guarantee Exotic", function()
			local values = {}
			for _, id in RarityConfig.Order do
				values[id] = RarityConfig.Rarities[id].Index
			end
			local a = WorldLogic.expectedValue(LootTables.WorldCapsule.A, values)
			local b = WorldLogic.expectedValue(LootTables.WorldCapsule.B, values)
			local c = WorldLogic.expectedValue(LootTables.WorldCapsule.C, values)
			t.expect(a < b and b < c).toBeTruthy()
			t.expect(LootTables.Event.Exotic < 100).toBeTruthy()
		end)
		t.it("validation catches a missing rarity and a wrong total", function()
			t.expect((WorldLogic.validateWeights({ Common = 100 }, RarityConfig.Order))).toBe(false)
			local bad = table.clone(LootTables.WorldCapsule.A)
			bad.Common = 50
			t.expect((WorldLogic.validateWeights(bad, RarityConfig.Order))).toBe(false)
		end)
		t.it("rewards per hour: death loss and backpack capacity reduce income", function()
			local params = {
				TripSeconds = 90,
				Capacity = 3,
				FoundPerTrip = 4,
				DeathChance = 0,
				LossOnDeath = 0.5,
				ValuePerCapsule = 10,
			}
			local safe = WorldLogic.rewardsPerHour(params)
			t.expect(safe).toBeNear(40 * 3, 1e-6) -- capped by capacity
			params.DeathChance = 0.2
			local risky = WorldLogic.rewardsPerHour(params)
			t.expect(risky < safe).toBeTruthy()
		end)
	end)

	t.describe("Guarded capsules", function()
		t.it("only fighters may take the capsule while it is reserved, anyone afterwards", function()
			local eligible = WorldLogic.guardEligible({ [1] = 100, [2] = 10 }, 450, 0.1)
			t.expect(eligible[1]).toBe(true)
			t.expect(eligible[2]).toBeNil()
			local reservation = { Until = 30, Eligible = eligible }
			t.expect(WorldLogic.canPickupGuarded(reservation, 1, 5)).toBe(true)
			t.expect(WorldLogic.canPickupGuarded(reservation, 2, 5)).toBe(false)
			t.expect(WorldLogic.canPickupGuarded(reservation, 3, 5)).toBe(false)
			t.expect(WorldLogic.canPickupGuarded(reservation, 3, 30)).toBe(true)
			t.expect(WorldLogic.canPickupGuarded(nil, 3, 0)).toBe(true)
		end)
	end)

	t.describe("Tiers 2-4 world content (Stage E)", function()
		local function tierAt(p, lift)
			local z = zoneAt({ p[1], p[2] + (lift or 3), p[3] })
			return z
		end
		t.it("all tiers are built with a surface height per region", function()
			for tier = 1, 4 do
				local info = WorldConfig.Tiers[tier]
				t.expect(info.Built).toBe(true)
				for _, region in WorldConfig.RegionOrder do
					t.expect(type(info.Surface[region])).toBe("number")
				end
			end
		end)
		t.it("guardians, arenas, hidden sites and hazards sit in their own tier", function()
			for _, g in WorldConfig.Guardians do
				local z = tierAt(g.Position)
				t.expect(z ~= nil and z.Tier == g.Tier and z.Region == g.Region).toBeTruthy()
			end
			for _, a in WorldConfig.BossArenas do
				local z = tierAt(a.Center)
				t.expect(z ~= nil and z.Tier == a.Tier).toBeTruthy()
			end
			for _, site in WorldConfig.HiddenCapsuleSites do
				local z = tierAt(site.Position)
				t.expect(z ~= nil and z.Tier == site.Tier).toBeTruthy()
			end
			for _, hazard in WorldConfig.Hazards do
				local mid = {
					(hazard.Min[1] + hazard.Max[1]) / 2,
					hazard.Min[2],
					(hazard.Min[3] + hazard.Max[3]) / 2,
				}
				local z = tierAt(mid)
				t.expect(z ~= nil and z.Tier == hazard.Tier and not z.Safe).toBeTruthy()
			end
		end)
		t.it("enemy group areas lie inside their tier and region", function()
			for _, g in WorldConfig.EnemyGroups do
				local surface = WorldConfig.Tiers[g.Tier].Surface[g.Region]
				for _, corner in { g.Area.Min, g.Area.Max } do
					local z = zoneAt({ corner[1], surface + 3, corner[3] })
					t.expect(z ~= nil and z.Tier == g.Tier).toBeTruthy()
				end
				t.expect(CombatConfig.Enemies[g.EnemyId] ~= nil).toBeTruthy()
				t.expect(CombatConfig.Enemies[g.EnemyId].Add).toBeNil()
			end
		end)
		t.it("NPCs and quest objects of the open world are in a tier zone, never in the hub", function()
			for _, list in { WorldConfig.SurfaceNpcs, WorldConfig.SurfaceObjects } do
				for _, item in list do
					local z = tierAt(item.Position)
					t.expect(z ~= nil and z.Tier ~= nil and z.Tier >= 2).toBeTruthy()
				end
			end
		end)
		t.it("the route Tier 1 -> 2 -> ridge -> 3 -> trail -> 4 is a chain of zones", function()
			t.expect(zoneAt({ 440, 43, -540 }).Tier).toBe(2) -- just past the Tier 1 east gate
			t.expect(zoneAt({ 0, 55, -690 }).Name).toBe("NorthernRidge")
			t.expect(zoneAt({ -440, 67, -680 }).Tier).toBe(3) -- west end of the ridge
			t.expect(zoneAt({ -490, 76, -780 }).Name).toBe("SummitTrail")
			t.expect(zoneAt({ -490, 83, -880 }).Tier).toBe(4) -- top of the trail
			-- the ridge needs Tier 2, the trail Tier 3: neither is a free skip
			t.expect(zoneAt({ 0, 55, -690 }).Tier).toBe(2)
			t.expect(zoneAt({ -490, 76, -780 }).Tier).toBe(3)
		end)
		t.it("canyons stay inside Tier 3 and miss arenas and guardians", function()
			for _, canyon in WorldConfig.Canyons do
				t.expect(zoneAt({ canyon.X, canyon.Floor + 3, (canyon.Min + canyon.Max) / 2 }).Tier).toBe(3)
				for _, list in { WorldConfig.BossArenas, WorldConfig.Guardians } do
					for _, item in list do
						local p = item.Center or item.Position
						local r = (item.Radius or 8) + canyon.Width / 2 + 4
						t.expect(math.abs(p[1] - canyon.X) > r or p[3] < canyon.Min - r or p[3] > canyon.Max + r)
							.toBeTruthy()
					end
				end
			end
		end)
	end)

	t.describe("Cave layout", function()
		t.it("has four layers, 10-14 meaningful dead ends and 8-12 NPCs", function()
			t.expect(#CaveConfig.Layers).toBe(4)
			local deadEnds = 0
			for _, room in CaveConfig.Rooms do
				if room.Kind == "DeadEnd" then
					deadEnds += 1
				end
			end
			t.expect(deadEnds >= 10 and deadEnds <= 14).toBeTruthy()
			t.expect(#CaveConfig.NpcPlacements >= 8 and #CaveConfig.NpcPlacements <= 12).toBeTruthy()
		end)
		t.it("every dead end has a purpose (NPC, object, course, landmark, sealed door or shortcut)", function()
			local used = {}
			for _, list in
				{ CaveConfig.NpcPlacements, CaveConfig.ObjectPlacements, CaveConfig.Courses, CaveConfig.SealedDoors }
			do
				for _, item in list do
					used[item.Room] = true
				end
			end
			for _, room in CaveConfig.Rooms do
				if room.Kind == "DeadEnd" then
					t.expect(used[room.Id] or room.Landmark ~= nil).toBeTruthy()
				end
			end
		end)
		t.it("all tunnels reference real rooms and every room is reachable from an entrance", function()
			local neighbors = {}
			for _, tunnel in CaveConfig.Tunnels do
				for _, id in tunnel do
					t.expect(WorldLogic.findRoom(CaveConfig, id) ~= nil).toBeTruthy()
					neighbors[id] = neighbors[id] or {}
				end
				table.insert(neighbors[tunnel[1]], tunnel[2])
				table.insert(neighbors[tunnel[2]], tunnel[1])
			end
			local seen, queue = {}, {}
			for _, entrance in CaveConfig.Entrances do
				seen[entrance.Room] = true
				table.insert(queue, entrance.Room)
			end
			while #queue > 0 do
				local id = table.remove(queue)
				for _, n in neighbors[id] or {} do
					if not seen[n] then
						seen[n] = true
						table.insert(queue, n)
					end
				end
			end
			for _, room in CaveConfig.Rooms do
				t.expect(seen[room.Id]).toBe(true)
			end
		end)
		t.it("layer ramps are walkable (slope under 30 degrees)", function()
			for _, tunnel in CaveConfig.Tunnels do
				local a = WorldLogic.findRoom(CaveConfig, tunnel[1])
				local b = WorldLogic.findRoom(CaveConfig, tunnel[2])
				local ay, by = a.EntryFloor or a.Center[2], b.EntryFloor or b.Center[2]
				local dx, dz = a.Center[1] - b.Center[1], a.Center[3] - b.Center[3]
				local run = math.sqrt(dx * dx + dz * dz)
				t.expect(math.deg(math.atan(math.abs(ay - by) / run)) < 30).toBeTruthy()
			end
		end)
		t.it("the Sanctum (layer 4) and its reward chamber are story-gated; layers 1-3 are open", function()
			t.expect(CaveConfig.Layers[4].StoryGate).toBe("CH4")
			for layer = 1, 3 do
				t.expect(CaveConfig.Layers[layer].StoryGate).toBeNil()
			end
			local chamber = WorldLogic.findRoom(CaveConfig, "L4_RewardChamber")
			local z = zoneAt({ chamber.Center[1], chamber.Center[2] + 3, chamber.Center[3] })
			t.expect(z.StoryGate).toBe("WardenDefeated")
		end)
		t.it("there are at most two independent secret courses in the whole world", function()
			local secrets = 0
			for _, list in { CaveConfig.Courses, CaveConfig.SurfaceCourses } do
				for _, course in list do
					if course.Secret then
						secrets += 1
					end
				end
			end
			t.expect(secrets >= 1 and secrets <= 2).toBeTruthy()
		end)
		t.it("parkour jumps are fair: edge gap <= 6 studs, rise <= 5 (default jump ~7 high, ~8 far)", function()
			local function check(course)
				local points, width = course.Checkpoints, course.Platform[1]
				for i = 2, #points do
					local a, b = points[i - 1], points[i]
					local dx, dz = b[1] - a[1], b[3] - a[3]
					local gap = math.sqrt(dx * dx + dz * dz) - width
					if gap > 6 or b[2] - a[2] > 5 then
						error(string.format("%s step %d: gap %.1f, rise %.1f", course.CourseId, i, gap, b[2] - a[2]))
					end
				end
			end
			for _, course in CaveConfig.Courses do
				check(course)
			end
			for _, course in CaveConfig.SurfaceCourses do
				check(course)
			end
		end)
	end)
end
