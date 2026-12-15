--!strict
--[[
	CombatController
	================
	When you click/tap with a weapon equipped, this sends ONE thing to the server:
	  Attack(weaponId, aimDirection)

	The server decides everything else: cooldown, range, who was hit, damage, PvP rules.
	The client only adds its own small cooldown so it doesn't spam requests.

	Aiming:
	  * PC: the ray under the mouse cursor.
	  * Touch: the ray under the last tap; otherwise the centre of the screen.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Util.Net)
local CombatConfig = require(Shared.Config.CombatConfig)

local player = Players.LocalPlayer

local CombatController = {}

local lastAttack: { [string]: number } = {}
local lastAnyTime, lastAnyCooldown = 0, 0 -- matches the server's shared cross-weapon gate
local lastPointer: Vector2? = nil
local lastPointerTime = 0

local function aimPoint(): Vector3?
	local camera = workspace.CurrentCamera
	if not camera then
		return nil
	end
	local screenPoint: Vector2
	if UserInputService.MouseEnabled and not UserInputService.TouchEnabled then
		screenPoint = UserInputService:GetMouseLocation()
		local ray = camera:ViewportPointToRay(screenPoint.X, screenPoint.Y)
		return CombatController.castFrom(ray)
	end
	if lastPointer and os.clock() - lastPointerTime < 0.5 then
		screenPoint = lastPointer
		-- Touch/mouse InputObject positions are relative to the area below the top bar inset.
		local ray = camera:ScreenPointToRay(screenPoint.X, screenPoint.Y)
		return CombatController.castFrom(ray)
	end
	local size = camera.ViewportSize
	local ray = camera:ViewportPointToRay(size.X / 2, size.Y / 2)
	return CombatController.castFrom(ray)
end

function CombatController.castFrom(ray: Ray): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude: { Instance } = {}
	if player.Character then
		table.insert(exclude, player.Character)
	end
	params.FilterDescendantsInstances = exclude
	local result = workspace:Raycast(ray.Origin, ray.Direction * 500, params)
	return if result then result.Position else ray.Origin + ray.Direction * 500
end

local function onActivated(tool: Tool)
	local weaponId = tool:GetAttribute("WeaponId")
	if type(weaponId) ~= "string" then
		return
	end
	local weapon = CombatConfig.Weapons[weaponId]
	if not weapon then
		return
	end
	local now = os.clock()
	if now - (lastAttack[weaponId] or 0) < weapon.Cooldown or now - lastAnyTime < lastAnyCooldown then
		return
	end
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	local point = aimPoint()
	if not (head and head:IsA("BasePart") and point) then
		return
	end
	local direction = point - head.Position
	if direction.Magnitude < 0.01 then
		return
	end
	lastAttack[weaponId] = now
	lastAnyTime, lastAnyCooldown = now, weapon.Cooldown
	Net.get("Attack"):FireServer(weaponId, direction.Unit)
end

local function watchTool(tool: Instance)
	if tool:IsA("Tool") and tool:GetAttribute("WeaponId") ~= nil and not tool:GetAttribute("ClientHooked") then
		tool:SetAttribute("ClientHooked", true) -- local only, prevents double connections
		tool.Activated:Connect(function()
			onActivated(tool)
		end)
	end
end

local function onCharacter(character: Model)
	character.ChildAdded:Connect(watchTool)
	for _, child in character:GetChildren() do
		watchTool(child)
	end
end

function CombatController.Start()
	UserInputService.InputBegan:Connect(function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1
		then
			lastPointer = Vector2.new(input.Position.X, input.Position.Y)
			lastPointerTime = os.clock()
		end
	end)
	local backpack = player:WaitForChild("Backpack")
	backpack.ChildAdded:Connect(watchTool)
	player.CharacterAdded:Connect(function(character: Model)
		onCharacter(character)
		local newBackpack = player:WaitForChild("Backpack")
		newBackpack.ChildAdded:Connect(watchTool)
		for _, child in newBackpack:GetChildren() do
			watchTool(child)
		end
	end)
	if player.Character then
		onCharacter(player.Character)
	end
	for _, child in backpack:GetChildren() do
		watchTool(child)
	end
end

return CombatController
