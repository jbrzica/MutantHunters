--!strict
--[[
	Client entry point
	==================
	Starts every client controller in a fixed order. Controllers never require each other;
	they share data through ClientState (signals + latest snapshot).

	Client code is for DISPLAY and INPUT only. The server validates every request.
]]

local Client = script.Parent

local ClientState = require(Client.ClientState)
local Controllers = Client.Controllers

local ORDER = {
	"HUDController",
	"FieldDeckController",
	"InventoryController",
	"CombatController",
	"InputController",
	"EffectsController",
	"LabController",
	"JournalController",
	"CompanionController",
	"CampusDisplayController",
	"WildlifeController",
	"LabPresentationController",
	"ArenaController",
	"BossBarController",
	"EventController",
	"MetaController",
	"CodexController",
	"AtmosphereController",
	"LandscapeController",
}

for _, name in ORDER do
	local module = require(Controllers:WaitForChild(name)) :: any
	local ok, err = pcall(module.Start)
	if not ok then
		warn("[Client] " .. name .. " failed to start: " .. tostring(err))
	end
end

-- Connect to server data last, so every controller is already listening.
ClientState.Start()
