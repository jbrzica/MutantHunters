--!strict
--[[
	QuestConfig
	===========
	NPCs, chapters, clues and quests of the cave storyline "The Exiled Experiments".
	Everything is DATA: QuestLogic (pure) and QuestService (server) run any quest written here, so a new
	quest needs no new code (QUEST_ARCHITECTURE.md explains every field).

	IDs are STABLE: they are saved in player data. Never rename or reuse an id; add new ones instead.

	Objective types (QuestLogic):
	  Talk     { Target = npcId }                       talk to an NPC (not the giver)
	  Discover { Targets = { landmarkId, ... } }       reach each landmark (any order)
	  Find     { Target = objectId, Count = n }        use a quest object ("collect", "read", "retrieve data")
	  Kill     { Target = enemyId, Count = n }         kill credit / boss participation
	  Parkour  { Target = courseId }                   finish a course (server-validated checkpoints)
	  Activate { Sequence = { objectId, ... } }        use objects in this exact order (a wrong one resets)
	Ordered = true: objectives count only in the listed order (e.g. the climb before the notes on top).

	Rewards: Xp, Coins, Eggs = { eggTypeId }, Enchantment = { Type, Level }, Clue, Chapter, Flags,
	Shortcut, Title. Repeatable quests need CooldownSeconds (anti-farming).
	Dialogue lines are short (mobile). Clues describe LANDMARKS, never coordinates.
	Pure data: no Roblox APIs, no require.
]]

local QuestConfig = {}

-- How close (studs) a player must be to talk to an NPC / use a quest object. Re-checked by the server.
QuestConfig.TalkDistance = 12
QuestConfig.ObjectDistance = 10
QuestConfig.DistanceTolerance = 4

QuestConfig.Chapters = {
	CH1 = { Name = "Echoes Below", Order = 1, StartsUnlocked = true },
	CH2 = { Name = "The Containment", Order = 2 },
	CH3 = { Name = "Power and Keys", Order = 3 },
	CH4 = { Name = "The Sanctum", Order = 4 },
	-- Open-world field work in Tiers 2-4. Unlocked from the start; each quest needs the tier's level.
	CH5 = { Name = "Field Reports", Order = 5, StartsUnlocked = true },
} :: { [string]: any }

QuestConfig.Npcs = {
	LostResearcher = {
		Name = "Dr. Wren Avila",
		Title = "The Lost Researcher",
		Personality = "Nervous, kind, talks too fast.",
		Greeting = {
			"Oh! A real person. I thought the mushrooms were talking again.",
			"I got lost writing my field notes. Now I'm just... lost.",
		},
	},
	FormerTechnician = {
		Name = "Bram Kettle",
		Title = "The Former Technician",
		Personality = "Grumpy, practical, proud of his machines.",
		Greeting = { "Mind the cables. Everything down here still works if you hit it right." },
	},
	TunnelCartographer = {
		Name = "Ivo Marsh",
		Title = "The Tunnel Cartographer",
		Personality = "Cheerful, obsessed with maps, a little confused.",
		Greeting = { "You found my nook! Most people follow my arrows the wrong way." },
	},
	RogueScientist = {
		Name = "Dr. Selene Voss",
		Title = "The Rogue Scientist",
		Personality = "Cold, brilliant, secretly guilty.",
		Greeting = { "Don't touch the glass. The last specimen bit through it." },
	},
	ExiledCaretaker = {
		Name = "Old Maro",
		Title = "The Exiled Caretaker",
		Personality = "Quiet, protective, speaks to the creatures more than to people.",
		Greeting = { "Shh. They sleep lighter than you think.", "You're not here to hurt them. I can tell." },
	},
	SilentEngineer = {
		Name = "Kit Arden",
		Title = "The Silent Engineer",
		Personality = "Says almost nothing; writes notes on a slate.",
		Greeting = { "*writes on a slate* YOU CROSSED THE COLLAPSE. IMPRESSIVE." },
	},
	ForgottenGuardian = {
		Name = "Sentry Unit 0",
		Title = "The Forgotten Guardian",
		Personality = "An old guard robot, loyal to orders nobody remembers.",
		Greeting = { "IDENTIFY. ...Visitor. No clearance found. Proceed with caution." },
	},
	FieldToxicologist = {
		Name = "Dr. Odile Vale",
		Title = "The Field Toxicologist",
		Personality = "Brisk, practical, wears three respirators at once.",
		Greeting = { "Breathe through the filter. Not the mouth. Never the mouth." },
	},
	CrystalResearcher = {
		Name = "Dr. Iona Pell",
		Title = "The Crystal Researcher",
		Personality = "Dreamy, precise about numbers, hums along with the crystals.",
		Greeting = { "Listen... they ring when something big moves. Lately they ring a lot." },
	},
	ProjectArchivist = {
		Name = "Archivist Sefa Moreau",
		Title = "The Project Archivist",
		Personality = "Calm, formal, has read every file Project ZERO left behind.",
		Greeting = { "Credentials are irrelevant now. Survival is the only clearance left." },
	},
	LastResearcher = {
		Name = "Professor Halden Rook",
		Title = "The Last Researcher",
		Personality = "Tired, honest, carries the whole story.",
		Greeting = { "So you followed the trail all the way down. Then you deserve the truth." },
	},
} :: { [string]: any }

-- Clues are shown in the journal after they are unlocked. They point at LANDMARKS, not coordinates.
QuestConfig.Clues = {
	CL_Technician = "Wren: 'Bram kept the maintenance bay running. Go down past the roots, follow the pipes, and look where the research lights have all died.'",
	CL_Cartographer = "Bram: 'Ivo draws arrows on walls. Follow them backwards to a branch that seems to go nowhere, west of the crossing.'",
	CL_RogueScientist = "Ivo: 'Dr. Voss never left. Her lab is the broken containment chamber under the old bridge.'",
	CL_Caretaker = "Voss: 'Someone has been feeding them. Take the deep tunnel past the guardian's vault, then look behind the curtain of hanging roots.'",
	CL_Engineer = "Maro: 'Kit lives past the collapse. Jump where the stones still float. Kit only answers people who make the crossing.'",
	CL_Guardian = "Kit's slate: 'THE OLD SENTRY STILL STANDS WATCH. CAVE BELOW THE ROOTS, THE ROOM WITH THE STONE SOLDIER.'",
	CL_LastResearcher = "Sentry: 'The key opens the Sanctum door, behind the sentinel's hall. One researcher still waits in the candle-lit cell.'",
	CL_T2_Report = "Vale: 'The furnace creature nests in the deepest slag fields, east past the vents. Its breath is a cone: never stand in front of it.'",
	CL_T3_Report = "Vale: 'Iona Pell went west along the old ridge to study the crystal canyons. Tell her the furnace is quiet now.'",
	CL_T3_Resonance = "Iona: 'The Revenant floats where the canyons end, far west. When its shards circle it, break the cores first.'",
	CL_T4_Report = "Iona: 'Above the canyons a trail climbs to the summit complex. An archivist still keeps the ZERO files up there.'",
	CL_T4_Zero = "Moreau: 'The Designate waits at the top terrace, inside the complex. It always leaves a gap in its sweeps. Find the gap.'",
	CL_FutureChapter = "Rook: 'The blast door in the research tunnels and the cold vent in the depths. One day they will open. What's beyond them is worse.'",
} :: { [string]: string }

QuestConfig.Quests = {
	-- CHAPTER 1: Echoes Below --------------------------------------------------------------------
	Q1_ScatteredNotes = {
		Giver = "LostResearcher",
		Chapter = "CH1",
		Name = "Scattered Notes",
		Summary = "Climb the ledges in the research camp shaft and bring back Wren's notes.",
		Ordered = true,
		Objectives = {
			{ Type = "Parkour", Target = "PK_NotesClimb", Text = "Climb the research camp shaft" },
			{ Type = "Find", Target = "Notes_Page", Count = 1, Text = "Grab the notes on the top ledge" },
		},
		Dialogue = {
			Offer = {
				"My notes blew up onto the ledges in the old camp shaft, near the crossing tunnels.",
				"Can you climb up and get them? The ledges are wide. Mostly.",
			},
			Progress = "The shaft is by the old research camp. Ledges go round and round.",
			Complete = {
				"My notes! They mention a 'containment project'... and a technician.",
				"Here, I found this egg. It was warm. You should have it.",
			},
		},
		Rewards = { Xp = 150, Coins = 100, Eggs = { "EGG_MYSTERY_STARTER" }, Clue = "CL_Technician" },
	},
	Q2_DeadTerminals = {
		Giver = "FormerTechnician",
		Chapter = "CH1",
		Name = "Dead Terminals",
		Summary = "Find a fuse box, then power the control room terminals in the right order.",
		Requires = { Quests = { "Q1_ScatteredNotes" } },
		Ordered = true,
		Objectives = {
			{ Type = "Find", Target = "Fuse_Box", Count = 1, Text = "Find a spare fuse box in the east tunnel" },
			{
				Type = "Activate",
				Sequence = { "Terminal_1", "Terminal_2", "Terminal_3" },
				Text = "Power the terminals: left, right, then back",
			},
		},
		Dialogue = {
			Offer = {
				"Wren sent you? Fine. My terminals are dead and I want their logs.",
				"Bring a fuse from the east tunnel. Then left terminal, right terminal, back terminal. In THAT order.",
			},
			Progress = "Fuse first. Then left, right, back. Don't improvise.",
			Complete = {
				"Logs are up. 'Specimens relocated below. Containment unstable.' Hm.",
				"Take this. It kept me alive down here. Ask Ivo about the lower tunnels.",
			},
		},
		Rewards = { Xp = 220, Coins = 150, Enchantment = { Type = "Plating", Level = 1 }, Clue = "CL_Cartographer" },
	},
	Q3_TornMap = {
		Giver = "TunnelCartographer",
		Chapter = "CH1",
		Name = "The Torn Map",
		Summary = "Visit three landmarks, then climb the chasm for the torn map fragment.",
		Requires = { Quests = { "Q2_DeadTerminals" } },
		Objectives = {
			{
				Type = "Discover",
				Targets = { "LM_RadioTower", "LM_Waterfall", "LM_BrokenBridge" },
				Text = "See the radio tower top, the waterfall and the old bridge",
			},
			{ Type = "Parkour", Target = "PK_MapFragment", Text = "Climb the chasm wall under the bridge" },
			{ Type = "Find", Target = "Map_Fragment", Count = 1, Text = "Take the map fragment" },
		},
		Dialogue = {
			Offer = {
				"My map tore in three... no, four places. I need fresh landmarks.",
				"Climb the old radio tower in the forest, visit the waterfall, and stand under the old bridge down here.",
				"Oh, and my missing fragment is stuck high on the chasm wall.",
			},
			Progress = "Radio tower top, the waterfall, the old bridge. And the fragment on the chasm wall!",
			Complete = {
				"Perfect! The map shows a lab UNDER the bridge. Someone still lives there.",
				"Take this egg, I found it in a crate labelled 'DO NOT HATCH'.",
			},
		},
		Rewards = { Xp = 300, Coins = 200, Eggs = { "EGG_MYSTERY_CAVE" }, Clue = "CL_RogueScientist", Chapter = "CH2" },
	},
	-- CHAPTER 2: The Containment ------------------------------------------------------------------
	Q4_Specimen7 = {
		Giver = "RogueScientist",
		Chapter = "CH2",
		Name = "Specimen 7",
		Summary = "Defeat the containment guardian in the specimen vault and bring back the sample.",
		Requires = { Quests = { "Q3_TornMap" }, Chapters = { "CH2" } },
		Ordered = true,
		Objectives = {
			{
				Type = "Kill",
				Target = "ContainmentGuardian",
				Count = 1,
				Text = "Defeat the guardian in the specimen vault",
			},
			{ Type = "Find", Target = "Bio_Sample", Count = 1, Text = "Retrieve the biological sample" },
		},
		Dialogue = {
			Offer = {
				"We made them stronger every year. The unstable ones were 'exiled' below.",
				"My last sample is in the specimen vault. The guardian there still follows protocol.",
			},
			Progress = "The vault is west of the landing. The guardian won't let you just walk in.",
			Complete = {
				"Sample 7. Still alive. They weren't failures. They were never meant to be weapons.",
				"Someone down there has been feeding the exiled ones. Find them.",
			},
		},
		Rewards = { Xp = 400, Coins = 300, Enchantment = { Type = "Scholar", Level = 1 }, Clue = "CL_Caretaker" },
	},
	Q5_LostClutch = {
		Giver = "ExiledCaretaker",
		Chapter = "CH2",
		Name = "The Lost Clutch",
		Summary = "Gently recover three Exiled eggs from the glowing nests.",
		Requires = { Quests = { "Q4_Specimen7" } },
		Objectives = {
			{ Type = "Find", Target = "Exiled_Egg_A", Count = 1, Text = "Recover the first egg" },
			{ Type = "Find", Target = "Exiled_Egg_B", Count = 1, Text = "Recover the second egg" },
			{ Type = "Find", Target = "Exiled_Egg_C", Count = 1, Text = "Recover the third egg" },
		},
		Dialogue = {
			Offer = {
				"The husks scattered the clutch. Three eggs, in the glowing nests to the west.",
				"Carry them gently. Bring them back to me.",
			},
			Progress = "Three eggs. The nests glow. Be gentle.",
			Complete = {
				"All three. Warm. Thank you.",
				"The scientists helped some of them escape, you know. Kit fixed the power for us. Find Kit.",
			},
		},
		Rewards = { Xp = 500, Coins = 350, Clue = "CL_Engineer", Chapter = "CH3", Flags = { "MetTheExiled" } },
	},
	-- Branch (choose ONE): help the scientist study the nest, or help the caretaker shelter it.
	QB_ScienceSamples = {
		Giver = "RogueScientist",
		Chapter = "CH2",
		Name = "Samples for Science",
		Summary = "Collect a spore cluster from the nests for Dr. Voss's research.",
		Requires = { Quests = { "Q5_LostClutch" } },
		ExclusiveGroup = "Branch_Nest",
		Objectives = {
			{ Type = "Find", Target = "Spore_Cluster", Count = 1, Text = "Collect a spore cluster from the nests" },
		},
		Dialogue = {
			Offer = {
				"The caretaker won't share. One spore cluster from the nests could explain everything.",
				"(Choosing this closes the caretaker's request.)",
			},
			Progress = "One cluster. The nests, west of the landing.",
			Complete = { "Fascinating. I'll publish this... if anyone is left to read it." },
		},
		Rewards = {
			Xp = 350,
			Coins = 250,
			Enchantment = { Type = "Scholar", Level = 2 },
			Flags = { "SidedWithScience" },
		},
	},
	QB_ShelterTheYoung = {
		Giver = "ExiledCaretaker",
		Chapter = "CH2",
		Name = "Shelter the Young",
		Summary = "Bring Maro's old blanket to the nests to calm the hatchlings.",
		Requires = { Quests = { "Q5_LostClutch" } },
		ExclusiveGroup = "Branch_Nest",
		Ordered = true,
		Objectives = {
			{ Type = "Find", Target = "Nest_Blanket", Count = 1, Text = "Take Maro's old blanket" },
			{ Type = "Find", Target = "Spore_Cluster", Count = 1, Text = "Cover the nest with it" },
		},
		Dialogue = {
			Offer = {
				"The scientist wants to cut the nests open. Help me shelter them instead.",
				"(Choosing this closes the scientist's request.)",
			},
			Progress = "My blanket is here in the hollow. Then cover the nest that glows brightest.",
			Complete = { "They're calm now. Here. This one chose you. Raise it well." },
		},
		Rewards = { Xp = 350, Coins = 150, Eggs = { "EGG_EXILED_NEST" }, Flags = { "SidedWithCaretaker" } },
	},
	-- Repeatable (cooldown) side job.
	QR_FeedingRound = {
		Giver = "ExiledCaretaker",
		Chapter = "CH2",
		Name = "Feeding Round",
		Summary = "Drive off husks around the nests (repeatable once per cooldown).",
		Requires = { Quests = { "Q5_LostClutch" } },
		Repeatable = true,
		CooldownSeconds = 20 * 3600,
		Objectives = { { Type = "Kill", Target = "ExiledHusk", Count = 5, Text = "Drive off 5 Exiled Husks" } },
		Dialogue = {
			Offer = { "The husks keep coming back to the nests. Drive five of them off?" },
			Progress = "Five husks. Near the nests.",
			Complete = { "Quiet again. For a while. Come back tomorrow." },
		},
		Rewards = { Xp = 120, Coins = 200 },
	},
	-- CHAPTER 3: Power and Keys -------------------------------------------------------------------
	Q6_RestorePower = {
		Giver = "SilentEngineer",
		Chapter = "CH3",
		Name = "Restore Power",
		Summary = "Throw the three relays in the power room in order to restore the lift.",
		Requires = { Quests = { "Q5_LostClutch" }, Chapters = { "CH3" } },
		Objectives = {
			{
				Type = "Activate",
				Sequence = { "Relay_1", "Relay_3", "Relay_2" },
				Text = "Throw relays: near-left, far-left, far-right",
			},
		},
		Dialogue = {
			Offer = {
				"*slate* RELAYS. POWER ROOM NEXT DOOR. ORDER: NEAR-LEFT, FAR-LEFT, FAR-RIGHT.",
				"*slate* THEN THE SERVICE LIFT WORKS. FOR YOU.",
			},
			Progress = "*slate* NEAR-LEFT. FAR-LEFT. FAR-RIGHT.",
			Complete = {
				"*slate* LIFT IS LIVE. CATWALK FIXED. YOU NO LONGER NEED TO JUMP.",
				"*slate* THE OLD SENTRY KNOWS WHERE THE KEY IS.",
			},
		},
		Rewards = {
			Xp = 600,
			Coins = 400,
			Enchantment = { Type = "Swiftness", Level = 1 },
			Shortcuts = { "SC_ServiceLift", "SC_CollapseBridge" },
			Clue = "CL_Guardian",
		},
	},
	Q7_KeyOfTheDeep = {
		Giver = "ForgottenGuardian",
		Chapter = "CH3",
		Name = "Key of the Deep",
		Summary = "Defeat the Containment Sentinel and take the containment key.",
		Requires = { Quests = { "Q6_RestorePower" } },
		Ordered = true,
		Objectives = {
			{ Type = "Kill", Target = "ContainmentSentinel", Count = 1, Text = "Defeat the Containment Sentinel" },
			{ Type = "Find", Target = "Containment_Key", Count = 1, Text = "Take the containment key" },
		},
		Dialogue = {
			Offer = {
				"ORDER 14: NO ONE ENTERS THE SANCTUM. ...Order giver: deceased.",
				"The Sentinel holds the key. Defeat it. I will not stop you.",
			},
			Progress = "The Sentinel's hall is east of this post.",
			Complete = {
				"Key accepted. Sanctum door: unlocked for you.",
				"Take this. Recovered from the sentinel's hall long ago.",
			},
		},
		Rewards = { Xp = 800, Coins = 600, Eggs = { "EGG_MYSTERY_DEEP" }, Chapter = "CH4", Clue = "CL_LastResearcher" },
	},
	-- CHAPTER 4: The Sanctum ----------------------------------------------------------------------
	Q8_ExiledTruth = {
		Giver = "LastResearcher",
		Chapter = "CH4",
		Name = "The Exiled Truth",
		Summary = "Recover the archive drive and defeat the Exiled Warden (optional cave boss).",
		Requires = { Quests = { "Q7_KeyOfTheDeep" }, Chapters = { "CH4" } },
		Objectives = {
			{ Type = "Find", Target = "Archive_Drive", Count = 1, Text = "Recover the archive drive" },
			{ Type = "Kill", Target = "ExiledWarden", Count = 1, Text = "Defeat the Exiled Warden" },
		},
		Dialogue = {
			Offer = {
				"We built the Warden to keep the exiled ones IN. Then the tunnels collapsed with us inside.",
				"Bring me the archive drive, and put the Warden to rest. The reward chamber opens after.",
			},
			Progress = "Archive vault to the west. The Warden's hall is straight ahead.",
			Complete = {
				"It's over. The exiled ones were never monsters. We were the experiment.",
				"Take this egg from the cradle line. And remember the doors we sealed... they won't hold forever.",
			},
		},
		Rewards = {
			Xp = 1200,
			Coins = 1000,
			Eggs = { "EGG_EXILED_SANCTUM" },
			Title = "Keeper of the Exiled",
			Clue = "CL_FutureChapter",
		},
	},
	-- CHAPTER 5: Field Reports (open world, Tiers 2-4) --------------------------------------------
	QT2_ContainmentReadings = {
		Giver = "FieldToxicologist",
		Chapter = "CH5",
		Name = "Containment Readings",
		Summary = "Survey the wasteland landmarks, thin out the slag hounds and close a leaking sample valve.",
		Requires = { Level = 11 },
		Objectives = {
			{
				Type = "Discover",
				Targets = { "LM_T2_Smokestack", "LM_T2_AcidBasin" },
				Text = "Visit the smokestack and the acid basin",
			},
			{ Type = "Kill", Target = "SlagHound", Count = 6, Text = "Defeat 6 slag hounds (they telegraph a charge)" },
			{
				Type = "Find",
				Target = "T2_Sample_Valve",
				Count = 1,
				Text = "Close the sample valve in the far slag fields",
			},
		},
		Dialogue = {
			Offer = {
				"The readings out here make no sense. I need eyes on the smokestack and the acid basin.",
				"Hounds keep chewing my cables. And a sample valve is leaking in the far fields. Close it?",
			},
			Progress = "Smokestack, acid basin, six hounds, one valve. The glowing ground hurts: stay off it.",
			Complete = {
				"These readings... the leak isn't an accident. Something down here is FEEDING on the slag.",
				"Here, a bonus from my grant. Don't tell the committee.",
			},
		},
		Rewards = { Xp = 2200, Coins = 2500, Clue = "CL_T2_Report" },
	},
	QT2_SmokestackSignal = {
		Giver = "FieldToxicologist",
		Chapter = "CH5",
		Name = "Smokestack Signal",
		Summary = "Climb the old smokestack and pull the beacon log from its top ring.",
		Requires = { Level = 12, Quests = { "QT2_ContainmentReadings" } },
		Ordered = true,
		Objectives = {
			{ Type = "Parkour", Target = "PK_T2_Smokestack", Text = "Climb the smokestack platforms" },
			{ Type = "Find", Target = "T2_Beacon_Log", Count = 1, Text = "Take the beacon log near the top" },
		},
		Dialogue = {
			Offer = { "The beacon on the smokestack recorded everything. The ladder rusted away. Climb?" },
			Progress = "Platforms spiral up the stack. If you fall, the last ring you touched still counts.",
			Complete = { "The log shows a huge heat signature in the east. Our furnace has teeth." },
		},
		Rewards = { Xp = 1800, Coins = 2000, Enchantment = { Type = "Plating", Level = 2 } },
	},
	QT2_FurnaceMaw = {
		Giver = "FieldToxicologist",
		Chapter = "CH5",
		Name = "Quench the Furnace",
		Summary = "Defeat the Furnace Maw in the deepest slag fields.",
		Requires = { Level = 15, Quests = { "QT2_ContainmentReadings" } },
		Objectives = { { Type = "Kill", Target = "Tier2Boss", Count = 1, Text = "Defeat the Furnace Maw" } },
		Dialogue = {
			Offer = {
				"That heat signature is a creature. It breathes in a cone and vents the floor in lanes.",
				"Watch which lanes stay dark: those are safe. Hit it while it cools down.",
			},
			Progress = "Dark lanes are safe. Never stand in front of its mouth.",
			Complete = { "It's quiet. Iona Pell went west to the crystals: she'll want to hear this." },
		},
		Rewards = { Xp = 3500, Coins = 4000, Clue = "CL_T3_Report", Title = "Furnace Breaker" },
	},
	QT3_ResonanceSurvey = {
		Giver = "CrystalResearcher",
		Chapter = "CH5",
		Name = "Resonance Survey",
		Summary = "Visit the crystal spire and the canyon floor, silence the snipers and tune three pylons.",
		Requires = { Level = 21 },
		Ordered = true,
		Objectives = {
			{
				Type = "Discover",
				Targets = { "LM_T3_Spire", "LM_T3_Canyon" },
				Text = "Visit the crystal spire and the east canyon floor",
			},
			{
				Type = "Kill",
				Target = "PrismSniper",
				Count = 6,
				Text = "Defeat 6 prism snipers (sidestep their aim line)",
			},
			{
				Type = "Activate",
				Sequence = { "T3_Pylon_1", "T3_Pylon_2", "T3_Pylon_3" },
				Text = "Tune the pylons: low note, middle note, high note",
			},
		},
		Dialogue = {
			Offer = {
				"The crystals sing in three notes. My pylons near the ridge are out of tune.",
				"First the spire and the canyon floor, then the snipers. They aim a beam: step sideways.",
				"Then tune the pylons, low, middle, high. The tallest one is the high note.",
			},
			Progress = "Low, middle, high. If you hit the wrong note, start over.",
			Complete = { "Hear that? Harmony. And something angry under it, far west." },
		},
		Rewards = { Xp = 4500, Coins = 5000, Clue = "CL_T3_Resonance" },
	},
	QT3_SpireClimb = {
		Giver = "CrystalResearcher",
		Chapter = "CH5",
		Name = "Spire Ascent",
		Summary = "Climb the crystal spire course to its crown.",
		Requires = { Level = 22, Quests = { "QT3_ResonanceSurvey" } },
		Objectives = { { Type = "Parkour", Target = "PK_T3_CrystalSpire", Text = "Climb the crystal spire" } },
		Dialogue = {
			Offer = { "From the spire's crown you can see the whole canyon. The jumps are... musical." },
			Progress = "Shards spiral up the spire. Each one you touch remembers you.",
			Complete = { "You saw the Revenant's lair from up there? Then you know where to go." },
		},
		Rewards = { Xp = 3500, Coins = 4000, Eggs = { "EGG_MYSTERY_DEEP" } },
	},
	QT3_PrismRevenant = {
		Giver = "CrystalResearcher",
		Chapter = "CH5",
		Name = "Shatter the Revenant",
		Summary = "Defeat the Prism Revenant where the western canyons end.",
		Requires = { Level = 25, Quests = { "QT3_ResonanceSurvey" } },
		Objectives = { { Type = "Kill", Target = "Tier3Boss", Count = 1, Text = "Defeat the Prism Revenant" } },
		Dialogue = {
			Offer = {
				"The Revenant hides behind rotating shields. Break the glowing cores and the shield drops.",
				"Its beam is a long line, its burst a ring. Hug it, or run far.",
			},
			Progress = "Cores first. Then everything you have.",
			Complete = { "The canyon is quiet. Above us, a trail climbs to the summit. Moreau is up there." },
		},
		Rewards = { Xp = 7000, Coins = 8000, Clue = "CL_T4_Report", Title = "Prism Breaker" },
	},
	QT4_DerelictLogs = {
		Giver = "ProjectArchivist",
		Chapter = "CH5",
		Name = "Derelict Logs",
		Summary = "Recover two ZERO logs from the summit complex and drive off the prowlers.",
		Requires = { Level = 31 },
		Objectives = {
			{ Type = "Find", Target = "T4_Log_1", Count = 1, Text = "Recover the east log in the complex" },
			{ Type = "Find", Target = "T4_Log_2", Count = 1, Text = "Recover the west log in the complex" },
			{ Type = "Kill", Target = "ZeroProwler", Count = 3, Text = "Defeat 3 ZERO prowlers" },
		},
		Dialogue = {
			Offer = {
				"Two log terminals still run inside the complex on the top terrace.",
				"Prowlers guard them. They were built to. Please be quick.",
			},
			Progress = "East terminal, west terminal, three prowlers. The storm vents sweep the terraces: watch the frost glow.",
			Complete = { "These logs name the final subject. The Designate. Everything here was built for it." },
		},
		Rewards = { Xp = 9000, Coins = 10000, Clue = "CL_T4_Zero" },
	},
	QT4_FrostLedges = {
		Giver = "ProjectArchivist",
		Chapter = "CH5",
		Name = "Frost Ledges",
		Summary = "Climb the frozen ledges by the great crystal.",
		Requires = { Level = 32, Quests = { "QT4_DerelictLogs" } },
		Objectives = { { Type = "Parkour", Target = "PK_T4_FrostLedges", Text = "Climb the frost ledges" } },
		Dialogue = {
			Offer = { "The old survey team left a cache on the frost ledges. They never came back for it." },
			Progress = "Ledges climb beside the great crystal. Fall, and the last ledge you touched still counts.",
			Complete = { "Still sealed. They really never came back. Take what's in it." },
		},
		Rewards = { Xp = 7000, Coins = 8000, Enchantment = { Type = "Plating", Level = 3 } },
	},
	QT4_ZeroDesignate = {
		Giver = "ProjectArchivist",
		Chapter = "CH5",
		Name = "Project ZERO",
		Summary = "Defeat the ZERO Designate at the top of the summit.",
		Requires = { Level = 35, Quests = { "QT4_DerelictLogs" } },
		Objectives = { { Type = "Kill", Target = "Tier4Boss", Count = 1, Text = "Defeat the ZERO Designate" } },
		Dialogue = {
			Offer = {
				"The Designate fights in phases. Its sweeps always leave gaps: stand in a gap.",
				"When it shields itself, destroy the phase targets around the arena.",
			},
			Progress = "Gaps in the sweep. Targets break the shield. Bring friends if you have them.",
			Complete = { "Project ZERO is closed. For the record, hunter: thank you." },
		},
		Rewards = { Xp = 14000, Coins = 15000, Title = "Project ZERO Breaker" },
	},
} :: { [string]: any }

-- The order quests are shown in an NPC's dialogue (first available wins).
QuestConfig.NpcQuestOrder = {
	LostResearcher = { "Q1_ScatteredNotes" },
	FormerTechnician = { "Q2_DeadTerminals" },
	TunnelCartographer = { "Q3_TornMap" },
	RogueScientist = { "Q4_Specimen7", "QB_ScienceSamples" },
	ExiledCaretaker = { "Q5_LostClutch", "QB_ShelterTheYoung", "QR_FeedingRound" },
	SilentEngineer = { "Q6_RestorePower" },
	ForgottenGuardian = { "Q7_KeyOfTheDeep" },
	LastResearcher = { "Q8_ExiledTruth" },
	FieldToxicologist = { "QT2_ContainmentReadings", "QT2_SmokestackSignal", "QT2_FurnaceMaw" },
	CrystalResearcher = { "QT3_ResonanceSurvey", "QT3_SpireClimb", "QT3_PrismRevenant" },
	ProjectArchivist = { "QT4_DerelictLogs", "QT4_FrostLedges", "QT4_ZeroDesignate" },
} :: { [string]: { string } }

-- Quest objects: what the prompt says. ("Find" objects only react while a quest needs them.)
QuestConfig.Objects = {
	Notes_Page = { Action = "Pick up", Label = "Torn Notes" },
	Fuse_Box = { Action = "Take", Label = "Spare Fuse Box" },
	Terminal_1 = { Action = "Power", Label = "Left Terminal" },
	Terminal_2 = { Action = "Power", Label = "Right Terminal" },
	Terminal_3 = { Action = "Power", Label = "Back Terminal" },
	Map_Fragment = { Action = "Take", Label = "Map Fragment" },
	Bio_Sample = { Action = "Retrieve", Label = "Sample Canister" },
	Exiled_Egg_A = { Action = "Lift gently", Label = "Exiled Egg" },
	Exiled_Egg_B = { Action = "Lift gently", Label = "Exiled Egg" },
	Exiled_Egg_C = { Action = "Lift gently", Label = "Exiled Egg" },
	Relay_1 = { Action = "Throw", Label = "Relay" },
	Relay_2 = { Action = "Throw", Label = "Relay" },
	Relay_3 = { Action = "Throw", Label = "Relay" },
	Containment_Key = { Action = "Take", Label = "Containment Key" },
	Archive_Drive = { Action = "Download", Label = "Archive Terminal" },
	Spore_Cluster = { Action = "Use", Label = "Bright Nest" },
	Nest_Blanket = { Action = "Take", Label = "Old Blanket" },
	Sanctum_Cradle = { Action = "Open", Label = "Exiled Cradle" },
	T2_Sample_Valve = { Action = "Close", Label = "Leaking Sample Valve" },
	T2_Beacon_Log = { Action = "Download", Label = "Beacon Log" },
	T3_Pylon_1 = { Action = "Tune", Label = "Low Pylon" },
	T3_Pylon_2 = { Action = "Tune", Label = "Middle Pylon" },
	T3_Pylon_3 = { Action = "Tune", Label = "High Pylon" },
	T4_Log_1 = { Action = "Download", Label = "East Log Terminal" },
	T4_Log_2 = { Action = "Download", Label = "West Log Terminal" },
} :: { [string]: { Action: string, Label: string } }

--[[
	One-time hidden rewards (claimed exactly once per player, saved under Quests.Claimed[ClaimKey]).
	Source = what triggers it: a finished course or a used object.
	Secret courses have NO journal entry, map marker or quest (SECRET_CONTENT.md).
]]
QuestConfig.HiddenRewards = {
	{
		ClaimKey = "Hidden_EchoPocket",
		Course = "Secret_EchoPocket",
		Rewards = { Eggs = { "EGG_SECRET_ECHO" }, Xp = 200 },
		Message = "Something glows in a crack above the drip... an Echo Egg!",
	},
	{
		ClaimKey = "Hidden_Waterfall",
		Course = "Secret_Waterfall",
		Rewards = { Eggs = { "EGG_SECRET_FALLS" }, Xp = 200 },
		Message = "Behind the falls, a dry nest. A Falls Egg!",
	},
	{
		ClaimKey = "Hidden_SanctumCradle",
		Object = "Sanctum_Cradle",
		RequiresFlag = "WardenDefeated",
		Rewards = { Eggs = { "EGG_EXILED_SANCTUM" }, Coins = 1500 },
		Message = "The cradle opens. An Exiled Egg rests inside.",
	},
} :: { any }

return QuestConfig
