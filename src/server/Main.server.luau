--!strict
--[[
	Main (server bootstrap)
	=======================
	Starts every server service in a fixed order.

	Each service is a ModuleScript in ./Services that may have:
	  :Init()  - set up its own state. Must NOT call other services.
	  :Start() - connect events, start loops. May call services that come EARLIER in ORDER.

	A service may only require() services that appear EARLIER in this list. This keeps the
	dependency graph one-directional (no circular requires). See ARCHITECTURE.md.
]]

local Services = script.Parent:WaitForChild("Services")

local ORDER = {
	"RemoteService", -- remotes, rate limiting, notifications
	"PlayerDataService", -- loading/saving player data, PlayerReady / PlayerLeaving signals
	"MapService", -- builds the greybox map
	"ZoneService", -- which zone each player is in (safe / danger)
	"EconomyService", -- coins
	"ProgressionService", -- XP, levels, tier access
	"BaseService", -- laboratory ownership, doors, access control
	"MutantService", -- mutant displays, placement, passive income, selling
	"ResearchService", -- scientists researching stored capsules
	"CombatStateService", -- PvE combat tags (deploy/recall, gear lock), carried count. No open-world PvP.
	"EquipmentService", -- backpacks (capacity) and enchantments
	"CapsuleService", -- world capsules: spawn, pickup, carry, drop, deposit
	"CombatService", -- health, weapons, damage, respawn
	"InventoryService", -- shop, armor, weapon upgrades, consumables, loot selling
	"EnemyService", -- NPC enemies and the boss
	"QuestService", -- cave storyline: NPCs, quests, parkour, shortcuts, story gates, eggs
	"CompanionService", -- mutant team deploy/recall and its PvE damage/heal/guard (one scheduler)
	"ArenaService", -- ranked 1v1 turn-based mutant arena (the only PvP) + practice bot
	"EventService", -- server events (outbreak, breach, capsule storm, exiled signal, toxic night)
	"PlayerMetaService", -- tutorial tracker and player settings
	"MonetizationService", -- developer products / game passes (disabled until real ids exist)
	"DevService", -- Studio-only developer commands (mock data store only)
}

local loaded: { [string]: any } = {}

for _, name in ORDER do
	local moduleScript = Services:FindFirstChild(name)
	assert(moduleScript and moduleScript:IsA("ModuleScript"), "Missing service module: " .. name)
	loaded[name] = require(moduleScript) :: any
end

for _, name in ORDER do
	local service = loaded[name]
	local init: (any) -> () = service.Init
	if init then
		init(service)
	end
end

for _, name in ORDER do
	local service = loaded[name]
	local start: (any) -> () = service.Start
	if start then
		start(service)
	end
end

-- Only now start loading players, so every service is listening for PlayerReady.
loaded.PlayerDataService:BeginAcceptingPlayers()

print(string.format("[Mutant Hunters] Server started with %d services", #ORDER))
