--!strict
-- Fit the visible parts of a static model or a pair of rivals in a ViewportFrame.
-- The same pose can be shown at very different aspect ratios on desktop and phones.
local PreviewCamera = {}
local angle = CFrame.Angles(math.rad(-11), 0, 0)
local signs = { -0.5, 0.5 }

function PreviewCamera.fit(viewport: ViewportFrame)
	local camera = viewport.CurrentCamera
	local size = viewport.AbsoluteSize
	if not camera or size.X <= 0 or size.Y <= 0 then
		return
	end
	local minimum = Vector3.one * math.huge
	local maximum = -minimum
	local points: { Vector3 } = {}
	for _, part in viewport:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			local basis = angle:ToObjectSpace(part.CFrame)
			for _, x in signs do
				for _, y in signs do
					for _, z in signs do
						local p = basis * (part.Size * Vector3.new(x, y, z))
						minimum = minimum:Min(p)
						maximum = maximum:Max(p)
						table.insert(points, p)
					end
				end
			end
		end
	end
	if #points == 0 then
		return
	end
	local center = (minimum + maximum) / 2
	local halfHeight = math.tan(math.rad(camera.FieldOfView / 2)) * 0.9
	local halfWidth = halfHeight * size.X / size.Y
	local distance = 0
	for _, p in points do
		local offset = p - center
		-- The nearer corners project larger. Reserve a margin on both axes.
		distance = math.max(
			distance,
			offset.Z + math.max(0.6, math.abs(offset.X) / halfWidth, math.abs(offset.Y) / halfHeight)
		)
	end
	camera.CFrame = angle * CFrame.new(center + Vector3.zAxis * distance)
end

function PreviewCamera.watch(viewport: ViewportFrame)
	viewport:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		PreviewCamera.fit(viewport)
	end)
end

return PreviewCamera
