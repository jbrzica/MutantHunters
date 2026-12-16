--!strict
--[[
	QuestService
	============
	The cave storyline "The Exiled Experiments": NPCs, quests, quest objects, quest parkour, hidden
	rewards, shortcuts, story gates and eggs. All rules live in pure modules (QuestLogic,
	ParkourLogic, EggLogic); this service adds the Roblox side and the SECURITY CHECKS:

	  - The client only sends INTENT: QuestAction(action, questId) and OpenEgg(eggId). Talking, quest
	    objects and shortcuts use ProximityPrompts (server events), checkpoints use Touched (server).
	  - Every action re-checks: data loaded, character alive, distance (server position of the NPC /
	    object / pad), quest state, story unlocks.
	  - Claims are EXACTLY ONCE: QuestLogic.claim records the claim and returns the rewards in one step,
	    and the rewards are granted in the same frame (no yields between check and grant).
	  - Parkour completion is decided by ParkourLogic from ordered, speed-checked checkpoint touches.
	  - Shortcuts: never while carrying capsules or combat-tagged, never into a safe zone, and the
	    destination's tier and story gates are checked like walking there.
	  - Story gates: a player in a gated cave area without the chapter/flag is sent back to its
	    ReturnPosition (or pushed just outside).
	  - Eggs are secured on receipt (EggConfig.SecuredOnReceipt) and opened only in safe zones.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local QuestConfig = require(Shared.Config.QuestConfig)
local CaveConfig = require(Shared.Config.CaveConfig)
local EggConfig = require(Shared.Config.EggConfig)
local RarityConfig = require(Shared.Config.RarityConfig)
local SpeciesConfig = require(Shared.Config.SpeciesConfig)
local BiomeConfig = require(Shared.Config.BiomeConfig)
local MutantConfig = require(Shared.Config.MutantConfig)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local QuestLogic = require(Shared.Logic.QuestLogic)
local ParkourLogic = require(Shared.Logic.ParkourLogic)
local EggLogic = require(Shared.Logic.EggLogic)
local MutantLogic = require(Shared.Logic.MutantLogic)
local WorldLogic = require(Shared.Logic.WorldLogic)
local WeightedRandom = require(Shared.Logic.WeightedRandom)
local Validate = require(Shared.Util.Validate)

local PlayerDataService = require(script.Parent.PlayerDataService)
local RemoteService = require(script.Parent.RemoteService)
local MapService = require(script.Parent.MapService)
local ZoneService = require(script.Parent.ZoneService)
local EconomyService = require(script.Parent.EconomyService)
local ProgressionService = require(script.Parent.ProgressionService)
local CombatStateService = require(script.Parent.CombatStateService)
local EquipmentService = require(script.Parent.EquipmentService)
local CapsuleService = require(script.Parent.CapsuleService)
local EnemyService = require(script.Parent.EnemyService)
local ModelFactory = require(script.Parent.Parent.World.ModelFactory)
local Build = require(script.Parent.Parent.World.Build)

local QuestService = {}

local DISCOVER_INTERVAL = 1 -- seconds between landmark checks
local OBJECT_COOLDOWN = 0.75 -- seconds between uses of quest objects / NPCs per player
local SHORTCUT_COOLDOWN = 5

local rng = Random.new()
local runs: { [Player]: ParkourLogic.Run } = {} -- current parkour run per player
local lastUse: { [Player]: number } = {}
local lastShortcut: { [Player]: number } = {}
local npcPositions: { [string]: Vector3 } = {}
local objectPositions: { [string]: Vector3 } = {}

local NPC_COLORS = {
	Color3.fromRGB(90, 140, 200),
	Color3.fromRGB(200, 140, 60),
	Color3.fromRGB(90, 170, 110),
	Color3.fromRGB(170, 80, 150),
	Color3.fromRGB(140, 120, 90),
	Color3.fromRGB(80, 160, 170),
	Color3.fromRGB(150, 150, 160),
	Color3.fromRGB(200, 90, 80),
}

local function aliveRoot(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function near(root: BasePart, position: Vector3, distance: number): boolean
	return (root.Position - position).Magnitude <= distance + QuestConfig.DistanceTolerance
end

-- Simple per-player spam guard for prompts (prompts are not rate limited by RemoteService).
local function onCooldown(map: { [Player]: number }, player: Player, seconds: number): boolean
	local t = os.clock()
	if map[player] and t - map[player] < seconds then
		return true
	end
	map[player] = t
	return false
end

---------------------------------------------------------------------------------------------------
-- Rewards
---------------------------------------------------------------------------------------------------

-- Free egg space needed by a reward (checked BEFORE claiming, so an egg is never lost).
local function eggRoomOk(data: any, rewards: any): boolean
	local needed = if rewards.Eggs then #rewards.Eggs else 0
	return EggLogic.count(data) + needed <= EggConfig.MaxStoredEggs
end

-- Grants the non-story part of a reward table (story unlocks were applied by QuestLogic). No yields.
local function grantRewards(player: Player, data: any, rewards: any, source: string)
	if rewards.Coins and rewards.Coins > 0 then
		EconomyService:AddCoins(player, rewards.Coins, source)
	end
	if rewards.Xp and rewards.Xp > 0 then
		ProgressionService:AddXp(player, rewards.Xp, source)
	end
	for _, eggType in rewards.Eggs or {} do
		local ok, result = EggLogic.grant(data, EggConfig, eggType, PlayerDataService:MakeId(), os.time(), source)
		if ok then
			local def = EggConfig.Eggs[eggType]
			RemoteService:Notify(player, "You got a " .. def.DisplayName .. "! Open it in a safe zone.", "Success")
		else
			warn(string.format("[QuestService] egg %s not granted to %s: %s", eggType, player.Name, result))
		end
	end
	if rewards.Enchantment then
		EquipmentService:GrantEnchantment(player, rewards.Enchantment.Type, rewards.Enchantment.Level, source)
	end
	if rewards.Clue then
		RemoteService:Notify(player, "New clue in your journal (J).", "Info")
	end
	if rewards.Chapter and QuestConfig.Chapters[rewards.Chapter] then
		RemoteService:Notify(player, "Chapter unlocked: " .. QuestConfig.Chapters[rewards.Chapter].Name, "Success")
	end
	for _, shortcutId in rewards.Shortcuts or {} do
		RemoteService:Notify(player, "Shortcut unlocked: " .. shortcutId, "Success")
	end
	if rewards.Title then
		RemoteService:Notify(player, "Title earned: " .. rewards.Title, "Success")
	end
	PlayerDataService:MarkDirty(player)
end

---------------------------------------------------------------------------------------------------
-- Events -> quest progress
---------------------------------------------------------------------------------------------------

local function applyEvent(player: Player, data: any, eventType: string, target: string): boolean
	local results = QuestLogic.applyEvent(QuestConfig, data, { Type = eventType, Target = target })
	for _, result in results do
		local def = QuestConfig.Quests[result.QuestId]
		local objective = def.Objectives[result.Objective]
		if result.Result == "Reset" then
			RemoteService:Notify(player, "Wrong order. The sequence starts over.", "Warning")
		elseif result.Result == "Done" then
			local active = data.Quests.Active[result.QuestId]
			if active and QuestLogic.isComplete(def, active) then
				RemoteService:Notify(player, def.Name .. ": done! Return to the quest giver.", "Success")
			else
				RemoteService:Notify(player, "Objective complete: " .. objective.Text, "Success")
			end
		else
			local active = data.Quests.Active[result.QuestId]
			local progress = if active then active.Progress[result.Objective] else 0
			RemoteService:Notify(
				player,
				string.format("%s (%d/%d)", objective.Text, progress, QuestLogic.objectiveGoal(objective)),
				"Info"
			)
		end
	end
	if #results > 0 then
		PlayerDataService:MarkDirty(player)
	end
	return #results > 0
end

local function tryHidden(player: Player, data: any, hidden: any)
	if data.Quests.Claimed[hidden.ClaimKey] then
		return -- already found: secrets stay quiet the second time
	end
	if hidden.RequiresFlag and not QuestLogic.hasStoryFlag(data, hidden.RequiresFlag) then
		RemoteService:Notify(player, "It won't open. Something still guards this place.", "Warning")
		return
	end
	if not eggRoomOk(data, hidden.Rewards) then
		RemoteService:Notify(player, "Egg storage full. Open some eggs first.", "Warning")
		return
	end
	local ok, rewards = QuestLogic.claimHidden(data, hidden)
	if ok then
		RemoteService:Notify(player, hidden.Message, "Success")
		grantRewards(player, data, rewards, "Hidden:" .. hidden.ClaimKey)
	end
end

---------------------------------------------------------------------------------------------------
-- NPCs and dialogue
---------------------------------------------------------------------------------------------------

local function onTalk(player: Player, npcId: string)
	local data = PlayerDataService:GetData(player)
	local root = aliveRoot(player)
	local position = npcPositions[npcId]
	local npc = QuestConfig.Npcs[npcId]
	if not data or not root or not position or not npc or onCooldown(lastUse, player, OBJECT_COOLDOWN) then
		return
	end
	if not near(root, position, QuestConfig.TalkDistance) then
		RemoteService:Reject(player, "Talk", "too far")
		return
	end
	if not data.Story.Npcs[npcId] then
		data.Story.Npcs[npcId] = true
		PlayerDataService:MarkDirty(player)
	end
	applyEvent(player, data, "Talk", npcId)

	local questId, status = QuestLogic.npcOffer(QuestConfig, data, npcId, os.time())
	local lines: { string } = npc.Greeting
	local def = if questId then QuestConfig.Quests[questId] else nil
	if def and status == "Available" then
		lines = def.Dialogue.Offer
	elseif def and status == "Active" then
		lines = { def.Dialogue.Progress }
	elseif def and status == "ReadyToClaim" then
		lines = def.Dialogue.Complete
	elseif def and status == "Cooldown" then
		lines = { "Thank you. Come back a bit later, they'll be hungry again." }
	end
	RemoteService:Fire("Dialogue", player, {
		NpcId = npcId,
		Name = npc.Name,
		Title = npc.Title,
		Lines = lines,
		QuestId = questId,
		QuestName = if def then def.Name else nil,
		Summary = if def then def.Summary else nil,
		Status = status,
	})
end

local function onQuestAction(player: Player, action: any, questId: any)
	if not Validate.string(action, 16) or not Validate.key(questId, QuestConfig.Quests) then
		return
	end
	local data = PlayerDataService:GetData(player)
	local root = aliveRoot(player)
	if not data or not root then
		return
	end
	local def = QuestConfig.Quests[questId]
	if action == "Abandon" then
		if QuestLogic.abandon(data, questId) then
			RemoteService:Notify(player, "Quest abandoned: " .. def.Name, "Info")
			PlayerDataService:MarkDirty(player)
		end
		return
	end
	-- Accept and Claim happen face to face with the quest giver.
	local giverPosition = if def.Giver then npcPositions[def.Giver] else nil
	if not giverPosition or not near(root, giverPosition, QuestConfig.TalkDistance) then
		RemoteService:Reject(player, "QuestAction", "not near the quest giver")
		return
	end
	local now = os.time()
	if action == "Accept" then
		local ok, reason = QuestLogic.accept(QuestConfig, data, questId, now)
		if ok then
			RemoteService:Notify(player, "Quest accepted: " .. def.Name, "Success")
			PlayerDataService:MarkDirty(player)
		else
			RemoteService:Reject(player, "QuestAction", "accept " .. reason)
		end
	elseif action == "Claim" then
		if not eggRoomOk(data, def.Rewards or {}) then
			RemoteService:Notify(player, "Egg storage full. Open some eggs first.", "Warning")
			return
		end
		-- No yields from here: claim (records it) and grant in the same frame.
		local ok, rewards = QuestLogic.claim(QuestConfig, data, questId, now)
		if not ok then
			RemoteService:Reject(player, "QuestAction", "claim " .. tostring(rewards))
			return
		end
		data.Stats.QuestsCompleted = (data.Stats.QuestsCompleted or 0) + 1
		RemoteService:Notify(player, "Quest complete: " .. def.Name, "Success")
		grantRewards(player, data, rewards, "Quest:" .. questId)
	end
end

---------------------------------------------------------------------------------------------------
-- Quest objects
---------------------------------------------------------------------------------------------------

local function onObject(player: Player, objectId: string)
	local data = PlayerDataService:GetData(player)
	local root = aliveRoot(player)
	local position = objectPositions[objectId]
	if not data or not root or not position or onCooldown(lastUse, player, OBJECT_COOLDOWN) then
		return
	end
	if not near(root, position, QuestConfig.ObjectDistance) then
		RemoteService:Reject(player, "QuestObject", "too far")
		return
	end
	for _, hidden in QuestConfig.HiddenRewards do
		if hidden.Object == objectId then
			tryHidden(player, data, hidden)
			return
		end
	end
	local used = false
	for _, eventType in { "Find", "Activate" } do
		local event = { Type = eventType, Target = objectId }
		if QuestLogic.needsEvent(QuestConfig, data, event) then
			used = applyEvent(player, data, eventType, objectId) or used
		end
	end
	if not used then
		RemoteService:Notify(player, "Nothing to do here right now.", "Info")
	end
end

---------------------------------------------------------------------------------------------------
-- Parkour checkpoints
---------------------------------------------------------------------------------------------------

local function onCheckpoint(hit: BasePart, courseId: string, index: number, pad: BasePart, count: number)
	local character = hit.Parent
	if not character or not character:IsA("Model") then
		return
	end
	local player = Players:GetPlayerFromCharacter(character)
	if not player then
		return
	end
	local data = PlayerDataService:GetData(player)
	local root = aliveRoot(player)
	if not data or not root then
		return
	end
	-- The touch must match where the server sees the character (Touched comes from any limb).
	local reach = math.max(pad.Size.X, pad.Size.Z) / 2 + 6
	if (root.Position - pad.Position).Magnitude > reach then
		return
	end
	local p = root.Position
	local run, result = ParkourLogic.touch(runs[player], courseId, count, index, os.clock(), { p.X, p.Y, p.Z })
	runs[player] = run
	if result == "Started" or result == "Advanced" then
		player:SetAttribute("ParkourProgress", string.format("%d/%d", index, count))
	elseif result == "TooFast" then
		player:SetAttribute("ParkourProgress", nil)
		RemoteService:Notify(player, "Run cancelled (moved too fast). Start again at the first pad.", "Warning")
	elseif result == "Finished" then
		player:SetAttribute("ParkourProgress", nil)
		local progressed = applyEvent(player, data, "Parkour", courseId)
		for _, hidden in QuestConfig.HiddenRewards do
			if hidden.Course == courseId then
				tryHidden(player, data, hidden)
				progressed = true
			end
		end
		if not progressed then
			RemoteService:Notify(player, "Course finished!", "Info")
		end
	end
end

---------------------------------------------------------------------------------------------------
-- Landmarks (Discover objectives)
---------------------------------------------------------------------------------------------------

local function discoverLoop()
	local landmarks = MapService:GetRefs().Landmarks
	while true do
		task.wait(DISCOVER_INTERVAL)
		for _, player in PlayerDataService:GetReadyPlayers() do
			local data = PlayerDataService:GetData(player)
			local root = aliveRoot(player)
			if data and root then
				for _, landmark in landmarks do
					if (root.Position - landmark.Position).Magnitude <= landmark.Radius then
						if not data.Story.Discoveries[landmark.LandmarkId] then
							data.Story.Discoveries[landmark.LandmarkId] = true
							PlayerDataService:MarkDirty(player)
						end
						local event = { Type = "Discover", Target = landmark.LandmarkId }
						if QuestLogic.needsEvent(QuestConfig, data, event) then
							applyEvent(player, data, "Discover", landmark.LandmarkId)
						end
					end
				end
			end
		end
	end
end

---------------------------------------------------------------------------------------------------
-- Shortcuts
---------------------------------------------------------------------------------------------------

local function shortcutName(shortcutId: string): string
	for _, shortcut in CaveConfig.Shortcuts do
		if shortcut.ShortcutId == shortcutId then
			return shortcut.Name
		end
	end
	return shortcutId
end

local function onShortcut(player: Player, shortcutId: string, destination: Vector3, from: Vector3)
	local data = PlayerDataService:GetData(player)
	local root = aliveRoot(player)
	local character = player.Character
	if not data or not root or not character or onCooldown(lastShortcut, player, SHORTCUT_COOLDOWN) then
		return
	end
	if not near(root, from, QuestConfig.ObjectDistance) then
		RemoteService:Reject(player, "Shortcut", "too far")
		return
	end
	if not data.Story.Shortcuts[shortcutId] then
		RemoteService:Notify(player, "It's jammed. Someone down here could repair it.", "Warning")
		return
	end
	-- A shortcut is never a free extraction or an escape from a fight.
	if CapsuleService:IsCarrying(player) then
		RemoteService:Notify(player, "Too heavy: you can't use shortcuts while carrying capsules.", "Warning")
		return
	end
	if CombatStateService:IsInCombat(player) then
		RemoteService:Notify(player, "You can't use shortcuts during combat.", "Warning")
		return
	end
	local zone = ZoneService:GetZoneAt(destination)
	if zone.Safe then
		warn("[QuestService] shortcut " .. shortcutId .. " ends in a safe zone; refused")
		return
	end
	if zone.Tier then
		local allowed, reason = ProgressionService:CanEnterTier(player, zone.Tier)
		if not allowed then
			RemoteService:Notify(player, WorldLogic.accessMessage(reason, zone.Tier, BiomeConfig), "Warning")
			return
		end
	end
	if zone.StoryGate and not QuestLogic.hasStoryFlag(data, zone.StoryGate) then
		RemoteService:Notify(player, zone.GateMessage or "That way is sealed.", "Warning")
		return
	end
	character:PivotTo(CFrame.new(destination + Vector3.new(0, 4, 0)))
	ZoneService:Refresh(player)
end

local function buildShortcuts(folder: Instance)
	for shortcutId, entry in MapService:GetRefs().Shortcuts do
		local a, b = entry.A, entry.B
		if a and b then
			for _, pair in { { a, b }, { b, a } } do
				local from, to = pair[1], pair[2]
				local pad = Build.disc(
					"Shortcut_" .. shortcutId,
					from + Vector3.new(0, 0.2, 0),
					6,
					0.4,
					Color3.fromRGB(240, 190, 60),
					Enum.Material.Metal,
					folder
				)
				local prompt = Build.prompt(pad, "Use", shortcutName(shortcutId), 0.5, QuestConfig.ObjectDistance)
				prompt.Triggered:Connect(function(player: Player)
					onShortcut(player, shortcutId, to, from)
				end)
			end
		end
	end
end

---------------------------------------------------------------------------------------------------
-- Story gates
---------------------------------------------------------------------------------------------------

local function onZoneChanged(player: Player, zone: any)
	if not zone.StoryGate then
		return
	end
	local data = PlayerDataService:GetData(player)
	if not data or QuestLogic.hasStoryFlag(data, zone.StoryGate) then
		return
	end
	local character = player.Character
	local root = aliveRoot(player)
	if not character or not root then
		return
	end
	local target: Vector3
	if zone.ReturnPosition then
		local r = zone.ReturnPosition
		target = Vector3.new(r[1], r[2] + 3, r[3])
	else
		local p = root.Position
		local pushed = WorldLogic.pushOutside(zone, { p.X, p.Y, p.Z }, 6)
		target = Vector3.new(pushed[1], pushed[2] + 3, pushed[3])
	end
	character:PivotTo(CFrame.new(target))
	ZoneService:Refresh(player)
	RemoteService:Notify(player, zone.GateMessage or "This way is sealed for now.", "Warning")
end

---------------------------------------------------------------------------------------------------
-- Eggs
---------------------------------------------------------------------------------------------------

local function rollMutation(luck: number): string
	local weights = MutantLogic.getMutationWeights(luck, MutantConfig)
	return WeightedRandom.pick(MutantConfig.MutationOrder, weights, rng:NextNumber()) or "Normal"
end

local function onOpenEgg(player: Player, eggId: any)
	if not Validate.id(eggId) then
		return
	end
	local data = PlayerDataService:GetData(player)
	if not data or not aliveRoot(player) then
		return
	end
	if not ZoneService:IsInSafeZone(player) then
		RemoteService:Notify(player, "Open eggs in the hub or your lab.", "Warning")
		return
	end
	local owned = 0
	for _ in data.Mutants do
		owned += 1
	end
	if owned >= EconomyConfig.MaxMutants then
		RemoteService:Notify(player, "Too many mutants. Sell some first.", "Warning")
		return
	end
	-- No yields: EggLogic.open removes the egg and adds the mutant in one step.
	local mutant, reason = EggLogic.open(
		data,
		eggId,
		{ Egg = EggConfig, Rarity = RarityConfig, Biome = BiomeConfig, Species = SpeciesConfig },
		function(): number
			return rng:NextNumber()
		end,
		rollMutation,
		PlayerDataService:MakeId(),
		os.time()
	)
	if not mutant then
		RemoteService:Reject(player, "OpenEgg", reason)
		return
	end
	data.Stats.EggsHatched = (data.Stats.EggsHatched or 0) + 1
	local rarityInfo = RarityConfig.Rarities[mutant.Rarity] or RarityConfig.Rarities.Common
	local mutationText = if mutant.Mutation == "Normal" then "" else (mutant.Mutation .. " ")
	RemoteService:Notify(
		player,
		string.format(
			"Hatched: %s%s %s (%s)! Place it from the Mutants menu.",
			mutationText,
			rarityInfo.DisplayName,
			mutant.Species,
			mutant.Family
		),
		"Success"
	)
	PlayerDataService:MarkDirty(player)
end

---------------------------------------------------------------------------------------------------

function QuestService:Init() end

function QuestService:Start()
	local refs = MapService:GetRefs()
	local folder = refs.RuntimeFolders.QuestObjects

	-- NPCs (no Humanoid: they can't be attacked)
	local colorIndex = 0
	for npcId, standAt in refs.Npcs do
		local npc = QuestConfig.Npcs[npcId]
		if npc then
			colorIndex += 1
			local model, torso =
				ModelFactory.createNpc(npcId, npc.Name, standAt, NPC_COLORS[(colorIndex - 1) % #NPC_COLORS + 1])
			model.Parent = folder
			npcPositions[npcId] = torso.Position
			local prompt = Build.prompt(torso, "Talk", npc.Name, 0, QuestConfig.TalkDistance)
			prompt.Triggered:Connect(function(player: Player)
				onTalk(player, npcId)
			end)
		else
			warn("[QuestService] NPC marker with unknown NpcId " .. npcId)
		end
	end

	-- Quest objects (a small glowing crate/console at each marker)
	for objectId, position in refs.QuestObjects do
		local object = QuestConfig.Objects[objectId]
		if object then
			local part = Build.part({
				Name = "QuestObject_" .. objectId,
				Size = Vector3.new(2, 2, 2),
				Position = position + Vector3.new(0, 1, 0),
				Color = Color3.fromRGB(255, 210, 90),
				Material = Enum.Material.Neon,
				Parent = folder,
			})
			objectPositions[objectId] = part.Position
			local prompt = Build.prompt(part, object.Action, object.Label, 0.3, QuestConfig.ObjectDistance)
			prompt.Triggered:Connect(function(player: Player)
				onObject(player, objectId)
			end)
		else
			warn("[QuestService] quest object marker with unknown ObjectId " .. objectId)
		end
	end

	-- Parkour checkpoints
	for courseId, pads in refs.Courses do
		for index, pad in pads do
			pad.Touched:Connect(function(hit: BasePart)
				onCheckpoint(hit, courseId, index, pad, #pads)
			end)
		end
	end

	buildShortcuts(folder)
	ZoneService.ZoneChanged:Connect(onZoneChanged)

	-- Kill credit and the Warden flag
	EnemyService.EnemyKilled:Connect(function(enemyId: string, players: { Player }, _position: Vector3)
		for _, player in players do
			local data = PlayerDataService:GetData(player)
			if data then
				applyEvent(player, data, "Kill", enemyId)
				if enemyId == "ExiledWarden" and not data.Story.Flags.WardenDefeated then
					data.Story.Flags.WardenDefeated = true
					RemoteService:Notify(player, "The Warden has fallen. The Sanctum chamber is open.", "Success")
					PlayerDataService:MarkDirty(player)
				end
			end
		end
	end)

	RemoteService:OnEvent("QuestAction", onQuestAction)
	RemoteService:OnEvent("OpenEgg", onOpenEgg)

	PlayerDataService.PlayerLeaving:Connect(function(player: Player)
		runs[player] = nil
		lastUse[player] = nil
		lastShortcut[player] = nil
	end)
	-- Dying cancels a parkour run (no resuming a run across a respawn).
	Players.PlayerAdded:Connect(function(player: Player)
		player.CharacterAdded:Connect(function()
			runs[player] = nil
			player:SetAttribute("ParkourProgress", nil)
		end)
	end)

	task.spawn(discoverLoop)
end

return QuestService
