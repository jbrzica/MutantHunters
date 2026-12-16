--!strict
-- Sparse local weather on the generated surface. Respect the player's Effects and motion settings.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local player = Players.LocalPlayer
local Controller = {}
local v, rgb = Vector3.new, Color3.fromRGB
local sprayAt = v(-398, 2, -96)
local color = {
	[0] = rgb(255, 235, 153),
	[1] = rgb(222, 255, 140),
	[2] = rgb(255, 176, 112),
	[3] = rgb(219, 148, 255),
	[4] = rgb(226, 246, 255),
}
local function emitter(parent: Instance, name: string, size: Vector3, texture: string): ParticleEmitter
	local source = Instance.new("Part")
	source.Name = name
	source.Transparency = 1
	source.Size = size
	source.Anchored = true
	source.CanQuery = false
	source.CanCollide = false
	source.CanTouch = false
	source.CastShadow = false
	local mist = Instance.new("ParticleEmitter")
	mist.Name = name
	mist.Enabled = false
	mist.Texture = "rbxasset://textures/particles/" .. texture .. ".dds"
	mist.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, 0.44),
		NumberSequenceKeypoint.new(0.72, 0.6),
		NumberSequenceKeypoint.new(1, 1),
	})
	mist.Rotation = NumberRange.new(0, 360)
	mist.RotSpeed = NumberRange.new(-16, 16)
	mist.LightEmission = 0.34
	mist.Parent = source
	source.Parent = parent
	return mist
end
local function bed(parent: Instance, group: SoundGroup, name: string, file: string, speed: number): Sound
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = "rbxasset://sounds/" .. file
	s.Looped = true
	s.PlaybackSpeed = speed
	s.SoundGroup = group
	s.Volume = 0
	s.Parent = parent
	return s
end
local function volume(s: Sound, target: number)
	s.Volume += (target - s.Volume) * 0.28
	if target > 0 and not s.Playing then
		s:Play()
	elseif target == 0 and s.Volume < 0.001 and s.Playing then
		s:Stop()
	end
end

local function run(world: Instance, group: SoundGroup)
	local effects = Instance.new("Folder")
	effects.Name = "LocalWeather"
	effects.Parent = workspace
	local bloom = Instance.new("BloomEffect")
	bloom.Name = "MH_Lens"
	bloom.Intensity = 0.17
	bloom.Size = 19
	bloom.Threshold = 1.28
	bloom.Parent = Lighting
	local rays = Instance.new("SunRaysEffect")
	rays.Name = "MH_HighSun"
	rays.Intensity = 0.048
	rays.Spread = 0.82
	rays.Parent = Lighting
	local flurry = emitter(effects, "Drift", v(47, 1, 47), "sparkles_main")
	local source = flurry.Parent :: BasePart
	flurry.Lifetime = NumberRange.new(2.5, 4.2)
	flurry.SpreadAngle = Vector2.new(14, 14)
	local spray = emitter(effects, "Spray", v(4, 1, 21), "smoke_main")
	local pool = spray.Parent :: BasePart
	pool.Position = sprayAt
	spray.Color = ColorSequence.new(rgb(189, 231, 247))
	spray.Size = NumberSequence.new(2.7, 7.1)
	spray.Lifetime = NumberRange.new(0.78, 1.63)
	spray.Speed = NumberRange.new(2, 5)
	spray.SpreadAngle = Vector2.new(37, 25)
	spray.Rate = 15
	spray.Acceleration = v(2.2, 0, 0)
	local wind = bed(effects, group, "Wind", "action_falling.ogg", 0.76)
	local water = bed(effects, group, "Cascade", "action_swim.mp3", 0.69)
	local last = -1
	while world.Parent do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local reduced = player:GetAttribute("ReducedMotion") == true
		local zone = tostring(player:GetAttribute("Zone"))
		local tier = tonumber(zone:match("^Tier(%d)")) or 0
		local surface = root and root:IsA("BasePart") and root.Position.Y > -2 and (tier > 0 or zone == "Hub")
		local pos = if surface and root and root:IsA("BasePart") then root.Position else v(0, -1000, 0)
		local falls = math.clamp(1 - (pos - sprayAt).Magnitude / 86, 0, 1)
		local outside = surface and (tier > 0 or (math.abs(pos.X) < 27 and pos.Z > 0))
		local snow = tier == 4
		if tier ~= last then
			flurry.Color = ColorSequence.new(color[tier] or color[0])
			flurry.Rate = if snow then 32 elseif tier > 0 then 8 else 4
			flurry.Speed = if snow then NumberRange.new(4.5, 6.4) else NumberRange.new(0.5, 1.3)
			flurry.EmissionDirection = if snow then Enum.NormalId.Bottom else Enum.NormalId.Top
			flurry.Acceleration = v(1.2, 0, 0.7)
			flurry.Size = NumberSequence.new(if snow then 0.46 else 0.21)
			last = tier
		end
		-- Particles stay in world space so they do not follow the camera when turning.
		source.Position = pos + v(0, if snow then 13 else 0, 0)
		flurry.Enabled = outside == true and not reduced
		spray.Enabled = falls > 0 and not reduced
		if reduced then
			flurry:Clear()
			spray:Clear()
		end
		rays.Enabled = surface == true and not reduced
		volume(wind, if surface and tier > 0 then (if snow then 0.13 else 0.039) else 0)
		volume(water, falls * 0.16)
		task.wait(0.24)
	end
	effects:Destroy()
	rays:Destroy()
	bloom:Destroy()
end
function Controller.Start()
	task.spawn(function()
		local world = workspace:WaitForChild("World", 30)
		local group = SoundService:WaitForChild("Effects", 10)
		if world and world:GetAttribute("MH_Generated") == true and group and group:IsA("SoundGroup") then
			run(world, group)
		end
	end)
end
return Controller
