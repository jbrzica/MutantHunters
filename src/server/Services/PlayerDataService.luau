--!strict
--[[
	PlayerDataService
	=================
	Owns every player's saved data and the player life cycle.

	JOIN:   PlayerAdded -> load data (with session lock) -> PlayerReady:Fire(player, data)
	        -> send snapshot to client -> spawn character
	LEAVE:  PlayerRemoving -> PlayerLeaving:Fire(player, data) -> save + release lock

	RULES FOR OTHER SERVICES
	  - Do NOT connect to Players.PlayerAdded / PlayerRemoving for anything involving data.
	    Use PlayerDataService.PlayerReady and PlayerDataService.PlayerLeaving instead.
	  - Get data with PlayerDataService:GetData(player). It returns nil while loading or leaving,
	    so ALWAYS check for nil.
	  - After changing data, call PlayerDataService:MarkDirty(player) so the client UI updates.
	  - Never yield (task.wait, :WaitForChild, DataStore calls...) between checking data and changing it.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Signal = require(Shared.Util.Signal)
local GameConfig = require(Shared.Config.GameConfig)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local ScientistConfig = require(Shared.Config.ScientistConfig)
local CombatConfig = require(Shared.Config.CombatConfig)
local EquipmentConfig = require(Shared.Config.EquipmentConfig)
local EnchantmentConfig = require(Shared.Config.EnchantmentConfig)
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local ResearchLogic = require(Shared.Logic.ResearchLogic)
local MutantLogic = require(Shared.Logic.MutantLogic)
local BackpackLogic = require(Shared.Logic.BackpackLogic)
local EnchantLogic = require(Shared.Logic.EnchantLogic)
local ProgressionMath = require(Shared.Logic.ProgressionMath)
local QuestLogic = require(Shared.Logic.QuestLogic)
local EggLogic = require(Shared.Logic.EggLogic)
local QuestConfig = require(Shared.Config.QuestConfig)
local EggConfig = require(Shared.Config.EggConfig)
local MutantConfig = require(Shared.Config.MutantConfig)
local SpeciesConfig = require(Shared.Config.SpeciesConfig)
local CarrierLogic = require(Shared.Logic.CarrierLogic)
local TeamLogic = require(Shared.Logic.TeamLogic)
local GearLogic = require(Shared.Logic.GearLogic)
local RarityConfig = require(Shared.Config.RarityConfig)
local BiomeConfig = require(Shared.Config.BiomeConfig)
local DataFolder = script.Parent.Parent:WaitForChild("Data")
local DataSchema = require(DataFolder.DataSchema)
local ProfileStore = require(DataFolder.ProfileStore)
local MockStore = require(DataFolder.MockStore)
local DataStoreAdapter = require(DataFolder.DataStoreAdapter)
local SnapshotBuilder = require(DataFolder.SnapshotBuilder)
local LoadPipeline = require(DataFolder.LoadPipeline)

local RemoteService = require(script.Parent.RemoteService)

type Profile = {
	Player: Player,
	Key: string,
	Data: any,
	Ready: boolean,
	Releasing: boolean,
}

local PlayerDataService = {}

-- Fired once a player's data is loaded. Handlers: (player: Player, data: PlayerData)
PlayerDataService.PlayerReady = Signal.new()
-- Fired when a player is leaving, BEFORE the final save. Handlers: (player: Player, data: PlayerData)
-- GetData() already returns nil here, so use the `data` argument.
PlayerDataService.PlayerLeaving = Signal.new()

local profiles: { [Player]: Profile } = {}
local loading: { [Player]: boolean } = {}
local dirty: { [Player]: boolean } = {}
local store: ProfileStore.Store
local usingMock = false
local shuttingDown = false
local activeReleases = 0

local STARTER = {
	StartingCoins = EconomyConfig.StartingCoins,
	StarterScientistRarity = ScientistConfig.StarterRarity,
	StarterWeapons = CombatConfig.StarterWeapons,
	StarterConsumables = CombatConfig.StarterConsumables,
	StarterBackpack = EquipmentConfig.StarterBackpack,
	StarterCarrier = EquipmentConfig.StarterCarrier,
}

-- Everything the load pipeline needs (it is pure and requires nothing itself).
local PIPELINE_DEPS = {
	DataSchema = DataSchema,
	BackpackLogic = BackpackLogic,
	CarrierLogic = CarrierLogic,
	EnchantLogic = EnchantLogic,
	ProgressionMath = ProgressionMath,
	ResearchLogic = ResearchLogic,
	MutantLogic = MutantLogic,
	QuestLogic = QuestLogic,
	EggLogic = EggLogic,
	TeamLogic = TeamLogic,
	GearLogic = GearLogic,
	RarityConfig = RarityConfig,
	BiomeConfig = BiomeConfig,
	CombatConfig = CombatConfig,
	EquipmentConfig = EquipmentConfig,
	EnchantmentConfig = EnchantmentConfig,
	ProgressionConfig = ProgressionConfig,
	EconomyConfig = EconomyConfig,
	QuestConfig = QuestConfig,
	EggConfig = EggConfig,
	MutantConfig = MutantConfig,
	SpeciesConfig = SpeciesConfig,
}

local function makeId(): string
	return HttpService:GenerateGUID(false)
end

local function createDefault(): any
	return DataSchema.createDefault(STARTER, makeId, os.time())
end

-- Runs on every load: upgrade old saves, fill missing fields, fix impossible states.
-- The steps live in Data/LoadPipeline.luau (tests/DataSchema.spec.luau runs the same function).
local function prepare(data: any): any
	local _, fixes = LoadPipeline.run(data, PIPELINE_DEPS, createDefault)
	local parts = {}
	for step, count in fixes do
		if count > 0 then
			table.insert(parts, string.format("%s=%d", step, count))
		end
	end
	if #parts > 0 then
		table.sort(parts)
		warn("[PlayerDataService] repaired: " .. table.concat(parts, ", "))
	end
	return data
end

local function keyFor(player: Player): string
	return "Player_" .. tostring(player.UserId)
end

function PlayerDataService:Init()
	local adapter: any
	local cfg = GameConfig.Data
	if RunService:IsStudio() and cfg.UseMockInStudio then
		adapter = MockStore.new()
		usingMock = true
		print("[PlayerDataService] Studio: using in-memory MockStore (data resets every test).")
	else
		local real, err = DataStoreAdapter.new(cfg.DataStoreName)
		if real then
			adapter = real
		else
			adapter = MockStore.new()
			usingMock = true
			warn("[PlayerDataService] DataStores unavailable, progress will NOT be saved: " .. tostring(err))
		end
	end
	local jobId = if game.JobId ~= "" then game.JobId else ("Studio-" .. makeId())
	store = ProfileStore.new({
		adapter = adapter,
		jobId = jobId,
		now = function(): number
			return os.time()
		end,
		wait = function(seconds: number)
			task.wait(seconds)
		end,
		config = cfg,
		createDefault = createDefault,
		prepare = prepare,
		log = warn,
	})
end

local function applyStudioDebug(data: any)
	if not RunService:IsStudio() then
		return
	end
	local debugCfg = GameConfig.Debug
	if debugCfg.StudioStartingCoins then
		data.Coins = math.max(data.Coins, debugCfg.StudioStartingCoins)
	end
	if debugCfg.StudioStartingLevel then
		data.Level = math.min(ProgressionConfig.MaxLevel, math.max(data.Level, debugCfg.StudioStartingLevel))
	end
	if debugCfg.StudioGrantAllBackpacks then
		for _, backpackId in EquipmentConfig.BackpackOrder do
			data.Equipment.OwnedBackpacks[backpackId] = true
		end
	end
	if debugCfg.StudioStartingEnchantments then
		for _, typeId in EnchantmentConfig.TypeOrder do
			EnchantLogic.grant(data, typeId, 1, makeId, os.time(), EnchantmentConfig, "StudioDebug")
		end
	end
end

local function onPlayerAdded(player: Player)
	if profiles[player] or loading[player] or shuttingDown then
		return
	end
	loading[player] = true
	local key = keyFor(player)
	local ok, result = store:load(key)
	loading[player] = nil

	if not ok then
		warn(string.format("[PlayerDataService] could not load %s (%s)", player.Name, tostring(result)))
		if player.Parent == Players then
			local message = if result == "Locked"
				then "Your data is still being saved on another server. Please wait a minute and rejoin."
				else "Roblox data servers are having problems. Your progress is safe - please rejoin later."
			player:Kick(message)
		end
		return
	end

	if player.Parent ~= Players then
		-- Left while loading: give the lock back without changing anything.
		store:save(key, result, true)
		return
	end

	applyStudioDebug(result)
	-- Ready is set BEFORE firing so handlers can use GetData(). Handlers run synchronously, so no
	-- loop elsewhere can touch this player until they have all finished.
	local profile: Profile = { Player = player, Key = key, Data = result, Ready = true, Releasing = false }
	profiles[player] = profile
	PlayerDataService.PlayerReady:Fire(player, result)
	PlayerDataService:MarkDirty(player)
	if usingMock and not RunService:IsStudio() then
		RemoteService:Notify(
			player,
			"Saving is unavailable right now. Progress from this session may be lost.",
			"Warning"
		)
	end
	if player.Parent == Players then
		player:LoadCharacterAsync()
	end
end

-- Final save for a leaving player. Safe to call more than once.
local function release(player: Player)
	local profile = profiles[player]
	if not profile or profile.Releasing then
		return
	end
	profile.Releasing = true
	activeReleases += 1
	PlayerDataService.PlayerLeaving:Fire(player, profile.Data)
	local ok, reason = store:save(profile.Key, profile.Data, true)
	if not ok then
		warn(string.format("[PlayerDataService] final save failed for %s: %s", player.Name, reason))
	end
	profiles[player] = nil
	dirty[player] = nil
	activeReleases -= 1
end

local function autosaveLoop()
	while true do
		task.wait(GameConfig.Data.AutosaveSeconds)
		local list = {}
		for _, profile in profiles do
			table.insert(list, profile)
		end
		local gap = math.min(2, GameConfig.Data.AutosaveSeconds / math.max(1, #list) / 2)
		for _, profile in list do
			if profile.Ready and not profile.Releasing and profiles[profile.Player] == profile then
				local ok, reason = store:save(profile.Key, profile.Data, false)
				if not ok and reason == "LockLost" and profile.Player.Parent == Players then
					profile.Releasing = true -- stop using this copy of the data
					profile.Player:Kick("Your data was opened on another server. Please rejoin.")
				end
				task.wait(gap) -- spread saves out to respect DataStore limits
			end
		end
	end
end

local SYNC_INTERVAL = 0.2
local syncTimer = 0

local function flushDirty(dt: number)
	syncTimer += dt
	if syncTimer < SYNC_INTERVAL then
		return
	end
	syncTimer = 0
	for player in dirty do
		dirty[player] = nil
		local profile = profiles[player]
		if profile and profile.Ready and not profile.Releasing then
			RemoteService:Fire("DataSync", player, SnapshotBuilder.build(profile.Data))
		end
	end
end

function PlayerDataService:Start()
	RemoteService:OnEvent("RequestSync", function(player: Player)
		PlayerDataService:MarkDirty(player)
	end)
	Players.PlayerRemoving:Connect(release)
	RunService.Heartbeat:Connect(flushDirty)
	task.spawn(autosaveLoop)
	game:BindToClose(function()
		shuttingDown = true
		for player in profiles do
			task.spawn(release, player)
		end
		local deadline = os.clock() + GameConfig.Data.ShutdownTimeoutSeconds
		while (next(profiles) ~= nil or activeReleases > 0) and os.clock() < deadline do
			task.wait(0.25)
		end
	end)
end

-- Called by Main once every service has started.
function PlayerDataService:BeginAcceptingPlayers()
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
end

-- Returns the player's live data table, or nil if not loaded / leaving. ALWAYS check for nil.
function PlayerDataService:GetData(player: Player): any?
	local profile = profiles[player]
	if profile and profile.Ready and not profile.Releasing then
		return profile.Data
	end
	return nil
end

-- Players whose data is loaded and usable.
function PlayerDataService:GetReadyPlayers(): { Player }
	local list = {}
	for player, profile in profiles do
		if profile.Ready and not profile.Releasing then
			table.insert(list, player)
		end
	end
	return list
end

-- Schedules a UI update for this player (batched, at most 5 per second).
function PlayerDataService:MarkDirty(player: Player)
	if profiles[player] then
		dirty[player] = true
	end
end

--[[
	Saves this player's data now and returns whether the save succeeded. YIELDS (DataStore call).
	Used by receipt processing: a purchase is only reported as granted once it is saved.
]]
function PlayerDataService:SaveNow(player: Player): boolean
	local profile = profiles[player]
	if not profile or not profile.Ready or profile.Releasing then
		return false
	end
	local ok, reason = store:save(profile.Key, profile.Data, false)
	if not ok then
		warn(string.format("[PlayerDataService] save for %s failed: %s", player.Name, reason))
	end
	return ok
end

-- True when data is held in memory only (Studio mock store, or DataStores unavailable).
function PlayerDataService:IsUsingMockStore(): boolean
	return usingMock
end

function PlayerDataService:MakeId(): string
	return makeId()
end

return PlayerDataService
