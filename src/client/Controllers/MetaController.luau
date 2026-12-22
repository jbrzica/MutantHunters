--!strict
--[[
	MetaController
	==============
	  * Tutorial card (left, under the stats box): the current step from the player attribute
	    "TutorialStep" (set by PlayerMetaService) with a SKIP button.
	  * Settings window (O key or the SETTINGS button): reduced motion, music / effects volume,
	    tutorial skip / restart, short help. Saved on the server (SaveSettings).
	  * Store window (STORE button): boosts and passes from MonetizationConfig. Items without a real
	    id show "Not available yet" and their buttons are disabled; nothing is ever bought here
	    without Roblox's own purchase prompt.
	  * Dev panel (Studio + mock data only, player attribute "DevTools"): start an event, mock
	    purchases, coins / XP. Ordinary players never see it.

	Settings applied on this client:
	  ReducedMotion -> player attribute "ReducedMotion" (read by effects and scenery)
	  MusicVolume / SfxVolume -> SoundGroups "Music" / "Effects" in SoundService.
]]

local Input = game:GetService("UserInputService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Util.Net)
local TutorialConfig = require(Shared.Config.TutorialConfig)
local MonetizationConfig = require(Shared.Config.MonetizationConfig)
local EventConfig = require(Shared.Config.EventConfig)

local Client = script.Parent.Parent
local ClientState = require(Client.ClientState)
local UIKit = require(Client.UIKit)

local player = Players.LocalPlayer
local C = UIKit.Colors

local MetaController = {}

local tutorialCard: Frame
local tutorialTitle: TextLabel
local tutorialText: TextLabel
local settingsPanel: Frame
local storePanel: Frame
local devPanel: Frame?
local settingsButtons: { [string]: TextButton } = {}
local volumeLabels: { [string]: TextLabel } = {}
local volumeFills: { [string]: Frame } = {}
local boostLabels: { [string]: TextLabel } = {}
local snapshotReceivedAt = os.clock()

-- local copy of the settings, sent to the server when changed
local settings: { [string]: any } = { ReducedMotion = false, MusicVolume = 0.5, SfxVolume = 0.8 }

local function soundGroup(name: string): SoundGroup
	local group = SoundService:FindFirstChild(name)
	if group and group:IsA("SoundGroup") then
		return group
	end
	local created = Instance.new("SoundGroup")
	created.Name = name
	created.Parent = SoundService
	return created
end

local function applySettings()
	player:SetAttribute("ReducedMotion", settings.ReducedMotion == true)
	soundGroup("Music").Volume = settings.MusicVolume or 0.5
	soundGroup("Effects").Volume = settings.SfxVolume or 0.8
	local motion = settingsButtons.ReducedMotion
	if motion then
		motion.Text = if settings.ReducedMotion then "Reduced motion     •     ON" else "Reduced motion     /     OFF"
		UIKit.tab(motion, settings.ReducedMotion == true)
	end
	for key, label in volumeLabels do
		volumeFills[key].Size = UDim2.fromScale(math.clamp(settings[key] or 0, 0, 1), 1)
		label.Text = string.format(
			"%s %d%%",
			if key == "MusicVolume" then "Music" else "Effects",
			math.floor((settings[key] or 0) * 100 + 0.5)
		)
	end
end

local function save()
	applySettings()
	Net.get("SaveSettings"):FireServer({
		ReducedMotion = settings.ReducedMotion,
		MusicVolume = settings.MusicVolume,
		SfxVolume = settings.SfxVolume,
	})
end

local function setOpen(panel: Frame, open: boolean)
	panel.Visible = open
end

---------------------------------------------------------------------------------------------------
-- Tutorial card
---------------------------------------------------------------------------------------------------

local function buildTutorial(screen: ScreenGui)
	tutorialCard = UIKit.frame({
		Name = "TutorialCard",
		Size = UDim2.fromScale(0.24, 0.095),
		Position = UDim2.new(0.012, 0, 0, 110),
		BackgroundTransparency = 0.15,
		Visible = false,

		Parent = screen,
	})
	local size = Instance.new("UISizeConstraint")
	size.MaxSize = Vector2.new(260, 64)
	size.MinSize = Vector2.new(182, 58)
	size.Parent = tutorialCard
	UIKit.corner(tutorialCard, 10)
	UIKit.surface(tutorialCard)
	UIKit.padding(tutorialCard, 6)
	tutorialTitle = UIKit.label({
		Name = "Step",
		Size = UDim2.fromScale(0.72, 0.31),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.fromRGB(102, 235, 218),
		MaxTextSize = 13,
		Parent = tutorialCard,
	})
	tutorialText = UIKit.label({
		Name = "Objective",
		Size = UDim2.fromScale(0.72, 0.66),
		Position = UDim2.fromScale(0, 0.34),
		MaxTextSize = 15,
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = tutorialCard,
	})
	UIKit.button({
		Size = UDim2.fromScale(0.26, 0.84),
		Position = UDim2.fromScale(0.74, 0.08),
		MaxTextSize = 14,
		Text = "SKIP",
		BackgroundColor3 = C.Gray,
		Parent = tutorialCard,
	}, function()
		Net.get("TutorialAction"):FireServer("Skip")
	end)
end

local function refreshTutorial()
	local step = player:GetAttribute("TutorialStep")
	local info = if type(step) == "number" and step > 0 then TutorialConfig.Steps[step] else nil
	tutorialCard.Visible = info ~= nil
	if info then
		tutorialTitle.Text = string.format("FIELD GUIDE   %d/%d", step :: number, #TutorialConfig.Steps)
		tutorialText.Text = info.Text
	end
end

---------------------------------------------------------------------------------------------------
-- Settings
---------------------------------------------------------------------------------------------------

-- Use the available safe area on short landscape screens. Keep desktop windows compact.
local function fieldWindow(name: string, title: string, screen: ScreenGui): (Frame, Frame)
	local panel, body = UIKit.window(name, title, screen)
	panel.Size = UIKit.FieldWindowSize
	local bounds = panel:FindFirstChildOfClass("UISizeConstraint")
	if bounds then
		bounds.MaxSize = Vector2.new(640, 450)
	end
	return panel, body
end

local function row(index: number): UDim2
	return UDim2.fromScale(0, (index - 1) * 0.182)
end

local function buildSettings(screen: ScreenGui)
	local panel, body = fieldWindow("Settings", "Settings & Help", screen)
	settingsPanel = panel
	settingsButtons.ReducedMotion = UIKit.button({
		Size = UDim2.fromScale(1, 0.16),
		Position = row(1),
		Text = "Reduced motion: OFF",
		Parent = body,
	}, function()
		settings.ReducedMotion = not settings.ReducedMotion
		save()
	end)
	for i, key in { "MusicVolume", "SfxVolume" } do
		local y = row(i + 1)
		volumeLabels[key] = UIKit.label({
			Size = UDim2.fromScale(0.5, 0.118),
			Position = y,
			Text = "",
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = body,
		})
		local rail = UIKit.frame({
			Size = UDim2.new(0.48, 0, 0, 7),
			Position = y + UDim2.fromScale(0, 0.13),
			BackgroundColor3 = C.Gray,
			Parent = body,
		})
		UIKit.corner(rail, 3)
		local fill = UIKit.frame({ BackgroundColor3 = C.Accent, Parent = rail })
		UIKit.corner(fill, 3)
		volumeFills[key] = fill
		for j, delta in { -0.1, 0.1 } do
			UIKit.button({
				Size = UDim2.fromScale(0.23, 0.16),
				Position = y + UDim2.fromScale(0.52 + (j - 1) * 0.25, 0),
				Text = if delta < 0 then "− 10%" else "+ 10%",
				MaxTextSize = 15,
				BackgroundColor3 = C.PanelLight,
				Parent = body,
			}, function()
				settings[key] = math.clamp(math.floor(((settings[key] or 0) + delta) * 10 + 0.5) / 10, 0, 1)
				save()
			end)
		end
	end
	UIKit.button({
		Size = UDim2.fromScale(0.49, 0.16),
		Position = row(4),
		Text = "Restart tutorial",
		BackgroundColor3 = C.Gray,
		Parent = body,
	}, function()
		Net.get("TutorialAction"):FireServer("Restart")
	end)
	UIKit.button({
		Size = UDim2.fromScale(0.49, 0.16),
		Position = row(4) + UDim2.fromScale(0.51, 0),
		Text = "Skip tutorial",
		BackgroundColor3 = C.Gray,
		Parent = body,
	}, function()
		Net.get("TutorialAction"):FireServer("Skip")
	end)
	local help = UIKit.label({
		Name = "Tips",
		Size = UDim2.fromScale(1, 0.27),
		Position = row(5),
		TextColor3 = Color3.fromRGB(193, 212, 214),
		TextXAlignment = Enum.TextXAlignment.Left,
		MaxTextSize = 16,
		Parent = body,
	})
	help.BackgroundTransparency = 0.25
	help.BackgroundColor3 = C.PanelLight
	UIKit.corner(help, 9)
	UIKit.padding(help, 7)
	local function updateTips()
		local controls = if Input.PreferredInput == Enum.PreferredInput.Touch
			then "Tap a weapon, then tap a mutant to attack."
			elseif
				Input.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
			then "1 / 2 equip weapons    Click to attack    G drop    Q medkit    R serum"
			else "Equip a weapon from your backpack."
		help.Text = controls
			.. "\nBring capsules to your lab. PvP is arena only.\nAdjust Effects for wind and waterfall sounds."
	end
	Input:GetPropertyChangedSignal("PreferredInput"):Connect(updateTips)
	updateTips()
end

---------------------------------------------------------------------------------------------------
-- Store
---------------------------------------------------------------------------------------------------

local function sortedKeys(map: { [string]: any }): { string }
	local keys = {}
	for key in map do
		table.insert(keys, key)
	end
	table.sort(keys)
	return keys
end

local function buildStore(screen: ScreenGui)
	local panel, body = fieldWindow("Store", "Hunter Store", screen)
	storePanel = panel
	local list = Instance.new("ScrollingFrame")
	list.Name = "Offers"
	list.ScrollBarImageColor3 = C.Yellow
	list.Size = UDim2.new(1, 0, 0.86, -38)
	list.Position = UDim2.fromOffset(0, 38)
	local tabs: { TextButton } = {}
	for i, label in { "All offers", "Boosts", "Passes" } do
		local b = UIKit.button({
			Name = "Offers" .. i,
			Text = label,
			Size = UDim2.new(1 / 3, -6, 0, 32),
			Position = UDim2.fromScale((i - 1) / 3, 0),
			MaxTextSize = 14,
			Parent = body,
		}, function()
			for j, t in tabs do
				UIKit.tab(t, i == j)
			end
			for _, card in list:GetChildren() do
				if card:IsA("Frame") then
					card.Visible = i == 1 or card:GetAttribute("Group") == i
				end
			end
			list.CanvasPosition = Vector2.zero
		end)
		tabs[i] = b
		UIKit.tab(b, i == 1)
	end
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 4
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.Parent = body
	local layout = Instance.new("UIGridLayout")
	layout.CellPadding = UDim2.fromOffset(8, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	-- Fit two rows when possible. Base pixel sizes on the viewport, never the growing canvas.
	local function resize()
		local width, height = list.AbsoluteSize.X, list.AbsoluteSize.Y
		local columns = if width >= 408 then 2 else 1
		layout.CellSize =
			UDim2.fromOffset(math.max(1, math.floor(width / columns) - 8), math.max(100, math.floor(height / 2) - 4))
	end
	list:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
	resize()

	local offerGroup = 2
	local function item(order: number, title: string, text: string, configured: boolean, onBuy: () -> ()): TextLabel
		local card = UIKit.frame({
			Name = "Offer" .. order,
			BackgroundColor3 = C.PanelLight,
			LayoutOrder = order,
			Parent = list,
		})
		card:SetAttribute("Group", offerGroup)
		UIKit.corner(card, 9)
		UIKit.padding(card, 8)
		UIKit.stroke(card, C.Edge)
		UIKit.label({
			Size = UDim2.fromScale(1, 0.23),
			MaxTextSize = 18,
			Text = title,
			TextColor3 = C.Yellow,
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = card,
		})
		local detail = UIKit.label({
			Size = UDim2.fromScale(1, 0.38),
			Position = UDim2.fromScale(0, 0.235),
			MaxTextSize = 15,
			TextColor3 = Color3.fromRGB(193, 212, 214),
			Text = text,
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = card,
		})
		local buy = UIKit.button({
			BackgroundColor3 = if configured then C.Yellow else C.Gray,
			Size = UDim2.fromScale(1, 0.34),
			Position = UDim2.fromScale(0, 0.66),
			MaxTextSize = 16,
			Text = "Buy",
			Parent = card,
		}, onBuy)
		if not configured then
			UIKit.setEnabled(buy, false, "Not available yet")
		end
		return detail
	end

	local order = 0
	for _, key in sortedKeys(MonetizationConfig.Products) do
		local product = MonetizationConfig.Products[key]
		order += 1
		boostLabels[product.Boost] = item(
			order,
			product.DisplayName,
			product.Description,
			product.Id ~= nil and MonetizationConfig.Enabled,
			function()
				Net.get("BuyProduct"):FireServer(key)
			end
		)
	end
	offerGroup = 3
	for _, key in sortedKeys(MonetizationConfig.Passes) do
		local pass = MonetizationConfig.Passes[key]
		order += 1
		item(order, pass.DisplayName, pass.Description, pass.Id ~= nil and MonetizationConfig.Enabled, function()
			Net.get("BuyPass"):FireServer(key)
		end)
	end
	UIKit.label({
		Size = UDim2.fromScale(1, 0.12),
		Position = UDim2.fromScale(0, 0.88),
		Text = "Purchases never skip level or boss gates and never affect ranked battles.",
		TextColor3 = C.Muted,
		MaxTextSize = 15,
		Parent = body,
	})
end

local function refreshBoosts()
	local snapshot = ClientState.Snapshot
	if not snapshot or not snapshot.Boosts then
		return
	end
	local serverNow = snapshot.SnapshotTime + (os.clock() - snapshotReceivedAt)
	for _, key in sortedKeys(MonetizationConfig.Products) do
		local product = MonetizationConfig.Products[key]
		local label = boostLabels[product.Boost]
		local ends = (snapshot.Boosts :: any)[product.Boost] or 0
		local left = math.max(0, ends - serverNow)
		if label then
			label.Text = if left > 0
				then string.format("Active: %d:%02d left", math.floor(left / 60), math.floor(left % 60))
				else product.Description
		end
	end
end

---------------------------------------------------------------------------------------------------
-- Dev panel (Studio + mock data only)
---------------------------------------------------------------------------------------------------

local function buildDev(screen: ScreenGui)
	local panel, body = fieldWindow("DevPanel", "Developer tools   /   Studio", screen)
	devPanel = panel
	local commands: { { Label: string, Run: () -> () } } = {}
	for _, eventId in EventConfig.Order do
		table.insert(commands, {
			Label = "Start " .. EventConfig.Events[eventId].DisplayName,
			Run = function()
				Net.get("DevCommand"):FireServer("StartEvent", eventId)
			end,
		})
	end
	for _, key in sortedKeys(MonetizationConfig.Products) do
		table.insert(commands, {
			Label = "Mock buy " .. key,
			Run = function()
				Net.get("DevMockPurchase"):FireServer(key)
			end,
		})
	end
	table.insert(commands, {
		Label = "+10,000 coins",
		Run = function()
			Net.get("DevCommand"):FireServer("GiveCoins")
		end,
	})
	table.insert(commands, {
		Label = "+5,000 XP",
		Run = function()
			Net.get("DevCommand"):FireServer("GiveXp")
		end,
	})
	table.insert(commands, {
		Label = "Fast movement + jump",
		Run = function()
			Net.get("DevCommand"):FireServer("ToggleSurvey")
		end,
	})
	table.insert(commands, {
		Label = "Unlock map (test)",
		Run = function()
			Net.get("DevCommand"):FireServer("SurveyAccess")
		end,
	})
	for i, entry in commands do
		local column = (i - 1) % 2
		local line = math.floor((i - 1) / 2)
		UIKit.button({
			Name = "DevAction" .. i,
			Size = UDim2.fromScale(0.49, 0.145),
			Position = UDim2.fromScale(column * 0.51, line * 0.17),
			Text = entry.Label,
			BackgroundColor3 = if entry.Label:find("Mock") then C.PanelLight else C.Amber,
			TextColor3 = if entry.Label:find("Mock") then C.Text else C.Panel,
			Parent = body,
		}, entry.Run)
	end
end

---------------------------------------------------------------------------------------------------

-- Mock-only tools stay accessible from Settings, out of the normal field view.
function MetaController.Start()
	local screen = UIKit.getScreen()
	buildTutorial(UIKit.hud())
	buildSettings(screen)
	buildStore(screen)
	local function allowDev()
		if player:GetAttribute("DevTools") == true and not devPanel then
			buildDev(screen)
			local button = UIKit.button({
				Name = "DevShortcut",
				Text = "DEV",
				Size = UDim2.fromOffset(54, 34),
				Position = UDim2.new(1, -112, 0, 6),
				MaxTextSize = 12,
				Parent = settingsPanel,
			}, function()
				ClientState.PanelRequested:Fire("Dev")
			end)
			button.ZIndex = 4
		end
	end
	player:GetAttributeChangedSignal("DevTools"):Connect(allowDev)
	allowDev()
	applySettings()

	-- one panel at a time: opening one of ours closes the others (and other controllers close theirs)
	ClientState.PanelRequested:Connect(function(name: string)
		local panels: { [string]: Frame? } = { Settings = settingsPanel, Store = storePanel, Dev = devPanel }
		for panelName, panel in panels do
			if panel then
				setOpen(panel, panelName == name and not panel.Visible)
			end
		end
	end)

	player:GetAttributeChangedSignal("TutorialStep"):Connect(refreshTutorial)
	refreshTutorial()

	ClientState.Changed:Connect(function(snapshot: any)
		snapshotReceivedAt = os.clock()
		if snapshot.Settings then
			for key, value in snapshot.Settings do
				settings[key] = value
			end
			applySettings()
		end
		refreshBoosts()
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			if storePanel.Visible then
				refreshBoosts()
			end
		end
	end)
end

return MetaController
