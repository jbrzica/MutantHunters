--!strict
--[[
	WorldConfig
	===========
	The ONE interconnected world (v0.3): tier areas, difficulty regions, world graph (connections and
	gates), extraction routes, the four RESERVED areas, map mode and spawn budgets.

	Directions: -Z = NORTH ("up" on the developer sketch), +X = EAST ("right"). Y = height.

	  Tier 4 Forbidden Summit (furthest north, highest: a mesa at y 80-120, visible from everywhere)
	  Summit Trail (T3 -> T4)  [Reserved: central upper transition]      [Reserved: upper-right edge]
	  ---------------- Northern Ridge (T2 <-> T3 connection) ----------------
	  Tier 3 Crystal       |  Tier 1 Deep (C) + Warden    |  Tier 2 Toxic
	  Expanse (west)       |  Tier 1 Inner (B)            |  Wasteland (east)
	  [Reserved: outer     |  Tier 1 Outer (A) arc        |  [Reserved: outer
	   left near T3]       |     along the SAFE HUB       |   right near T2]
	                       |  South Gardens / radio trail |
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
-- Generated forest markers sit at y=0, below the top of rounded grass voxels.
-- Spawn above the voxel surface and let the rig settle without changing its home.
WorldConfig.ForestSpawnClearance = 4.5
WorldConfig.Tier4Height = 100 -- middle terrace of the Tier 4 mesa (landmark heights)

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
	Surface = ground height of each region in the generated greybox (an authored map ignores it).
]]
WorldConfig.Tiers = {
	[1] = {
		Built = true,
		Surface = { A = 0, B = 0, C = 16 },
		Bounds = { Min = { -420, -18, -620 }, Max = { 420, 400, 300 } },
		Regions = {
			A = {
				{ Min = { -300, -18, -300 }, Max = { 300, 400, 150 } },
				{ Min = { -300, -18, 150 }, Max = { -150, 400, 300 } },
				{ Min = { 150, -18, 150 }, Max = { 300, 400, 300 } },
			},
			B = {
				{ Min = { -420, -18, -460 }, Max = { 420, 400, -300 } },
				{ Min = { -420, -18, -300 }, Max = { -300, 400, 300 } },
				{ Min = { 300, -18, -300 }, Max = { 420, 400, 300 } },
			},
			C = { { Min = { -420, -18, -620 }, Max = { 420, 400, -460 } } },
		},
	},
	[2] = {
		Built = true,
		Surface = { A = 40, B = 40, C = 40 }, -- eastern foundry shelf
		Bounds = { Min = { 420, -18, -700 }, Max = { 920, 400, 100 } },
		Regions = {
			A = { { Min = { 420, -18, -700 }, Max = { 580, 400, 100 } } },
			B = { { Min = { 580, -18, -700 }, Max = { 750, 400, 100 } } },
			C = { { Min = { 750, -18, -700 }, Max = { 920, 400, 100 } } },
		},
	},
	[3] = {
		Built = true,
		Surface = { A = 64, B = 64, C = 64 }, -- cut by two crystal canyons (WorldConfig.Canyons)
		Bounds = { Min = { -920, -18, -700 }, Max = { -420, 400, 100 } },
		Regions = {
			A = { { Min = { -580, -18, -700 }, Max = { -420, 400, 100 } } },
			B = { { Min = { -750, -18, -700 }, Max = { -580, 400, 100 } } },
			C = { { Min = { -920, -18, -700 }, Max = { -750, 400, 100 } } },
		},
	},
	[4] = {
		Built = true,
		Surface = { A = 80, B = 100, C = 120 }, -- three terraces climbing north, joined by ramps
		-- x starts at -560 so the Summit Trail from Tier 3 lands on the mesa (region A west strip)
		Bounds = { Min = { -560, 60, -1250 }, Max = { 400, 600, -850 } },
		Regions = {
			A = { { Min = { -560, 60, -950 }, Max = { 400, 600, -850 } } },
			B = { { Min = { -400, 60, -1100 }, Max = { 400, 600, -950 } } },
			C = { { Min = { -400, 60, -1250 }, Max = { 400, 600, -1100 } } },
		},
	},
} :: { [number]: any }

-- The Northern Ridge: the T2 <-> T3 surface route. It requires Tier 2 (you can only reach it from
-- Tier 2; a cliff separates it from Tier 1's deep region).
WorldConfig.ExtraZones = {
	{ Name = "NorthernRidge", Tier = 2, Region = "A", Min = { -420, 0, -720 }, Max = { 420, 400, -660 } },
	-- The climb from Tier 3 up to the Tier 4 mesa. Tier 3 content: the Tier 4 zone check happens at the top.
	{ Name = "SummitTrail", Tier = 3, Region = "C", Min = { -560, 0, -850 }, Max = { -420, 400, -700 } },
} :: { { Name: string, Tier: number, Region: string, Min: Vec, Max: Vec } }

-- Boss arenas (zones checked before regions so the HUD shows the arena name).
WorldConfig.BossArenas = {
	{ BossId = "Tier1Boss", Tier = 1, Region = "C", Center = { 0, 16, -545 }, Radius = 44 },
	{ BossId = "SporeMatriarch", Tier = 1, Region = "B", Center = { -360, 0, -380 }, Radius = 30 },
	-- Tier 2 Toxic Wasteland
	{ BossId = "Tier2Boss", Tier = 2, Region = "C", Center = { 835, 40, -300 }, Radius = 44 },
	{ BossId = "SlagMatron", Tier = 2, Region = "B", Center = { 665, 40, -520 }, Radius = 30 },
	{ BossId = "CorrosionEngine", Tier = 2, Region = "C", Center = { 835, 40, -600 }, Radius = 30 },
	-- Tier 3 Crystal Expanse
	{ BossId = "Tier3Boss", Tier = 3, Region = "C", Center = { -835, 64, -300 }, Radius = 44 },
	{ BossId = "FacetStalker", Tier = 3, Region = "B", Center = { -665, 64, -520 }, Radius = 30 },
	{ BossId = "ResonantColossus", Tier = 3, Region = "C", Center = { -835, 64, -600 }, Radius = 30 },
	-- Tier 4 Forbidden Summit
	{ BossId = "Tier4Boss", Tier = 4, Region = "C", Center = { 0, 120, -1180 }, Radius = 44 },
	{ BossId = "RimeclawAlpha", Tier = 4, Region = "B", Center = { -250, 100, -1030 }, Radius = 30 },
	{ BossId = "DesignatePrototype", Tier = 4, Region = "B", Center = { 250, 100, -1030 }, Radius = 30 },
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
	{ Id = "Hub_T1_South", From = "Hub", To = 1, Kind = "Open", Position = { -150, 0, 235 } },
	{ Id = "Hub_T1_West", From = "Hub", To = 1, Kind = "Open", Position = { -150, 0, 0 } },
	{ Id = "T1_T2_Gate", From = 1, To = 2, Kind = "Gate", Position = { 420, 40, -540 } },
	{ Id = "T2_T3_Ridge", From = 2, To = 3, Kind = "Gate", Position = { -420, 64, -690 } },
	{ Id = "T3_T4_Path", From = 3, To = 4, Kind = "Gate", Position = { -490, 80, -852 } },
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
		Area = { Min = { -280, 0, 170 }, Max = { -171, 0, 280 } },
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
	-- Tiers 2-4 (Stage E): three archetypes per tier spread over the regions, elites in the deep region
	{
		Tier = 2,
		Region = "A",
		EnemyId = "PipeCrawler",
		Count = 3,
		Area = { Min = { 480, 0, -650 }, Max = { 570, 0, -360 } },
	},
	{
		Tier = 2,
		Region = "A",
		EnemyId = "SlagHound",
		Count = 3,
		Area = { Min = { 480, 0, -300 }, Max = { 570, 0, 60 } },
	},
	{
		Tier = 2,
		Region = "A",
		EnemyId = "AcidSpitter",
		Count = 3,
		Area = { Min = { 480, 0, -650 }, Max = { 570, 0, 60 } },
	},
	{
		Tier = 2,
		Region = "B",
		EnemyId = "SlagHound",
		Count = 3,
		Area = { Min = { 600, 0, -460 }, Max = { 730, 0, 60 } },
	},
	{
		Tier = 2,
		Region = "B",
		EnemyId = "AcidSpitter",
		Count = 2,
		Area = { Min = { 600, 0, -680 }, Max = { 730, 0, -300 } },
	},
	{
		Tier = 2,
		Region = "B",
		EnemyId = "PipeCrawler",
		Count = 2,
		Area = { Min = { 600, 0, -300 }, Max = { 730, 0, 60 } },
	},
	{
		Tier = 2,
		Region = "C",
		EnemyId = "VentBrute",
		Count = 3,
		Area = { Min = { 770, 0, -520 }, Max = { 900, 0, -370 } },
	},
	{
		Tier = 2,
		Region = "C",
		EnemyId = "AcidSpitter",
		Count = 2,
		Area = { Min = { 770, 0, -240 }, Max = { 900, 0, 60 } },
	},
	{
		Tier = 2,
		Region = "C",
		EnemyId = "SlagHound",
		Count = 2,
		Area = { Min = { 770, 0, -200 }, Max = { 900, 0, 60 } },
	},
	{
		Tier = 3,
		Region = "A",
		EnemyId = "ShardSkitter",
		Count = 3,
		Area = { Min = { -570, 0, -640 }, Max = { -470, 0, 60 } },
	},
	{
		Tier = 3,
		Region = "A",
		EnemyId = "GeodeRam",
		Count = 3,
		Area = { Min = { -570, 0, -300 }, Max = { -470, 0, 60 } },
	},
	{
		Tier = 3,
		Region = "A",
		EnemyId = "PrismSniper",
		Count = 2,
		Area = { Min = { -570, 0, -640 }, Max = { -470, 0, -200 } },
	},
	{
		Tier = 3,
		Region = "B",
		EnemyId = "GeodeRam",
		Count = 3,
		Area = { Min = { -730, 0, -460 }, Max = { -600, 0, 60 } },
	},
	{
		Tier = 3,
		Region = "B",
		EnemyId = "PrismSniper",
		Count = 3,
		Area = { Min = { -730, 0, -680 }, Max = { -600, 0, 60 } },
	},
	{
		Tier = 3,
		Region = "B",
		EnemyId = "ShardSkitter",
		Count = 2,
		Area = { Min = { -730, 0, -300 }, Max = { -600, 0, 60 } },
	},
	{
		Tier = 3,
		Region = "C",
		EnemyId = "LatticeKnight",
		Count = 3,
		Area = { Min = { -900, 0, -520 }, Max = { -770, 0, -370 } },
	},
	{
		Tier = 3,
		Region = "C",
		EnemyId = "PrismSniper",
		Count = 2,
		Area = { Min = { -900, 0, -240 }, Max = { -770, 0, 60 } },
	},
	{
		Tier = 3,
		Region = "C",
		EnemyId = "GeodeRam",
		Count = 2,
		Area = { Min = { -900, 0, -200 }, Max = { -770, 0, 60 } },
	},
	{
		Tier = 4,
		Region = "A",
		EnemyId = "SummitHusk",
		Count = 3,
		Area = { Min = { -380, 0, -940 }, Max = { 380, 0, -870 } },
	},
	{
		Tier = 4,
		Region = "A",
		EnemyId = "FrostRaptor",
		Count = 3,
		Area = { Min = { -380, 0, -940 }, Max = { 380, 0, -870 } },
	},
	{
		Tier = 4,
		Region = "A",
		EnemyId = "StormCaster",
		Count = 2,
		Area = { Min = { -380, 0, -940 }, Max = { 380, 0, -870 } },
	},
	{
		Tier = 4,
		Region = "B",
		EnemyId = "FrostRaptor",
		Count = 3,
		Area = { Min = { -380, 0, -1090 }, Max = { 380, 0, -960 } },
	},
	{
		Tier = 4,
		Region = "B",
		EnemyId = "StormCaster",
		Count = 3,
		Area = { Min = { -380, 0, -1090 }, Max = { 380, 0, -960 } },
	},
	{
		Tier = 4,
		Region = "B",
		EnemyId = "SummitHusk",
		Count = 2,
		Area = { Min = { -380, 0, -1090 }, Max = { 380, 0, -960 } },
	},
	{
		Tier = 4,
		Region = "C",
		EnemyId = "ZeroProwler",
		Count = 3,
		Area = { Min = { -380, 0, -1240 }, Max = { 380, 0, -1110 } },
	},
	{
		Tier = 4,
		Region = "C",
		EnemyId = "StormCaster",
		Count = 2,
		Area = { Min = { -380, 0, -1240 }, Max = { 380, 0, -1110 } },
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
	{ GuardId = "T2_InnerGuardian", Tier = 2, Region = "B", EnemyId = "FurnaceSentry", Position = { 665, 40, -40 } },
	{ GuardId = "T2_DeepGuardian", Tier = 2, Region = "C", EnemyId = "FurnaceSentry", Position = { 835, 40, 20 } },
	{ GuardId = "T3_InnerGuardian", Tier = 3, Region = "B", EnemyId = "CrystalWarden", Position = { -665, 64, -40 } },
	{ GuardId = "T3_DeepGuardian", Tier = 3, Region = "C", EnemyId = "CrystalWarden", Position = { -835, 64, 20 } },
	{ GuardId = "T4_OuterGuardian", Tier = 4, Region = "A", EnemyId = "ApexSentinel", Position = { 250, 80, -900 } },
	{ GuardId = "T4_DeepGuardian", Tier = 4, Region = "C", EnemyId = "ApexSentinel", Position = { -280, 120, -1180 } },
} :: { any }

-- Natural capsule spawn points per region (before nothing: capsule density is NOT region-scaled,
-- rarity is). MaxAlive = how many natural capsules may exist in that region at once.
WorldConfig.CapsuleRegions = {
	{ Tier = 1, Region = "A", Points = 16, MaxAlive = 10, Interval = 6, Seed = 101 },
	{ Tier = 1, Region = "B", Points = 12, MaxAlive = 7, Interval = 7, Seed = 202 },
	{ Tier = 1, Region = "C", Points = 9, MaxAlive = 5, Interval = 8, Seed = 303 },
	{ Tier = 2, Region = "A", Points = 10, MaxAlive = 6, Interval = 7, Seed = 411 },
	{ Tier = 2, Region = "B", Points = 9, MaxAlive = 5, Interval = 8, Seed = 422 },
	{ Tier = 2, Region = "C", Points = 8, MaxAlive = 4, Interval = 9, Seed = 433 },
	{ Tier = 3, Region = "A", Points = 10, MaxAlive = 6, Interval = 7, Seed = 511 },
	{ Tier = 3, Region = "B", Points = 9, MaxAlive = 5, Interval = 8, Seed = 522 },
	{ Tier = 3, Region = "C", Points = 8, MaxAlive = 4, Interval = 9, Seed = 533 },
	{ Tier = 4, Region = "A", Points = 9, MaxAlive = 5, Interval = 8, Seed = 611 },
	{ Tier = 4, Region = "B", Points = 9, MaxAlive = 5, Interval = 8, Seed = 622 },
	{ Tier = 4, Region = "C", Points = 8, MaxAlive = 4, Interval = 9, Seed = 633 },
} :: { any }

--[[
	Hidden capsule sites: single spawn points with extra luck (rarer capsules), out of the way:
	parkour tops and corners you only find by exploring. They belong to their region's pool.
]]
WorldConfig.HiddenCapsuleSites = {
	{ Tier = 2, Region = "B", Position = { 708, 80, -143 }, Luck = 2.5 }, -- top of the smokestack climb
	{ Tier = 2, Region = "C", Position = { 905, 40, 85 }, Luck = 2 }, -- behind the far slag heaps
	{ Tier = 3, Region = "B", Position = { -682, 104, -153 }, Luck = 2.75 }, -- top of the crystal spire
	{ Tier = 3, Region = "B", Position = { -750, 50, 40 }, Luck = 2.25 }, -- canyon floor, south end
	{ Tier = 4, Region = "B", Position = { -52, 140, -983 }, Luck = 3 }, -- top of the frost ledges
	{ Tier = 4, Region = "C", Position = { 380, 120, -1235 }, Luck = 2.5 }, -- far corner behind the complex
} :: { { Tier: number, Region: string, Position: Vec, Luck: number } }

--[[
	Environmental hazards (EnemyService runs them; WorldGenerator draws them).
	Kind:
	  "Pool"  - always on: standing inside hurts every Tick seconds (acid pools)
	  "Pulse" - cycles: Period seconds, of which the LAST Active seconds hurt; for Warning seconds
	            before that it glows (vents, crystal pulses, storm vents). Offset shifts the cycle.
	Box: Min/Max on the ground (y = the surface; the hazard reaches 6 studs up).
	Damage is per tick (0.5 s) before armour. Safe zones never take damage.
]]
WorldConfig.HazardTick = 0.5
WorldConfig.Hazards = {
	-- Tier 2: acid pools (always on) and steam vents (timed) across the main paths
	{
		Id = "T2_AcidPool1",
		Tier = 2,
		Kind = "Pool",
		Style = "Acid",
		Damage = 10,
		Min = { 495, 40, -330 },
		Max = { 530, 40, -300 },
	},
	{
		Id = "T2_AcidPool2",
		Tier = 2,
		Kind = "Pool",
		Style = "Acid",
		Damage = 14,
		Min = { 630, 40, -380 },
		Max = { 675, 40, -345 },
	},
	{
		Id = "T2_AcidPool3",
		Tier = 2,
		Kind = "Pool",
		Style = "Acid",
		Damage = 14,
		Min = { 690, 40, -120 },
		Max = { 725, 40, -90 },
	},
	{
		Id = "T2_AcidPool4",
		Tier = 2,
		Kind = "Pool",
		Style = "Acid",
		Damage = 18,
		Min = { 780, 40, -470 },
		Max = { 820, 40, -430 },
	},
	{
		Id = "T2_Vent1",
		Tier = 2,
		Kind = "Pulse",
		Style = "Vent",
		Damage = 22,
		Period = 8,
		Active = 2.5,
		Warning = 1.5,
		Offset = 0,
		Min = { 490, 40, -470 },
		Max = { 570, 40, -462 },
	},
	{
		Id = "T2_Vent2",
		Tier = 2,
		Kind = "Pulse",
		Style = "Vent",
		Damage = 28,
		Period = 8,
		Active = 2.5,
		Warning = 1.5,
		Offset = 4,
		Min = { 610, 40, -250 },
		Max = { 740, 40, -242 },
	},
	{
		Id = "T2_Vent3",
		Tier = 2,
		Kind = "Pulse",
		Style = "Vent",
		Damage = 34,
		Period = 7,
		Active = 2.5,
		Warning = 1.5,
		Offset = 2,
		Min = { 770, 40, -150 },
		Max = { 900, 40, -142 },
	},
	-- Tier 3: crystal pulse fields (timed)
	{
		Id = "T3_Pulse1",
		Tier = 3,
		Kind = "Pulse",
		Style = "Crystal",
		Damage = 40,
		Period = 7,
		Active = 2,
		Warning = 1.5,
		Offset = 0,
		Min = { -545, 64, -420 },
		Max = { -505, 64, -380 },
	},
	{
		Id = "T3_Pulse2",
		Tier = 3,
		Kind = "Pulse",
		Style = "Crystal",
		Damage = 50,
		Period = 7,
		Active = 2,
		Warning = 1.5,
		Offset = 3.5,
		Min = { -705, 64, -300 },
		Max = { -655, 64, -260 },
	},
	{
		Id = "T3_Pulse3",
		Tier = 3,
		Kind = "Pulse",
		Style = "Crystal",
		Damage = 60,
		Period = 6,
		Active = 2,
		Warning = 1.5,
		Offset = 1,
		Min = { -880, 64, -480 },
		Max = { -790, 64, -470 },
	},
	-- Tier 4: storm vents that sweep the terraces (timed)
	{
		Id = "T4_Storm1",
		Tier = 4,
		Kind = "Pulse",
		Style = "Frost",
		Damage = 70,
		Period = 9,
		Active = 2.5,
		Warning = 1.8,
		Offset = 0,
		Min = { -380, 80, -912 },
		Max = { -140, 80, -904 },
	},
	{
		Id = "T4_Storm2",
		Tier = 4,
		Kind = "Pulse",
		Style = "Frost",
		Damage = 80,
		Period = 9,
		Active = 2.5,
		Warning = 1.8,
		Offset = 4.5,
		Min = { 140, 100, -1012 },
		Max = { 380, 100, -1004 },
	},
	{
		Id = "T4_Storm3",
		Tier = 4,
		Kind = "Pulse",
		Style = "Frost",
		Damage = 90,
		Period = 8,
		Active = 2.5,
		Warning = 1.8,
		Offset = 2,
		Min = { -380, 120, -1120 },
		Max = { -80, 120, -1112 },
	},
} :: { any }

--[[
	Tier 3 canyons: trenches cut into the plateau (floor at y = Floor), crossed by research bridges
	at the listed z positions and climbed out of by the ramp at the south end.
]]
WorldConfig.Canyons = {
	{ X = -580, Width = 22, Floor = 50, Min = -640, Max = 60, Bridges = { -560, -330, -80 } },
	{ X = -750, Width = 22, Floor = 50, Min = -640, Max = 60, Bridges = { -480, -220, 10 } },
} :: { any }

--[[
	Quest NPCs standing in the open world (one per tier, at the tier entrance). Their quests are in
	QuestConfig (chapter "Field Reports"). Positions are on the generated ground.
]]
WorldConfig.SurfaceNpcs = {
	{ NpcId = "FieldToxicologist", Position = { 500, 40, -585 } },
	{ NpcId = "CrystalResearcher", Position = { -485, 64, -640 } },
	{ NpcId = "ProjectArchivist", Position = { -480, 80, -905 } },
} :: { { NpcId: string, Position: Vec } }

-- Quest objects in the open world (QuestConfig.Objects).
WorldConfig.SurfaceObjects = {
	{ ObjectId = "T2_Sample_Valve", Position = { 790, 40, 60 } },
	{ ObjectId = "T2_Beacon_Log", Position = { 711, 75.5, -152 } },
	{ ObjectId = "T3_Pylon_1", Position = { -520, 64, -150 } },
	{ ObjectId = "T3_Pylon_2", Position = { -545, 64, -110 } },
	{ ObjectId = "T3_Pylon_3", Position = { -495, 64, -110 } },
	{ ObjectId = "T4_Log_1", Position = { 180, 120, -1150 } },
	{ ObjectId = "T4_Log_2", Position = { -180, 120, -1150 } },
} :: { { ObjectId: string, Position: Vec } }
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
