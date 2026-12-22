--!strict
--[[
	HUDController
	=============
	Always-visible UI:
	  * top-left:   coins, income per second, rating, backpack x/y, level + tier + XP bar, health bar
	  * top-centre: current zone, combat status (SAFE ZONE / EXPLORING / IN COMBAT / BOSS FIGHT)
	                and the recovery-cache timer after a death (the open world is PvE only)
	  * bottom-centre: backpack banner "Backpack 2/4" with the carried rarities and a DROP button
	  * right side: collapsible field menu and server ranks
	  * notifications from the server

	Values come from player attributes the server sets (Coins, Level, Zone, CombatStatus,
	RecoveryCacheUntil, CarriedCount, CarryCapacity, CarriedRarities) and from the snapshot in ClientState. Nothing here can change
	game state except by firing a remote that the server validates.
]]

local Input = game:GetService("UserInputService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Format = require(Shared.Util.Format)
local Net = require(Shared.Util.Net)
local RarityConfig = require(Shared.Config.RarityConfig)
local WorldConfig = require(Shared.Config.WorldConfig)
local CaveConfig = require(Shared.Config.CaveConfig)

local Client = script.Parent.Parent
local ClientState = require(Client.ClientState)
local UIKit = require(Client.UIKit)

local player = Players.LocalPlayer
local C = UIKit.Colors

local HUDController = {}

local coinsLabel: TextLabel
local incomeLabel: TextLabel
local levelLabel: TextLabel
local xpFill: Frame
local healthFill: Frame
local healthLabel: TextLabel
local zoneLabel: TextLabel
local pvpLabel: TextLabel
local timerLabel: TextLabel
local carryFrame: Frame
local carryLabel: TextLabel
local notifyList: Frame

local function buildStats(screen: ScreenGui)
	local box = UIKit.frame({
		Name = "Stats",
		Size = UDim2.fromScale(0.28, 0.158),
		Position = UDim2.new(0.012, 0, 0, 24),
		BackgroundColor3 = Color3.fromRGB(25, 33, 40),
		BackgroundTransparency = 0.13,
		Parent = screen,
	})
	local size = Instance.new("UISizeConstraint")
	size.MinSize = Vector2.new(177, 64)
	size.MaxSize = Vector2.new(277, 78)
	size.Parent = box
	UIKit.corner(box, 17)
	UIKit.stroke(box, Color3.fromRGB(80, 96, 98), 1.5)
	local portrait = Instance.new("ImageLabel")
	portrait.Name = "Hunter"
	portrait.Size = UDim2.fromScale(0.21, 0.76)
	portrait.Position = UDim2.fromScale(0.022, 0.12)
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.Parent = portrait
	portrait.BackgroundColor3 = Color3.fromRGB(36, 78, 79)
	portrait.Image = string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150", player.UserId)
	portrait.Parent = box
	UIKit.corner(portrait, 100)
	UIKit.stroke(portrait, C.Edge, 2)
	local function text(x: number, y: number, w: number, h: number, color: Color3): TextLabel
		return UIKit.label({
			Size = UDim2.fromScale(w, h),
			Position = UDim2.fromScale(x, y),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = color,
			MaxTextSize = 15,
			Parent = box,
		})
	end
	levelLabel = text(0.26, 0.06, 0.38, 0.23, C.Text)
	coinsLabel = text(0.65, 0.06, 0.33, 0.23, C.Yellow)
	coinsLabel.TextXAlignment = Enum.TextXAlignment.Right
	incomeLabel = text(0.26, 0.75, 0.71, 0.18, Color3.fromRGB(206, 221, 222))
	local function bar(y: number, h: number, color: Color3): (Frame, Frame)
		local base = UIKit.frame({
			Size = UDim2.fromScale(0.7, h),
			Position = UDim2.fromScale(0.26, y),
			BackgroundColor3 = Color3.fromRGB(13, 20, 25),
			Parent = box,
		})
		local fill = UIKit.frame({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = color, Parent = base })
		UIKit.corner(base, 8)
		UIKit.corner(fill, 8)
		return base, fill
	end
	local _, xp = bar(0.63, 0.064, Color3.fromRGB(42, 210, 198))
	xpFill = xp
	local hpBack, hp = bar(0.33, 0.25, C.Green)
	healthFill = hp
	healthLabel = UIKit.label({
		Size = UDim2.fromScale(1, 1),
		Text = "100 / 100",
		ZIndex = 2,
		MaxTextSize = 15,
		TextStrokeTransparency = 0.48,
		Parent = hpBack,
	})
end

local function buildStatus(screen: ScreenGui)
	local box = UIKit.frame({
		Name = "Status",
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromScale(0.22, 0.11),
		Position = UDim2.fromScale(0.5, 0.01),
		BackgroundTransparency = 0.43,
		Parent = screen,
	})
	local size = Instance.new("UISizeConstraint")
	size.MinSize = Vector2.new(112, 40)
	size.MaxSize = Vector2.new(174, 54)
	size.Parent = box
	UIKit.corner(box)
	UIKit.padding(box, 4)
	zoneLabel = UIKit.label({ Size = UDim2.fromScale(1, 0.34), Text = "", Parent = box })
	pvpLabel = UIKit.label({
		Size = UDim2.fromScale(1, 0.33),
		Position = UDim2.fromScale(0, 0.34),
		Text = "",
		TextColor3 = C.Muted,
		Parent = box,
	})
	-- Combat tag / protection countdowns (empty when nothing is running)
	timerLabel = UIKit.label({
		Size = UDim2.fromScale(1, 0.33),
		Position = UDim2.fromScale(0, 0.67),
		Text = "",
		TextColor3 = C.Yellow,
		MaxTextSize = 18,
		Parent = box,
	})
end

local function buildCarry(screen: ScreenGui)
	carryFrame = UIKit.frame({
		Name = "Carry",
		AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.fromScale(0.4, 0.08),
		Position = UDim2.fromScale(0.5, 0.79),
		BackgroundTransparency = 0.2,
		Visible = false,
		Parent = screen,
	})
	local size = Instance.new("UISizeConstraint")
	size.MinSize = Vector2.new(204, 40)
	size.MaxSize = Vector2.new(520, 70)
	size.Parent = carryFrame
	UIKit.corner(carryFrame)
	UIKit.padding(carryFrame, 5)
	carryLabel = UIKit.label({
		Size = UDim2.fromScale(0.68, 1),
		TextXAlignment = Enum.TextXAlignment.Left,
		RichText = true, -- rarity names in their own colours
		Text = "",
		Parent = carryFrame,
	})
	local drop = UIKit.button({
		Size = UDim2.fromScale(0.3, 1),
		Position = UDim2.fromScale(0.7, 0),
		BackgroundColor3 = C.Red,
		Text = "DROP",
		Parent = carryFrame,
	}, function()
		Net.get("DropCapsule"):FireServer()
	end)
	local function updateDrop()
		drop.Text = if Input.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then "DROP (G)" else "DROP"
	end
	Input:GetPropertyChangedSignal("PreferredInput"):Connect(updateDrop)
	updateDrop()
end

local function buildButtons(screen: ScreenGui)
	local function menuChip(name: string, y: number, label: string, callback: () -> ()): TextButton
		local b = UIKit.button({
			Name = name,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(0.988, 0, 0.46, y),
			Size = UDim2.fromOffset(76, 38),
			Text = label,
			MaxTextSize = 13,
			BackgroundColor3 = C.Panel,
			Parent = screen,
		}, callback)
		UIKit.stroke(b, C.Accent)
		return b
	end
	local tray = UIKit.frame({
		Name = "Buttons",
		Size = UDim2.fromOffset(224, 233),
		Position = UDim2.new(0.988, -84, 0.49, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		Visible = false,
		Stroke = true,
		Parent = screen,
		ZIndex = 8,
	})
	UIKit.corner(tray, 12)
	UIKit.padding(tray, 8)
	local grid = Instance.new("UIGridLayout")
	grid.CellPadding = UDim2.fromOffset(6, 5)
	grid.CellSize = UDim2.fromOffset(101, 39)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = tray
	local function shut()
		tray.Visible = false
	end
	screen:GetPropertyChangedSignal("Enabled"):Connect(shut)
	local menu = menuChip("Menu", -10, "MENU", function()
		tray.Visible = not tray.Visible
	end)
	tray:GetPropertyChangedSignal("Visible"):Connect(function()
		menu.Text = if tray.Visible then "CLOSE" else "MENU"
	end)
	menuChip("Ranks", 35, "RANKS", function()
		shut()
		ClientState.PanelRequested:Fire("Rankings")
	end)
	local items = {
		{ "Journal", "Journal", "J" },
		{ "Gear", "Gear", "P" },
		{ "Mutants", "Mutants", "M" },
		{ "Lab", "Scientists", "N" },
		{ "Arena", "Arena", "K" },
		{ "Codex", "Codex", "I" },
		{ "Shop", "Shop", "B" },
		{ "Door", "Door", "L" },
		{ "Settings", "Settings", "O" },
		{ "Store", "Store" },
	}
	local shortcuts: { TextButton } = {}
	local badges: { TextLabel } = {}
	for i, item in items do
		shortcuts[i] = UIKit.button({
			Name = "Open" .. item[2],
			Text = item[1],
			LayoutOrder = i,
			MaxTextSize = 14,
			BackgroundColor3 = if i == 4 then C.Blue else C.PanelLight,
			Parent = tray,
		}, function()
			shut()
			if item[2] == "Door" then
				Net.get("ToggleLabDoor"):FireServer()
			else
				ClientState.PanelRequested:Fire(item[2])
			end
		end)
	end
	local function labCount()
		local data = ClientState.Snapshot
		if not data or not data.StoredCapsules then
			return
		end
		local count = #data.StoredCapsules
		local lab = shortcuts[4]
		local text = if count > 0 then "Lab (" .. count .. ")" else "Lab"
		items[4][1] = text
		lab.Text = if badges[4] and badges[4].Visible then "  " .. text else text
	end
	ClientState.Changed:Connect(labCount)
	local function updateShortcuts()
		local keyboard = Input.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
		for i, entry in items do
			local button = shortcuts[i]
			if not badges[i] then
				local cap = UIKit.label({
					Name = "Key",
					Text = entry[3] or "",
					BackgroundTransparency = 0,
					BackgroundColor3 = C.Panel,
					TextColor3 = C.Accent,
					MaxTextSize = 12,
					Position = UDim2.new(1, -26, 0.5, -11),
					Size = UDim2.fromOffset(22, 22),
					Parent = button,
				})
				UIKit.corner(cap, 5)
				badges[i] = cap
			end
			local show = keyboard and entry[3] ~= nil
			badges[i].Visible = show
			button.Text = if show then "  " .. entry[1] else entry[1]
			button.TextXAlignment = if show then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
		end
	end
	Input:GetPropertyChangedSignal("PreferredInput"):Connect(updateShortcuts)
	updateShortcuts()
	labCount()
end

local NOTIFY_COLORS = { Info = C.PanelLight, Success = C.Green, Warning = C.Yellow, Error = C.Red }

local function notify(message: string, kind: string)
	local item = UIKit.frame({
		Size = UDim2.fromScale(1, 0.2),
		BackgroundColor3 = NOTIFY_COLORS[kind] or C.PanelLight,
		BackgroundTransparency = 0.1,
		LayoutOrder = -math.floor(os.clock() * 1000),
		Parent = notifyList,
	})
	UIKit.corner(item, 6)
	UIKit.padding(item, 4)
	local text = UIKit.label({
		Size = UDim2.fromScale(1, 1),
		Text = message,
		TextColor3 = if kind == "Warning" then Color3.new(0, 0, 0) else C.Text,
		Parent = item,
	})
	-- keep at most 4 messages
	local frames: { Frame } = {}
	for _, child in notifyList:GetChildren() do
		if child:IsA("Frame") then
			table.insert(frames, child :: Frame)
		end
	end
	table.sort(frames, function(a: Frame, b: Frame): boolean
		return a.LayoutOrder < b.LayoutOrder
	end)
	for i = 5, #frames do
		frames[i]:Destroy()
	end
	task.delay(4, function()
		if item.Parent then
			local info = TweenInfo.new(0.5)
			TweenService:Create(item, info, { BackgroundTransparency = 1 }):Play()
			TweenService:Create(text, info, { TextTransparency = 1 }):Play()
			task.wait(0.5)
			item:Destroy()
		end
	end)
end

local function buildNotifications(screen: ScreenGui)
	notifyList = UIKit.frame({
		Name = "Notifications",
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromScale(0.36, 0.3),
		Position = UDim2.fromScale(0.5, 0.12),
		BackgroundTransparency = 1,
		Parent = screen,
	})
	local size = Instance.new("UISizeConstraint")
	size.MaxSize = Vector2.new(480, 220)
	size.Parent = notifyList
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0.03, 0)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = notifyList
end

local function refreshCoins()
	local coins = player:GetAttribute("Coins")
	coinsLabel.Text = "◈  " .. Format.abbreviate(if type(coins) == "number" then coins else 0)
end

local function attributeNumber(name: string, default: number): number
	local value = player:GetAttribute(name)
	return if type(value) == "number" then value else default
end

local function refreshIncomeLine()
	local snapshot = ClientState.Snapshot
	if not snapshot then
		return
	end
	incomeLabel.Text = string.format(
		"+%s/min   •   Rating %d   •   Bag %d/%d",
		Format.abbreviate(snapshot.IncomePerSecond * 60),
		snapshot.Rating,
		attributeNumber("CarriedCount", 0),
		attributeNumber("CarryCapacity", snapshot.CarryCapacity or 1)
	)
end

local function refreshSnapshot(snapshot: any)
	refreshIncomeLine()
	local tier = snapshot.Tier or 1
	if snapshot.MaxLevel and snapshot.Level >= snapshot.MaxLevel then
		levelLabel.Text = string.format("%d MAX  T%d", snapshot.Level, tier)
	else
		levelLabel.Text = string.format("Lv. %d    T%d", snapshot.Level, tier)
	end
	local ratio = if snapshot.XpToNext > 0 then math.clamp(snapshot.Xp / snapshot.XpToNext, 0, 1) else 1
	xpFill.Size = UDim2.fromScale(ratio, 1)
end

local function colouredRarity(rarity: string): string
	local info = RarityConfig.Rarities[rarity]
	if not info then
		return rarity
	end
	local c = UIKit.rgb(info.Color)
	return string.format('<font color="#%s">%s</font>', c:ToHex(), info.DisplayName)
end

local function refreshCarry()
	refreshIncomeLine()
	local count = attributeNumber("CarriedCount", 0)
	local capacity = attributeNumber("CarryCapacity", 1)
	local raritiesText = player:GetAttribute("CarriedRarities")
	if count > 0 and type(raritiesText) == "string" then
		local parts = {}
		for rarity in string.gmatch(raritiesText, "[^,]+") do
			table.insert(parts, colouredRarity(rarity))
		end
		carryFrame.Visible = true
		carryLabel.Text = string.format("Backpack %d/%d: %s", count, capacity, table.concat(parts, ", "))
		carryLabel.TextColor3 = C.Text
	else
		carryFrame.Visible = false
	end
end

-- Readable place name: "Cave: Abandoned Research Tunnels", "Inner Forest (Lv 4-7)", "Hub"...
local function placeName(): string
	local zone = player:GetAttribute("Zone")
	local layer = player:GetAttribute("CaveLayer")
	if type(layer) == "number" and layer > 0 and CaveConfig.Layers[layer] then
		return "Cave: " .. CaveConfig.Layers[layer].Name
	end
	local region = player:GetAttribute("Region")
	local tier = player:GetAttribute("Tier")
	if type(region) == "string" and WorldConfig.RegionNames[region] and type(zone) == "string" then
		local tierIndex = tonumber(string.match(zone, "^Tier(%d)")) or (if type(tier) == "number" then tier else 1)
		local levels = WorldConfig.RecommendedLevels[tierIndex] and WorldConfig.RecommendedLevels[tierIndex][region]
		local suffix = if levels then string.format(" (Lv %d-%d)", levels[1], levels[2]) else ""
		return string.format("T%d %s%s", tierIndex, WorldConfig.RegionNames[region], suffix)
	end
	return if type(zone) == "string" then zone else ""
end

local function refreshStatus()
	zoneLabel.Text = placeName()
	local parkour = player:GetAttribute("ParkourProgress")
	if type(parkour) == "string" then
		zoneLabel.Text ..= "  |  Parkour " .. parkour
	end
	local status = player:GetAttribute("CombatStatus")
	local text = if type(status) == "string" then status else ""
	pvpLabel.Text = text
	pvpLabel.TextColor3 = if text == "IN COMBAT" or text == "BOSS FIGHT"
		then C.Red
		elseif text == "SAFE ZONE" then C.Green
		else C.Muted

	-- Timers (all run at the same time; show every one that is active)
	local serverNow = workspace:GetServerTimeNow()
	local timers = {}
	local cacheLeft = attributeNumber("RecoveryCacheUntil", 0) - serverNow
	if cacheLeft > 0 then
		table.insert(timers, "Recover your capsules: " .. Format.time(cacheLeft))
	end
	timerLabel.Text = table.concat(timers, "  |  ")
	local box = zoneLabel.Parent :: Frame
	box.Visible = not (text == "SAFE ZONE" and #timers == 0 and not parkour)
		and (UIKit.hud().AbsoluteSize.X >= 640 or text == "IN COMBAT" or #timers > 0)
end

local function refreshHealth()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	local ratio = if humanoid.MaxHealth > 0 then math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1) else 0
	healthFill.Size = UDim2.fromScale(ratio, 1)
	healthFill.BackgroundColor3 = if ratio > 0.5 then C.Green elseif ratio > 0.25 then C.Yellow else C.Red
	healthLabel.Text = string.format("%d / %d", math.ceil(humanoid.Health), math.ceil(humanoid.MaxHealth))
end

-- Studio's legacy chat opens over the portrait. Only move a default-sized desktop
-- chat and leave the input bar, channels and modern TextChatService untouched.
local function placeLegacyChat()
	local gui = game:GetService("StarterGui")
	if not game:IsLoaded() then
		game.Loaded:Wait()
	end
	task.wait(1.7)
	local cam = workspace.CurrentCamera
	if not cam or cam.ViewportSize.X < 980 or cam.ViewportSize.Y < 560 then
		return
	end
	for _ = 1, 16 do
		local ok, ready = pcall(function()
			local pos = gui:GetCore("ChatWindowPosition")
			local extent = gui:GetCore("ChatWindowSize")
			if typeof(pos) ~= "UDim2" or typeof(extent) ~= "UDim2" then
				return false
			end
			if pos == UDim2.new() and math.abs(extent.X.Scale - 0.4) < 0.01 then
				gui:SetCore("ChatWindowSize", UDim2.fromScale(0.27, 0.28))
				gui:SetCore("ChatWindowPosition", UDim2.fromScale(0.012, 0.66))
			end
			return true
		end)
		if ok and ready then
			return
		end
		task.wait(0.25)
	end
end

function HUDController.Start()
	task.spawn(placeLegacyChat)
	local screen = UIKit.hud()
	buildStats(screen)
	buildStatus(screen)
	buildCarry(screen)
	buildButtons(screen)
	buildNotifications(screen)

	player:GetAttributeChangedSignal("Coins"):Connect(refreshCoins)
	for _, name in { "CarriedCount", "CarryCapacity", "CarriedRarities" } do
		player:GetAttributeChangedSignal(name):Connect(refreshCarry)
	end
	ClientState.Changed:Connect(refreshSnapshot)
	ClientState.Notified:Connect(notify)
	refreshCoins()
	refreshCarry()
	if ClientState.Snapshot then
		refreshSnapshot(ClientState.Snapshot)
	end

	-- Cheap UI refresh 4x per second (status countdown + health bar).
	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt: number)
		accumulator += dt
		if accumulator >= 0.25 then
			accumulator = 0
			refreshStatus()
			refreshHealth()
		end
	end)
end

return HUDController
