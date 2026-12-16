--!strict
--[[
	QuestLogic (pure logic)
	=======================
	The quest state machine. QuestService (server) calls these functions; they only change the plain
	saved-data tables, so every rule here is unit-tested with the `luau` CLI.

	Saved data (DataSchema v3):
	  data.Quests = {
	    Active      = { [questId] = { AcceptedAt, Progress = { n1, n2, ... }, Marks = { ["i:target"] = true } } },
	    Claimed     = { [questId or hiddenClaimKey] = true },   -- one-time claims (EXACTLY once)
	    LastClaimAt = { [questId] = time },                     -- repeatable quests (cooldown)
	    Completions = { [questId] = count },
	  }
	  data.Story = { Npcs, Clues, Chapters, Flags, Shortcuts, Titles, Discoveries }  (all { [id] = true })

	Quest states: "Locked" | "Available" | "Active" | "ReadyToClaim" | "Claimed" | "Cooldown"
	No Roblox APIs and no require(): the quest config is passed in.
]]

local QuestLogic = {}

local STORY_KEYS = { "Npcs", "Clues", "Chapters", "Flags", "Shortcuts", "Titles", "Discoveries" }

function QuestLogic.defaultQuests(): any
	return { Active = {}, Claimed = {}, LastClaimAt = {}, Completions = {} }
end

function QuestLogic.defaultStory(): any
	local story = {}
	for _, key in STORY_KEYS do
		story[key] = {}
	end
	return story
end

--[[
	Makes loaded data safe to use (runs on every load):
	  - missing containers are created
	  - active quests whose id no longer exists in the config are dropped (can't be claimed)
	  - progress arrays are fixed to the objective count and clamped
	  - chapters that start unlocked are unlocked
	Returns the number of fixes.
]]
function QuestLogic.repair(data: any, questConfig: any): number
	local fixes = 0
	if type(data.Quests) ~= "table" then
		data.Quests = QuestLogic.defaultQuests()
		fixes += 1
	end
	for _, key in { "Active", "Claimed", "LastClaimAt", "Completions" } do
		if type(data.Quests[key]) ~= "table" then
			data.Quests[key] = {}
			fixes += 1
		end
	end
	if type(data.Story) ~= "table" then
		data.Story = QuestLogic.defaultStory()
		fixes += 1
	end
	for _, key in STORY_KEYS do
		if type(data.Story[key]) ~= "table" then
			data.Story[key] = {}
			fixes += 1
		end
	end
	local cleaned = {}
	for questId, active in data.Quests.Active do
		local def = questConfig.Quests[questId]
		local keep = def ~= nil and type(active) == "table" and (def.Repeatable or not data.Quests.Claimed[questId])
		if keep then
			local progress = {}
			for i, objective in def.Objectives do
				local value = if type(active.Progress) == "table" then tonumber(active.Progress[i]) else nil
				progress[i] = math.clamp(math.floor(value or 0), 0, QuestLogic.objectiveGoal(objective))
			end
			cleaned[questId] = {
				AcceptedAt = tonumber(active.AcceptedAt) or 0,
				Progress = progress,
				Marks = if type(active.Marks) == "table" then active.Marks else {},
			}
		else
			fixes += 1
		end
	end
	data.Quests.Active = cleaned
	for chapterId, chapter in questConfig.Chapters do
		if chapter.StartsUnlocked and not data.Story.Chapters[chapterId] then
			data.Story.Chapters[chapterId] = true
		end
	end
	return fixes
end

-- How much progress an objective needs.
function QuestLogic.objectiveGoal(objective: any): number
	if objective.Type == "Discover" then
		return #objective.Targets
	elseif objective.Type == "Activate" then
		return #objective.Sequence
	elseif objective.Type == "Find" or objective.Type == "Kill" then
		return objective.Count or 1
	end
	return 1
end

function QuestLogic.isComplete(def: any, active: any): boolean
	for i, objective in def.Objectives do
		if (active.Progress[i] or 0) < QuestLogic.objectiveGoal(objective) then
			return false
		end
	end
	return true
end

-- Are the quest's prerequisites met? Returns (ok, reason).
function QuestLogic.prerequisitesMet(def: any, data: any): (boolean, string)
	local requires = def.Requires
	if def.Chapter and not data.Story.Chapters[def.Chapter] then
		return false, "ChapterLocked"
	end
	if requires then
		for _, questId in requires.Quests or {} do
			if not data.Quests.Claimed[questId] and (data.Quests.Completions[questId] or 0) < 1 then
				return false, "PreviousQuest"
			end
		end
		for _, chapterId in requires.Chapters or {} do
			if not data.Story.Chapters[chapterId] then
				return false, "ChapterLocked"
			end
		end
		if requires.Level and (data.Level or 1) < requires.Level then
			return false, "Level"
		end
	end
	return true, "Ok"
end

-- Is another quest of the same exclusive (branch) group active or claimed?
local function branchTaken(questConfig: any, data: any, def: any, questId: string): boolean
	if not def.ExclusiveGroup then
		return false
	end
	for otherId, other in questConfig.Quests do
		if otherId ~= questId and other.ExclusiveGroup == def.ExclusiveGroup then
			if data.Quests.Active[otherId] or data.Quests.Claimed[otherId] then
				return true
			end
		end
	end
	return false
end

function QuestLogic.status(questConfig: any, data: any, questId: string, now: number): string
	local def = questConfig.Quests[questId]
	if not def then
		return "Locked"
	end
	local active = data.Quests.Active[questId]
	if active then
		return if QuestLogic.isComplete(def, active) then "ReadyToClaim" else "Active"
	end
	if not def.Repeatable and data.Quests.Claimed[questId] then
		return "Claimed"
	end
	if def.Repeatable then
		local last = data.Quests.LastClaimAt[questId]
		if last and now - last < (def.CooldownSeconds or 0) then
			return "Cooldown"
		end
	end
	if not QuestLogic.prerequisitesMet(def, data) or branchTaken(questConfig, data, def, questId) then
		return "Locked"
	end
	return "Available"
end

function QuestLogic.accept(questConfig: any, data: any, questId: string, now: number): (boolean, string)
	local status = QuestLogic.status(questConfig, data, questId, now)
	if status ~= "Available" then
		return false, status
	end
	local def = questConfig.Quests[questId]
	local progress = {}
	for i = 1, #def.Objectives do
		progress[i] = 0
	end
	data.Quests.Active[questId] = { AcceptedAt = now, Progress = progress, Marks = {} }
	if def.Giver then
		data.Story.Npcs[def.Giver] = true
	end
	return true, "Ok"
end

-- Abandoning keeps nothing (progress is lost) but never removes claims or story unlocks.
function QuestLogic.abandon(data: any, questId: string): boolean
	if data.Quests.Active[questId] then
		data.Quests.Active[questId] = nil
		return true
	end
	return false
end

--[[
	Applies a gameplay event to every ACTIVE quest. event = { Type = "Kill"|"Find"|..., Target = id }.
	Returns a list of { QuestId, Objective, Result } where Result is "Progress", "Done" or "Reset"
	(wrong step of an activation sequence). Ordered quests only count the first unfinished objective.
]]
function QuestLogic.applyEvent(questConfig: any, data: any, event: { Type: string, Target: string }): { any }
	local results = {}
	for questId, active in data.Quests.Active do
		local def = questConfig.Quests[questId]
		if not def then
			continue
		end
		for i, objective in def.Objectives do
			local goal = QuestLogic.objectiveGoal(objective)
			local current = active.Progress[i] or 0
			if current >= goal then
				continue -- finished objectives never change again
			end
			local changed = false
			local result = "Progress"
			if objective.Type == event.Type then
				if objective.Type == "Discover" then
					local key = i .. ":" .. event.Target
					if table.find(objective.Targets, event.Target) and not active.Marks[key] then
						active.Marks[key] = true
						active.Progress[i] = current + 1
						changed = true
					end
				elseif objective.Type == "Activate" then
					local expected = objective.Sequence[current + 1]
					if event.Target == expected then
						active.Progress[i] = current + 1
						changed = true
					elseif table.find(objective.Sequence, event.Target) then
						-- wrong order: start again (the first step counts as a fresh start)
						active.Progress[i] = if event.Target == objective.Sequence[1] then 1 else 0
						changed = true
						result = "Reset"
					end
				elseif objective.Target == event.Target then
					active.Progress[i] = math.min(goal, current + 1)
					changed = true
				end
			end
			if changed then
				if result ~= "Reset" and active.Progress[i] >= goal then
					result = "Done"
				end
				table.insert(results, { QuestId = questId, Objective = i, Result = result })
			end
			if def.Ordered then
				break -- ordered quest: only the first unfinished objective may advance
			end
		end
	end
	return results
end

-- Does any active quest currently need this event? (Used to ignore objects nobody needs.)
function QuestLogic.needsEvent(questConfig: any, data: any, event: { Type: string, Target: string }): boolean
	for questId, active in data.Quests.Active do
		local def = questConfig.Quests[questId]
		if def then
			for i, objective in def.Objectives do
				local done = (active.Progress[i] or 0) >= QuestLogic.objectiveGoal(objective)
				if not done and objective.Type == event.Type then
					if objective.Target == event.Target then
						return true
					elseif objective.Targets and table.find(objective.Targets, event.Target) then
						return true
					elseif objective.Sequence and table.find(objective.Sequence, event.Target) then
						return true
					end
				end
				if def.Ordered and not done then
					break
				end
			end
		end
	end
	return false
end

--[[
	Claims a finished quest EXACTLY ONCE. In one step (no yields possible: pure code) it:
	  - removes the active entry
	  - records the claim (one-time) or the claim time (repeatable)
	  - unlocks clue, chapter, flags, shortcuts, title in data.Story
	Returns (true, rewards) or (false, reason). The server then grants coins/XP/eggs/enchantments from
	`rewards` in the same frame and marks the profile dirty, so the claim and the reward are saved together.
]]
function QuestLogic.claim(questConfig: any, data: any, questId: string, now: number): (boolean, any)
	local def = questConfig.Quests[questId]
	if not def then
		return false, "UnknownQuest"
	end
	local active = data.Quests.Active[questId]
	if not active then
		return false, if data.Quests.Claimed[questId] then "AlreadyClaimed" else "NotActive"
	end
	if not QuestLogic.isComplete(def, active) then
		return false, "NotComplete"
	end
	if not def.Repeatable and data.Quests.Claimed[questId] then
		data.Quests.Active[questId] = nil
		return false, "AlreadyClaimed"
	end
	data.Quests.Active[questId] = nil
	if def.Repeatable then
		data.Quests.LastClaimAt[questId] = now
	else
		data.Quests.Claimed[questId] = true
	end
	data.Quests.Completions[questId] = (data.Quests.Completions[questId] or 0) + 1
	QuestLogic.applyStoryRewards(data, def.Rewards or {})
	return true, def.Rewards or {}
end

function QuestLogic.applyStoryRewards(data: any, rewards: any)
	if rewards.Clue then
		data.Story.Clues[rewards.Clue] = true
	end
	if rewards.Chapter then
		data.Story.Chapters[rewards.Chapter] = true
	end
	for _, flag in rewards.Flags or {} do
		data.Story.Flags[flag] = true
	end
	for _, shortcutId in rewards.Shortcuts or {} do
		data.Story.Shortcuts[shortcutId] = true
	end
	if rewards.Title then
		data.Story.Titles[rewards.Title] = true
	end
end

--[[
	One-time hidden reward (secret course, cradle...). Exactly once per player: the claim key is
	recorded before the rewards are returned. Returns (true, rewards) or (false, reason).
]]
function QuestLogic.claimHidden(data: any, hidden: any): (boolean, any)
	if data.Quests.Claimed[hidden.ClaimKey] then
		return false, "AlreadyClaimed"
	end
	if hidden.RequiresFlag and not QuestLogic.hasStoryFlag(data, hidden.RequiresFlag) then
		return false, "Locked"
	end
	data.Quests.Claimed[hidden.ClaimKey] = true
	QuestLogic.applyStoryRewards(data, hidden.Rewards or {})
	return true, hidden.Rewards or {}
end

-- Story gates (cave layers, reward chamber) accept a chapter id or a flag.
function QuestLogic.hasStoryFlag(data: any, flag: string): boolean
	return data.Story.Chapters[flag] == true or data.Story.Flags[flag] == true
end

-- The quest an NPC offers right now (first not-finished quest in its list), with its status.
function QuestLogic.npcOffer(questConfig: any, data: any, npcId: string, now: number): (string?, string?)
	local fallback: string?, fallbackStatus: string? = nil, nil
	for _, questId in questConfig.NpcQuestOrder[npcId] or {} do
		local status = QuestLogic.status(questConfig, data, questId, now)
		if status == "Active" or status == "ReadyToClaim" or status == "Available" then
			return questId, status
		end
		if status == "Cooldown" and not fallback then
			fallback, fallbackStatus = questId, status
		end
	end
	return fallback, fallbackStatus
end

-- Journal lines for an active quest: { { Text, Done, Progress, Goal } }.
function QuestLogic.objectiveLines(def: any, active: any): { any }
	local lines = {}
	for i, objective in def.Objectives do
		local goal = QuestLogic.objectiveGoal(objective)
		local progress = active.Progress[i] or 0
		table.insert(lines, { Text = objective.Text, Done = progress >= goal, Progress = progress, Goal = goal })
	end
	return lines
end

return QuestLogic
