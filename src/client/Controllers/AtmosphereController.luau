--!strict
--[[
	AtmosphereController
	====================
	Gives every zone its own air: a LOCAL Atmosphere and ColorCorrectionEffect (created by this
	client inside Lighting, so they never replicate) that fade to BiomeConfig.Atmosphere[tier] when
	the player's "Zone" attribute changes. Safe zones and the hub use entry 0.
	It does not touch Lighting.ClockTime / Ambient: the server's Toxic Night event owns those.
	With Settings > Reduced motion the change is instant instead of a 2 s fade.
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BiomeConfig = require(Shared.Config.BiomeConfig)

local player = Players.LocalPlayer

local AtmosphereController = {}

local atmosphere: Atmosphere
local grading: ColorCorrectionEffect
local currentKey = -1

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

-- Smaller windows need the full field of view. Studio can resize its viewport
-- several times while a place loads, even when the player is standing still.
local function fieldOfView(view: Vector2, original: number): number
	if view.X < 900 or view.Y < 540 or math.abs(original - 70) > 0.01 then
		return original
	end
	local wide = math.clamp((view.X / view.Y - 1.53) / 0.57, 0, 1)
	return original - 9 * wide
end

local function frameArrival(character: Model)
	-- The server marks just the first spawn in the generated campus.
	for _ = 1, 50 do
		if character:GetAttribute("CampusArrival") then
			break
		end
		task.wait(0.1)
	end
	if not character:GetAttribute("CampusArrival") then
		return
	end
	if not game:IsLoaded() then
		game.Loaded:Wait()
	end
	local render = game:GetService("RunService").RenderStepped
	for _ = 1, 5 do
		render:Wait()
	end

	local camera = workspace.CurrentCamera
	local root = character:FindFirstChild("HumanoidRootPart")
	local human = character:FindFirstChildOfClass("Humanoid")
	if
		not camera
		or not root
		or not root:IsA("BasePart")
		or not human
		or player.Character ~= character
		or (root.Position - Vector3.new(0, 3, 46)).Magnitude >= 12
		or human.Health <= 0
		or camera.CameraSubject ~= human
		or human.CameraOffset.Magnitude > 0.01
		or human.MoveDirection.Magnitude > 0
		or camera.CameraType ~= Enum.CameraType.Custom
		or player:GetAttribute("ReducedMotion") == true
		or game:GetService("VRService").VREnabled
	then
		return
	end

	local point, offset = root.Position, Vector3.new(1.45, 1.44, 0)
	local original = camera.FieldOfView
	local lens = fieldOfView(camera.ViewportSize, original)
	camera.CFrame = CFrame.lookAt(point + Vector3.new(1.45, 2, 12), point + Vector3.new(1.45, 6.7, -42))
	human.CameraOffset = offset
	camera.FieldOfView = lens
	-- Wait for CameraModule to update Focus after the one-time change to CFrame.
	render:Wait()
	local zoom = (camera.Focus.Position - camera.CFrame.Position).Magnitude
	while
		character.Parent
		and root.Parent
		and human.Health > 0
		and workspace.CurrentCamera == camera
		and camera.CameraSubject == human
		and camera.CameraType == Enum.CameraType.Custom
	do
		local distance = (camera.Focus.Position - camera.CFrame.Position).Magnitude
		if
			player:GetAttribute("ReducedMotion") == true
			or human.MoveDirection.Magnitude > 0.01
			or (point - root.Position).Magnitude > 4
			or distance < 6
			or math.abs(distance - zoom) > 1
			or camera.CFrame.LookVector.Z > -0.75
			or (human.CameraOffset - offset).Magnitude > 0.01
			or math.abs(camera.FieldOfView - lens) > 0.01
		then
			break
		end
		local target = fieldOfView(camera.ViewportSize, original)
		if target ~= lens then
			lens = target
			camera.FieldOfView = lens
		end
		task.wait(0.08)
	end

	local smooth = player:GetAttribute("ReducedMotion") ~= true
		and workspace.CurrentCamera == camera
		and camera.CameraSubject == human
		and camera.CameraType == Enum.CameraType.Custom
	local ease = TweenInfo.new(if smooth then 0.42 else 0)
	-- Don't undo a change already made by another controller.
	if camera.Parent and original ~= lens and math.abs(camera.FieldOfView - lens) < 0.01 then
		TweenService:Create(camera, ease, { FieldOfView = original }):Play()
	end
	if human.Parent and (human.CameraOffset - offset).Magnitude < 0.01 then
		TweenService:Create(human, ease, { CameraOffset = Vector3.zero }):Play()
	end
end

local function apply()
	local zone = player:GetAttribute("Zone")
	local safe = player:GetAttribute("InSafeZone") == true
	local tier = tonumber(string.match(if type(zone) == "string" then zone else "", "^Tier(%d)")) or 0
	local key = if safe then 0 else tier
	local info = BiomeConfig.Atmosphere[key] or BiomeConfig.Atmosphere[0]
	if key == currentKey or not info then
		return
	end
	currentKey = key
	local seconds = if player:GetAttribute("ReducedMotion") == true then 0 else 2
	local tweenInfo = TweenInfo.new(seconds, Enum.EasingStyle.Sine)
	TweenService:Create(atmosphere, tweenInfo, {
		Density = info.Density,
		Haze = info.Haze,
		Glare = info.Glare,
		Color = rgb(info.Color),
		Decay = rgb(info.Decay),
	}):Play()
	TweenService:Create(grading, tweenInfo, {
		TintColor = rgb(info.Tint),
		Saturation = info.Saturation,
		Contrast = info.Contrast,
	}):Play()
end

function AtmosphereController.Start()
	if player.Character then
		task.spawn(frameArrival, player.Character)
	else
		player.CharacterAdded:Once(frameArrival)
	end
	-- an authored place may already have its own Atmosphere: then leave the sky to the builders
	if Lighting:FindFirstChildOfClass("Atmosphere") then
		return
	end
	atmosphere = Instance.new("Atmosphere")
	atmosphere.Name = "MH_ZoneAtmosphere"
	atmosphere.Offset = 0.1
	atmosphere.Parent = Lighting
	grading = Instance.new("ColorCorrectionEffect")
	grading.Name = "MH_ZoneGrading"
	grading.Parent = Lighting
	player:GetAttributeChangedSignal("Zone"):Connect(apply)
	player:GetAttributeChangedSignal("InSafeZone"):Connect(apply)
	apply()
end

return AtmosphereController
