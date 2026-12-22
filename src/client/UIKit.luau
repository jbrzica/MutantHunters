--!strict
--[[
	UIKit
	=====
	Tiny helpers to build UI from code (no assets needed). Everything uses Scale sizes plus
	size constraints so it works on phones, tablets and PCs.
]]

local Players = game:GetService("Players")

local UIKit = {}

-- Night blue field kit. Bright inks are for text, deep fills for buttons.
local rgb = Color3.fromRGB
UIKit.Colors = {
	Panel = rgb(12, 21, 37),
	PanelLight = rgb(29, 46, 68),
	Edge = rgb(63, 87, 111),
	Text = rgb(243, 249, 255),
	Muted = rgb(179, 199, 220),
	Accent = rgb(68, 234, 206),
	Amber = rgb(255, 185, 76),
	Yellow = rgb(255, 201, 101),
	Green = rgb(104, 238, 172),
	Red = rgb(217, 69, 89),
	Blue = rgb(12, 116, 117),
	Gray = rgb(46, 64, 88),
}
local C = UIKit.Colors

-- Reserve both lower corners for the Roblox movement and jump controls on landscape phones.
UIKit.FieldWindowSize = UDim2.fromScale(0.72, 0.94)

UIKit.Fonts = {
	Title = Enum.Font.GothamBlack,
	Body = Enum.Font.GothamBold,
	Mono = Enum.Font.Code, -- timers and numbers that should not jump around
}

function UIKit.rgb(c: { number }?): Color3
	if not c then
		return Color3.new(1, 1, 1)
	end
	return Color3.fromRGB(c[1], c[2], c[3])
end

local screenGui: ScreenGui? = nil

-- The single ScreenGui all controllers draw into. ResetOnSpawn=false so it survives respawns.
function UIKit.getScreen(): ScreenGui
	if screenGui then
		return screenGui
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "MutantHuntersUI"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local shade = Instance.new("Frame")
	shade.Name = "Backdrop"
	shade.Size = UDim2.fromScale(1, 1)
	shade.BackgroundColor3 = rgb(2, 7, 18)
	shade.BackgroundTransparency = 0.36
	shade.BorderSizePixel = 0
	shade.Visible = false
	shade.ZIndex = 0
	shade.Parent = gui
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	screenGui = gui
	return gui
end

-- Panels and the field HUD are separate rendering layers. Observe actual panel visibility
-- (including server-opened dialogs and X closes) rather than guessing from input toggles.
local hudScreen: ScreenGui? = nil
function UIKit.hud(): ScreenGui
	if hudScreen then
		return hudScreen
	end
	local panels = UIKit.getScreen()
	local hud = Instance.new("ScreenGui")
	hud.Name = "HunterHUD"
	hud.ResetOnSpawn = false
	hud.DisplayOrder = -1
	hud.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	hud.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	hud.Parent = panels.Parent
	hudScreen = hud
	local windows = {
		Arena = true,
		Panel = true,
		Journal = true,
		Settings = true,
		DevPanel = true,
		Store = true,
		Codex = true,
		Dialogue = true,
		Rankings = true,
	} :: { [string]: boolean }
	local shade = panels:WaitForChild("Backdrop") :: Frame
	local function sync()
		for _, w in panels:GetChildren() do
			if w:IsA("GuiObject") and windows[w.Name] and w.Visible then
				shade.Visible = true
				hud.Enabled = false
				return
			end
		end
		shade.Visible = false
		hud.Enabled = true
	end
	local function watch(w: Instance)
		if w:IsA("GuiObject") and windows[w.Name] then
			w:GetPropertyChangedSignal("Visible"):Connect(sync)
		end
		sync()
	end
	panels.ChildAdded:Connect(function(w)
		task.defer(watch, w)
	end)
	panels.ChildRemoved:Connect(sync)
	for _, w in panels:GetChildren() do
		watch(w)
	end
	return hud
end

function UIKit.corner(parent: GuiObject, radius: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 8)
	c.Parent = parent
end

function UIKit.padding(parent: GuiObject, px: number)
	local p = Instance.new("UIPadding")
	p.PaddingTop = UDim.new(0, px)
	p.PaddingBottom = UDim.new(0, px)
	p.PaddingLeft = UDim.new(0, px)
	p.PaddingRight = UDim.new(0, px)
	p.Parent = parent
end

function UIKit.frame(props: { [string]: any }): Frame
	local f = Instance.new("Frame")
	f.BackgroundColor3 = UIKit.Colors.Panel
	f.BorderSizePixel = 0
	for k, v in props do
		if k ~= "Stroke" then
			(f :: any)[k] = v
		end
	end
	if props.Name == "Buttons" and props.Parent == hudScreen then
		UIKit.surface(f)
	elseif props.Stroke then
		UIKit.stroke(f, if typeof(props.Stroke) == "Color3" then props.Stroke else nil)
	end
	return f
end

-- Thin outline (panel edges). Default colour: UIKit.Colors.Edge.
function UIKit.stroke(parent: GuiObject, color: Color3?, thickness: number?): UIStroke
	local st = Instance.new("UIStroke")
	st.Color = color or UIKit.Colors.Edge
	st.Thickness = thickness or 1
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Parent = parent
	return st
end

function UIKit.gradient(parent: GuiObject, first: Color3, last: Color3, angle: number)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(first, last)
	g.Rotation = angle
	g.Parent = parent
end

function UIKit.surface(panel: Frame)
	panel.BackgroundColor3 = Color3.new(1, 1, 1)
	panel.BackgroundTransparency = 0
	UIKit.gradient(panel, rgb(20, 41, 62), rgb(8, 15, 30), 68)
	UIKit.stroke(panel, rgb(79, 116, 144), 1.4)
end

-- Single-colour pixel emblems. Merge horizontal runs to keep the instance count low.
local emblems: { [string]: { string } } = {
	Scientists = { "0111110", "0010100", "0010100", "0100010", "0111010", "1111111", "0111110" },
	Gear = { "0011100", "0100010", "1111111", "1000001", "1011101", "1011101", "1111111" },
	Mutants = { "0100010", "1010101", "0100010", "0001000", "0011100", "0111110", "0100010" },
	Shop = { "0000001", "0000011", "0000110", "1001100", "0111000", "0110000", "1001000" },
	Journal = { "0111111", "0100001", "1111101", "0100001", "1111101", "0100001", "0111111" },
	Rankings = { "1111111", "1101011", "1111111", "0111110", "0011100", "0001000", "0111110" },
	Arena = { "1000001", "1100011", "0110110", "0011100", "1010101", "0100010", "1010101" },
	Codex = { "1110111", "1001001", "1001001", "1001001", "1111111", "0001000", "0000000" },
	Store = { "0001000", "0111110", "1101011", "1111111", "0111110", "0110110", "0111110" },
	Settings = { "0011100", "1100011", "1001001", "1011101", "1001001", "1100011", "0011100" },
	Dialogue = { "1111111", "1000001", "1011101", "1000001", "1111111", "0101000", "0110000" },
	DevPanel = { "0011000", "0001100", "1000111", "0100011", "1000111", "0001100", "0011000" },
}
local colors: { [string]: Color3 } = {
	Scientists = C.Accent,
	Shop = C.Yellow,
	Mutants = rgb(193, 162, 255),
	Codex = rgb(135, 194, 255),
	Arena = rgb(255, 135, 94),
	Rankings = C.Yellow,
	Journal = C.Yellow,
}
function UIKit.emblem(panel: Frame, key: string, default: Color3)
	local badge = panel:FindFirstChild("Insignia")
	if not badge or not badge:IsA("Frame") or badge:GetAttribute("Key") == key then
		return
	end
	badge:SetAttribute("Key", key)
	UIKit.clearList(badge)
	local ink = colors[key] or default
	badge.BackgroundColor3 = C.Panel:Lerp(ink, 0.16)
	for i, line in emblems[key] or emblems.Gear do
		local cursor = 1
		while cursor <= 7 do
			local first, last = string.find(line, "1+", cursor)
			if not first or not last then
				break
			end
			UIKit.frame({
				Size = UDim2.fromOffset((last - first + 1) * 3, 3),
				Position = UDim2.fromOffset(6 + (first - 1) * 3, 6 + (i - 1) * 3),
				BackgroundColor3 = ink,
				Parent = badge,
			})
			cursor = last + 1
		end
	end
end
function UIKit.masthead(panel: Frame, title: TextLabel, ink: Color3)
	UIKit.surface(panel)
	local badge =
		UIKit.frame({ Name = "Insignia", Size = UDim2.fromOffset(33, 33), Position = title.Position, Parent = panel })
	UIKit.corner(badge, 9)
	UIKit.emblem(panel, panel.Name, ink)
	title.Position += UDim2.fromOffset(43, 0)
	title.Size -= UDim2.fromOffset(43, 0)
	title.Font = UIKit.Fonts.Title
end

-- A compass and a short objective give empty pages a destination.
function UIKit.empty(parent: GuiObject, order: number, title: string, hint: string)
	local card = UIKit.frame({
		Name = "Objective",
		LayoutOrder = order,
		Size = UDim2.new(1, -8, 0, 108),
		BackgroundColor3 = C.PanelLight,
		Parent = parent,
	})
	UIKit.corner(card, 12)
	local ring = UIKit.frame({
		Position = UDim2.new(0, 16, 0.5, -24),
		Size = UDim2.fromOffset(48, 48),
		BackgroundColor3 = C.Panel,
		Parent = card,
	})
	UIKit.corner(ring, 24)
	UIKit.stroke(ring, C.Accent)
	for i = 0, 3 do
		local a = i * math.pi / 2
		UIKit.frame({
			Size = UDim2.fromOffset(2, 5),
			Position = UDim2.fromOffset(23 + 20 * math.sin(a), 21 - 20 * math.cos(a)),
			Rotation = i * 90,
			BackgroundColor3 = C.Muted,
			Parent = ring,
		})
	end
	for _, side in { -1, 1 } do
		UIKit.frame({
			Size = UDim2.fromOffset(6, 15),
			Position = UDim2.fromOffset(21 + side * 4, 16 - side * 6),
			Rotation = 34,
			BackgroundColor3 = if side == 1 then C.Accent else C.Edge,
			Parent = ring,
		})
	end
	UIKit.label({
		Position = UDim2.fromOffset(80, 16),
		Size = UDim2.new(1, -92, 0, 29),
		Text = title,
		MaxTextSize = 20,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = card,
	})
	UIKit.label({
		Position = UDim2.fromOffset(80, 46),
		Size = UDim2.new(1, -92, 0, 46),
		Text = hint,
		MaxTextSize = 16,
		Font = Enum.Font.Gotham,
		TextColor3 = C.Muted,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		Parent = card,
	})
end

-- Keep quantitative feedback at the edge so it never covers a label.
function UIKit.meter(parent: GuiObject, fraction: number, ink: Color3): Frame
	local track = UIKit.frame({
		Name = "Track",
		Size = UDim2.new(1, 0, 0, 4),
		Position = UDim2.new(0, 0, 1, -4),
		BackgroundColor3 = C.Gray,
		Parent = parent,
	})
	UIKit.corner(track, 2)
	local fill = UIKit.frame({
		Name = "Fill",
		Size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1),
		BackgroundColor3 = ink,
		Parent = track,
	})
	UIKit.corner(fill, 2)
	return fill
end

function UIKit.tab(button: TextButton, active: boolean)
	local marker = button:FindFirstChild("ActiveLine")
	if not marker then
		marker = UIKit.frame({
			Name = "ActiveLine",
			Size = UDim2.new(0.5, 0, 0, 3),
			Position = UDim2.new(0.25, 0, 1, -4),
			BackgroundColor3 = C.Panel,
			Parent = button,
		})
	end
	if marker and marker:IsA("Frame") then
		marker.Visible = active
	end
	button.BackgroundColor3 = if active then C.Accent else C.PanelLight
	button.TextColor3 = if active then C.Panel else C.Muted
end

function UIKit.window(name: string, titleText: string, parent: Instance): (Frame, Frame)
	local panel = UIKit.frame({
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.5, 0.62),
		Visible = false,
		Parent = parent,
	})
	local size = Instance.new("UISizeConstraint")
	size.MaxSize = Vector2.new(640, 520)
	size.MinSize = Vector2.new(300, 240)
	size.Parent = panel
	UIKit.corner(panel, 10)
	local title = UIKit.label({
		Name = "Title",
		Size = UDim2.new(0.8, 0, 0, 30),
		Position = UDim2.fromOffset(12, 8),
		Text = titleText,
		TextXAlignment = Enum.TextXAlignment.Left,
		Font = UIKit.Fonts.Title,
		MaxTextSize = 24,
		Parent = panel,
	})
	UIKit.masthead(panel, title, if name == "Store" then C.Yellow else C.Accent)
	UIKit.button({
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0),
		Size = UDim2.fromOffset(34, 30),
		Position = UDim2.new(1, -8, 0, 8),
		Text = "X",
		BackgroundColor3 = UIKit.Colors.Gray,
		Parent = panel,
	}, function()
		panel.Visible = false
	end)
	local body = UIKit.frame({
		Name = "Body",
		Size = UDim2.new(1, -24, 1, -54),
		Position = UDim2.fromOffset(12, 46),
		BackgroundTransparency = 1,
		Parent = panel,
	})
	return panel, body
end

function UIKit.label(props: { [string]: any }): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.TextColor3 = UIKit.Colors.Text
	l.Font = Enum.Font.GothamBold
	l.TextScaled = true
	l.TextWrapped = true
	l.Text = ""
	for k, v in props do
		if k ~= "MaxTextSize" then
			(l :: any)[k] = v
		end
	end
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = props.MaxTextSize or 22
	limit.MinTextSize = 8
	limit.Parent = l
	return l
end

function UIKit.button(props: { [string]: any }, onClick: () -> ()): TextButton
	local b = Instance.new("TextButton")
	b.BackgroundColor3 = UIKit.Colors.Blue
	b.TextColor3 = UIKit.Colors.Text
	b.Font = Enum.Font.GothamBold
	b.TextScaled = true
	b.AutoButtonColor = true
	b.BorderSizePixel = 0
	for k, v in props do
		if k ~= "MaxTextSize" then
			(b :: any)[k] = v
		end
	end
	local isClose = props.Text == "X"
	if isClose then
		b.Text = "×"
		b.Name = "Close"
		b.BackgroundColor3 = C.Gray
		b.TextColor3 = C.Text
	elseif
		not props.TextColor3
		and (b.BackgroundColor3 == C.Green or b.BackgroundColor3 == C.Accent or b.BackgroundColor3 == C.Yellow)
	then
		b.TextColor3 = C.Panel
	end
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = if isClose then 24 else props.MaxTextSize or 20
	limit.MinTextSize = 8
	limit.Parent = b
	UIKit.corner(b, 8)
	if b.Text ~= "" then
		local edge = UIKit.stroke(b, C.Edge)
		edge.Transparency = 0.45
		b.MouseEnter:Connect(function()
			if b.AutoButtonColor and not b:GetAttribute("Disabled") then
				edge.Color = C.Accent
				edge.Transparency = 0
			end
		end)
		b.MouseLeave:Connect(function()
			edge.Color = C.Edge
			edge.Transparency = 0.45
		end)
	end
	b.Activated:Connect(function()
		if b:GetAttribute("Disabled") then
			return
		end
		onClick()
	end)
	return b
end

-- Disabled look + no clicks, with an optional reason shown instead of the text.
function UIKit.setEnabled(button: TextButton, enabled: boolean, reason: string?)
	button:SetAttribute("Disabled", if enabled then nil else true)
	button.AutoButtonColor = enabled
	button.BackgroundTransparency = if enabled then 0 else 0.45
	button.TextTransparency = if enabled then 0 else 0.35
	if reason and not enabled then
		button.Text = reason
	end
end

-- Removes every child except layouts/padding/constraints (used to redraw lists).
function UIKit.clearList(container: Instance)
	for _, child in container:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

return UIKit
