--!strict
--[[
	GameConfig
	==========
	General settings that don't belong to one system.
]]

local GameConfig = {}

GameConfig.MaxPlayers = 12 -- also set "Max Players" in Game Settings > Places on the Roblox website

-- Interaction distances (studs). The server re-checks these; a little tolerance is added for lag.
GameConfig.PickupDistance = 10
GameConfig.DepositDistance = 12
GameConfig.StationDistance = 16 -- shop, sell station, scientist stall
GameConfig.DistanceTolerance = 4

-- Capsules
GameConfig.MaxCarriedCapsules = 1
GameConfig.CarryWalkSpeedMultiplier = 0.85 -- carrying a capsule slows you down
GameConfig.VoluntaryDropPickupCooldown = 2 -- seconds before you can pick up a capsule you just dropped
GameConfig.DroppedCapsuleDespawnSeconds = 180 -- dropped capsules disappear after this long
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
} :: { [string]: { Capacity: number, PerSecond: number } }

-- Debug / testing helpers. NEVER enable these in a published game.
GameConfig.Debug = {
	LogRemoteRejections = true, -- prints why the server rejected a request (useful while developing)
	StudioStartingCoins = nil :: number?, -- e.g. 100000 to test shops in Studio (Studio only)
	StudioStartingLevel = nil :: number?, -- e.g. 6 to test PvP in Studio (Studio only)
}

return GameConfig
