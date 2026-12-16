--!strict
-- Proximity-based, cosmetic previews in the lab galleries and on the promenade.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Species = require(Shared.Config.SpeciesConfig).Species
local CreatureFactory = require(Shared.Art.CreatureFactory)
local CreatureAnimator = require(Shared.Art.CreatureAnimator)
local Controller = {}
local tag = "MH_CampusDisplay"
type Display = { model: Model, animator: CreatureAnimator.Animator, phase: number }
local live: { [BasePart]: Display } = {}
local function retire(anchor: Instance)
	if not anchor:IsA("BasePart") then
		return
	end
	local item = live[anchor]
	if item then
		item.animator:destroy()
		item.model:Destroy()
		live[anchor] = nil
	end
end

function Controller.Start()
	local elapsed, scan = 0, 1
	local core: Model? = nil
	local origin = CFrame.identity
	local angle = 0
	CollectionService:GetInstanceRemovedSignal(tag):Connect(retire)
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		scan += dt
		local cam = workspace.CurrentCamera
		if not cam or elapsed < 1 / 24 then
			return
		end
		local step = elapsed
		elapsed = 0
		local eye = cam.CFrame.Position
		if scan >= 0.45 then
			scan = 0
			if not core or not core.Parent then
				local item = CollectionService:GetTagged("MH_Helix")[1]
				if item and item:IsA("Model") then
					core = item
					origin = item:GetPivot()
				end
			end
			for _, anchor in CollectionService:GetTagged(tag) do
				if not anchor:IsA("BasePart") or not anchor:IsDescendantOf(workspace) then
					continue
				end
				local dist = (eye - anchor.Position).Magnitude
				if dist > 168 then
					retire(anchor)
				elseif dist < 144 and not live[anchor] then
					local id = anchor:GetAttribute("Specimen")
					if type(id) ~= "string" or not Species[id] then
						continue
					end
					local model = CreatureFactory.build(
						id,
						{ Stage = 3, Gallery = true, Scale = anchor:GetAttribute("DisplayScale") }
					)
					model:PivotTo(anchor.CFrame)
					model.Parent = anchor
					live[anchor] = {
						model = model,
						animator = CreatureAnimator.new(model, Species[id].Plan),
						phase = anchor.Position.X * 0.16,
					}
				end
			end
		end
		if Players.LocalPlayer:GetAttribute("ReducedMotion") == true then
			return
		end
		local toCore = origin.Position - eye
		if core and core.Parent and toCore.Magnitude < 134 and toCore:Dot(cam.CFrame.LookVector) > -12 then
			angle = (angle + step * 0.27) % (2 * math.pi)
			core:PivotTo(origin * CFrame.Angles(0, angle, 0))
		end
		local character = Players.LocalPlayer.Character
		local visitor = if character then character:GetPivot().Position else eye
		for anchor, item in live do
			local delta = anchor.Position - eye
			if delta.Magnitude < 92 and delta:Dot(cam.CFrame.LookVector) > -6 then
				-- Glance towards nearby visitors without turning the feet or using a server event.
				local relative = anchor.CFrame:PointToObjectSpace(visitor)
				local yaw = if relative.Magnitude < 26 and relative.Z < 0
					then math.clamp(math.atan2(-relative.X, -relative.Z), -0.34, 0.34)
					else 0
				item.animator.Gaze += (yaw - item.animator.Gaze) * (1 - math.exp(-4.5 * step))
				item.animator:update(anchor.CFrame, os.clock() + item.phase, 0, true)
			end
		end
	end)
end
return Controller
