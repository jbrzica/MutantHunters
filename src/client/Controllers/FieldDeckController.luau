--!strict
-- Field controls: server roster and a live, local preview of the two owned tools.
-- The old Roblox backpack remains available for controller input or unexpected extra tools.
local Players = game:GetService("Players")
local Input = game:GetService("UserInputService")
local StarterGui = game:GetService("StarterGui")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local CombatConfig = require(Shared.Config.CombatConfig)
local Net = require(Shared.Util.Net)
local Format = require(Shared.Util.Format)
local UIKit = require(script.Parent.Parent.UIKit)
local ClientState = require(script.Parent.Parent.ClientState)
local player = Players.LocalPlayer
local C = UIKit.Colors
local Deck = {}
local function rankings()
	local panel, body = UIKit.window("Rankings", "Server Rankings", UIKit.getScreen())
	panel.AnchorPoint = Vector2.new(1, 0.5)
	panel.Position = UDim2.fromScale(0.984, 0.5)
	panel.Size = UDim2.fromScale(0.46, 0.76)
	local bounds = panel:FindFirstChildOfClass("UISizeConstraint")
	if bounds then
		bounds.MinSize = Vector2.new(282, 125)
		bounds.MaxSize = Vector2.new(396, 492)
	end
	local sorting = "Level"
	local draw: () -> ()
	local headings: { TextButton } = {}
	for i, label in { "HUNTER", "LEVEL", "COINS" } do
		local left = if i == 1 then 0 elseif i == 2 then 0.53 else 0.72
		local width = if i == 1 then 0.51 elseif i == 2 then 0.18 else 0.25
		headings[i] = UIKit.button({
			Name = "Sort" .. i,
			Position = UDim2.fromScale(left, 0),
			Size = UDim2.new(width, 0, 0, 30),
			Text = label,
			TextColor3 = Color3.fromRGB(163, 202, 214),
			MaxTextSize = 12,
			Parent = body,
		}, function()
			sorting = if i == 1 then "Hunter" elseif i == 2 then "Level" else "Coins"
			draw()
		end)
	end
	local list = Instance.new("ScrollingFrame")
	list.Size = UDim2.new(1, 0, 1, -36)
	list.Position = UDim2.fromOffset(0, 36)
	list.BackgroundTransparency = 1
	list.ScrollBarThickness = 4
	list.ScrollBarImageColor3 = C.Accent
	list.BorderSizePixel = 0
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.Parent = body
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 4)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	draw = function()
		for i, b in headings do
			UIKit.tab(
				b,
				(i == 1 and sorting == "Hunter") or (i == 2 and sorting == "Level") or (i == 3 and sorting == "Coins")
			)
		end
		UIKit.clearList(list)
		local rows = Players:GetPlayers()
		if bounds then
			bounds.MaxSize = Vector2.new(396, math.clamp(103 + #rows * 42, 145, 492))
		end
		table.sort(rows, function(a: Player, b: Player)
			if sorting == "Hunter" then
				local aName, bName = string.lower(a.DisplayName), string.lower(b.DisplayName)
				if aName ~= bName then
					return aName < bName
				end
				return a.UserId < b.UserId
			end
			local x, y = tonumber(a:GetAttribute(sorting)) or 0, tonumber(b:GetAttribute(sorting)) or 0
			if x ~= y then
				return x > y
			end
			return a.UserId < b.UserId
		end)
		for i, pl in rows do
			local r = UIKit.frame({
				LayoutOrder = i,
				Size = UDim2.new(1, -8, 0, 38),
				BackgroundColor3 = if pl == player then C.Blue else C.PanelLight,
				Parent = list,
			})
			UIKit.corner(r, 8)
			local medal = UIKit.label({
				Size = UDim2.fromOffset(26, 26),
				Position = UDim2.fromOffset(4, 6),
				BackgroundTransparency = 0,
				BackgroundColor3 = if i == 1
					then C.Yellow
					elseif i == 2 then C.Muted
					elseif i == 3 then Color3.fromRGB(238, 155, 96)
					else C.Gray,
				Text = tostring(i),
				TextColor3 = if i <= 3 then C.Panel else C.Text,
				MaxTextSize = 14,
				Parent = r,
			})
			UIKit.corner(medal, 13)
			if pl == player then
				UIKit.stroke(r, C.Accent)
			end
			UIKit.label({
				Size = UDim2.new(0.53, -33, 1, 0),
				Position = UDim2.fromOffset(33, 0),
				Text = pl.DisplayName,
				TextColor3 = if i == 1 and pl ~= player then C.Yellow else C.Text,
				MaxTextSize = 15,
				Parent = r,
			})
			UIKit.label({
				Position = UDim2.fromScale(0.54, 0),
				Size = UDim2.fromScale(0.18, 1),
				Text = tostring(pl:GetAttribute("Level") or 1),
				MaxTextSize = 15,
				Parent = r,
			})
			UIKit.label({
				Position = UDim2.fromScale(0.73, 0),
				Size = UDim2.fromScale(0.26, 1),
				Text = "◈ " .. Format.abbreviate(tonumber(pl:GetAttribute("Coins")) or 0),
				TextColor3 = Color3.fromRGB(255, 215, 124),
				MaxTextSize = 15,
				Parent = r,
			})
		end
	end
	ClientState.PanelRequested:Connect(function(name: string)
		panel.Visible = name == "Rankings" and not panel.Visible
		if panel.Visible then
			draw()
		end
	end)
	task.spawn(function()
		while panel.Parent do
			task.wait(3)
			if panel.Visible then
				draw()
			end
		end
	end)
end

local function toolSlot(button: TextButton, tool: Tool)
	local old = button:FindFirstChild("Preview")
	if old then
		old:Destroy()
	end
	local vp = Instance.new("ViewportFrame")
	vp.Name = "Preview"
	vp.Size = UDim2.fromScale(0.93, 0.85)
	vp.Position = UDim2.fromScale(0.045, 0.1)
	vp.BackgroundTransparency = 1
	vp.Ambient = Color3.fromRGB(192, 208, 225)
	vp.LightColor = Color3.fromRGB(255, 248, 219)
	vp.LightDirection = Vector3.new(-0.6, -1, 0.3)
	vp.Parent = button
	local model = Instance.new("Model")
	local center = tool:FindFirstChild("Handle")
	if not center or not center:IsA("BasePart") then
		vp:Destroy()
		return
	end
	for _, b in tool:GetChildren() do
		if b:IsA("BasePart") then
			local clone = b:Clone()
			clone:ClearAllChildren()
			clone.Anchored = true
			clone.CFrame = center.CFrame:ToObjectSpace(b.CFrame)
			clone.Parent = model
		end
	end
	model.Parent = vp
	local box, extent = model:GetBoundingBox()
	local camera = Instance.new("Camera")
	camera.FieldOfView = 35
	-- Show the forward end at the top right for both local tool axes.
	local config = CombatConfig.Weapons[tostring(tool:GetAttribute("WeaponId"))]
	local side = if config and config.Kind == "Melee" then -1 else 1
	camera.CFrame = CFrame.lookAt(box.Position + Vector3.new(side, 0.24, 0.14) * extent.Magnitude * 1.52, box.Position)
		* CFrame.Angles(0, 0, -0.56)
	camera.Parent = vp
	vp.CurrentCamera = camera
end
local keys = { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.M, Enum.KeyCode.Q, Enum.KeyCode.R }
local captions = { "1", "2", "M", "Q", "R" }
local function glyph(b: TextButton, index: number)
	local function tile(x: number, y: number, w: number, h: number, angle: number, color: Color3, r: number)
		local f = UIKit.frame({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(x, y),
			Size = UDim2.fromScale(w, h),
			Rotation = angle,
			BackgroundColor3 = color,
			Parent = b,
		})
		UIKit.corner(f, r)
	end
	local cyan = Color3.fromRGB(71, 241, 222)
	local silver = Color3.fromRGB(211, 228, 228)
	if index == 3 then
		tile(0.5, 0.53, 0.58, 0.58, 0, silver, 100)
		tile(0.5, 0.53, 0.61, 0.1, 0, C.Panel, 2)
		tile(0.5, 0.53, 0.27, 0.27, 0, C.PanelLight, 100)
		tile(0.5, 0.53, 0.18, 0.18, 0, cyan, 100)
	elseif index == 4 then
		tile(0.5, 0.56, 0.58, 0.48, 0, Color3.fromRGB(213, 91, 66), 6)
		tile(0.5, 0.56, 0.1, 0.33, 0, silver, 2)
		tile(0.5, 0.56, 0.32, 0.1, 0, silver, 2)
	else
		tile(0.5, 0.54, 0.32, 0.58, 32, silver, 6)
		tile(0.5, 0.54, 0.22, 0.38, 32, cyan, 3)
		tile(0.66, 0.29, 0.34, 0.12, 32, C.Muted, 3)
	end
end
function Deck.Start()
	rankings()
	local screen = UIKit.hud()
	local bar = UIKit.frame({
		Name = "Loadout",
		AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.fromScale(0.36, 0.11),
		Position = UDim2.fromScale(0.5, 0.985),
		BackgroundTransparency = 1,
		Parent = screen,
	})
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 5.45
	aspect.Parent = bar
	local limit = Instance.new("UISizeConstraint")
	limit.MinSize = Vector2.new(218, 40)
	limit.MaxSize = Vector2.new(327, 60)
	limit.Parent = bar
	local tools: { [number]: Tool } = {}
	local buttons: { TextButton } = {}
	local outlines: { UIStroke } = {}
	local counts: { [number]: TextLabel } = {}
	local custom = false
	local function activate(i: number)
		if i == 3 then
			ClientState.PanelRequested:Fire("Mutants")
		elseif i == 4 or i == 5 then
			Net.get("UseConsumable"):FireServer(if i == 4 then "Medkit" else "RegenSerum")
		else
			local tool = tools[i]
			local char = player.Character
			local humanoid = char and char:FindFirstChildOfClass("Humanoid")
			if tool and humanoid and humanoid.Health > 0 then
				if tool.Parent == char then
					humanoid:UnequipTools()
				elseif tool.Parent == player:FindFirstChildOfClass("Backpack") then
					humanoid:EquipTool(tool)
				end
			end
		end
	end
	local hints: { TextLabel } = {}
	for i, key in captions do
		local b = UIKit.button({
			Name = "Slot" .. i,
			Text = "",
			BackgroundColor3 = C.Panel,
			BackgroundTransparency = 0.13,
			Position = UDim2.fromScale((i - 1) * 0.204, 0),
			Size = UDim2.fromScale(0.183, 1),
			Parent = bar,
		}, function()
			activate(i)
		end)
		buttons[i] = b
		outlines[i] = UIKit.stroke(b, C.Edge, 1.5)
		hints[i] = UIKit.label({
			Name = "KeyHint",
			Text = key,
			Size = UDim2.fromScale(0.27, 0.29),
			Position = UDim2.fromScale(0.025, 0.01),
			MaxTextSize = 13,
			ZIndex = 2,
			Parent = b,
		})
		if i > 2 then
			glyph(b, i)
		end
		if i >= 4 then
			counts[i] = UIKit.label({
				Text = "",
				Position = UDim2.fromScale(0.62, 0.67),
				Size = UDim2.fromScale(0.36, 0.29),
				TextStrokeTransparency = 0.1,
				MaxTextSize = 13,
				Parent = b,
			})
		end
	end
	local function updateHints()
		for _, hint in hints do
			hint.Visible = Input.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
		end
	end
	Input:GetPropertyChangedSignal("PreferredInput"):Connect(updateHints)
	updateHints()
	ClientState.Changed:Connect(function(data: any)
		counts[4].Text = tostring(data.Consumables.Medkit or 0)
		counts[5].Text = tostring(data.Consumables.RegenSerum or 0)
	end)
	Input.InputBegan:Connect(function(key, processed)
		if processed or not custom or not screen.Enabled or Input:GetFocusedTextBox() then
			return
		end
		if key.KeyCode == keys[1] then
			activate(1)
		elseif key.KeyCode == keys[2] then
			activate(2)
		end
	end)
	local function update()
		local pack = player:FindFirstChildOfClass("Backpack")
		local char = player.Character
		if not pack or not char then
			return
		end
		local loadout: { [number]: Tool } = {}
		local fallback = Input.PreferredInput == Enum.PreferredInput.Gamepad
		for _, parent in { pack, char } do
			for _, tool in parent:GetChildren() do
				if tool:IsA("Tool") then
					local config = CombatConfig.Weapons[tostring(tool:GetAttribute("WeaponId"))]
					if not config then
						fallback = true
						continue
					end
					local i = if config.Kind == "Melee" then 1 else 2
					if loadout[i] then
						fallback = true
					end
					loadout[i] = tool
				end
			end
		end
		if custom == fallback then
			local ok = pcall(function()
				StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, fallback)
			end)
			if ok then
				custom = not fallback
			end
		end
		bar.Position = if custom then UDim2.fromScale(0.5, 0.985) else UDim2.new(0.5, 0, 1, -78)
		for i = 1, 2 do
			local t = loadout[i]
			buttons[i].Visible = custom and t ~= nil
			outlines[i].Color = if t and t.Parent == char then C.Accent else C.Edge
			if t and (t ~= tools[i] or not buttons[i]:FindFirstChild("Preview")) then
				toolSlot(buttons[i], t)
			end
		end
		tools = loadout
	end
	task.spawn(function()
		while bar.Parent do
			update()
			task.wait(0.18)
		end
	end)
end
return Deck
