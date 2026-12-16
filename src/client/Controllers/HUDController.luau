--!strict
--[[
	HUDController
	=============
	Always-visible UI:
	  * top-left:   coins, income per second, rating, backpack x/y, level + tier + XP bar, health bar
	  * top-centre: current zone, PvP status (protected / vulnerable / safe) and timers
	                (respawn protection, protection from your last killer, combat tag)
	  * bottom-centre: backpack banner "Backpack 2/4" with the carried rarities and a DROP button
	  * right side: big touch-friendly buttons (Gear, Mutants, Lab, Door, Medkit, Serum)
	  * notifications from the server

	Values come from player attributes the server sets (Coins, Level, Zone, PvPStatus,
	ProtectedUntil, CombatTagUntil, KillerProtectedUntil, KillerName, CarriedCount, CarryCapacity,
	CarriedRarities) and from the snapshot in ClientState. Nothing here can change
	game state except by firing a remote that the server validates.
]]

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
		Size = UDim2.fromScale(0.22, 0.2),
		Position = UDim2.fromScale(0.01, 0.02),
		BackgroundTransparency = 0.25,
		Parent = screen,
	})
	local size = Instance.new("UISizeConstraint")
	size.MinSize = Vector2.new(170, 110)
	size.MaxSize = Vector2.new(320, 170)
	size.Parent = box
	UIKit.corner(box)
	UIKit.padding(box, 6)

	coinsLabel = UIKit.label({
		Size = UDim2.fromScale(1, 0.3),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.Yellow,
		MaxTextSize = 28,
		Text = "Coins: 0",
		Parent = box,
	})
	incomeLabel = UIKit.label({
		Size = UDim2.fromScale(1, 0.18),
		Position = UDim2.fromScale(0, 0.3),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.Muted,
		Text = "+0/s",
		Parent = box,
	})
	levelLabel = UIKit.label({
		Size = UDim2.fromScale(1, 0.18),
		Position = UDim2.fromScale(0, 0.5),
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "Level 1",
		Parent = box,
	})

	local xpBack = UIKit.frame({
		Size = UDim2.fromScale(1, 0.1),
		Position = UDim2.fromScale(0, 0.69),
		BackgroundColor3 = C.PanelLight,
		Parent = box,
	})
	UIKit.corner(xpBack, 4)
	xpFill = UIKit.frame({ Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.Blue, Parent = xpBack })
	UIKit.corner(xpFill, 4)

	local hpBack = UIKit.frame({
		Size = UDim2.fromScale(1, 0.16),
		Position = UDim2.fromScale(0, 0.84),
		BackgroundColor3 = C.PanelLight,
		Parent = box,
	})
	UIKit.corner(hpBack, 4)
	healthFill = UIKit.frame({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.Green, Parent = hpBack })
	UIKit.corner(healthFill, 4)
	healthLabel = UIKit.label({ Size = UDim2.fromScale(1, 1), Text = "100 / 100", ZIndex = 2, Parent = hpBack })
end

local function buildStatus(screen: ScreenGui)
	local box = UIKit.frame({
		Name = "Status",
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromScale(0.32, 0.12),
		Position = UDim2.fromScale(0.5, 0.01),
		BackgroundTransparency = 0.35,
		Parent = screen,
	})
	local size = Instance.new("UISizeConstraint")
	size.MinSize = Vector2.new(210, 60)
	size.MaxSize = Vector2.new(440, 105)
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
		Position = UDim2.fromScale(0.5, 0.86),
		BackgroundTransparency = 0.2,
		Visible = false,
		Parent = screen,
	})
	local size = Instance.new("UISizeConstraint")
	size.MinSize = Vector2.new(260, 44)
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
	UIKit.button({
		Size = UDim2.fromScale(0.3, 1),
		Position = UDim2.fromScale(0.7, 0),
		BackgroundColor3 = C.Red,
		Text = "DROP (G)",
		Parent = carryFrame,
	}, function()
		Net.get("DropCapsule"):FireServer()
	end)
end

local function buildButtons(screen: ScreenGui)
	-- Right side, above the mobile jump button.
	local column = UIKit.frame({
		Name = "Buttons",
		AnchorPoint = Vector2.new(1, 0.5),
		Size = UDim2.fromScale(0.09, 0.54),
		Position = UDim2.fromScale(0.99, 0.42),
		BackgroundTransparency = 1,
		Parent = screen,
	})
	local size = Instance.new("UISizeConstraint")
	size.MinSize = Vector2.new(64, 270)
	size.MaxSize = Vector2.new(110, 440)
	size.Parent = column
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0.012, 0)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = column

	local entries: { { any } } = {
		{
			"Journal (J)",
			C.Yellow,
			function()
				ClientState.PanelRequested:Fire("Journal")
			end,
		},
		{
			"Gear (P)",
			C.Yellow,
			function()
				ClientState.PanelRequested:Fire("Gear")
			end,
		},
		{
			"Mutants (M)",
			C.Blue,
			function()
				ClientState.PanelRequested:Fire("Mutants")
			end,
		},
		{
			"Lab (N)",
			C.Blue,
			function()
				ClientState.PanelRequested:Fire("Scientists")
			end,
		},
		{
			"Door (L)",
			C.Gray,
			function()
				Net.get("ToggleLabDoor"):FireServer()
			end,
		},
		{
			"Medkit (Q)",
			C.Green,
			function()
				Net.get("UseConsumable"):FireServer("Medkit")
			end,
		},
		{
			"Serum (R)",
			C.Green,
			function()
				Net.get("UseConsumable"):FireServer("RegenSerum")
			end,
		},
	}
	for index, entry in entries do
		UIKit.button({
			Size = UDim2.fromScale(1, 0.115), -- 8 buttons + padding fit the column
			LayoutOrder = index,
			BackgroundColor3 = entry[2],
			Text = entry[1],
			MaxTextSize = 16,
			Parent = column,
		}, entry[3] :: () -> ())
	end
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
	coinsLabel.Text = "Coins: " .. Format.abbreviate(if type(coins) == "number" then coins else 0)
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
		"+%s/s   Rating %d   Bag %d/%d",
		Format.abbreviate(snapshot.IncomePerSecond),
		snapshot.Rating,
		attributeNumber("CarriedCount", 0),
		attributeNumber("CarryCapacity", snapshot.CarryCapacity or 1)
	)
end

local function refreshSnapshot(snapshot: any)
	refreshIncomeLine()
	local tier = snapshot.Tier or 1
	if snapshot.MaxLevel and snapshot.Level >= snapshot.MaxLevel then
		levelLabel.Text = string.format("Level %d (MAX)  Tier %d", snapshot.Level, tier)
	else
		levelLabel.Text = string.format(
			"Level %d  Tier %d  (%s / %s XP)",
			snapshot.Level,
			tier,
			Format.abbreviate(snapshot.Xp),
			Format.abbreviate(snapshot.XpToNext)
		)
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
	local status = player:GetAttribute("PvPStatus")
	local text = if type(status) == "string" then status else ""
	local protectedUntil = player:GetAttribute("ProtectedUntil")
	if type(protectedUntil) == "number" then
		local left = protectedUntil - workspace:GetServerTimeNow()
		if left > 0 then
			text ..= " (" .. Format.time(left) .. ")"
		end
	end
	pvpLabel.Text = text
	pvpLabel.TextColor3 = if player:GetAttribute("Vulnerable") == true
		then C.Red
		elseif player:GetAttribute("InSafeZone") == true then C.Green
		else C.Muted

	-- Timers (all run at the same time; show every one that is active)
	local serverNow = workspace:GetServerTimeNow()
	local timers = {}
	local tagLeft = attributeNumber("CombatTagUntil", 0) - serverNow
	if tagLeft > 0 then
		table.insert(timers, "Combat tag " .. Format.time(tagLeft))
	end
	local killerLeft = attributeNumber("KillerProtectedUntil", 0) - serverNow
	local killerName = player:GetAttribute("KillerName")
	if killerLeft > 0 and type(killerName) == "string" and killerName ~= "" then
		table.insert(timers, "Safe from " .. killerName .. " " .. Format.time(killerLeft))
	end
	timerLabel.Text = table.concat(timers, "  |  ")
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

function HUDController.Start()
	local screen = UIKit.getScreen()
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
