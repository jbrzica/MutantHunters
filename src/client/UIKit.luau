--!strict
--[[
	UIKit
	=====
	Tiny helpers to build UI from code (no assets needed). Everything uses Scale sizes plus
	size constraints so it works on phones, tablets and PCs.
]]

local Players = game:GetService("Players")

local UIKit = {}

--[[
	Theme: an industrial field-terminal look (original, not copied from any game).
	  * dark slate panels in two layers (Panel, PanelLight)
	  * warm off-white text, muted grey-green secondary text
	  * teal (Accent) = research / interaction / primary buttons
	  * amber (Yellow / Amber) = danger, warnings, events
	  * green / red only for success / failure states, always next to a text label
	Keep the old key names (Blue, Yellow...) so every controller picks up the theme automatically:
	Blue is now the primary (teal) button colour.
]]
UIKit.Colors = {
	Panel = Color3.fromRGB(21, 25, 30), -- dark slate
	PanelLight = Color3.fromRGB(35, 42, 49), -- raised surface
	Edge = Color3.fromRGB(62, 74, 82), -- thin outlines
	Text = Color3.fromRGB(236, 230, 218), -- warm neutral
	Muted = Color3.fromRGB(150, 160, 158),
	Accent = Color3.fromRGB(38, 166, 160), -- teal
	Amber = Color3.fromRGB(232, 158, 52),
	Green = Color3.fromRGB(86, 182, 112),
	Red = Color3.fromRGB(206, 82, 70),
	Yellow = Color3.fromRGB(232, 158, 52), -- amber (old key)
	Blue = Color3.fromRGB(30, 132, 128), -- primary button (teal, old key)
	Gray = Color3.fromRGB(66, 74, 82), -- secondary / disabled button
}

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
	local function sync()
		for _, w in panels:GetChildren() do
			if w:IsA("GuiObject") and windows[w.Name] and w.Visible then
				hud.Enabled = false
				return
			end
		end
		hud.Enabled = true
	end
	local function watch(w: Instance)
		if w:IsA("GuiObject") then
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
	if props.Stroke then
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

--[[
	A titled window panel: dark body, a teal accent bar and a title line. Returns (panel, body);
	put content in `body`. Used by the newer screens (settings, store); older screens keep their
	own layout but share the colours above.
]]
function UIKit.window(name: string, titleText: string, parent: Instance): (Frame, Frame)
	local panel = UIKit.frame({
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.5, 0.62),
		Visible = false,
		Stroke = true,
		Parent = parent,
	})
	local size = Instance.new("UISizeConstraint")
	size.MaxSize = Vector2.new(640, 520)
	size.MinSize = Vector2.new(300, 240)
	size.Parent = panel
	UIKit.corner(panel, 10)
	local bar = UIKit.frame({
		Name = "AccentBar",
		Size = UDim2.new(1, 0, 0, 4),
		BackgroundColor3 = UIKit.Colors.Accent,
		Parent = panel,
	})
	UIKit.corner(bar, 2)
	UIKit.label({
		Name = "Title",
		Size = UDim2.new(0.8, 0, 0, 30),
		Position = UDim2.fromOffset(12, 8),
		Text = titleText,
		TextXAlignment = Enum.TextXAlignment.Left,
		Font = UIKit.Fonts.Title,
		MaxTextSize = 24,
		Parent = panel,
	})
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
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = props.MaxTextSize or 20
	limit.MinTextSize = 8
	limit.Parent = b
	UIKit.corner(b, 6)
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
