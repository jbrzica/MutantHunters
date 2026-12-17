--!strict
-- Client command bar in a local solo Studio session. No player inventory edits.
-- Project the part corners back into landscape, square and narrow preview frames.
local run = game:GetService("RunService")
local player = game:GetService("Players").LocalPlayer
assert(run:IsStudio() and run:IsClient() and game.PlaceId == 0 and player:GetAttribute("DevTools"))
local shared = game:GetService("ReplicatedStorage").Shared
local catalog = require(shared.Config.SpeciesConfig)
local creatures = require(shared.Art.CreatureFactory)
local preview = require(player.PlayerScripts.Client.PreviewCamera)
local frames: { ViewportFrame } = {}
for _, size in { Vector2.new(210, 98), Vector2.new(200, 200), Vector2.new(140, 180) } do
	local frame = Instance.new("ViewportFrame")
	frame.Name = "LocalFramingCheck"
	frame.Visible = false
	frame.Size = UDim2.fromOffset(size.X, size.Y)
	frame.Parent = player.PlayerGui.MutantHuntersUI
	local camera = Instance.new("Camera")
	camera.FieldOfView = 40
	camera.Parent = frame
	frame.CurrentCamera = camera
	table.insert(frames, frame)
end
local maximum, cases = 0, 0
local function check(model: Model, frame: ViewportFrame)
	model.Parent = frame
	local camera = assert(frame.CurrentCamera)
	local width, height = frame.AbsoluteSize.X, frame.AbsoluteSize.Y
	preview.fit(frame)
	local yScale = math.tan(math.rad(camera.FieldOfView / 2))
	local xScale = yScale * width / height
	local extent = 0
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") or part.Transparency >= 1 then
			continue
		end
		for i = 0, 7 do
			local sign = Vector3.new(i % 2, i // 2 % 2, i // 4) - Vector3.one / 2
			local world = part.CFrame:PointToWorldSpace(part.Size * sign)
			local projected = camera.CFrame:PointToObjectSpace(world)
			assert(projected.Z < -0.5, "part behind near plane")
			extent = math.max(
				extent,
				math.abs(projected.X / (projected.Z * xScale)),
				math.abs(projected.Y / (projected.Z * yScale))
			)
		end
	end
	assert(extent > 0.88 and extent < 0.91, "unexpected projected extent " .. extent)
	maximum = math.max(maximum, extent)
	cases += 1
end
local ok, err = pcall(function()
	for i, id in catalog.IndexOrder do
		for stage = 1, 3 do
			local model = creatures.build(id, { Stage = stage })
			model:PivotTo(CFrame.Angles(0, math.rad(-140), 0))
			for _, frame in frames do
				check(model, frame)
			end
			model:Destroy()
		end
		if i % 4 == 0 then
			task.wait()
		end
	end
end)
for _, frame in frames do
	frame:Destroy()
end
assert(ok, tostring(err))
return { cases = cases, peakExtent = maximum, species = #catalog.IndexOrder }
