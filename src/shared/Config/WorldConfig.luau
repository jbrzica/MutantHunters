--!strict
--[[
	WorldConfig
	===========
	The ONE interconnected world (v0.3): tier areas, difficulty regions, world graph (connections and
	gates), extraction routes, the four RESERVED areas, map mode and spawn budgets.

	Directions: -Z = NORTH ("up" on the developer sketch), +X = EAST ("right"). Y = height.

	  Tier 4 The Void (furthest north, highest: y ~ 150, visible from everywhere)
	  [Reserved: central upper transition]      [Reserved: upper-right edge]
	  ---------------- Northern Ridge (T2 <-> T3 connection) ----------------
	  Tier 3 Underground   |  Tier 1 Deep (C) + Rot King  |  Tier 2 Toxic
	  Facility (west)      |  Tier 1 Inner (B)            |  Wasteland (east)
	  [Reserved: outer     |  Tier 1 Outer (A) ring       |  [Reserved: outer
	   left near T3]       |     around the SAFE HUB      |   right near T2]
	                       |  Tier 1 Outer (A) behind hub |
	  Cave network: under Tier 1, reaching under the edges of Tier 2 and Tier 3.

	Positions are used by the code-GENERATED greybox and as the default zone boxes. In an AUTHORED
	Studio world the developers can override zones with tagged marker parts (MAP_BUILDING_GUIDE.md).
	All numbers are PROVISIONAL (ZONE_BALANCE.md). Pure data: no Roblox APIs, no require.
]]

export type Vec = { number }
export type Box = { Min: Vec, Max: Vec }

local WorldConfig = {}

--[[
	Map mode:
	  "Auto"      - if Workspace.World exists and is NOT marked as generated, use it (authored);
	                otherwise generate the greybox.
	  "Generated" - always build the greybox (refuses to run if an authored World exists).
	  "Authored"  - never generate; stop with a clear error if required markers are missing.
]]
WorldConfig.MapMode = "Auto"

-- Surface height of the Tier 1 deep plateau (cliffs + ramps between Inner and Deep).
WorldConfig.DeepPlateauHeight = 16
WorldConfig.Tier4Height = 150

-- Region ids, from the hub outward. No internal level walls: these are RECOMMENDATIONS.
WorldConfig.RegionOrder = { "A", "B", "C" } :: { string }
WorldConfig.RegionNames = { A = "Outer", B = "Inner", C = "Deep" } :: { [string]: string }

--[[
	Region scaling, applied ONCE to the base stats of an enemy when it spawns (WorldLogic.scaleEnemy).
	Base enemy stats in CombatConfig are written for the Outer region of THEIR tier. Tier difficulty
	comes from which enemies a tier uses, never from a second multiplier, so nothing is multiplied twice.
	Guardians, mini-bosses and bosses have RegionScaling = false (they are tuned directly).
]]
WorldConfig.RegionScaling = {
	A = {
		Health = 1,
		Damage = 1,
		Xp = 1,
		Density = 1,
		Loot = 1,
		Aggro = 1,
		Speed = 1,
		Respawn = 1,
		CapsuleInterval = 1,
	},
	B = {
		Health = 1.8,
		Damage = 1.5,
		Xp = 1.7,
		Density = 1.2,
		Loot = 1.3,
		Aggro = 1.15,
		Speed = 1.05,
		Respawn = 0.9,
		CapsuleInterval = 1.1,
	},
	C = {
		Health = 3,
		Damage = 2.3,
		Xp = 2.7,
		Density = 1.4,
		Loot = 1.7,
		Aggro = 1.3,
		Speed = 1.1,
		Respawn = 0.8,
		CapsuleInterval = 1.25,
	},
} :: { [string]: { [string]: number } }

-- Recommended levels per tier and region (shown on signs and in the HUD).
WorldConfig.RecommendedLevels = {
	[1] = { A = { 1, 3 }, B = { 4, 7 }, C = { 8, 10 } },
	[2] = { A = { 11, 13 }, B = { 14, 17 }, C = { 18, 20 } },
	[3] = { A = { 21, 23 }, B = { 24, 27 }, C = { 28, 30 } },
	[4] = { A = { 31, 33 }, B = { 34, 37 }, C = { 38, 40 } },
} :: { [number]: { [string]: { number } } }

--[[
	Tier areas. Each region is a list of boxes; when boxes of one tier overlap, the deeper region wins
	(zones are checked C, then B, then A). Y ranges stop above the cave (caves are below y = -18).
	Built = true: the greybox builds full gameplay content. Built = false: only ground, a closed gate,
	a sign and distant landmarks ("show future areas before they are unlocked").
]]
WorldConfig.Tiers = {
	[1] = {
		Built = true,
		Bounds = { Min = { -420, -18, -620 }, Max = { 420, 400, 300 } },
		Regions = {
			A = { { Min = { -300, -18, -300 }, Max = { 300, 400, 300 } } },
			B = {
				{ Min = { -420, -18, -460 }, Max = { 420, 400, -300 } },
				{ Min = { -420, -18, -300 }, Max = { -300, 400, 300 } },
				{ Min = { 300, -18, -300 }, Max = { 420, 400, 300 } },
			},
			C = { { Min = { -420, -18, -620 }, Max = { 420, 400, -460 } } },
		},
	},
	[2] = {
		Built = false,
		Bounds = { Min = { 420, -18, -700 }, Max = { 920, 400, 100 } },
		Regions = {
			A = { { Min = { 420, -18, -700 }, Max = { 580, 400, 100 } } },
			B = { { Min = { 580, -18, -700 }, Max = { 750, 400, 100 } } },
			C = { { Min = { 750, -18, -700 }, Max = { 920, 400, 100 } } },
		},
	},
	[3] = {
		Built = false,
		Bounds = { Min = { -920, -18, -700 }, Max = { -420, 400, 100 } },
		Regions = {
			A = { { Min = { -580, -18, -700 }, Max = { -420, 400, 100 } } },
			B = { { Min = { -750, -18, -700 }, Max = { -580, 400, 100 } } },
			C = { { Min = { -920, -18, -700 }, Max = { -750, 400, 100 } } },
		},
	},
	[4] = {
		Built = false,
		Bounds = { Min = { -400, 60, -1250 }, Max = { 400, 600, -850 } },
		Regions = {
			A = { { Min = { -400, 60, -950 }, Max = { 400, 600, -850 } } },
			B = { { Min = { -400, 60, -1100 }, Max = { 400, 600, -950 } } },
			C = { { Min = { -400, 60, -1250 }, Max = { 400, 600, -1100 } } },
		},
	},
} :: { [number]: any }

-- The Northern Ridge: the T2 <-> T3 surface route. It requires Tier 2 (you can only reach it from
-- Tier 2; a cliff separates it from Tier 1's deep region).
WorldConfig.ExtraZones = {
	{ Name = "NorthernRidge", Tier = 2, Region = "A", Min = { -420, 20, -720 }, Max = { 420, 400, -660 } },
} :: { { Name: string, Tier: number, Region: string, Min: Vec, Max: Vec } }

-- Boss arenas (zones checked before regions so the HUD shows the arena name).
WorldConfig.BossArenas = {
	{ BossId = "Tier1Boss", Tier = 1, Region = "C", Center = { 0, 16, -545 }, Radius = 44 },
	{ BossId = "SporeMatriarch", Tier = 1, Region = "B", Center = { -360, 0, -380 }, Radius = 30 },
} :: { { BossId: string, Tier: number, Region: string, Center: Vec, Radius: number } }

--[[
	World graph. Kind:
	  "Open"     - always open (hub exits)
	  "Gate"     - physical gate, server checks the destination tier (level + previous boss)
	  "AltGate"  - optional alternative route; ALWAYS needs the destination tier requirements too
	  "Cave"     - cave entrance/exit (cave is Tier 1 content; exits into other tiers are gated)
	Future = true: built closed/sealed in this version (destination not implemented).
	Every route, whatever its kind, ends in a tier zone, and the ZONE check (ProgressionService) is what
	actually enforces access. Jumping, climbing, caves, shortcuts or help from other players cannot skip it.
]]
WorldConfig.Connections = {
	{ Id = "Hub_T1_North", From = "Hub", To = 1, Kind = "Open", Position = { 0, 0, -150 } },
	{ Id = "Hub_T1_East", From = "Hub", To = 1, Kind = "Open", Position = { 150, 0, 0 } },
	{ Id = "Hub_T1_South", From = "Hub", To = 1, Kind = "Open", Position = { 0, 0, 150 } },
	{ Id = "Hub_T1_West", From = "Hub", To = 1, Kind = "Open", Position = { -150, 0, 0 } },
	{ Id = "T1_T2_Gate", From = 1, To = 2, Kind = "Gate", Position = { 420, 16, -540 } },
	{ Id = "T2_T3_Ridge", From = 2, To = 3, Kind = "Gate", Position = { -420, 40, -690 } },
	{ Id = "T3_T4_Path", From = 3, To = 4, Kind = "Gate", Position = { -400, 80, -880 } },
	{ Id = "T2_T4_Alt", From = 2, To = 4, Kind = "AltGate", Position = { 400, 80, -880 }, Future = true },
	{ Id = "Cave_T1_Main", From = 1, To = "Cave", Kind = "Cave", Position = { 240, 0, -270 } },
	{ Id = "Cave_T1_Sinkhole", From = 1, To = "Cave", Kind = "Cave", Position = { -240, 0, -140 } },
	{ Id = "Cave_T2_Sealed", From = "Cave", To = 2, Kind = "Cave", Position = { 380, -80, 40 }, Future = true },
	{ Id = "Cave_T3_Concealed", From = "Cave", To = 3, Kind = "Cave", Position = { -640, -120, -100 }, Future = true },
} :: { any }

--[[
	The FOUR RESERVED future-content areas (red marks on the developer sketch).
	They stay EMPTY: only ground and an invisible marker. No NPCs, shops, bosses, events, parkour,
	secret rewards or encounters. Tests fail if any spawn, NPC, object or course is placed inside.
	The generated greybox puts them OUTSIDE the playable boundary walls until the developers decide.
]]
WorldConfig.ReservedAreas = {
	{
		Id = "Reserved_OuterLeft",
		Description = "Outer left, near Tier 3",
		Min = { -1080, -18, -500 },
		Max = { -940, 400, -100 },
	},
	{
		Id = "Reserved_CentralUpper",
		Description = "Central upper transition between higher tiers",
		Min = { -160, -18, -830 },
		Max = { 160, 400, -740 },
	},
	{
		Id = "Reserved_OuterRight",
		Description = "Outer right, near Tier 2",
		Min = { 940, -18, -300 },
		Max = { 1080, 400, 100 },
	},
	{
		Id = "Reserved_UpperRight",
		Description = "Upper-right edge",
		Min = { 700, -18, -1150 },
		Max = { 1000, 600, -850 },
	},
} :: { { Id: string, Description: string, Min: Vec, Max: Vec } }

--[[
	Extraction routes from deep Tier 1 back to the hub (measured in studs of walking path; at the base
	walk speed of 16 studs/s with the 0.85 carry slowdown = 13.6 studs/s):
	  Long/safer: ~540 studs -> ~40 s (west forest trail: tree cover, few enemies, no long sight lines)
	  Short/risky: ~340 studs -> ~25 s (central bridge over the Inner ravine: exposed, more enemies)
	Waypoints are used by the greybox for path markings and by the balance report.
]]
WorldConfig.ExtractionRoutes = {
	{
		Id = "T1_West_Trail",
		Kind = "Long",
		Waypoints = { { -40, 16, -520 }, { -330, 16, -520 }, { -360, 0, -250 }, { -220, 0, -60 }, { -150, 0, 0 } },
	},
	{
		Id = "T1_Central_Bridge",
		Kind = "Short",
		Waypoints = { { 0, 16, -480 }, { 0, 16, -380 }, { 0, 0, -300 }, { 0, 0, -150 } },
	},
	{
		Id = "T1_East_Ravine",
		Kind = "Long",
		Waypoints = { { 60, 16, -520 }, { 360, 16, -500 }, { 360, 0, -200 }, { 220, 0, 0 }, { 150, 0, 0 } },
	},
} :: { any }

--[[
	Spawn budgets for a FULL server (MapLayout.MaxPlayers = 16). Counts are BEFORE the region Density
	multiplier (WorldLogic.spawnCount applies it). Areas are boxes inside the region where the greybox
	scatters spawn points (with a fixed seed, so the layout is the same every server).
]]
WorldConfig.EnemyGroups = {
	{
		Tier = 1,
		Region = "A",
		EnemyId = "ToxicSlime",
		Count = 4,
		Area = { Min = { -280, 0, -280 }, Max = { 280, 0, -170 } },
	},
	{
		Tier = 1,
		Region = "A",
		EnemyId = "MutantRat",
		Count = 3,
		Area = { Min = { 170, 0, -280 }, Max = { 280, 0, 280 } },
	},
	{
		Tier = 1,
		Region = "A",
		EnemyId = "SporeCreature",
		Count = 3,
		Area = { Min = { -280, 0, -280 }, Max = { -170, 0, 280 } },
	},
	{
		Tier = 1,
		Region = "A",
		EnemyId = "ToxicSlime",
		Count = 2,
		Area = { Min = { -280, 0, 170 }, Max = { 280, 0, 280 } },
	},
	{
		Tier = 1,
		Region = "B",
		EnemyId = "SporeBeast",
		Count = 3,
		Area = { Min = { -400, 0, -440 }, Max = { 400, 0, -320 } },
	},
	{
		Tier = 1,
		Region = "B",
		EnemyId = "RadioactiveStalker",
		Count = 3,
		Area = { Min = { 320, 0, -440 }, Max = { 400, 0, 260 } },
	},
	{
		Tier = 1,
		Region = "B",
		EnemyId = "MutatedWolf",
		Count = 3,
		Area = { Min = { -400, 0, -300 }, Max = { -320, 0, 260 } },
	},
	{
		Tier = 1,
		Region = "C",
		EnemyId = "EliteSporeBeast",
		Count = 3,
		Area = { Min = { -400, 16, -600 }, Max = { -80, 16, -480 } },
	},
	{
		Tier = 1,
		Region = "C",
		EnemyId = "ExperimentalGolem",
		Count = 2,
		Area = { Min = { 80, 16, -600 }, Max = { 400, 16, -480 } },
	},
} :: { any }

-- Guardians protect ONE capsule each. The capsule appears when the guardian dies and is reserved for
-- the players who fought it (WorldLogic.canPickupGuarded). Guardians respawn with RespawnSeconds.
WorldConfig.Guardians = {
	{ GuardId = "T1_InnerGuardian", Tier = 1, Region = "B", EnemyId = "CapsuleGuardian", Position = { 330, 0, -380 } },
	{
		GuardId = "T1_DeepGuardian",
		Tier = 1,
		Region = "C",
		EnemyId = "CorruptedGuardian",
		Position = { -250, 16, -590 },
	},
} :: { any }

-- Natural capsule spawn points per region (before nothing: capsule density is NOT region-scaled,
-- rarity is). MaxAlive = how many natural capsules may exist in that region at once.
WorldConfig.CapsuleRegions = {
	{ Tier = 1, Region = "A", Points = 16, MaxAlive = 10, Interval = 6, Seed = 101 },
	{ Tier = 1, Region = "B", Points = 12, MaxAlive = 7, Interval = 7, Seed = 202 },
	{ Tier = 1, Region = "C", Points = 9, MaxAlive = 5, Interval = 8, Seed = 303 },
} :: { any }
WorldConfig.MaxWorldCapsules = 100 -- hard cap including drops (all tiers, 16 players)

-- Performance: enemy AI only runs when a player is this close (studs). Empty caves cost ~nothing.
WorldConfig.EnemyActivationRange = 160
-- A boss/mini-boss with no valid target for this long heals to full and forgets damage (reset).
WorldConfig.BossResetSeconds = 12
-- Seconds a guarded capsule is reserved for the guardian's fighters before anyone may take it.
WorldConfig.GuardedReserveSeconds = 30
-- Share of the guardian's max health a player must deal to be eligible for its capsule.
WorldConfig.GuardianEligibleFraction = 0.1

return WorldConfig
