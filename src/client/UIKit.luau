--!strict
--[[
	UIKit
	=====
	Tiny helpers to build UI from code (no assets needed). Everything uses Scale sizes plus
	size constraints so it works on phones, tablets and PCs.
]]

local Players = game:GetService("Players")

local UIKit = {}

UIKit.Colors = {
	Panel = Color3.fromRGB(24, 28, 34),
	PanelLight = Color3.fromRGB(40, 46, 56),
	Text = Color3.fromRGB(240, 240, 240),
	Muted = Color3.fromRGB(170, 175, 185),
	Green = Color3.fromRGB(70, 190, 90),
	Red = Color3.fromRGB(200, 70, 70),
	Yellow = Color3.fromRGB(230, 190, 60),
	Blue = Color3.fromRGB(70, 130, 220),
	Gray = Color3.fromRGB(90, 95, 105),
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
		(f :: any)[k] = v
	end
	return f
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
		onClick()
	end)
	return b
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
