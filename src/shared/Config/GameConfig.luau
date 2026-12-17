--!strict
--[[
	GameConfig
	==========
	General settings that don't belong to one system.
]]

local GameConfig = {}

-- Server capacity lives in MapLayout.MaxPlayers (16 since v0.3), next to the lab plots it controls.

-- Interaction distances (studs). The server re-checks these; a little tolerance is added for lag.
GameConfig.PickupDistance = 10
GameConfig.DepositDistance = 12
GameConfig.StationDistance = 16 -- shop, sell station, scientist stall
GameConfig.DistanceTolerance = 4

-- Capsules
-- How many capsules you can carry comes from your equipped BACKPACK (EquipmentConfig.Backpacks).
-- This is only the fallback if the backpack data is somehow missing (never more than the starter).
GameConfig.FallbackCarryCapacity = 1
GameConfig.CarryWalkSpeedMultiplier = 0.85 -- carrying any capsules slows you down (same for 1 or 10)
GameConfig.DropSpreadStuds = 3 -- several capsules dropped at once are spread in a circle this wide
GameConfig.VoluntaryDropPickupCooldown = 2 -- seconds before you can pick up a capsule you just dropped
GameConfig.DroppedCapsuleDespawnSeconds = 180 -- dropped capsules disappear after this long
-- v4 recovery cache: on death your carried capsules drop where you fell, reserved for YOU only.
GameConfig.RecoveryCacheSeconds = 90 -- then the cache despawns (no griefing: nobody else can take it)
GameConfig.VoluntaryDropReserveSeconds = 90 -- a capsule you drop on purpose is yours this long, then anyone may take it
GameConfig.CarrierMaxSpeedTolerance = 1.6 -- anti-teleport: carriers may move at most WalkSpeed * this
GameConfig.CarrierSpeedSlackStuds = 12 -- extra studs allowed per check (for lag spikes / knockback)
GameConfig.CapsulePromptHoldSeconds = 0.4

-- Zone checks run this often (seconds). 0.2 is cheap for 12 players.
GameConfig.ZoneCheckInterval = 0.2

-- Data persistence
GameConfig.Data = {
	DataStoreName = "MutantHunters_PlayerData_v1",
	-- In Roblox Studio, use an in-memory fake DataStore (data resets every test). Set to false to test
	-- real saving in Studio (requires Game Settings > Security > "Enable Studio Access to API Services").
	UseMockInStudio = true,
	AutosaveSeconds = 60,
	SessionLockTimeoutSeconds = 300, -- a lock older than this is considered abandoned (crashed server)
	LoadAttempts = 6,
	LoadRetryDelaySeconds = 5,
	SaveAttempts = 4,
	ShutdownTimeoutSeconds = 25,
}

-- Remote rate limits: Capacity = burst size, PerSecond = refill rate.
GameConfig.RateLimits = {
	Default = { Capacity = 6, PerSecond = 3 },
	Attack = { Capacity = 8, PerSecond = 6 },
	RequestSync = { Capacity = 2, PerSecond = 0.5 },
	QuestAction = { Capacity = 4, PerSecond = 1 },
	OpenEgg = { Capacity = 3, PerSecond = 1 },
	ArenaQueue = { Capacity = 3, PerSecond = 0.5 },
	ArenaAction = { Capacity = 4, PerSecond = 2 },
	ArenaOpen = { Capacity = 3, PerSecond = 1 },
	SaveSettings = { Capacity = 3, PerSecond = 0.5 },
	TutorialAction = { Capacity = 2, PerSecond = 0.5 },
	BuyProduct = { Capacity = 2, PerSecond = 0.5 },
	BuyPass = { Capacity = 2, PerSecond = 0.5 },
	DevMockPurchase = { Capacity = 2, PerSecond = 0.5 },
	DevCommand = { Capacity = 4, PerSecond = 1 },
} :: { [string]: { Capacity: number, PerSecond: number } }

-- Debug / testing helpers. NEVER enable these in a published game.
GameConfig.Debug = {
	-- Opt-in from DEV, gated by Studio + an in-memory profile.
	SurveySpeed = 192,
	SurveyJumpPower = 210,
	LogRemoteRejections = true, -- prints why the server rejected a request (useful while developing)
	StudioStartingCoins = nil :: number?, -- e.g. 100000 to test shops in Studio (Studio only)
	StudioStartingLevel = nil :: number?, -- e.g. 6 to test PvP in Studio (Studio only)
	StudioGrantAllBackpacks = false, -- true = own every backpack (Studio only, for testing the UI/capacity)
	StudioStartingEnchantments = false, -- true = get one of every enchantment at level I (Studio only)
}

return GameConfig
