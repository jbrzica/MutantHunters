--!strict
--[[
	ZoneService
	===========
	Tracks which zone every player is in, on the SERVER (clients can't lie about it).
	Zones are axis-aligned boxes, checked in this order (first match wins):
	  1. the 16 laboratories (from the lab plot markers, MapBuilder)
	  2. authored MH_Zone override boxes (optional, placed in Studio)
	  3. WorldLogic.buildZones: Hub (safe), cave gated areas, cave layers, boss arenas, extra zones,
	     reserved areas, then tier regions C, B, A (deeper regions are checked first)

	Other services use:
	  ZoneService:GetZone(player)       -> zone box table ({ Name, Safe, Tier, ... }) or nil
	  ZoneService:IsInSafeZone(player)  -> boolean
	  ZoneService.ZoneChanged           -> Signal(player, newZone, oldZone)

	For the client UI, the player gets attributes "Zone" (name), "InSafeZone" (bool), "Region"
	("A"/"B"/"C" or "") and "CaveLayer" (0 = not in the cave).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Signal = require(Shared.Util.Signal)
local MapLayout = require(Shared.Config.MapLayout)
local WorldConfig = require(Shared.Config.WorldConfig)
local CaveConfig = require(Shared.Config.CaveConfig)
local GameConfig = require(Shared.Config.GameConfig)
local ZoneMath = require(Shared.Logic.ZoneMath)
local WorldLogic = require(Shared.Logic.WorldLogic)

local MapService = require(script.Parent.MapService)

local ZoneService = {}

ZoneService.ZoneChanged = Signal.new()

local boxes: { any } = {}
local current: { [Player]: any } = {}
local lastPositions: { [Player]: Vector3 } = {}

function ZoneService:Init() end

-- Zone boxes come from the map (lab plot markers), so they are built in Start, after MapService:Init.
local function buildBoxes()
	local refs = MapService:GetRefs()
	for i, lab in refs.Labs do
		local box: any = table.clone(lab.ZoneBox)
		box.LabIndex = i
		table.insert(boxes, box)
	end
	for _, box in refs.ZoneOverrides do
		table.insert(boxes, box)
	end
	for _, box in WorldLogic.buildZones(MapLayout.HubZone, WorldConfig, CaveConfig) do
		table.insert(boxes, box)
	end
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	if not character then
		return nil
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function update(player: Player)
	local root = rootOf(player)
	if not root then
		return
	end
	local p = root.Position
	lastPositions[player] = p
	local zone = ZoneMath.findZone(p.X, p.Y, p.Z, boxes, MapLayout.WildernessZone)
	local old = current[player]
	if old ~= zone then
		current[player] = zone
		player:SetAttribute("Zone", zone.Name)
		player:SetAttribute("InSafeZone", zone.Safe)
		player:SetAttribute("Region", zone.Region or "")
		player:SetAttribute("CaveLayer", zone.CaveLayer or 0)
		ZoneService.ZoneChanged:Fire(player, zone, old)
	end
end

function ZoneService:Start()
	buildBoxes()
	Players.PlayerRemoving:Connect(function(player)
		current[player] = nil
		lastPositions[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(GameConfig.ZoneCheckInterval)
			for _, player in Players:GetPlayers() do
				update(player)
			end
		end
	end)
end

-- Re-check a player's zone right now (e.g. right after teleporting them).
function ZoneService:Refresh(player: Player)
	update(player)
end

function ZoneService:GetZone(player: Player): any?
	return current[player]
end

-- Players with no zone yet (just spawned) count as SAFE, so nobody is attacked before the first check.
function ZoneService:IsInSafeZone(player: Player): boolean
	local zone = current[player]
	return zone == nil or zone.Safe == true
end

-- Position from the most recent zone check (useful when the character is already gone).
function ZoneService:GetLastPosition(player: Player): Vector3?
	return lastPositions[player]
end

-- The zone box that contains a position (for checking where something would be dropped).
function ZoneService:GetZoneAt(position: Vector3): any
	return ZoneMath.findZone(position.X, position.Y, position.Z, boxes, MapLayout.WildernessZone)
end

-- Players currently inside lab number `index`.
function ZoneService:GetPlayersInLab(index: number): { Player }
	local list = {}
	for player, zone in current do
		if zone.LabIndex == index then
			table.insert(list, player)
		end
	end
	return list
end

return ZoneService
