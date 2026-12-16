--!strict
--[[
	BaseService
	===========
	Laboratory ownership and access control.

	  - Each player gets ONE lab when their data loads (lowest free number). A lab can never have two
	    owners: assignment checks and sets ownership in one step with no yielding.
	  - The owner's name is shown on the sign above the door, and the player gets the attribute
	    "LabIndex" so their client can highlight it.
	  - Owners arrive on the promenade in generated worlds, then respawn inside their lab.
	  - Doors: closed = only the owner may be inside; open = anyone may visit.
	    The door part blocks walking, but exploiters can walk through walls, so the SERVER also
	    checks positions and teleports unauthorized players out (this is the real protection).
	  - When the owner leaves, the lab is reset for the next player. Their mutants, scientists and
	    capsules are NOT lost: they live in saved data and come back in whichever lab they get next.

	Signals: LabAssigned(player, labIndex), LabReleased(player, labIndex)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Signal = require(Shared.Util.Signal)
local Cleaner = require(Shared.Util.Cleaner)
local GameConfig = require(Shared.Config.GameConfig)
local MapLayout = require(Shared.Config.MapLayout)
local LabLogic = require(Shared.Logic.LabLogic)

local PlayerDataService = require(script.Parent.PlayerDataService)
local RemoteService = require(script.Parent.RemoteService)
local MapService = require(script.Parent.MapService)
local ZoneService = require(script.Parent.ZoneService)

local BaseService = {}

BaseService.LabAssigned = Signal.new()
BaseService.LabReleased = Signal.new()

type LabState = { Owner: Player?, DoorOpen: boolean }

local labs: { [number]: LabState } = {}
local ownerToLab: { [Player]: number } = {}
local cleaners: { [Player]: Cleaner.Cleaner } = {}

local DOOR_CLOSED_COLOR = Color3.fromRGB(220, 60, 60)
local DOOR_OPEN_COLOR = Color3.fromRGB(60, 220, 100)

local function setDoorVisual(index: number)
	local refs = MapService:GetLab(index)
	local state = labs[index]
	if not refs then
		return
	end
	local open = state.DoorOpen
	refs.Door.CanCollide = not open
	refs.Door.Transparency = if open then 0.85 else 0.2
	refs.Door.Color = if open then DOOR_OPEN_COLOR else DOOR_CLOSED_COLOR
	refs.Door:SetAttribute("Open", open)
	refs.DoorPrompt.ActionText = if open then "Close Door" else "Open Door"
end

local function canAccess(player: Player, index: number): boolean
	local state = labs[index]
	if not state or not state.Owner then
		return false
	end
	return state.Owner == player or state.DoorOpen
end

local function eject(player: Player, index: number)
	local refs = MapService:GetLab(index)
	local character = player.Character
	if refs and character then
		character:PivotTo(CFrame.new(refs.EntrancePosition))
		ZoneService:Refresh(player)
		RemoteService:Notify(player, "That laboratory is closed to visitors.", "Warning")
	end
end

local function sweepLab(index: number)
	for _, player in ZoneService:GetPlayersInLab(index) do
		if not canAccess(player, index) then
			eject(player, index)
		end
	end
end

local function placeHunter(player: Player, character: Model, arrival: boolean)
	local index = ownerToLab[player]
	if not index then
		return
	end
	local root = character:WaitForChild("HumanoidRootPart", 5)
	if not root then
		return
	end
	task.wait() -- let Roblox finish placing the character at the hub spawn first
	local refs = MapService:GetLab(index)
	if refs and character.Parent and ownerToLab[player] == index then
		if arrival then
			-- Four lanes keep simultaneous arrivals from stacking up on one point.
			local lanes = { -1.5, 1.5, -4.5, 4.5 }
			local offset = lanes[1 + (index - 1) % 4]
			local row = math.floor((index - 1) / 4)
			character:PivotTo(MapService:GetRefs().HubSpawn.CFrame * CFrame.new(offset, 3, row * 4))
			character:SetAttribute("CampusArrival", true)
		else
			character:PivotTo(refs.Spawn.CFrame + Vector3.new(0, 4, 0))
		end
		ZoneService:Refresh(player)
	end
end

local function assign(player: Player)
	if ownerToLab[player] then
		return
	end
	-- Find and claim a free lab in one step (no yields between check and claim).
	local chosen = LabLogic.pickFreeLab(MapLayout.Lab.Count, function(index: number): boolean
		return labs[index].Owner ~= nil
	end)
	if not chosen then
		RemoteService:Notify(player, "All laboratories are taken. You can still explore.", "Warning")
		return
	end
	local index = chosen :: number
	labs[index].Owner = player
	labs[index].DoorOpen = false
	ownerToLab[player] = index
	player:SetAttribute("LabIndex", index)

	local refs = MapService:GetLab(index)
	if refs then
		refs.SignLabel.Text = string.upper(player.DisplayName) .. "'S LAB"
		refs.Model:SetAttribute("OwnerUserId", player.UserId)
	end
	setDoorVisual(index)
	sweepLab(index)

	local cleaner = Cleaner.new()
	cleaners[player] = cleaner
	local arrival = MapService:GetRefs().Mode == "Generated"
	cleaner:Add(player.CharacterAdded:Connect(function(character)
		local first = arrival
		arrival = false
		placeHunter(player, character, first)
	end))
	BaseService.LabAssigned:Fire(player, index)
end

local function release(player: Player)
	local index = ownerToLab[player]
	local cleaner = cleaners[player]
	if cleaner then
		cleaner:Clean()
		cleaners[player] = nil
	end
	if not index then
		return
	end
	ownerToLab[player] = nil
	labs[index].Owner = nil
	labs[index].DoorOpen = false
	local refs = MapService:GetLab(index)
	if refs then
		refs.SignLabel.Text = "LAB " .. index .. " - AVAILABLE"
		refs.Model:SetAttribute("OwnerUserId", nil)
		if refs.Model:HasTag("MH_ResearchLab") then
			refs.Model:SetAttribute("UpgradeLevel", nil)
			refs.StorageLabel.Text = "Storage"
			for i, bench in refs.Benches do
				bench:SetAttribute("ResearchPhase", nil)
				bench:SetAttribute("SampleRarity", nil)
				refs.BenchLabels[i].Text = "Empty bench"
			end
		end
	end
	setDoorVisual(index)
	BaseService.LabReleased:Fire(player, index)
	sweepLab(index) -- visitors are sent out of an unowned lab
end

local function toggleDoor(player: Player)
	local index = ownerToLab[player]
	if not index then
		return
	end
	labs[index].DoorOpen = not labs[index].DoorOpen
	setDoorVisual(index)
	RemoteService:Notify(
		player,
		if labs[index].DoorOpen then "Lab door OPEN: visitors can enter." else "Lab door CLOSED: visitors removed.",
		"Info"
	)
	if not labs[index].DoorOpen then
		sweepLab(index)
	end
end

function BaseService:Init()
	for index = 1, MapLayout.Lab.Count do
		labs[index] = { Owner = nil, DoorOpen = false }
	end
end

function BaseService:Start()
	PlayerDataService.PlayerReady:Connect(assign)
	PlayerDataService.PlayerLeaving:Connect(release)
	-- Safety net: if a player somehow leaves without PlayerLeaving (e.g. data never loaded)
	Players.PlayerRemoving:Connect(function(player)
		if ownerToLab[player] then
			release(player)
		end
	end)

	for index = 1, MapLayout.Lab.Count do
		local refs = MapService:GetLab(index)
		if refs then
			setDoorVisual(index)
			refs.DoorPrompt.Triggered:Connect(function(player: Player)
				if labs[index].Owner ~= player then
					RemoteService:Notify(player, "Only the owner can use this door.", "Warning")
					return
				end
				local character = player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart")
				if not root or not root:IsA("BasePart") then
					return
				end
				if (root.Position - refs.DoorPanel.Position).Magnitude > 8 + GameConfig.DistanceTolerance then
					RemoteService:Reject(player, "DoorPrompt", "too far")
					return
				end
				toggleDoor(player)
			end)
		end
	end

	-- HUD button version (works from anywhere; it only controls your own door)
	RemoteService:OnEvent("ToggleLabDoor", function(player: Player)
		toggleDoor(player)
	end)

	ZoneService.ZoneChanged:Connect(function(player: Player, zone: any)
		if zone.LabIndex and not canAccess(player, zone.LabIndex) then
			eject(player, zone.LabIndex)
		end
	end)

	-- Slow sweep catches anything the events miss (players standing still while a door closes, etc.)
	task.spawn(function()
		while true do
			task.wait(1)
			for index = 1, MapLayout.Lab.Count do
				sweepLab(index)
			end
		end
	end)
end

function BaseService:GetLabIndex(player: Player): number?
	return ownerToLab[player]
end

function BaseService:GetLabRefs(player: Player): any?
	local index = ownerToLab[player]
	return if index then MapService:GetLab(index) else nil
end

function BaseService:GetOwner(index: number): Player?
	local state = labs[index]
	return if state then state.Owner else nil
end

return BaseService
