--!strict
-- A single local display case. Parts live inside its viewport, never in the map.
local UI = require(script.Parent.UIKit)
local C = UI.Colors
local v, cf, rot, rgb = Vector3.new, CFrame.new, CFrame.Angles, Color3.fromRGB
local Showcase = {}
local dark = rgb(23, 31, 43)
local steel = rgb(155, 180, 192)
local palette = { rgb(60, 204, 182), rgb(154, 203, 87), rgb(81, 168, 244), rgb(186, 134, 255), rgb(253, 125, 81) }
local function color(item: any): Color3
	if item.Grade == "Elite" then
		return C.Yellow
	end
	return palette[1 + (item.Tier + item.Capacity - 2) % #palette]
end

local function model(view: ViewportFrame, item: any, pack: boolean)
	local hue = color(item)
	local shell = hue:Lerp(dark, 0.48)
	local function part(name: string, at: CFrame, size: Vector3, tint: Color3, shape: Enum.PartType?)
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Size = size
		p.CFrame = at
		p.Shape = shape or Enum.PartType.Block
		p.Color = tint
		p.Material = if tint == steel then Enum.Material.Metal else Enum.Material.SmoothPlastic
		p.Parent = view
	end
	local function drum(x: number, y: number, z: number, r: number, h: number, tint: Color3)
		part("Ring", cf(x, y, z) * rot(0, 0, math.pi / 2), v(h, r, r), tint, Enum.PartType.Cylinder)
	end
	if pack then
		local h = 2.3 + math.min(0.55, item.Capacity * 0.09)
		part("Body", cf(0, 0, 0), v(2.15, h, 1.1), shell)
		part("Lid", cf(0, h / 2, 0), v(2.24, 0.28, 1.2), dark)
		part("Flap", cf(0, 0.74, 0.58) * rot(-0.15, 0, 0), v(2.21, 0.85, 0.28), hue)
		part("Handle", cf(0, h / 2 + 0.43, 0), v(0.97, 0.13, 0.23), dark)
		part("Front pocket", cf(0, -0.46, 0.7), v(1.86, 1.05, 0.46), dark)
		part("Pocket panel", cf(0, -0.52, 0.94), v(1.62, 0.69, 0.08), shell)
		part("Zipper", cf(0, -0.05, 0.94), v(1.65, 0.06, 0.06), steel)
		for _, s in { -1, 1 } do
			part("Grip", cf(s * 0.42, h / 2 + 0.27, 0), v(0.13, 0.36, 0.23), dark)
			part("Strap", cf(s * 0.62, 0.05, -0.72) * rot(-0.12, 0, 0), v(0.33, h - 0.18, 0.27), dark)
			part("Binding", cf(s * 0.75, 0.79, 0.77), v(0.24, 1.19, 0.13), dark)
			part("Buckle", cf(s * 0.75, 0.4, 0.87), v(0.34, 0.27, 0.12), steel)
			part("Latch", cf(s * 0.75, 0.4, 0.94), v(0.16, 0.17, 0.04), dark)
			part("Base guard", cf(s * 0.8, -h / 2, 0), v(0.65, 0.29, 1.21), dark)
			if item.Capacity >= 3 or s == 1 then
				drum(s * 1.22, -0.17, 0, 0.5, 1.75, steel)
				drum(s * 1.22, 0.74, 0, 0.4, 0.19, hue)
				drum(s * 1.22, -0.44, 0, 0.59, 1.23, dark)
				drum(s * 1.22, 0.02, 0, 0.61, 0.14, hue)
			end
		end
		for i = -1, 1 do
			part("Mark", cf(0.19 * i, -0.53, 1) * rot(0, 0, -0.32), v(0.1, 0.34, 0.07), hue)
		end
	else
		drum(0, 0, 0, 1.96, 2.55, shell)
		drum(0, 0, 0, 2, 1.52, hue)
		for _, s in { -1, 1 } do
			drum(0, 1.15 * s, 0, 2.24, 0.58, dark)
			drum(0, 1.12 * s, 0, 2.27, 0.11, steel)
			drum(0, 1.48 * s, 0, 1.76, 0.13, hue)
			drum(0, 1.59 * s, 0, 1.22, 0.15, steel)
		end
		for i = 1, 6 do
			part("Brace", rot(0, i * math.pi / 3, 0) * cf(0, 0, 1), v(0.15, 1.88, 0.16), dark)
		end
		drum(0, 0, 0, 2.12, 0.28, dark)
		part("Seal", cf(0, 0, 1.14) * rot(0, 0, math.pi / 4), v(0.56, 0.56, 0.18), steel)
		part("Core", cf(0, 0, 1.26) * rot(0, 0, math.pi / 4), v(0.38, 0.38, 0.1), hue)
	end
end

function Showcase.draw(
	host: Frame,
	item: any,
	pack: boolean,
	current: number,
	requirements: string,
	action: string,
	enabled: boolean,
	request: () -> ()
)
	UI.clearList(host)
	local hue = color(item)
	local short = host.AbsoluteSize.Y < 285
	local view = Instance.new("ViewportFrame")
	view.Name = "GearPreview"
	view.Size = UDim2.fromScale(if short then 0.39 else 1, if short then 1 else 0.56)
	view.BackgroundTransparency = 1
	view.Ambient = rgb(168, 186, 214)
	view.LightDirection = v(-0.6, -1, -0.8)
	view.LightColor = rgb(255, 244, 215)
	view.Parent = host
	local camera = Instance.new("Camera")
	camera.FieldOfView = 31
	camera.Parent = view
	view.CurrentCamera = camera
	model(view, item, pack)
	local angle = if host:GetAttribute("PreviewId") == item.Id
		then tonumber(host:GetAttribute("Angle")) or 0.56
		else 0.56
	host:SetAttribute("PreviewId", item.Id)
	host:SetAttribute("Angle", angle)
	local function aim()
		local size = view.AbsoluteSize
		local r = 7.8 * math.max(1, size.Y / math.max(1, size.X))
		camera.CFrame = CFrame.lookAt(v(math.sin(angle) * r, r * 0.32, math.cos(angle) * r), v(0, 0, 0))
	end
	aim()
	view:GetPropertyChangedSignal("AbsoluteSize"):Connect(aim)
	local function turn(step: number)
		angle = (angle + step) % (math.pi * 2)
		host:SetAttribute("Angle", angle)
		aim()
	end
	local rotate = UI.button(
		{ Name = "Rotate", Size = view.Size, BackgroundTransparency = 1, Text = "", Parent = host, ZIndex = 2 },
		function()
			turn(math.pi / 3)
		end
	)
	local tag = UI.label({
		Text = if short then "ROTATE" else "SELECT MODEL TO ROTATE",
		TextColor3 = C.Muted,
		Size = UDim2.new(1, 0, 0, 16),
		Position = UDim2.new(0, 0, 1, -17),
		MaxTextSize = 11,
		Parent = rotate,
	})
	tag.ZIndex = 2
	if not short then
		for _, dir in { -1, 1 } do
			UI.button({
				Name = if dir == 1 then "NextAngle" else "PreviousAngle",
				Size = UDim2.fromOffset(36, 38),
				Position = UDim2.new(if dir == 1 then 1 else 0, if dir == 1 then -43 else 7, 0.28, -19),
				Text = if dir == 1 then ">" else "<",
				BackgroundColor3 = C.Panel,
				TextColor3 = C.Accent,
				Parent = host,
				ZIndex = 3,
			}, function()
				turn(dir * math.pi / 3)
			end)
		end
	end
	local body = UI.frame({
		Size = if short then UDim2.fromScale(0.61, 1) else UDim2.fromScale(1, 0.44),
		Position = if short then UDim2.fromScale(0.39, 0) else UDim2.fromScale(0, 0.56),
		BackgroundTransparency = 1,
		Parent = host,
	})
	UI.padding(body, if short then 5 else 11)
	local function line(y: number, h: number, str: string, tint: Color3, limit: number)
		UI.label({
			Text = str,
			Position = UDim2.fromScale(0, y),
			Size = UDim2.fromScale(1, h),
			TextColor3 = tint,
			MaxTextSize = limit,
			Parent = body,
		})
	end
	line(0, 0.21, item.DisplayName, C.Text, 20)
	local gain = item.Capacity - current
	local delta = if gain == 0 then "" else string.format("  (%+d)", gain)
	line(
		0.22,
		0.16,
		tostring(item.Capacity)
			.. (if pack
				then (if item.Capacity == 1 then " team slot" else " team slots")
				else (if item.Capacity == 1 then " capsule" else " capsules"))
			.. delta,
		hue,
		16
	)
	line(0.39, 0.14, requirements, C.Muted, 13)
	local sockets = if pack then string.format("%d/%d enchants", #item.AppliedEnchantments, item.EnchantSlots) else ""
	local price = if item.Owned then "" else tostring(item.Cost) .. " coins"
	line(0.54, 0.14, sockets .. (if sockets ~= "" and price ~= "" then "   •   " else "") .. price, C.Yellow, 13)
	local b = UI.button({
		Name = "GearAction",
		Size = UDim2.fromScale(1, 0.29),
		Position = UDim2.fromScale(0, 0.71),
		Text = action,
		MaxTextSize = 16,
		BackgroundColor3 = if enabled then C.Accent else C.PanelLight,
		TextColor3 = if enabled then C.Panel elseif item.Equipped then C.Accent else C.Muted,
		Parent = body,
	}, request)
	b:SetAttribute("Disabled", not enabled)
	b.AutoButtonColor = enabled
end
return Showcase
