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
