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
	local function frameArrival(character: Model)
		-- A single initial viewpoint, never a camera lock or a respawn override.
		for _ = 1, 50 do
			if character:GetAttribute("CampusArrival") then
				if not game:IsLoaded() then
					game.Loaded:Wait()
				end
				-- The first character can arrive before the first few rendered frames.
				for _ = 1, 5 do
					game:GetService("RunService").RenderStepped:Wait()
				end
				local camera = workspace.CurrentCamera
				local root = character:FindFirstChild("HumanoidRootPart")
				if camera and root and root:IsA("BasePart") and player.Character == character then
					local point = root.Position
					if (point - Vector3.new(0, 3, 46)).Magnitude < 12 then
						-- A short shoulder offset reveals the steps behind the avatar. Release it on
						-- movement, zoom, or camera change so regular play uses Roblox defaults.
						local human = character:FindFirstChildOfClass("Humanoid")
						if
							not human
							or camera.CameraSubject ~= human
							or human.CameraOffset.Magnitude > 0.01
							or human.MoveDirection.Magnitude > 0
							or camera.CameraType ~= Enum.CameraType.Custom
						then
							return
						end
						camera.CFrame =
							CFrame.lookAt(point + Vector3.new(1.45, 2, 12), point + Vector3.new(1.45, 6.7, -42))
						local offset = Vector3.new(1.45, 1.66, 0)
						human.CameraOffset = offset
						repeat
							task.wait(0.08)
						until not character.Parent
							or camera.CameraSubject ~= human
							or (point - root.Position).Magnitude > 4
							or (camera.Focus.Position - camera.CFrame.Position).Magnitude < 6
							or camera.CFrame.LookVector.Z > -0.75
						if human.Parent and (human.CameraOffset - offset).Magnitude < 0.01 then
							local duration = if player:GetAttribute("ReducedMotion") == true then 0 else 0.38
							TweenService:Create(human, TweenInfo.new(duration), { CameraOffset = Vector3.zero }):Play()
						end
					end
				end
				return
			end
			task.wait(0.1)
		end
	end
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
