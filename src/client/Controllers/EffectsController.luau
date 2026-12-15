--!strict
--[[
	EffectsController
	=================
	Purely visual, client-side effects:
	  * HitEffect from the server: a short beam for ranged shots, a slash flash for melee.
	  * Mutants displayed in labs (tag "MutantDisplay") gently bob and spin.
	  * Enemy/boss telegraphs are built by the server, so everyone sees the same warning.

	Nothing here affects gameplay.
]]

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Util.Net)

local EffectsController = {}

local MUTANT_TAG = "MutantDisplay"

local effectsFolder: Folder

local function beam(from: Vector3, to: Vector3, color: Color3, width: number, lifetime: number)
	local distance = (to - from).Magnitude
	if distance < 0.1 or distance > 600 then
		return
	end
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Size = Vector3.new(width, width, distance)
	part.CFrame = CFrame.lookAt((from + to) / 2, to)
	part.Parent = effectsFolder
	Debris:AddItem(part, lifetime)
end

local function burst(at: Vector3, color: Color3)
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Ball
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Transparency = 0.3
	part.Size = Vector3.new(1.5, 1.5, 1.5)
	part.Position = at
	part.Parent = effectsFolder
	Debris:AddItem(part, 0.15)
end

local function onHitEffect(from: any, to: any, weaponKind: any, hit: any)
	if typeof(from) ~= "Vector3" or typeof(to) ~= "Vector3" then
		return
	end
	if weaponKind == "Ranged" then
		beam(from, to, Color3.fromRGB(120, 255, 80), 0.25, 0.08)
	else
		beam(from, to, Color3.fromRGB(230, 255, 200), 0.6, 0.06)
	end
	if hit == true then
		burst(to, Color3.fromRGB(255, 80, 60))
	end
end

-- Mutant display animation ----------------------------------------------------
type Animated = { Model: Model, Base: CFrame, Phase: number }
local animated: { [Model]: Animated } = {}

local function addMutant(instance: Instance)
	if instance:IsA("Model") then
		animated[instance] = { Model = instance, Base = instance:GetPivot(), Phase = math.random() * math.pi * 2 }
	end
end

function EffectsController.Start()
	local folder = Instance.new("Folder")
	folder.Name = "ClientEffects"
	folder.Parent = workspace
	effectsFolder = folder

	Net.get("HitEffect").OnClientEvent:Connect(onHitEffect)

	CollectionService:GetInstanceAddedSignal(MUTANT_TAG):Connect(addMutant)
	CollectionService:GetInstanceRemovedSignal(MUTANT_TAG):Connect(function(instance: Instance)
		if instance:IsA("Model") then
			animated[instance] = nil
		end
	end)
	for _, instance in CollectionService:GetTagged(MUTANT_TAG) do
		addMutant(instance)
	end

	local t = 0
	RunService.RenderStepped:Connect(function(dt: number)
		t += dt
		for model, entry in animated do
			if model.Parent == nil then
				animated[model] = nil
			else
				local offset = math.sin(t * 2 + entry.Phase) * 0.3
				model:PivotTo(entry.Base * CFrame.new(0, 0.3 + offset, 0) * CFrame.Angles(0, t * 0.6 + entry.Phase, 0))
			end
		end
	end)
end

return EffectsController
