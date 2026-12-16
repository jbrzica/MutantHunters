-- v0.3 cave storyline: quest state machine, exactly-once claims, chapters, parkour, eggs.
local QuestLogic = require("../src/shared/Logic/QuestLogic")
local ParkourLogic = require("../src/shared/Logic/ParkourLogic")
local EggLogic = require("../src/shared/Logic/EggLogic")
local WorldLogic = require("../src/shared/Logic/WorldLogic")
local QuestConfig = require("../src/shared/Config/QuestConfig")
local CaveConfig = require("../src/shared/Config/CaveConfig")
local EggConfig = require("../src/shared/Config/EggConfig")
local CombatConfig = require("../src/shared/Config/CombatConfig")
local EnchantmentConfig = require("../src/shared/Config/EnchantmentConfig")
local RarityConfig = require("../src/shared/Config/RarityConfig")
local BiomeConfig = require("../src/shared/Config/BiomeConfig")

local function newData()
	local data = { Level = 1, Mutants = {} }
	QuestLogic.repair(data, QuestConfig)
	EggLogic.repair(data, EggConfig)
	return data
end

-- Completes every objective of an accepted quest by sending the right events.
local function finishObjectives(data, questId)
	for _, objective in QuestConfig.Quests[questId].Objectives do
		if objective.Type == "Discover" then
			for _, target in objective.Targets do
				QuestLogic.applyEvent(QuestConfig, data, { Type = "Discover", Target = target })
			end
		elseif objective.Type == "Activate" then
			for _, target in objective.Sequence do
				QuestLogic.applyEvent(QuestConfig, data, { Type = "Activate", Target = target })
			end
		else
			for _ = 1, objective.Count or 1 do
				QuestLogic.applyEvent(QuestConfig, data, { Type = objective.Type, Target = objective.Target })
			end
		end
	end
end

local function doQuest(t, data, questId, now)
	local ok, reason = QuestLogic.accept(QuestConfig, data, questId, now or 0)
	if not ok then
		error(questId .. " not accepted: " .. reason)
	end
	finishObjectives(data, questId)
	local claimed, rewards = QuestLogic.claim(QuestConfig, data, questId, now or 0)
	t.expect(claimed).toBe(true)
	return rewards
end

local MAIN_CHAIN = {
	"Q1_ScatteredNotes",
	"Q2_DeadTerminals",
	"Q3_TornMap",
	"Q4_Specimen7",
	"Q5_LostClutch",
	"Q6_RestorePower",
	"Q7_KeyOfTheDeep",
	"Q8_ExiledTruth",
}

return function(t)
	t.describe("Quest config", function()
		t.it(
			"every quest references real NPCs, chapters, clues, objects, enemies, courses, eggs, enchantments",
			function()
				local objects, courses, landmarks = {}, {}, {}
				for _, o in CaveConfig.ObjectPlacements do
					objects[o.ObjectId] = true
				end
				for _, o in require("../src/shared/Config/WorldConfig").SurfaceObjects do
					objects[o.ObjectId] = true
				end
				for _, list in { CaveConfig.Courses, CaveConfig.SurfaceCourses } do
					for _, c in list do
						courses[c.CourseId] = true
					end
				end
				for _, list in { CaveConfig.LandmarkPlacements, CaveConfig.SurfaceLandmarks } do
					for _, l in list do
						landmarks[l.LandmarkId] = true
					end
				end
				for questId, q in QuestConfig.Quests do
					t.expect(QuestConfig.Npcs[q.Giver] ~= nil).toBeTruthy()
					t.expect(QuestConfig.Chapters[q.Chapter] ~= nil).toBeTruthy()
					t.expect(table.find(QuestConfig.NpcQuestOrder[q.Giver], questId) ~= nil).toBeTruthy()
					for _, o in q.Objectives do
						if o.Type == "Find" then
							t.expect(objects[o.Target]).toBe(true)
						elseif o.Type == "Activate" then
							for _, id in o.Sequence do
								t.expect(objects[id]).toBe(true)
							end
						elseif o.Type == "Kill" then
							t.expect(CombatConfig.Enemies[o.Target] ~= nil or CombatConfig.Bosses[o.Target] ~= nil)
								.toBeTruthy()
						elseif o.Type == "Parkour" then
							t.expect(courses[o.Target]).toBe(true)
						elseif o.Type == "Discover" then
							for _, id in o.Targets do
								t.expect(landmarks[id]).toBe(true)
							end
						end
						t.expect(type(o.Text)).toBe("string")
					end
					local r = q.Rewards
					if r.Clue then
						t.expect(QuestConfig.Clues[r.Clue] ~= nil).toBeTruthy()
					end
					if r.Chapter then
						t.expect(QuestConfig.Chapters[r.Chapter] ~= nil).toBeTruthy()
					end
					for _, egg in r.Eggs or {} do
						t.expect(EggConfig.Eggs[egg] ~= nil).toBeTruthy()
					end
					if r.Enchantment then
						t.expect(EnchantmentConfig.Types[r.Enchantment.Type] ~= nil).toBeTruthy()
					end
					if q.Repeatable then
						t.expect((q.CooldownSeconds or 0) >= 3600).toBeTruthy() -- anti-farming
					end
				end
				for _, placement in CaveConfig.NpcPlacements do
					t.expect(QuestConfig.Npcs[placement.NpcId] ~= nil).toBeTruthy()
				end
				for _, hidden in QuestConfig.HiddenRewards do
					if hidden.Course then
						t.expect(courses[hidden.Course]).toBe(true)
					end
					for _, egg in hidden.Rewards.Eggs or {} do
						t.expect(EggConfig.Eggs[egg] ~= nil).toBeTruthy()
					end
				end
			end
		)
		t.it("NPC placements are inside the cave, spread out (no two NPCs within 30 studs)", function()
			local points = {}
			for _, placement in CaveConfig.NpcPlacements do
				local p = WorldLogic.placementPoint(CaveConfig, placement)
				t.expect(p ~= nil and p[2] < -18).toBeTruthy()
				for _, other in points do
					local dx, dz = p[1] - other[1], p[3] - other[3]
					t.expect(math.sqrt(dx * dx + dz * dz) + math.abs(p[2] - other[2]) > 30).toBeTruthy()
				end
				table.insert(points, p)
			end
		end)
		t.it("dialogue lines are short enough for mobile (<= 140 characters)", function()
			for _, q in QuestConfig.Quests do
				for _, key in { "Offer", "Complete" } do
					for _, line in q.Dialogue[key] do
						t.expect(#line <= 140).toBeTruthy()
					end
				end
				t.expect(#q.Dialogue.Progress <= 140).toBeTruthy()
			end
		end)
		t.it("the cave storyline is never required for tier progression", function()
			for _, tier in BiomeConfig.Tiers do
				if tier.RequiredBossKey then
					t.expect(CombatConfig.Bosses.ExiledWarden.BossKey ~= tier.RequiredBossKey).toBeTruthy()
					t.expect(CombatConfig.Bosses.ContainmentSentinel.BossKey ~= tier.RequiredBossKey).toBeTruthy()
				end
			end
		end)
	end)

	t.describe("Quest state machine", function()
		t.it("first quest is available, later ones are locked until their prerequisite is claimed", function()
			local d = newData()
			t.expect(QuestLogic.status(QuestConfig, d, "Q1_ScatteredNotes", 0)).toBe("Available")
			t.expect(QuestLogic.status(QuestConfig, d, "Q2_DeadTerminals", 0)).toBe("Locked")
			t.expect((QuestLogic.accept(QuestConfig, d, "Q2_DeadTerminals", 0))).toBe(false)
			doQuest(t, d, "Q1_ScatteredNotes")
			t.expect(QuestLogic.status(QuestConfig, d, "Q2_DeadTerminals", 0)).toBe("Available")
		end)
		t.it("ordered objectives: the notes can't be taken before the climb is done", function()
			local d = newData()
			QuestLogic.accept(QuestConfig, d, "Q1_ScatteredNotes", 0)
			QuestLogic.applyEvent(QuestConfig, d, { Type = "Find", Target = "Notes_Page" })
			t.expect(d.Quests.Active.Q1_ScatteredNotes.Progress[2]).toBe(0)
			QuestLogic.applyEvent(QuestConfig, d, { Type = "Parkour", Target = "PK_NotesClimb" })
			QuestLogic.applyEvent(QuestConfig, d, { Type = "Find", Target = "Notes_Page" })
			t.expect(QuestLogic.status(QuestConfig, d, "Q1_ScatteredNotes", 0)).toBe("ReadyToClaim")
		end)
		t.it("activation sequences must be done in order; a wrong step resets", function()
			local d = newData()
			doQuest(t, d, "Q1_ScatteredNotes")
			QuestLogic.accept(QuestConfig, d, "Q2_DeadTerminals", 0)
			QuestLogic.applyEvent(QuestConfig, d, { Type = "Find", Target = "Fuse_Box" })
			QuestLogic.applyEvent(QuestConfig, d, { Type = "Activate", Target = "Terminal_1" })
			local r = QuestLogic.applyEvent(QuestConfig, d, { Type = "Activate", Target = "Terminal_3" })
			t.expect(r[1].Result).toBe("Reset")
			t.expect(d.Quests.Active.Q2_DeadTerminals.Progress[2]).toBe(0)
			for _, id in { "Terminal_1", "Terminal_2", "Terminal_3" } do
				QuestLogic.applyEvent(QuestConfig, d, { Type = "Activate", Target = id })
			end
			t.expect(QuestLogic.status(QuestConfig, d, "Q2_DeadTerminals", 0)).toBe("ReadyToClaim")
		end)
		t.it("discover objectives count each landmark once, in any order", function()
			local d = newData()
			doQuest(t, d, "Q1_ScatteredNotes")
			doQuest(t, d, "Q2_DeadTerminals")
			QuestLogic.accept(QuestConfig, d, "Q3_TornMap", 0)
			for _ = 1, 3 do
				QuestLogic.applyEvent(QuestConfig, d, { Type = "Discover", Target = "LM_Waterfall" })
			end
			t.expect(d.Quests.Active.Q3_TornMap.Progress[1]).toBe(1)
		end)
		t.it("claims happen EXACTLY once: a second claim (spam, replay, reconnect) gives nothing", function()
			local d = newData()
			QuestLogic.accept(QuestConfig, d, "Q1_ScatteredNotes", 0)
			finishObjectives(d, "Q1_ScatteredNotes")
			local ok1, rewards = QuestLogic.claim(QuestConfig, d, "Q1_ScatteredNotes", 0)
			local ok2, reason = QuestLogic.claim(QuestConfig, d, "Q1_ScatteredNotes", 0)
			t.expect(ok1).toBe(true)
			t.expect(rewards.Eggs[1]).toBe("EGG_MYSTERY_STARTER")
			t.expect(ok2).toBe(false)
			t.expect(reason).toBe("AlreadyClaimed")
			t.expect((QuestLogic.accept(QuestConfig, d, "Q1_ScatteredNotes", 0))).toBe(false)
			t.expect(d.Quests.Completions.Q1_ScatteredNotes).toBe(1)
		end)
		t.it("an unfinished quest can't be claimed and progress survives a save/load round trip", function()
			local d = newData()
			QuestLogic.accept(QuestConfig, d, "Q1_ScatteredNotes", 0)
			QuestLogic.applyEvent(QuestConfig, d, { Type = "Parkour", Target = "PK_NotesClimb" })
			t.expect((QuestLogic.claim(QuestConfig, d, "Q1_ScatteredNotes", 0))).toBe(false)
			-- simulate death/disconnect: data is saved and loaded again
			local copy = { Level = 1, Mutants = {}, Quests = d.Quests, Story = d.Story }
			QuestLogic.repair(copy, QuestConfig)
			t.expect(copy.Quests.Active.Q1_ScatteredNotes.Progress[1]).toBe(1)
		end)
		t.it("events for quests that are not active do nothing (no progress stored in advance)", function()
			local d = newData()
			QuestLogic.applyEvent(QuestConfig, d, { Type = "Parkour", Target = "PK_NotesClimb" })
			t.expect(next(d.Quests.Active)).toBeNil()
			t.expect(QuestLogic.needsEvent(QuestConfig, d, { Type = "Find", Target = "Notes_Page" })).toBe(false)
		end)
		t.it("the whole main chain unlocks chapters, clues, shortcuts and the title in order", function()
			local d = newData()
			for i, questId in MAIN_CHAIN do
				doQuest(t, d, questId, i)
			end
			for _, chapter in { "CH1", "CH2", "CH3", "CH4" } do
				t.expect(d.Story.Chapters[chapter]).toBe(true)
			end
			t.expect(d.Story.Shortcuts.SC_ServiceLift).toBe(true)
			t.expect(d.Story.Titles["Keeper of the Exiled"]).toBe(true)
			t.expect(d.Story.Clues.CL_FutureChapter).toBe(true)
			t.expect(QuestLogic.hasStoryFlag(d, "CH4")).toBe(true)
		end)
		t.it("Sanctum gate: a player who skipped the story is not eligible", function()
			local d = newData()
			t.expect(QuestLogic.hasStoryFlag(d, "CH4")).toBe(false)
			t.expect(QuestLogic.hasStoryFlag(d, "WardenDefeated")).toBe(false)
		end)
		t.it("branch quests are exclusive: taking one locks the other", function()
			local d = newData()
			for i = 1, 5 do
				doQuest(t, d, MAIN_CHAIN[i], i)
			end
			t.expect(QuestLogic.status(QuestConfig, d, "QB_ScienceSamples", 0)).toBe("Available")
			QuestLogic.accept(QuestConfig, d, "QB_ShelterTheYoung", 0)
			t.expect(QuestLogic.status(QuestConfig, d, "QB_ScienceSamples", 0)).toBe("Locked")
			QuestLogic.abandon(d, "QB_ShelterTheYoung")
			t.expect(QuestLogic.status(QuestConfig, d, "QB_ScienceSamples", 0)).toBe("Available")
		end)
		t.it("repeatable quests respect their cooldown", function()
			local d = newData()
			for i = 1, 5 do
				doQuest(t, d, MAIN_CHAIN[i], i)
			end
			doQuest(t, d, "QR_FeedingRound", 100)
			local cooldown = QuestConfig.Quests.QR_FeedingRound.CooldownSeconds
			t.expect(QuestLogic.status(QuestConfig, d, "QR_FeedingRound", 100 + cooldown - 1)).toBe("Cooldown")
			t.expect(QuestLogic.status(QuestConfig, d, "QR_FeedingRound", 100 + cooldown)).toBe("Available")
			doQuest(t, d, "QR_FeedingRound", 100 + cooldown)
			t.expect(d.Quests.Completions.QR_FeedingRound).toBe(2)
		end)
		t.it("hidden rewards are claimed once; the cradle needs the Warden defeated", function()
			local d = newData()
			local echo = QuestConfig.HiddenRewards[1]
			t.expect((QuestLogic.claimHidden(d, echo))).toBe(true)
			t.expect((QuestLogic.claimHidden(d, echo))).toBe(false)
			local cradle = QuestConfig.HiddenRewards[3]
			t.expect((QuestLogic.claimHidden(d, cradle))).toBe(false)
			d.Story.Flags.WardenDefeated = true
			t.expect((QuestLogic.claimHidden(d, cradle))).toBe(true)
		end)
		t.it("NPC offer: shows the current quest, then the next one", function()
			local d = newData()
			t.expect((QuestLogic.npcOffer(QuestConfig, d, "LostResearcher", 0))).toBe("Q1_ScatteredNotes")
			doQuest(t, d, "Q1_ScatteredNotes")
			t.expect((QuestLogic.npcOffer(QuestConfig, d, "LostResearcher", 0))).toBeNil()
		end)
	end)

	t.describe("Parkour validation", function()
		local function run(points, times)
			local state, result = nil, nil
			for i, p in points do
				state, result = ParkourLogic.touch(state, "C", 3, p.Index, times[i], p.Pos) -- a 3-checkpoint course
			end
			return state, result
		end
		t.it("checkpoints in order with realistic timing finish the course", function()
			local _, result = run({
				{ Index = 1, Pos = { 0, 0, 0 } },
				{ Index = 2, Pos = { 10, 4, 0 } },
				{ Index = 3, Pos = { 20, 8, 0 } },
			}, { 0, 1, 2 })
			t.expect(result).toBe("Finished")
		end)
		t.it("skipping a checkpoint gives no progress", function()
			local state, result = run({ { Index = 1, Pos = { 0, 0, 0 } }, { Index = 3, Pos = { 20, 8, 0 } } }, { 0, 2 })
			t.expect(result).toBe("Skipped")
			t.expect(state.Next).toBe(2)
		end)
		t.it("teleporting between checkpoints cancels the run", function()
			local state, result = run(
				{ { Index = 1, Pos = { 0, 0, 0 } }, { Index = 2, Pos = { 300, 0, 0 } } },
				{ 0, 1 }
			)
			t.expect(result).toBe("TooFast")
			t.expect(state).toBeNil()
		end)
		t.it("finishing without starting (or starting mid-course) does nothing", function()
			local state, result = ParkourLogic.touch(nil, "C", 3, 3, 0, { 0, 0, 0 })
			t.expect(result).toBe("Ignored")
			t.expect(state).toBeNil()
		end)
		t.it("falling back to an earlier checkpoint keeps the progress", function()
			local state = run({ { Index = 1, Pos = { 0, 0, 0 } }, { Index = 2, Pos = { 10, 4, 0 } } }, { 0, 1 })
			local after, result = ParkourLogic.touch(state, "C", 3, 1, 5, { 0, 0, 0 })
			t.expect(result).toBe("Resumed")
			t.expect(after.Next).toBe(3)
		end)
		t.it("old runs expire", function()
			local state = run({ { Index = 1, Pos = { 0, 0, 0 } } }, { 0 })
			local _, result = ParkourLogic.touch(state, "C", 3, 2, 10000, { 10, 4, 0 })
			t.expect(result).toBe("Ignored")
		end)
	end)

	t.describe("Eggs", function()
		local configs = { Egg = EggConfig, Rarity = RarityConfig, Biome = BiomeConfig }
		t.it("Exiled is a family, never an eighth rarity", function()
			t.expect(#RarityConfig.Order).toBe(7)
			t.expect(RarityConfig.Rarities.Exiled).toBeNil()
			for _, egg in EggConfig.Eggs do
				t.expect(egg.Family == "Exiled" or egg.Family == "Mystery").toBeTruthy()
			end
		end)
		t.it("an egg hatches exactly once into one mutant with a family", function()
			local d = newData()
			t.expect((EggLogic.grant(d, EggConfig, "EGG_EXILED_SANCTUM", "egg1", 0, "Test"))).toBe(true)
			t.expect((EggLogic.grant(d, EggConfig, "EGG_EXILED_SANCTUM", "egg1", 0, "Test"))).toBe(false)
			local rng = t.rng(4)
			local mutant = EggLogic.open(d, "egg1", configs, rng, function()
				return "Golden"
			end, "m1", 5)
			t.expect(mutant ~= nil).toBeTruthy()
			t.expect(mutant.Family).toBe("Exiled")
			t.expect(RarityConfig.Rarities[mutant.Rarity] ~= nil).toBeTruthy()
			t.expect(mutant.Mutation).toBe("Golden")
			t.expect(d.Mutants.m1).toBe(mutant)
			t.expect(d.Collection.Eggs.egg1).toBeNil()
			local again = EggLogic.open(d, "egg1", configs, rng, function()
				return "Normal"
			end, "m2", 6)
			t.expect(again).toBeNil()
			t.expect(d.Mutants.m2).toBeNil()
			t.expect(d.Collection.Index[mutant.Species]).toBe(1)
		end)
		t.it("unknown egg types and a full egg storage are refused", function()
			local d = newData()
			t.expect((EggLogic.grant(d, EggConfig, "EGG_NOPE", "x", 0, "Test"))).toBe(false)
			for i = 1, EggConfig.MaxStoredEggs do
				EggLogic.grant(d, EggConfig, "EGG_MYSTERY_STARTER", "e" .. i, 0, "Test")
			end
			t.expect(select(2, EggLogic.grant(d, EggConfig, "EGG_MYSTERY_STARTER", "extra", 0, "Test"))).toBe("Full")
		end)
		t.it("every egg species exists and secret eggs give their unique creature", function()
			for _, egg in EggConfig.Eggs do
				t.expect(#EggConfig.Species[egg.Pool] > 0).toBeTruthy()
			end
			t.expect(EggConfig.Species.EchoWisp[1].Name).toBe("Echo Wisp")
			t.expect(EggLogic.findSpecies(EggConfig, "Exiled Gravemaw") ~= nil).toBeTruthy()
		end)
	end)
end
