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
