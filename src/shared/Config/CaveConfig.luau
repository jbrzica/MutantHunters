--!strict
--[[
	CaveConfig
	==========
	The central cave network ("The Exiled Experiments") under Tier 1. Four layers:
	  1 Forgotten Entrance          floor y = -50   (two surface entrances in Tier 1 Outer)
	  2 Abandoned Research Tunnels  floor y = -95   (sealed future exit toward Tier 2)
	  3 Exiled Depths               floor y = -140  (concealed future exit toward Tier 3)
	  4 Exiled Sanctum              floor y = -190  (story-gated: needs Chapter 4 "The Sanctum")

	Rooms are boxes (Center = FLOOR center, Size = {width, height, depth}). Tunnels join two rooms (or a
	surface point and a room) in a straight line; if the floors differ in height the tunnel becomes a ramp.
	The greybox carves all of this out of rock Terrain. In an AUTHORED world the developers build the
	cave themselves and only place the tagged markers (MAP_BUILDING_GUIDE.md); these numbers are then
	only used as the default zone boxes.

	The cave is OPTIONAL content: it never gates tier progression. Pure data: no Roblox APIs, no require.
]]

export type Vec = { number }

local CaveConfig = {}

CaveConfig.Layers = {
	{
		Layer = 1,
		Name = "Forgotten Entrance",
		Region = "A", -- enemy scaling / loot region used inside this layer
		Zone = { Min = { -140, -82, -280 }, Max = { 270, -18, -30 } },
	},
	{
		Layer = 2,
		Name = "Abandoned Research Tunnels",
		Region = "B",
		Zone = { Min = { -260, -127, -80 }, Max = { 400, -55, 205 } },
	},
	{
		Layer = 3,
		Name = "Exiled Depths",
		Region = "C",
		Zone = { Min = { -670, -172, -205 }, Max = { -80, -100, 215 } },
	},
	{
		Layer = 4,
		Name = "Exiled Sanctum",
		Region = "C",
		Zone = { Min = { -150, -215, -580 }, Max = { 150, -145, -195 } },
		-- Story gate: players without this chapter are sent back to ReturnPosition.
		StoryGate = "CH4",
		ReturnPosition = { -120, -136, -170 },
		GateMessage = "A sealed containment door. It needs the containment key.",
	},
} :: { any }

-- Story-gated sub-areas (checked before the layer zones).
CaveConfig.GatedAreas = {
	{
		Id = "SanctumRewardChamber",
		Name = "Exiled Reward Chamber",
		Layer = 4,
		Zone = { Min = { -17, -195, -548 }, Max = { 17, -160, -512 } },
		StoryGate = "WardenDefeated",
		ReturnPosition = { 0, -186, -420 },
		GateMessage = "The chamber stays shut while the Exiled Warden guards it.",
	},
} :: { any }

CaveConfig.Rooms =
	{
		-- Layer 1: Forgotten Entrance
		{ Id = "L1_Mouth", Layer = 1, Center = { 240, -50, -160 }, Size = { 44, 24, 40 }, Kind = "Room" },
		{ Id = "L1_Fork", Layer = 1, Center = { 120, -50, -160 }, Size = { 36, 22, 36 }, Kind = "Room" },
		{
			Id = "L1_BlueMushrooms",
			Layer = 1,
			Center = { 120, -50, -250 },
			Size = { 32, 22, 30 },
			Kind = "DeadEnd",
			Landmark = "BlueMushrooms",
		},
		{
			Id = "L1_SupplyRoom",
			Layer = 1,
			Center = { 240, -50, -60 },
			Size = { 30, 20, 30 },
			Kind = "DeadEnd",
			Landmark = "CollapsedCrates",
		},
		{ Id = "L1_Junction", Layer = 1, Center = { 20, -50, -160 }, Size = { 34, 22, 34 }, Kind = "Room" },
		{
			Id = "L1_NotesShaft",
			Layer = 1,
			Center = { 20, -50, -60 },
			Size = { 40, 30, 40 },
			Kind = "DeadEnd",
			Landmark = "ResearchCamp",
		},
		{ Id = "L1_RootHollow", Layer = 1, Center = { -120, -50, -160 }, Size = { 36, 22, 36 }, Kind = "Room" },
		{
			Id = "L1_EchoPocket",
			Layer = 1,
			Center = { -120, -50, -250 },
			Size = { 26, 30, 26 },
			Kind = "DeadEnd",
			Landmark = "DrippingStone",
		},
		{ Id = "L1_Descent", Layer = 1, Center = { -120, -50, -60 }, Size = { 30, 22, 30 }, Kind = "Room" },
		-- Layer 2: Abandoned Research Tunnels
		{ Id = "L2_Landing", Layer = 2, Center = { -120, -95, 50 }, Size = { 36, 24, 36 }, Kind = "Room" },
		{
			Id = "L2_Hub",
			Layer = 2,
			Center = { 0, -95, 50 },
			Size = { 40, 26, 40 },
			Kind = "Room",
			Landmark = "TheCrossing",
		},
		{
			Id = "L2_MaintenanceBay",
			Layer = 2,
			Center = { 0, -95, -60 },
			Size = { 30, 22, 30 },
			Kind = "DeadEnd",
			Landmark = "DeadLights",
		},
		{
			Id = "L2_ControlRoom",
			Layer = 2,
			Center = { 120, -95, 50 },
			Size = { 40, 24, 36 },
			Kind = "Room",
			Landmark = "Terminals",
		},
		{ Id = "L2_EastTunnel", Layer = 2, Center = { 250, -95, 50 }, Size = { 30, 22, 30 }, Kind = "Room" },
		{
			Id = "L2_SealedT2Exit",
			Layer = 2,
			Center = { 380, -95, 50 },
			Size = { 26, 22, 26 },
			Kind = "DeadEnd",
			Landmark = "BlastDoor",
		},
		{
			Id = "L2_CartographerNook",
			Layer = 2,
			Center = { -120, -95, 160 },
			Size = { 30, 22, 30 },
			Kind = "DeadEnd",
			Landmark = "ScratchedArrows",
		},
		{
			Id = "L2_BridgeChasm",
			Layer = 2,
			Center = { 0, -95, 170 },
			Size = { 56, 40, 50 },
			Kind = "Chamber",
			Landmark = "OldBridge",
		},
		{
			Id = "L2_ContainmentLab",
			Layer = 2,
			Center = { 120, -95, 170 },
			Size = { 32, 22, 32 },
			Kind = "DeadEnd",
			Landmark = "BrokenContainment",
		},
		{ Id = "L2_SpecimenVault", Layer = 2, Center = { -240, -95, 50 }, Size = { 40, 24, 40 }, Kind = "Chamber" },
		{ Id = "L2_Descent", Layer = 2, Center = { -240, -95, -60 }, Size = { 28, 22, 28 }, Kind = "Room" },
		-- Layer 3: Exiled Depths
		{ Id = "L3_Landing", Layer = 3, Center = { -360, -140, -60 }, Size = { 36, 24, 36 }, Kind = "Room" },
		{
			Id = "L3_CaretakerHollow",
			Layer = 3,
			Center = { -360, -140, -170 },
			Size = { 30, 22, 30 },
			Kind = "DeadEnd",
			Landmark = "HangingRoots",
		},
		{
			Id = "L3_NestCaverns",
			Layer = 3,
			Center = { -480, -140, -60 },
			Size = { 44, 24, 40 },
			Kind = "Chamber",
			Landmark = "GlowingNests",
		},
		{
			Id = "L3_ConcealedT3Exit",
			Layer = 3,
			Center = { -640, -140, -60 },
			Size = { 26, 22, 26 },
			Kind = "DeadEnd",
			Landmark = "VentGrate",
		},
		-- The collapse is a pit: its floor is 25 studs lower; the parkour platforms sit at the normal floor height.
		{
			Id = "L3_Collapse",
			Layer = 3,
			Center = { -360, -165, 80 },
			Size = { 40, 50, 110 },
			Kind = "Chamber",
			Landmark = "Collapse",
			EntryFloor = -140,
		},
		{
			Id = "L3_EngineerRefuge",
			Layer = 3,
			Center = { -360, -140, 190 },
			Size = { 30, 22, 30 },
			Kind = "DeadEnd",
			Landmark = "HummingCables",
		},
		{
			Id = "L3_PowerRoom",
			Layer = 3,
			Center = { -240, -140, 190 },
			Size = { 36, 24, 36 },
			Kind = "Room",
			Landmark = "Relays",
		},
		{
			Id = "L3_GuardianPost",
			Layer = 3,
			Center = { -240, -140, -170 },
			Size = { 28, 22, 28 },
			Kind = "DeadEnd",
			Landmark = "StoneSentry",
		},
		{ Id = "L3_SentinelArena", Layer = 3, Center = { -120, -140, -170 }, Size = { 70, 34, 70 }, Kind = "Arena" },
		-- Layer 4: Exiled Sanctum
		{ Id = "L4_Antechamber", Layer = 4, Center = { 0, -190, -300 }, Size = { 40, 26, 40 }, Kind = "Room" },
		{
			Id = "L4_LastResearcherCell",
			Layer = 4,
			Center = { 120, -190, -300 },
			Size = { 28, 22, 28 },
			Kind = "DeadEnd",
			Landmark = "CandleCell",
		},
		{
			Id = "L4_ArchiveVault",
			Layer = 4,
			Center = { -120, -190, -300 },
			Size = { 30, 22, 30 },
			Kind = "DeadEnd",
			Landmark = "Archive",
		},
		{ Id = "L4_BossHall", Layer = 4, Center = { 0, -190, -420 }, Size = { 90, 40, 90 }, Kind = "Arena" },
		{
			Id = "L4_RewardChamber",
			Layer = 4,
			Center = { 0, -190, -530 },
			Size = { 34, 24, 34 },
			Kind = "Chamber",
			Landmark = "Cradle",
		},
	} :: { { Id: string, Layer: number, Center: Vec, Size: Vec, Kind: string, Landmark: string?, EntryFloor: number? } }

-- Surface entrances (a ramp from the surface point down to a room).
CaveConfig.Entrances = {
	{
		Id = "Entrance_Main",
		ConnectionId = "Cave_T1_Main",
		Surface = { 240, 0, -270 },
		Room = "L1_Mouth",
		Hidden = false,
	},
	{
		Id = "Entrance_Sinkhole",
		ConnectionId = "Cave_T1_Sinkhole",
		Surface = { -240, 0, -160 },
		Room = "L1_RootHollow",
		Hidden = true,
	},
} :: { any }

CaveConfig.Tunnels = {
	{ "L1_Mouth", "L1_Fork" },
	{ "L1_Fork", "L1_BlueMushrooms" },
	{ "L1_Mouth", "L1_SupplyRoom" },
	{ "L1_Fork", "L1_Junction" },
	{ "L1_Junction", "L1_NotesShaft" },
	{ "L1_Junction", "L1_RootHollow" },
	{ "L1_RootHollow", "L1_EchoPocket" },
	{ "L1_RootHollow", "L1_Descent" },
	{ "L1_Descent", "L2_Landing" },
	{ "L2_Landing", "L2_Hub" },
	{ "L2_Hub", "L2_MaintenanceBay" },
	{ "L2_Hub", "L2_ControlRoom" },
	{ "L2_ControlRoom", "L2_EastTunnel" },
	{ "L2_EastTunnel", "L2_SealedT2Exit" },
	{ "L2_Landing", "L2_CartographerNook" },
	{ "L2_Hub", "L2_BridgeChasm" },
	{ "L2_BridgeChasm", "L2_ContainmentLab" },
	{ "L2_Landing", "L2_SpecimenVault" },
	{ "L2_SpecimenVault", "L2_Descent" },
	{ "L2_Descent", "L3_Landing" },
	{ "L3_Landing", "L3_CaretakerHollow" },
	{ "L3_Landing", "L3_NestCaverns" },
	{ "L3_NestCaverns", "L3_ConcealedT3Exit" },
	{ "L3_Landing", "L3_Collapse" },
	{ "L3_Collapse", "L3_EngineerRefuge" },
	{ "L3_EngineerRefuge", "L3_PowerRoom" },
	{ "L3_CaretakerHollow", "L3_GuardianPost" },
	{ "L3_GuardianPost", "L3_SentinelArena" },
	{ "L3_SentinelArena", "L4_Antechamber" },
	{ "L4_Antechamber", "L4_LastResearcherCell" },
	{ "L4_Antechamber", "L4_ArchiveVault" },
	{ "L4_Antechamber", "L4_BossHall" },
	{ "L4_BossHall", "L4_RewardChamber" },
} :: { { string } }
CaveConfig.TunnelWidth = 14
CaveConfig.TunnelHeight = 14

-- Sealed doors (future exits). Built closed, with a sign; no gameplay behind them yet.
CaveConfig.SealedDoors = {
	{
		Id = "Door_T2Exit",
		Room = "L2_SealedT2Exit",
		ConnectionId = "Cave_T2_Sealed",
		Text = "BLAST DOOR - SEALED\nToxic air beyond.",
	},
	{
		Id = "Door_T3Exit",
		Room = "L3_ConcealedT3Exit",
		ConnectionId = "Cave_T3_Concealed",
		Text = "A vent grate, rusted shut.\nCold air from the west.",
	},
} :: { any }

-- Regular cave enemies (one per entry, region from the layer). Count before nothing: caves are
-- small spaces, so density is set directly here.
CaveConfig.EnemySpawns = {
	{ EnemyId = "SludgeCrawler", Room = "L1_Fork", Count = 2 },
	{ EnemyId = "SludgeCrawler", Room = "L1_Junction", Count = 1 },
	{ EnemyId = "SludgeCrawler", Room = "L1_RootHollow", Count = 2 },
	{ EnemyId = "TunnelLurker", Room = "L2_Hub", Count = 2 },
	{ EnemyId = "TunnelLurker", Room = "L2_EastTunnel", Count = 2 },
	{ EnemyId = "TunnelLurker", Room = "L2_Landing", Count = 1 },
	{ EnemyId = "ExiledHusk", Room = "L3_NestCaverns", Count = 3 },
	{ EnemyId = "ExiledHusk", Room = "L3_Landing", Count = 2 },
	{ EnemyId = "ExiledHusk", Room = "L4_Antechamber", Count = 2 },
} :: { any }

-- Guardians in the cave (the Rogue Scientist's quest needs the Containment Guardian).
CaveConfig.Guardians = {
	{ GuardId = "Cave_SpecimenGuardian", EnemyId = "ContainmentGuardian", Room = "L2_SpecimenVault" },
} :: { any }

-- Mini-boss and optional cave boss arenas.
CaveConfig.BossArenas = {
	{ BossId = "ContainmentSentinel", Room = "L3_SentinelArena" },
	{ BossId = "ExiledWarden", Room = "L4_BossHall" },
} :: { any }

-- Natural capsules in the cave (a few, in side rooms; region from the layer).
CaveConfig.CapsuleSpawns = {
	{ Room = "L1_SupplyRoom", Offset = { 6, 0, 6 } },
	{ Room = "L1_Junction", Offset = { -10, 0, 8 } },
	{ Room = "L2_EastTunnel", Offset = { 8, 0, -8 } },
	{ Room = "L2_Landing", Offset = { -12, 0, -10 } },
	{ Room = "L3_NestCaverns", Offset = { 15, 0, 12 } },
	{ Room = "L3_Landing", Offset = { 12, 0, 12 } },
} :: { any }
CaveConfig.CapsuleMaxAlive = 4
CaveConfig.CapsuleInterval = 9

--[[
	Quest markers. Offsets are from the room's FLOOR center. Ids must match QuestConfig.
	NPCs stand at the back of their dead end.
]]
CaveConfig.NpcPlacements = {
	{ NpcId = "LostResearcher", Room = "L1_BlueMushrooms", Offset = { 0, 0, -10 } },
	{ NpcId = "FormerTechnician", Room = "L2_MaintenanceBay", Offset = { 0, 0, -10 } },
	{ NpcId = "TunnelCartographer", Room = "L2_CartographerNook", Offset = { 0, 0, 10 } },
	{ NpcId = "RogueScientist", Room = "L2_ContainmentLab", Offset = { 8, 0, 8 } },
	{ NpcId = "ExiledCaretaker", Room = "L3_CaretakerHollow", Offset = { 0, 0, -10 } },
	{ NpcId = "SilentEngineer", Room = "L3_EngineerRefuge", Offset = { 0, 0, 10 } },
	{ NpcId = "ForgottenGuardian", Room = "L3_GuardianPost", Offset = { 0, 0, -8 } },
	{ NpcId = "LastResearcher", Room = "L4_LastResearcherCell", Offset = { 8, 0, 0 } },
} :: { any }

CaveConfig.ObjectPlacements = {
	{ ObjectId = "Notes_Page", Room = "L1_NotesShaft", Offset = { 12, 20, 12 } }, -- top of the beginner climb
	{ ObjectId = "Fuse_Box", Room = "L2_EastTunnel", Offset = { -10, 0, 10 } },
	{ ObjectId = "Terminal_1", Room = "L2_ControlRoom", Offset = { -14, 0, -12 } },
	{ ObjectId = "Terminal_2", Room = "L2_ControlRoom", Offset = { 14, 0, -12 } },
	{ ObjectId = "Terminal_3", Room = "L2_ControlRoom", Offset = { 0, 0, 12 } },
	{ ObjectId = "Map_Fragment", Room = "L2_BridgeChasm", Offset = { 20, 28, -14 } }, -- top of the chasm climb
	{ ObjectId = "Bio_Sample", Room = "L2_SpecimenVault", Offset = { 0, 0, 14 } },
	{ ObjectId = "Exiled_Egg_A", Room = "L3_NestCaverns", Offset = { -16, 0, -12 } },
	{ ObjectId = "Exiled_Egg_B", Room = "L3_NestCaverns", Offset = { 16, 0, -14 } },
	{ ObjectId = "Exiled_Egg_C", Room = "L3_NestCaverns", Offset = { -4, 0, 16 } },
	{ ObjectId = "Relay_1", Room = "L3_PowerRoom", Offset = { -12, 0, -12 } },
	{ ObjectId = "Relay_2", Room = "L3_PowerRoom", Offset = { 12, 0, 12 } },
	{ ObjectId = "Relay_3", Room = "L3_PowerRoom", Offset = { 12, 0, -12 } },
	{ ObjectId = "Containment_Key", Room = "L3_SentinelArena", Offset = { 0, 0, 26 } },
	{ ObjectId = "Archive_Drive", Room = "L4_ArchiveVault", Offset = { 0, 0, -10 } },
	{ ObjectId = "Sanctum_Cradle", Room = "L4_RewardChamber", Offset = { 0, 0, -8 } },
	{ ObjectId = "Spore_Cluster", Room = "L3_NestCaverns", Offset = { 18, 0, 10 } },
	{ ObjectId = "Nest_Blanket", Room = "L3_CaretakerHollow", Offset = { 10, 0, 8 } },
} :: { any }

-- Surface landmarks (absolute positions) used by quests.
CaveConfig.SurfaceLandmarks = {
	{ LandmarkId = "LM_RadioTower", Position = { -200, 36, 230 }, Radius = 9 }, -- top of the old radio tower
	{ LandmarkId = "LM_Waterfall", Position = { -395, 0, -100 }, Radius = 26 }, -- pool at the foot of the falls
	-- Tiers 2-4 (Field Reports quests)
	{ LandmarkId = "LM_T2_Smokestack", Position = { 700, 16, -150 }, Radius = 24 },
	{ LandmarkId = "LM_T2_AcidBasin", Position = { 652, 16, -362 }, Radius = 30 },
	{ LandmarkId = "LM_T3_Spire", Position = { -690, 16, -160 }, Radius = 24 },
	{ LandmarkId = "LM_T3_Canyon", Position = { -580, 2, -200 }, Radius = 14 }, -- on the canyon floor
	{ LandmarkId = "LM_T4_Crystal", Position = { 0, 100, -1050 }, Radius = 30 },
} :: { any }

-- Landmarks for "discover" objectives (an invisible sphere; Radius in studs).
CaveConfig.LandmarkPlacements = {
	{ LandmarkId = "LM_BrokenBridge", Room = "L2_BridgeChasm", Offset = { 0, 0, 0 }, Radius = 22 },
	{ LandmarkId = "LM_BlueMushrooms", Room = "L1_BlueMushrooms", Offset = { 0, 0, 0 }, Radius = 16 },
} :: { any }

--[[
	Parkour courses. Checkpoints are platform TOPS as offsets from the room floor center, in order.
	The last checkpoint is the finish. Platform = {width, depth} of each platform.
	Courses marked Secret = true are the independent hidden courses (SECRET_CONTENT.md).
]]
CaveConfig.Courses = {
	{
		CourseId = "PK_NotesClimb",
		Room = "L1_NotesShaft",
		Platform = { 8, 8 },
		Checkpoints = { { -12, 4, -12 }, { 0, 8, -14 }, { 12, 12, -12 }, { 14, 16, 0 }, { 12, 20, 12 } },
	},
	{
		CourseId = "PK_MapFragment",
		Room = "L2_BridgeChasm",
		Platform = { 6, 6 },
		Checkpoints = {
			{ -20, 4, 16 },
			{ -12, 8, 18 },
			{ -2, 12, 16 },
			{ 8, 16, 14 },
			{ 14, 20, 6 },
			{ 18, 24, -4 },
			{ 20, 28, -14 },
		},
	},
	{
		CourseId = "PK_CollapseTraverse",
		Room = "L3_Collapse",
		Platform = { 7, 7 },
		-- Pit floor is 25 below the platforms (fall = climb back via the side ramp, progress is kept).
		Checkpoints = {
			{ 0, 25, -44 },
			{ -4, 26, -34 },
			{ 4, 27, -24 },
			{ -4, 28, -14 },
			{ 4, 28, -4 },
			{ -4, 27, 6 },
			{ 4, 26, 16 },
			{ 0, 25, 26 },
		},
	},
	{
		CourseId = "Secret_EchoPocket",
		Room = "L1_EchoPocket",
		Platform = { 5, 5 },
		Secret = true,
		Checkpoints = { { -8, 4, -8 }, { 0, 7, -9 }, { 8, 10, -6 }, { 8, 13, 4 }, { 0, 16, 8 }, { -8, 19, 4 } },
	},
} :: { any }

-- Surface courses (absolute positions). PK_RadioTower is the Cartographer's quest climb;
-- Secret_Waterfall is the second (and last) independent secret course (SECRET_CONTENT.md).
CaveConfig.SurfaceCourses = {
	{
		CourseId = "PK_RadioTower",
		Platform = { 7, 7 },
		Checkpoints = {
			{ -190, 4, 230 },
			{ -197, 8, 239 },
			{ -208, 13, 236 },
			{ -209, 18, 225 },
			{ -198, 22, 220 },
			{ -190, 26, 228 },
			{ -195, 31, 239 },
			{ -206, 36, 238 },
			{ -200, 36, 230 },
		},
	},
	{
		CourseId = "Secret_Waterfall",
		Platform = { 5, 5 },
		Secret = true,
		Checkpoints = {
			{ -410, 4, -92 },
			{ -412, 9, -84 },
			{ -409, 14, -76 },
			{ -406, 19, -84 },
			{ -409, 24, -93 },
			{ -412, 29, -101 },
		},
	},
	-- One climb per tier for the Field Reports quests (a spiral around a landmark).
	{
		CourseId = "PK_T2_Smokestack",
		Platform = { 6, 6 },
		Checkpoints = {
			{ 711, 20.0, -150 },
			{ 707, 24.5, -142 },
			{ 698, 29.0, -139 },
			{ 690, 33.5, -144 },
			{ 690, 38.0, -154 },
			{ 696, 42.5, -160 },
			{ 706, 47.0, -160 },
			{ 711, 51.5, -152 },
			{ 708, 56.0, -143 },
		},
	},
	{
		CourseId = "PK_T3_CrystalSpire",
		Platform = { 6, 6 },
		Checkpoints = {
			{ -679, 20.0, -160 },
			{ -683, 24.5, -152 },
			{ -692, 29.0, -149 },
			{ -700, 33.5, -154 },
			{ -700, 38.0, -164 },
			{ -694, 42.5, -170 },
			{ -684, 47.0, -170 },
			{ -679, 51.5, -162 },
			{ -682, 56.0, -153 },
		},
	},
	{
		CourseId = "PK_T4_FrostLedges",
		Platform = { 6, 6 },
		Checkpoints = {
			{ -49, 104.0, -990 },
			{ -53, 108.5, -982 },
			{ -62, 113.0, -979 },
			{ -70, 117.5, -984 },
			{ -70, 122.0, -994 },
			{ -64, 126.5, -1000 },
			{ -54, 131.0, -1000 },
			{ -49, 135.5, -992 },
			{ -52, 140.0, -983 },
		},
	},
} :: { any }

--[[
	Unlockable shortcuts (a ProximityPrompt at each end). A player can USE one only after unlocking it
	(quest reward), never while carrying capsules (no instant extraction), and never into a zone they
	may not enter (gates are re-checked).
]]
CaveConfig.Shortcuts = {
	{
		ShortcutId = "SC_ServiceLift",
		Name = "Service Lift",
		EndA = { Room = "L3_PowerRoom", Offset = { -12, 0, 12 } },
		EndB = { Surface = { -240, 0, 190 } }, -- Tier 1 Outer, south-west (NOT the hub)
	},
	{
		ShortcutId = "SC_CollapseBridge",
		Name = "Restored Catwalk",
		EndA = { Room = "L3_Landing", Offset = { 0, 0, 16 } },
		EndB = { Room = "L3_EngineerRefuge", Offset = { 0, 0, -10 } },
	},
} :: { any }

return CaveConfig
