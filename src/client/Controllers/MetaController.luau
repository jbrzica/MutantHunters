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
	  ReducedMotion -> player attribute "ReducedMotion" (read by EffectsController / BossBar)
	  MusicVolume / SfxVolume -> SoundGroups "Music" / "Effects" in SoundService (the game has no
	  sounds yet; future sounds should use these groups so the sliders work for them).
]]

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
local tutorialText: TextLabel
local settingsPanel: Frame
local storePanel: Frame
local devPanel: Frame?
local settingsButtons: { [string]: TextButton } = {}
local volumeLabels: { [string]: TextLabel } = {}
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
		motion.Text = if settings.ReducedMotion then "Reduced motion: ON" else "Reduced motion: OFF"
	end
	for key, label in volumeLabels do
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
		Size = UDim2.fromScale(0.22, 0.075),
		Position = UDim2.fromScale(0.01, 0.235),
		BackgroundTransparency = 0.15,
		Visible = false,
		Stroke = C.Accent,
		Parent = screen,
	})
	local size = Instance.new("UISizeConstraint")
	size.MaxSize = Vector2.new(330, 64)
	size.MinSize = Vector2.new(190, 44)
	size.Parent = tutorialCard
	UIKit.corner(tutorialCard)
	UIKit.padding(tutorialCard, 4)
	tutorialText = UIKit.label({
		Size = UDim2.fromScale(0.74, 1),
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = tutorialCard,
	})
	UIKit.button({
		Size = UDim2.fromScale(0.24, 0.8),
		Position = UDim2.fromScale(0.76, 0.1),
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
		tutorialText.Text = string.format("OBJECTIVE %d/%d  %s", step :: number, #TutorialConfig.Steps, info.Text)
	end
end

---------------------------------------------------------------------------------------------------
-- Settings
---------------------------------------------------------------------------------------------------

local function row(parent: Instance, index: number): UDim2
	return UDim2.fromScale(0, (index - 1) * 0.13)
end

local function buildSettings(screen: ScreenGui)
	local panel, body = UIKit.window("Settings", "SETTINGS & HELP", screen)
	settingsPanel = panel
	settingsButtons.ReducedMotion = UIKit.button({
		Size = UDim2.fromScale(1, 0.11),
		Position = row(body, 1),
		Text = "Reduced motion: OFF",
		Parent = body,
	}, function()
		settings.ReducedMotion = not settings.ReducedMotion
		save()
	end)
	for i, key in { "MusicVolume", "SfxVolume" } do
		local y = row(body, i + 1)
		volumeLabels[key] = UIKit.label({
			Size = UDim2.fromScale(0.5, 0.11),
			Position = y,
			Text = "",
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = body,
		})
		for j, delta in { -0.1, 0.1 } do
			UIKit.button({
				Size = UDim2.fromScale(0.22, 0.11),
				Position = y + UDim2.fromScale(0.52 + (j - 1) * 0.24, 0),
				Text = if delta < 0 then "-" else "+",
				BackgroundColor3 = C.PanelLight,
				Parent = body,
			}, function()
				settings[key] = math.clamp(math.floor(((settings[key] or 0) + delta) * 10 + 0.5) / 10, 0, 1)
				save()
			end)
		end
	end
	UIKit.label({
		Size = UDim2.fromScale(1, 0.07),
		Position = row(body, 4),
		Text = "The game has no sound yet; the volume settings are saved for when it does.",
		TextColor3 = C.Muted,
		Parent = body,
	})
	UIKit.button({
		Size = UDim2.fromScale(0.49, 0.11),
		Position = row(body, 5) - UDim2.fromScale(0, 0.04),
		Text = "Restart tutorial",
		BackgroundColor3 = C.Gray,
		Parent = body,
	}, function()
		Net.get("TutorialAction"):FireServer("Restart")
	end)
	UIKit.button({
		Size = UDim2.fromScale(0.49, 0.11),
		Position = row(body, 5) + UDim2.fromScale(0.51, -0.04),
		Text = "Skip tutorial",
		BackgroundColor3 = C.Gray,
		Parent = body,
	}, function()
		Net.get("TutorialAction"):FireServer("Skip")
	end)
	UIKit.label({
		Size = UDim2.fromScale(1, 0.34),
		Position = row(body, 6),
		Text = "Hunt in the field, carry capsules to your lab, research them into mutants and team up.\n"
			.. "Keys: G drop capsule, Q medkit, R serum, M mutants, N lab, B shop, P gear, I codex, J journal, K arena, L door, O settings.\n"
			.. "The open world is co-op only. The only PvP is the ranked arena.",
		TextColor3 = C.Muted,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		MaxTextSize = 16,
		Parent = body,
	})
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
	local panel, body = UIKit.window("Store", "STORE", screen)
	storePanel = panel
	local list = UIKit.frame({ Size = UDim2.fromScale(1, 0.86), BackgroundTransparency = 1, Parent = body })
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0.02, 0)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list

	local function item(order: number, title: string, text: string, configured: boolean, onBuy: () -> ()): TextLabel
		local card = UIKit.frame({
			Size = UDim2.fromScale(1, 0.22),
			BackgroundColor3 = C.PanelLight,
			LayoutOrder = order,
			Parent = list,
		})
		UIKit.corner(card, 6)
		UIKit.padding(card, 4)
		UIKit.label({
			Size = UDim2.fromScale(0.7, 0.45),
			Text = title,
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = card,
		})
		local detail = UIKit.label({
			Size = UDim2.fromScale(0.7, 0.5),
			Position = UDim2.fromScale(0, 0.5),
			Text = text,
			TextColor3 = C.Muted,
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = card,
		})
		local buy = UIKit.button({
			Size = UDim2.fromScale(0.28, 0.8),
			Position = UDim2.fromScale(0.72, 0.1),
			Text = "BUY",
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
	local panel, body = UIKit.window("DevPanel", "[TEST] DEV TOOLS (Studio only)", screen)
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
	for i, entry in commands do
		local column = (i - 1) % 2
		local line = math.floor((i - 1) / 2)
		UIKit.button({
			Size = UDim2.fromScale(0.49, 0.12),
			Position = UDim2.fromScale(column * 0.51, line * 0.14),
			Text = entry.Label,
			BackgroundColor3 = C.Amber,
			Parent = body,
		}, entry.Run)
	end
end

---------------------------------------------------------------------------------------------------

local function buildButtons(screen: ScreenGui)
	local bar = UIKit.frame({
		Name = "MetaButtons",
		AnchorPoint = Vector2.new(0, 1),
		Size = UDim2.fromScale(0.2, 0.05),
		Position = UDim2.fromScale(0.01, 0.985),
		BackgroundTransparency = 1,
		Parent = screen,
	})
	local size = Instance.new("UISizeConstraint")
	size.MaxSize = Vector2.new(300, 42)
	size.MinSize = Vector2.new(180, 32)
	size.Parent = bar
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0.02, 0)
	layout.Parent = bar
	UIKit.button(
		{ Size = UDim2.fromScale(0.48, 1), Text = "SETTINGS", BackgroundColor3 = C.Gray, Parent = bar },
		function()
			ClientState.PanelRequested:Fire("Settings")
		end
	)
	UIKit.button(
		{ Size = UDim2.fromScale(0.48, 1), Text = "STORE", BackgroundColor3 = C.Gray, Parent = bar },
		function()
			ClientState.PanelRequested:Fire("Store")
		end
	)
	local devButton = UIKit.button({
		Size = UDim2.fromScale(0.3, 1),
		Text = "DEV",
		BackgroundColor3 = C.Amber,
		Visible = false,
		Parent = bar,
	}, function()
		ClientState.PanelRequested:Fire("Dev")
	end)
	local function showDev()
		local allowed = player:GetAttribute("DevTools") == true
		devButton.Visible = allowed
		if allowed and not devPanel then
			buildDev(screen)
		end
	end
	player:GetAttributeChangedSignal("DevTools"):Connect(showDev)
	showDev()
end

function MetaController.Start()
	local screen = UIKit.getScreen()
	buildTutorial(screen)
	buildSettings(screen)
	buildStore(screen)
	buildButtons(screen)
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
