--!strict
--[[
	EventService
	============
	Runs the server events from EventConfig, one at a time:

	  Mutation Outbreak  - time-limited elites at enemy spawn points of the event tier
	  Containment Breach - one of the tier's minibosses breaks out at a random spot (co-op fight)
	  Capsule Storm      - waves of extra capsules (LootTables.Event) at the tier's capsule spawns
	  Exiled Signal      - a beacon somewhere in tier 2+; each player who finds it is rewarded once
	  Toxic Night        - darker sky and stronger hazards in one tier; staying out there pays

	Lifecycle (EventLogic decides the rules, this file owns timers and world objects):
	  wait a gap -> pick an event + tier -> announce -> active -> end -> reward -> clean up.
	Cleanup always runs, even when nobody took part or every participant left.

	State for the client is published as attributes on Workspace.Runtime.Events (that folder
	replicates): EventId, EventName, EventText, EventTier, EventPhase, EventEndsAt (server time),
	EventLocation (Vector3). The client banner (EventController) only reads these.

	Rewards: each qualifying player once per event (EventLogic.claim, then grant with no yield).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EventConfig = require(Shared.Config.EventConfig)
local BiomeConfig = require(Shared.Config.BiomeConfig)
local CombatConfig = require(Shared.Config.CombatConfig)
local LootTables = require(Shared.Config.LootTables)
local MaterialConfig = require(Shared.Config.MaterialConfig)
local EventLogic = require(Shared.Logic.EventLogic)

local PlayerDataService = require(script.Parent.PlayerDataService)
local RemoteService = require(script.Parent.RemoteService)
local MapService = require(script.Parent.MapService)
local ZoneService = require(script.Parent.ZoneService)
local EconomyService = require(script.Parent.EconomyService)
local ProgressionService = require(script.Parent.ProgressionService)
local CapsuleService = require(script.Parent.CapsuleService)
local EnemyService = require(script.Parent.EnemyService)
local Build = require(script.Parent.Parent.World.Build)

local EventService = {}

local rng = Random.new()
local function random01(): number
	return rng:NextNumber()
end

local serial = 0
local current: EventLogic.Instance? = nil
local lastEventId: string? = nil
local forcedEventId: string? = nil -- DevService (Studio only): run this event next, now
local stateFolder: Folder
local eventObjects: { Instance } = {} -- world objects to destroy when the event ends

local function now(): number
	return workspace:GetServerTimeNow()
end

-- How many ready players may enter each tier (progression gate), for picking the event tier.
local function tierCounts(): ({ [number]: number }, number)
	local counts: { [number]: number } = {}
	local best = 0
	for tier = 1, #BiomeConfig.Tiers do
		counts[tier] = 0
	end
	for _, player in PlayerDataService:GetReadyPlayers() do
		for tier = 1, #BiomeConfig.Tiers do
			local ok = ProgressionService:CanEnterTier(player, tier)
			if ok and BiomeConfig.Tiers[tier].Implemented then
				counts[tier] += 1
				best = math.max(best, tier)
			end
		end
	end
	return counts, best
end

local function publish(instance: EventLogic.Instance?, location: Vector3?)
	if not instance then
		for _, name in
			{
				"EventId",
				"EventName",
				"EventText",
				"EventTier",
				"EventPhase",
				"EventEndsAt",
				"EventLocation",
				"EventStayGoal",
			}
		do
			stateFolder:SetAttribute(name, nil)
		end
		return
	end
	local def = EventConfig.Events[instance.EventId]
	local phase = EventLogic.phaseOf(instance, now())
	stateFolder:SetAttribute("EventId", instance.EventId)
	stateFolder:SetAttribute("EventName", def.DisplayName)
	stateFolder:SetAttribute("EventText", def.Description)
	stateFolder:SetAttribute("EventTier", instance.Tier)
	stateFolder:SetAttribute("EventStayGoal", instance.StayGoal)
	stateFolder:SetAttribute("EventPhase", phase)
	stateFolder:SetAttribute("EventEndsAt", if phase == "Announce" then instance.StartsAt else instance.EndsAt)
	if location and instance.EventId ~= "CapsuleStorm" then
		stateFolder:SetAttribute("EventLocation", location)
	end
end

local function track(object: Instance)
	table.insert(eventObjects, object)
end

-- A tall glowing column so the event location is visible from far away (no collisions, no queries).
local function beacon(position: Vector3, color: Color3): Part
	local part = Build.part({
		Name = "EventBeacon",
		Size = Vector3.new(4, 160, 4),
		Position = position + Vector3.new(0, 80, 0),
		Color = color,
		Material = Enum.Material.Neon,
		Transparency = 0.55,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Parent = stateFolder,
	})
	track(part)
	return part
end

-- Open-world spots of a tier (not cave), from the capsule spawn markers.
local function tierSpots(tier: number): { Vector3 }
	local list = {}
	for _, spot in MapService:GetRefs().CapsuleSpawns do
		if spot.Tier == tier and not spot.Cave then
			table.insert(list, spot.Position)
		end
	end
	return list
end

local function shuffled<T>(list: { T }): { T }
	local copy = table.clone(list)
	for i = #copy, 2, -1 do
		local j = rng:NextInteger(1, i)
		copy[i], copy[j] = copy[j], copy[i]
	end
	return copy
end

local function inEventTier(player: Player, tier: number): boolean
	local zone = ZoneService:GetZone(player)
	return EventLogic.onSurface(zone, tier)
end

---------------------------------------------------------------------------------------------------
-- Rewards
---------------------------------------------------------------------------------------------------

local function grant(player: Player, instance: EventLogic.Instance)
	local def = EventConfig.Events[instance.EventId]
	-- claim first (marks it), then grant with no yield in between (exactly once)
	if not EventLogic.claim(def, instance, player.UserId) then
		return
	end
	local data = PlayerDataService:GetData(player)
	if not data then
		return
	end
	local reward = EventLogic.reward(def, BiomeConfig.Tiers[instance.Tier].ValueMultiplier)
	EconomyService:AddCoins(player, reward.Coins, "Event")
	ProgressionService:AddXp(player, reward.Xp, "Event")
	local materialId = CombatConfig.UpgradeMaterial[instance.Tier]
	local material = materialId and MaterialConfig.Materials[materialId]
	local extra = ""
	if material and reward.Material > 0 then
		data.Materials[materialId] = math.min(material.MaxStack, (data.Materials[materialId] or 0) + reward.Material)
		extra = string.format(", %d %s", reward.Material, material.DisplayName)
	end
	data.Stats.EventsCompleted = (data.Stats.EventsCompleted or 0) + 1
	PlayerDataService:MarkDirty(player)
	RemoteService:Notify(
		player,
		string.format("%s reward: %d coins, %d XP%s.", def.DisplayName, reward.Coins, reward.Xp, extra),
		"Success"
	)
end

---------------------------------------------------------------------------------------------------
-- Event kinds: start(instance) returns the location shown to players (or nil to cancel)
---------------------------------------------------------------------------------------------------

local function tagOf(instance: EventLogic.Instance): string
	return "Event" .. instance.Serial
end

local starters: { [string]: (EventLogic.Instance) -> Vector3? } = {}

-- Advance the tracked position when the first elite falls. Keep the four local
-- columns over the surviving targets instead of sending hunters to an empty spot.
local outbreakTargets: { { Enemy: Model, Beam: BasePart } } = {}
local function trackOutbreak()
	if #outbreakTargets == 0 then
		return
	end
	local first: Vector3? = nil
	for _, target in outbreakTargets do
		local enemy = target.Enemy
		local hum = enemy:FindFirstChildOfClass("Humanoid")
		if enemy.Parent and hum and hum.Health > 0 then
			local position = enemy:GetPivot().Position
			target.Beam.Position = position + Vector3.new(0, 80, 0)
			first = first or position
		elseif target.Beam.Parent then
			target.Beam:Destroy()
		end
	end
	stateFolder:SetAttribute("EventLocation", first)
end

starters.MutationOutbreak = function(instance: EventLogic.Instance): Vector3?
	local def = EventConfig.Events.MutationOutbreak
	local elites = BiomeConfig.Content[instance.Tier] and BiomeConfig.Content[instance.Tier].StrongEnemies
	if not elites or #elites == 0 then
		return nil
	end
	local spots: { any } = {}
	for _, spawn in MapService:GetRefs().EnemySpawns do
		if
			spawn.Tier == instance.Tier and EventLogic.onSurface(ZoneService:GetZoneAt(spawn.Position), instance.Tier)
		then
			table.insert(spots, spawn)
		end
	end
	if #spots == 0 then
		return nil
	end
	spots = shuffled(spots)
	local first: Vector3? = nil
	for i = 1, math.min(def.Count or 4, #spots) do
		local spot = spots[i]
		local enemyId = elites[(i - 1) % #elites + 1]
		local model =
			EnemyService:SpawnEventEnemy(enemyId, spot.Position, instance.Tier, spot.Region, tagOf(instance), false)
		if model then
			first = first or spot.Position
			local beam = beacon(spot.Position, Color3.fromRGB(255, 120, 40))
			table.insert(outbreakTargets, { Enemy = model, Beam = beam })
		end
	end
	return first
end

starters.ContainmentBreach = function(instance: EventLogic.Instance): Vector3?
	local content = BiomeConfig.Content[instance.Tier]
	local bosses = content and content.MiniBosses
	local spots = tierSpots(instance.Tier)
	if not bosses or #bosses == 0 or #spots == 0 then
		return nil
	end
	local bossId = bosses[rng:NextInteger(1, #bosses)]
	local at = spots[rng:NextInteger(1, #spots)]
	local zone = ZoneService:GetZoneAt(at)
	local region = if zone and zone.Region then zone.Region else "B"
	if not EnemyService:SpawnEventEnemy(bossId, at, instance.Tier, region, tagOf(instance), true) then
		return nil
	end
	beacon(at, Color3.fromRGB(255, 70, 70))
	return at
end

-- Prefer a recent storm drop. Pickup destroys its original visual, so the beacon
-- cannot end up tracking a carried capsule or a private recovery drop.
local stormDrops: { BasePart } = {}
local stormBeam: BasePart? = nil
local function trackStorm()
	local beam = stormBeam
	if not beam then
		return
	end
	local latest = stormDrops[#stormDrops]
	while latest and not latest.Parent do
		table.remove(stormDrops)
		latest = stormDrops[#stormDrops]
	end
	if latest then
		beam.Position = latest.Position + Vector3.new(0, 80, 0)
		beam.Transparency = 0.55
		stateFolder:SetAttribute("EventLocation", latest.Position)
	else
		beam.Transparency = 1
		stateFolder:SetAttribute("EventLocation", nil)
	end
end

starters.CapsuleStorm = function(instance: EventLogic.Instance): Vector3?
	local def = EventConfig.Events.CapsuleStorm
	local spots = tierSpots(instance.Tier)
	if #spots == 0 then
		return nil
	end
	local waves = def.Waves or 3
	stormBeam = beacon(spots[1], Color3.fromRGB(80, 220, 220))
	local serialAtStart = instance.Serial
	task.spawn(function()
		for wave = 1, waves do
			local delay = EventLogic.waveAt(instance, wave, waves) - now()
			if delay > 0 then
				task.wait(delay)
			end
			-- stop if this event already ended (cleanup ran)
			local running = current
			if not running or running.Serial ~= serialAtStart or EventLogic.phaseOf(running, now()) == "Over" then
				return
			end
			local perWave = def.Count or 4
			for _, at in shuffled(spots) do
				if perWave <= 0 then
					break
				end
				local _, drop = CapsuleService:SpawnDrop(at + Vector3.new(0, 2, 0), instance.Tier, def.Luck or 1, {
					Weights = LootTables.Event,
				})
				if drop then
					table.insert(stormDrops, drop)
				end
				perWave -= 1
			end
			trackStorm()
		end
	end)
	return spots[1]
end

starters.ExiledSignal = function(instance: EventLogic.Instance): Vector3?
	local def = EventConfig.Events.ExiledSignal
	local spots = tierSpots(instance.Tier)
	if #spots == 0 then
		return nil
	end
	local at = spots[rng:NextInteger(1, #spots)]
	local source = Build.part({
		Name = "ExiledSignal",
		Size = Vector3.new(3, 5, 3),
		Position = at + Vector3.new(0, 2.5, 0),
		Color = Color3.fromRGB(170, 90, 255),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = stateFolder,
	})
	track(source)
	local prompt = Build.prompt(source, "Trace the signal", "Exiled Signal", def.BeaconSeconds or 2)
	prompt.MaxActivationDistance = 12
	local serialAtStart = instance.Serial
	prompt.Triggered:Connect(function(player: Player)
		local inst = current
		if not inst or inst.Serial ~= serialAtStart or inst.Claimed[player.UserId] then
			return
		end
		-- server checks: data loaded, in the event tier's open world, close to the source
		if not PlayerDataService:GetData(player) or not inEventTier(player, inst.Tier) then
			return
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local human = character and character:FindFirstChildOfClass("Humanoid")
		if
			not human
			or human.Health <= 0
			or not (root and root:IsA("BasePart"))
			or (root.Position - source.Position).Magnitude > 16
		then
			return
		end
		if EventLogic.addProgress(inst, player.UserId, "Found", 1, now()) then
			grant(player, inst)
		end
	end)
	-- the signal is found by searching: the beacon is faint and offset so it gives the area, not the spot
	local offset = Vector3.new(rng:NextNumber(-30, 30), 0, rng:NextNumber(-30, 30))
	local hint = beacon(at + offset, Color3.fromRGB(170, 90, 255))
	hint.Transparency = 0.75
	return at + offset
end

local savedLighting: { [string]: any }? = nil

starters.ToxicNight = function(instance: EventLogic.Instance): Vector3?
	local def = EventConfig.Events.ToxicNight
	EnemyService:SetHazardScale(instance.Tier, def.HazardDamage or 1.5)
	savedLighting = {
		ClockTime = Lighting.ClockTime,
		Ambient = Lighting.Ambient,
		OutdoorAmbient = Lighting.OutdoorAmbient,
	}
	Lighting.ClockTime = 0.5
	Lighting.Ambient = Color3.fromRGB(40, 60, 45)
	Lighting.OutdoorAmbient = Color3.fromRGB(70, 110, 80)
	local spots = tierSpots(instance.Tier)
	return if #spots > 0 then spots[1] else nil
end

-- Undo everything an event created. Runs for every event, even with no participants.
local function cleanup(instance: EventLogic.Instance)
	stormBeam = nil
	table.clear(stormDrops)
	table.clear(outbreakTargets)
	if instance.StayGoal then
		for _, player in Players:GetPlayers() do
			player:SetAttribute("EventStaySeconds", nil)
		end
	end
	EnemyService:ClearEvent(tagOf(instance))
	EnemyService:SetHazardScale(instance.Tier, 1)
	if savedLighting then
		Lighting.ClockTime = savedLighting.ClockTime
		Lighting.Ambient = savedLighting.Ambient
		Lighting.OutdoorAmbient = savedLighting.OutdoorAmbient
		savedLighting = nil
	end
	for _, object in eventObjects do
		object:Destroy()
	end
	eventObjects = {}
	-- Capsule Storm capsules are ordinary world drops: they despawn on their own timer.
end

---------------------------------------------------------------------------------------------------
-- Scheduler
---------------------------------------------------------------------------------------------------

local function scale(): number
	return if RunService:IsStudio() then EventConfig.Schedule.StudioScale else 1
end

local function announceAll(text: string, kind: string)
	for _, player in PlayerDataService:GetReadyPlayers() do
		RemoteService:Notify(player, text, kind)
	end
end

local function runOne()
	local counts, best = tierCounts()
	if best == 0 then
		return -- nobody on the server
	end
	local candidates = EventLogic.candidates(EventConfig.Events, EventConfig.Order, best)
	local eventId = EventLogic.pickEvent(EventConfig.Events, candidates, lastEventId, random01)
	if forcedEventId then
		eventId = forcedEventId
		forcedEventId = nil
	end
	if not eventId then
		return
	end
	local def = EventConfig.Events[eventId]
	local tier = EventLogic.chooseTier(counts, def.MinTier, random01)
	if not tier then
		return
	end
	serial += 1
	local announce = EventConfig.Schedule.AnnounceSeconds * scale()
	local instance = EventLogic.newInstance(serial, eventId, def, tier, now(), announce, scale())
	current = instance
	lastEventId = eventId
	publish(instance, nil)
	local tierName = BiomeConfig.Tiers[tier].Name
	announceAll(string.format("%s in %s starts in %d s.", def.DisplayName, tierName, math.floor(announce)), "Info")

	task.wait(announce)
	local ok, location = pcall(starters[eventId], instance)
	if not ok then
		warn("[EventService] " .. eventId .. " failed to start: " .. tostring(location))
		location = nil
	end
	if location == nil then
		-- nothing could be placed (e.g. an authored map without markers): cancel cleanly
		cleanup(instance)
		current = nil
		publish(nil)
		return
	end
	publish(instance, location)
	trackStorm()
	announceAll(string.format("%s has started in %s!", def.DisplayName, tierName), "Warning")
	print(string.format("[EventService] %s started in tier %d", eventId, tier))

	-- participation sampling (StaySeconds) until the event ends
	local tick = EventConfig.Schedule.ParticipationTick
	while EventLogic.phaseOf(instance, now()) ~= "Over" do
		task.wait(tick)
		trackStorm()
		trackOutbreak()
		local goal = instance.StayGoal
		if goal then
			for _, player in PlayerDataService:GetReadyPlayers() do
				if
					inEventTier(player, tier)
					and EventLogic.addProgress(instance, player.UserId, "StaySeconds", tick, now())
				then
					local seconds = instance.Progress[player.UserId].StaySeconds
					player:SetAttribute("EventStaySeconds", math.min(seconds, goal))
				end
			end
		end
	end

	-- end: reward everyone who qualified and is still here, then clean up
	for _, player in Players:GetPlayers() do
		grant(player, instance)
	end
	cleanup(instance)
	current = nil
	publish(nil)
	announceAll(def.DisplayName .. " is over.", "Info")
end

function EventService:Init() end

-- The running event instance (nil when none). For other services and debugging.
function EventService:GetCurrent(): EventLogic.Instance?
	return current
end

--[[
	Studio test helper (DevService): run `eventId` as soon as possible. Returns false while another
	event runs or for unknown ids. The event still needs a tier someone can enter (MinTier).
]]
function EventService:ForceNext(eventId: string): boolean
	local def = EventConfig.Events[eventId]
	if current or forcedEventId or not def then
		return false
	end
	local _, best = tierCounts()
	if best < def.MinTier then
		return false
	end
	forcedEventId = eventId
	return true
end

-- Waits `seconds`, but returns early when a forced event is queued.
local function waitOrForced(seconds: number)
	local waited = 0
	while waited < seconds and not forcedEventId do
		task.wait(1)
		waited += 1
	end
end

function EventService:Start()
	stateFolder = MapService:GetRefs().RuntimeFolders.Events

	-- kill credit for event enemies (Outbreak elites, Breach boss)
	EnemyService.EnemyKilled:Connect(function(_enemyId: string, players: { Player }, _position: Vector3, tag: string?)
		local inst = current
		if not inst or tag ~= tagOf(inst) then
			return
		end
		for _, player in players do
			EventLogic.addProgress(inst, player.UserId, "Kills", 1, now())
		end
		-- the breach is over as soon as its specimen falls
		if inst.EventId == "ContainmentBreach" then
			inst.EndsAt = math.min(inst.EndsAt, now() + 1)
		end
	end)

	if not EventConfig.Enabled then
		return
	end
	task.spawn(function()
		waitOrForced(EventConfig.Schedule.FirstDelay * scale())
		while true do
			local ok, err = pcall(runOne)
			if not ok then
				warn("[EventService] event loop error: " .. tostring(err))
				local running = current
				if running then
					pcall(cleanup, running)
					current = nil
					publish(nil)
				end
			end
			waitOrForced(EventLogic.nextGap(EventConfig.Schedule, random01, scale()))
		end
	end)
end

return EventService
