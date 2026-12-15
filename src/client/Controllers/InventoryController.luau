--!strict
--[[
	InventoryController
	===================
	The three big panels:
	  * Mutants     - your collection: place in lab / store / sell
	  * Scientists  - research queue, scientist upgrades, hiring (the "Lab" button)
	  * Shop        - armor, weapon upgrades, consumables, loot overview

	Panels open from HUD buttons / keybinds (ClientState.PanelRequested) or from ProximityPrompts
	that have the attribute OpensPanel (shop counter, scientist counter in the hub).

	Every button only FIRES A REQUEST. The server checks money, distance, ownership, zone, etc.
	and answers with a new snapshot (and a notification if something was refused).
]]

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Format = require(Shared.Util.Format)
local Net = require(Shared.Util.Net)
local RarityConfig = require(Shared.Config.RarityConfig)
local MutantConfig = require(Shared.Config.MutantConfig)
local CombatConfig = require(Shared.Config.CombatConfig)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local EconomyMath = require(Shared.Logic.EconomyMath)

local Client = script.Parent.Parent
local ClientState = require(Client.ClientState)
local UIKit = require(Client.UIKit)

local player = Players.LocalPlayer
local C = UIKit.Colors

local InventoryController = {}

local TITLES = { Mutants = "Mutant Collection", Scientists = "Lab: Research & Scientists", Shop = "Shop" }

local panel: Frame
local titleLabel: TextLabel
local infoLabel: TextLabel
local list: ScrollingFrame
local openPanel: string? = nil
local timerLabels: { { Label: TextLabel, FinishAt: number, Prefix: string } } = {}

local function fire(remote: string, ...: any)
	Net.get(remote):FireServer(...)
end

local function rarityColor(rarity: string): Color3
	local info = RarityConfig.Rarities[rarity]
	return if info then UIKit.rgb(info.Color) else C.Text
end

local function rarityName(rarity: string): string
	local info = RarityConfig.Rarities[rarity]
	return if info then info.DisplayName else rarity
end

-- One row: coloured name on the left, details under it, up to 2 buttons on the right.
type ButtonSpec = { Text: string, Color: Color3, OnClick: () -> (), Enabled: boolean? }

local function row(
	order: number,
	title: string,
	titleColor: Color3,
	details: string,
	buttons: { ButtonSpec }
): TextLabel
	local item = UIKit.frame({
		Size = UDim2.new(1, -8, 0, 64),
		BackgroundColor3 = C.PanelLight,
		LayoutOrder = order,
		Parent = list,
	})
	UIKit.corner(item, 6)
	UIKit.padding(item, 5)
	local textWidth = 1 - 0.25 * #buttons
	UIKit.label({
		Size = UDim2.fromScale(textWidth - 0.02, 0.5),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = titleColor,
		Text = title,
		MaxTextSize = 20,
		Parent = item,
	})
	local detailLabel = UIKit.label({
		Size = UDim2.fromScale(textWidth - 0.02, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.Muted,
		Font = Enum.Font.Gotham,
		Text = details,
		MaxTextSize = 16,
		Parent = item,
	})
	for index, spec in buttons do
		local enabled = spec.Enabled ~= false
		UIKit.button({
			Size = UDim2.fromScale(0.235, 0.9),
			Position = UDim2.fromScale(textWidth + 0.25 * (index - 1), 0.05),
			BackgroundColor3 = if enabled then spec.Color else C.Gray,
			AutoButtonColor = enabled,
			Text = spec.Text,
			MaxTextSize = 16,
			Parent = item,
		}, function()
			if enabled then
				spec.OnClick()
			end
		end)
	end
	return detailLabel
end

local function header(order: number, text: string)
	UIKit.label({
		Size = UDim2.new(1, -8, 0, 30),
		LayoutOrder = order,
		TextColor3 = C.Yellow,
		Text = text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = list,
	})
end

local function coins(): number
	local value = player:GetAttribute("Coins")
	return if type(value) == "number" then value else 0
end

---------------------------------------------------------------- panel contents

local function drawMutants(s: any)
	local placed = 0
	for _, m in s.Mutants do
		if m.Placed then
			placed += 1
		end
	end
	infoLabel.Text = string.format(
		"In lab: %d/%d   Collection: %d/%d   Income: +%s/s   (place/sell only in safe zones)",
		placed,
		s.MutantSlots,
		#s.Mutants,
		s.MaxMutants,
		Format.abbreviate(s.IncomePerSecond)
	)
	if #s.Mutants == 0 then
		header(1, "No mutants yet. Bring a capsule to your lab and a scientist will research it.")
		return
	end
	for index, m in s.Mutants do
		local mutation = MutantConfig.Mutations[m.Mutation]
		local mutationText = if m.Mutation ~= "Normal" and mutation then mutation.DisplayName .. " " else ""
		local title = string.format("%s%s (%s, Tier %d)", mutationText, m.Species, rarityName(m.Rarity), m.Tier)
		local details = string.format(
			"+%s/s   %s",
			Format.abbreviate(m.Income),
			if m.Placed then "In lab, slot " .. tostring(m.Slot) else "Stored"
		)
		local id = m.Id
		row(index, title, rarityColor(m.Rarity), details, {
			{
				Text = if m.Placed then "Store" else "Place",
				Color = C.Blue,
				Enabled = m.Placed or placed < s.MutantSlots,
				OnClick = function()
					fire("PlaceMutant", id, not m.Placed)
				end,
			},
			{
				Text = "Sell " .. Format.abbreviate(m.SellValue),
				Color = C.Red,
				OnClick = function()
					fire("SellMutant", id)
				end,
			},
		})
	end
end

local function drawScientists(s: any)
	infoLabel.Text = string.format(
		"Capsules in storage: %d/%d. Research pauses while you are offline.",
		#s.StoredCapsules,
		s.MaxStoredCapsules
	)
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end

	header(nextOrder(), "Research queue")
	if #s.StoredCapsules == 0 then
		header(nextOrder(), "Empty. Find capsules in the Contaminated Forest!")
	end
	local now = workspace:GetServerTimeNow()
	for _, capsule in s.StoredCapsules do
		local title = string.format("%s capsule (Tier %d)", rarityName(capsule.Rarity), capsule.Tier)
		local details: string
		local prefix = ""
		if capsule.State == "RESEARCHING" and capsule.FinishAt then
			prefix = "Researching... "
			details = prefix .. Format.time(capsule.FinishAt - now)
		elseif capsule.Blocked then
			details = "Waiting: " .. capsule.Blocked
		else
			details = "Waiting for a free scientist"
		end
		local label = row(nextOrder(), title, rarityColor(capsule.Rarity), details, {})
		if capsule.State == "RESEARCHING" and capsule.FinishAt then
			table.insert(timerLabels, { Label = label, FinishAt = capsule.FinishAt, Prefix = prefix })
		end
	end

	header(nextOrder(), "Scientists")
	for _, sci in s.Scientists do
		local title = string.format("%s Scientist  Lv %d", rarityName(sci.Rarity), sci.Level)
		local details = string.format(
			"Speed x%.2f  Luck x%.2f  XP x%.2f  %s",
			sci.Speed,
			sci.Luck,
			sci.Efficiency,
			if sci.ResearchingCapsuleId then "(busy)" else "(idle)"
		)
		local id = sci.Id
		local cost = sci.UpgradeCost
		row(nextOrder(), title, rarityColor(sci.Rarity), details, {
			{
				Text = if cost then "Upgrade " .. Format.abbreviate(cost) else "MAX",
				Color = C.Green,
				Enabled = cost ~= nil and coins() >= cost,
				OnClick = function()
					fire("UpgradeScientist", id)
				end,
			},
		})
	end
	local hireCost = s.HireCost
	row(nextOrder(), "Hire a new scientist", C.Text, "Random rarity. Must be in a safe zone.", {
		{
			Text = if hireCost then "Hire " .. Format.abbreviate(hireCost) else "FULL",
			Color = C.Green,
			Enabled = hireCost ~= nil and coins() >= hireCost,
			OnClick = function()
				fire("HireScientist")
			end,
		},
	})
end

local function drawShop(s: any)
	infoLabel.Text = string.format(
		"Rating %d. Buying needs you to stand at the shop counter; armor changes only in safe zones.",
		s.Rating
	)
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end

	header(nextOrder(), "Armor")
	for _, armorId in CombatConfig.ArmorOrder do
		local armor = CombatConfig.Armor[armorId]
		local owned = armorId == "None" or s.OwnedArmor[armorId] == true
		local equipped = s.EquippedArmor == armorId
		local details = string.format(
			"+%d HP, -%d%% damage taken, needs level %d",
			armor.BonusHealth,
			math.floor(armor.DamageReduction * 100 + 0.5),
			armor.MinLevel
		)
		local button: ButtonSpec = { Text = "", Color = C.Gray, OnClick = function() end }
		if equipped then
			button = { Text = "Equipped", Color = C.Gray, Enabled = false, OnClick = function() end } :: ButtonSpec
		elseif owned then
			button = {
				Text = "Equip",
				Color = C.Blue,
				OnClick = function()
					fire("EquipArmor", armorId)
				end,
			} :: ButtonSpec
		else
			button = {
				Text = "Buy " .. Format.abbreviate(armor.Cost),
				Color = C.Green,
				Enabled = coins() >= armor.Cost and s.Level >= armor.MinLevel,
				OnClick = function()
					fire("BuyItem", armorId)
				end,
			} :: ButtonSpec
		end
		row(nextOrder(), armor.DisplayName, UIKit.rgb(armor.Color), details, { button })
	end

	header(nextOrder(), "Weapon upgrades")
	for _, weaponId in CombatConfig.StarterWeapons do
		local weapon = CombatConfig.Weapons[weaponId]
		local level = s.WeaponLevels[weaponId] or 1
		local cost = EconomyMath.weaponUpgradeCost(weapon, level)
		local details = string.format(
			"%s, level %d/%d, +%d%% damage per level",
			weapon.Kind,
			level,
			weapon.MaxLevel,
			math.floor(weapon.DamagePerLevel * 100 + 0.5)
		)
		row(nextOrder(), weapon.DisplayName, C.Text, details, {
			{
				Text = if cost then "Upgrade " .. Format.abbreviate(cost) else "MAX",
				Color = C.Green,
				Enabled = cost ~= nil and coins() >= cost,
				OnClick = function()
					fire("UpgradeWeapon", weaponId)
				end,
			},
		})
	end

	header(nextOrder(), "Consumables")
	for _, itemId in CombatConfig.ConsumableOrder do
		local item = CombatConfig.Consumables[itemId]
		local count = s.Consumables[itemId] or 0
		local effect = if item.InstantHeal > 0
			then string.format("Heals %d instantly", item.InstantHeal)
			else string.format("Heals %d/s for %ds", item.HealPerSecond, item.HealDuration)
		row(nextOrder(), string.format("%s  (x%d)", item.DisplayName, count), C.Text, effect, {
			{
				Text = "Buy " .. Format.abbreviate(item.Cost),
				Color = C.Green,
				Enabled = coins() >= item.Cost and count < item.MaxStack,
				OnClick = function()
					fire("BuyItem", itemId)
				end,
			},
			{
				Text = "Use",
				Color = C.Blue,
				Enabled = count > 0,
				OnClick = function()
					fire("UseConsumable", itemId)
				end,
			},
		})
	end

	header(
		nextOrder(),
		string.format(
			"Loot (sell at the SELL counter): worth %s",
			Format.abbreviate(EconomyMath.lootValue(s.Loot, EconomyConfig.LootItems))
		)
	)
	for itemId, count in s.Loot do
		local info = EconomyConfig.LootItems[itemId]
		if info and count > 0 then
			row(
				nextOrder(),
				string.format("%s  x%d", info.DisplayName, count),
				C.Text,
				string.format("%d coins each", info.SellPrice),
				{}
			)
		end
	end
end

local DRAWERS: { [string]: (any) -> () } = { Mutants = drawMutants, Scientists = drawScientists, Shop = drawShop }

local function redraw()
	local name = openPanel
	local snapshot = ClientState.Snapshot
	if not name then
		return
	end
	titleLabel.Text = TITLES[name] or name
	UIKit.clearList(list)
	table.clear(timerLabels)
	if not snapshot then
		header(1, "Loading your data...")
		return
	end
	DRAWERS[name](snapshot)
end

function InventoryController.Toggle(name: string)
	if openPanel == name then
		openPanel = nil
		panel.Visible = false
		return
	end
	if not DRAWERS[name] then
		return
	end
	openPanel = name
	panel.Visible = true
	redraw()
end

local function build()
	local screen = UIKit.getScreen()
	panel = UIKit.frame({
		Name = "Panel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.52),
		Size = UDim2.fromScale(0.62, 0.72),
		BackgroundTransparency = 0.05,
		Visible = false,
		ZIndex = 5,
		Parent = screen,
	})
	local size = Instance.new("UISizeConstraint")
	size.MinSize = Vector2.new(320, 240)
	size.MaxSize = Vector2.new(760, 600)
	size.Parent = panel
	UIKit.corner(panel, 10)
	UIKit.padding(panel, 8)

	titleLabel = UIKit.label({
		Size = UDim2.new(1, -50, 0, 34),
		TextXAlignment = Enum.TextXAlignment.Left,
		MaxTextSize = 26,
		Parent = panel,
	})
	UIKit.button({
		Size = UDim2.fromOffset(40, 34),
		Position = UDim2.new(1, -40, 0, 0),
		BackgroundColor3 = C.Red,
		Text = "X",
		Parent = panel,
	}, function()
		if openPanel then
			InventoryController.Toggle(openPanel)
		end
	end)
	infoLabel = UIKit.label({
		Size = UDim2.new(1, 0, 0, 22),
		Position = UDim2.fromOffset(0, 36),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.Muted,
		Font = Enum.Font.Gotham,
		MaxTextSize = 16,
		Parent = panel,
	})

	list = Instance.new("ScrollingFrame")
	list.Size = UDim2.new(1, 0, 1, -64)
	list.Position = UDim2.fromOffset(0, 62)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 8
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
end

function InventoryController.Start()
	build()
	ClientState.PanelRequested:Connect(InventoryController.Toggle)
	ClientState.Changed:Connect(function()
		if openPanel then
			redraw()
		end
	end)
	-- Coins change often (passive income) and affect which buttons are enabled.
	local lastCoinRedraw = 0
	player:GetAttributeChangedSignal("Coins"):Connect(function()
		if openPanel and openPanel ~= "Mutants" and os.clock() - lastCoinRedraw > 1 then
			lastCoinRedraw = os.clock()
			redraw()
		end
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, who: Player)
		local name = prompt:GetAttribute("OpensPanel")
		if who == player and type(name) == "string" and openPanel ~= name then
			InventoryController.Toggle(name)
		end
	end)
	-- Count down research timers once per second without rebuilding the list.
	task.spawn(function()
		while true do
			task.wait(1)
			local now = workspace:GetServerTimeNow()
			for _, entry in timerLabels do
				entry.Label.Text = entry.Prefix .. Format.time(entry.FinishAt - now)
			end
		end
	end)
end

return InventoryController
