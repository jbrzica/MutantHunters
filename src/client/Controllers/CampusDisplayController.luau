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
	CollectionService:GetInstanceRemovedSignal(tag):Connect(retire)
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		scan += dt
		local cam = workspace.CurrentCamera
		if not cam or elapsed < 1 / 24 then
			return
		end
		elapsed = 0
		local eye = cam.CFrame.Position
		if scan >= 0.45 then
			scan = 0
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
		for anchor, item in live do
			local delta = anchor.Position - eye
			if delta.Magnitude < 92 and delta:Dot(cam.CFrame.LookVector) > -6 then
				item.animator:update(anchor.CFrame, os.clock() + item.phase, 0, true)
			end
		end
	end)
end
return Controller
