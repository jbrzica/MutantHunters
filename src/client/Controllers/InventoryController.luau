--!strict
--[[
	InventoryController
	===================
	The four big panels:
	  * Mutants     - your collection: place in lab / store / sell
	  * Scientists  - research queue, scientist upgrades, hiring (the "Lab" button)
	  * Shop        - armor, weapon upgrades, consumables, loot overview
	  * Gear        - level/tier progress, backpacks (buy / equip), enchantments (apply / move /
	                  remove) and the active bonuses (v0.2)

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
local MaterialConfig = require(Shared.Config.MaterialConfig)
local CombatConfig = require(Shared.Config.CombatConfig)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local EconomyMath = require(Shared.Logic.EconomyMath)
local GearLogic = require(Shared.Logic.GearLogic)
local CombatMath = require(Shared.Logic.CombatMath)

local Client = script.Parent.Parent
local ClientState = require(Client.ClientState)
local UIKit = require(Client.UIKit)

local player = Players.LocalPlayer
local C = UIKit.Colors
local Showcase = require(Client.GearShowcase)
local preview: Frame
local selection: string? = nil

local InventoryController = {}

local TITLES = {
	Mutants = "Mutant Collection",
	Scientists = "Research Lab",
	Shop = "Equipment Shop",
	Gear = "Hunter Gear",
}

local pages: { [string]: { string } } = {
	Scientists = { "Overview", "Queue", "Staff", "Income" },
	Mutants = { "All", "Team", "In lab", "Favorites" },
	Gear = { "Backpacks", "Carriers", "Enchants", "Progress" },
	Shop = { "Weapons", "Armor", "Supplies", "Loot" },
}
local compact = false
local category = 1
local tabs: { TextButton } = {}
local wallet: TextLabel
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

-- Small stitched pack and capsule emblems, built locally at a fixed size.
local function emblem(item: GuiObject, ink: Color3, pack: boolean)
	local tile = UIKit.frame({
		Name = "Emblem",
		Position = UDim2.new(0, 0, 0.5, -21),
		Size = UDim2.fromOffset(42, 42),
		BackgroundColor3 = ink:Lerp(C.Panel, 0.83),
		Parent = item,
	})
	UIKit.corner(tile, 10)
	local function piece(x: number, y: number, w: number, h: number, color: Color3, r: number)
		local bit = UIKit.frame({
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(w, h),
			BackgroundColor3 = color,
			Parent = tile,
		})
		UIKit.corner(bit, r)
	end
	if pack then
		piece(16, 6, 10, 7, ink, 3)
		piece(18, 8, 6, 5, C.Panel, 2)
		piece(10, 11, 22, 23, ink, 6)
		piece(13, 20, 16, 11, ink:Lerp(C.Panel, 0.63), 3)
		piece(16, 23, 10, 2, ink, 1)
		piece(15, 14, 12, 2, C.Panel, 1)
	else
		piece(12, 5, 18, 32, ink, 9)
		piece(15, 8, 12, 26, C.Panel, 6)
		piece(12, 19, 18, 4, ink, 1)
		piece(18, 11, 3, 6, ink, 2)
	end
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
		Size = UDim2.new(1, -8, 0, if compact then 54 else 64),
		BackgroundColor3 = C.PanelLight,
		LayoutOrder = order,
		Parent = list,
	})
	UIKit.corner(item, 10)
	UIKit.padding(item, if compact then 6 else 8)
	local equipped = #buttons == 1 and buttons[1].Text == "Equipped"
	local inset = 4
	if equipped then
		item.BackgroundColor3 = Color3.fromRGB(17, 63, 70)
		UIKit.stroke(item, C.Accent)
	end
	local textWidth = 1 - 0.25 * #buttons
	UIKit.label({
		Size = UDim2.new(textWidth - 0.02, -inset, 0.5, 0),
		Position = UDim2.fromOffset(inset, 0),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = if equipped then C.Accent else titleColor,
		Text = title,
		MaxTextSize = 20,
		Parent = item,
	})
	local detailLabel = UIKit.label({
		Size = UDim2.new(textWidth - 0.02, -inset, 0.5, 0),
		Position = UDim2.new(0, inset, 0.5, 0),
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
			BackgroundColor3 = if enabled then spec.Color elseif equipped then C.Accent else C.Panel,
			TextColor3 = if equipped or (enabled and (spec.Color == C.Green or spec.Color == C.Yellow))
				then C.Panel
				elseif enabled then C.Text
				else C.Muted,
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
		TextColor3 = C.Accent,
		MaxTextSize = 16,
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

-- Taller row for many actions: title + details on top, a full-width row of buttons below.
local function actionRow(order: number, title: string, titleColor: Color3, details: string, buttons: { ButtonSpec })
	local item = UIKit.frame({
		Size = UDim2.new(1, -8, 0, 96),
		BackgroundColor3 = C.PanelLight,
		LayoutOrder = order,
		Parent = list,
	})
	UIKit.corner(item, 10)
	UIKit.padding(item, 8)
	UIKit.label({
		Size = UDim2.fromScale(1, 0.3),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = titleColor,
		Text = title,
		MaxTextSize = 20,
		Parent = item,
	})
	UIKit.label({
		Size = UDim2.fromScale(1, 0.28),
		Position = UDim2.fromScale(0, 0.3),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.Muted,
		Font = Enum.Font.Gotham,
		Text = details,
		MaxTextSize = 15,
		Parent = item,
	})
	local width = 1 / math.max(1, #buttons)
	for index, spec in buttons do
		local enabled = spec.Enabled ~= false
		UIKit.button({
			Size = UDim2.fromScale(width - 0.01, 0.38),
			Position = UDim2.fromScale(width * (index - 1), 0.62),
			BackgroundColor3 = if enabled then spec.Color else C.Gray,
			AutoButtonColor = enabled,
			Text = spec.Text,
			MaxTextSize = 15,
			Parent = item,
		}, function()
			if enabled then
				spec.OnClick()
			end
		end)
	end
end

local ROLE_SHORT = { Attacker = "ATK", Tank = "TANK", Healer = "HEAL", Scout = "SCOUT", Support = "SUP" }

local function drawMutants(s: any)
	local placed = 0
	for _, m in s.Mutants do
		if m.Placed then
			placed += 1
		end
	end
	local team: { string } = s.Team or {}
	local teamCapacity = s.TeamCapacity or 1
	infoLabel.Text = string.format(
		"Team: %d/%d   Lab: %d/%d   Owned: %d/%d   Lab income: +%s/min (offline max %s)",
		#team,
		teamCapacity,
		placed,
		s.MutantSlots,
		#s.Mutants,
		s.MaxMutants,
		Format.abbreviate(s.IncomePerSecond * 60),
		Format.time(s.OfflineIncomeCapSeconds or 0)
	)
	if #s.Mutants == 0 then
		UIKit.empty(
			list,
			1,
			"Find your first mutant",
			"Bring a capsule to your lab. A scientist will research it for you."
		)
		return
	end
	-- Materials line
	local materialText = {}
	for id, count in s.Materials or {} do
		local info = MaterialConfig.Materials[id]
		table.insert(materialText, string.format("%s x%d", if info then info.DisplayName else id, count))
	end
	table.sort(materialText)
	header(
		1,
		"Team mutants fight beside you. Lab mutants earn coins. Catalysts: "
			.. (if #materialText > 0 then table.concat(materialText, ", ") else "none yet")
	)

	-- Team first, then lab, then storage (the server already sorts by lab + income).
	local ordered: { any } = {}
	for _, m in s.Mutants do
		if
			category == 1
			or (category == 2 and m.InTeam)
			or (category == 3 and m.Placed)
			or (category == 4 and m.Favorite)
		then
			table.insert(ordered, m)
		end
	end
	if #ordered == 0 then
		UIKit.empty(list, 2, "No matching mutants", "Open All to assign a mutant or mark a favorite.")
		return
	end
	table.sort(ordered, function(a: any, b: any): boolean
		local function group(m: any): number
			return if m.InTeam then 0 elseif m.Placed then 1 else 2
		end
		if group(a) ~= group(b) then
			return group(a) < group(b)
		end
		return false
	end)
	for index, m in ordered do
		local mutation = MutantConfig.Mutations[m.Mutation]
		local mutationText = if m.Mutation ~= "Normal" and mutation then mutation.DisplayName .. " " else ""
		local title = string.format(
			"%s%s%s  Lv %d  (%s, T%d, %s)%s",
			if m.Favorite then "* " else "",
			mutationText,
			m.StageName or m.Species,
			m.Level or 1,
			rarityName(m.Rarity),
			m.Tier,
			ROLE_SHORT[m.Role] or m.Role or "?",
			if m.Origin == "Exiled" then "  [EXILED]" else ""
		)
		local where = if m.InTeam then "In team" elseif m.Placed then "In lab, slot " .. tostring(m.Slot) else "Stored"
		local xpText = if (m.XpToNext or 0) > 0 then string.format("XP %d/%d", m.Xp, m.XpToNext) else "Max level"
		local details = string.format(
			"%s   +%s/min in lab   %s   %s",
			where,
			Format.abbreviate(m.Income * 60),
			xpText,
			if m.EvolveText then "Next form: " .. m.EvolveText else "Fully evolved"
		)
		local id = m.Id
		local buttons: { ButtonSpec } = {
			{
				Text = if m.InTeam then "Unteam" else "Team",
				Color = C.Green,
				Enabled = m.InTeam or (not m.Placed and #team < teamCapacity),
				OnClick = function()
					local newTeam = table.clone(team)
					local at = table.find(newTeam, id)
					if at then
						table.remove(newTeam, at)
					else
						table.insert(newTeam, id)
					end
					fire("SetTeam", newTeam) -- the server validates everything
				end,
			},
			{
				Text = if m.Placed then "Unassign" else "To lab",
				Color = C.Blue,
				Enabled = m.Placed or (not m.InTeam and placed < s.MutantSlots),
				OnClick = function()
					fire("PlaceMutant", id, not m.Placed)
				end,
			},
			{
				Text = if m.TrainCost then "Train " .. Format.abbreviate(m.TrainCost) else "Max Lv",
				Color = C.Blue,
				Enabled = m.TrainCost ~= nil and coins() >= m.TrainCost,
				OnClick = function()
					fire("TrainMutant", id)
				end,
			},
			{
				Text = if m.EvolveText then "Evolve" else "Apex",
				Color = C.Yellow,
				Enabled = m.EvolveReady == true,
				OnClick = function()
					fire("EvolveMutant", id)
				end,
			},
			{
				Text = if m.Favorite then "Unfav" else "Fav",
				Color = C.Gray,
				OnClick = function()
					fire("FavoriteMutant", id, not m.Favorite)
				end,
			},
			{
				Text = "Sell " .. Format.abbreviate(m.SellValue),
				Color = C.Red,
				Enabled = not m.Favorite and not m.InTeam,
				OnClick = function()
					fire("SellMutant", id)
				end,
			},
		}
		actionRow(index + 1, title, rarityColor(m.Rarity), details, buttons)
	end
end

local redraw: () -> ()
local function drawScientists(s: any)
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end

	local busy, placed, blocked = 0, 0, 0
	for _, sci in s.Scientists do
		if sci.ResearchingCapsuleId then
			busy += 1
		end
	end
	for _, m in s.Mutants do
		if m.Placed then
			placed += 1
		end
	end
	for _, cap in s.StoredCapsules do
		if cap.Blocked then
			blocked += 1
		end
	end
	infoLabel.Text = string.format(
		"Staff  %d    •    Capsules  %d    •    Research pauses offline",
		#s.Scientists,
		#s.StoredCapsules
	)
	local function jump(target: number)
		category = target
		list.CanvasPosition = Vector2.zero
		redraw()
	end
	if category == 1 then
		local band = UIKit.frame({
			Name = "LabSummary",
			Size = UDim2.new(1, -8, 0, if compact then 66 else 94),
			BackgroundTransparency = 1,
			LayoutOrder = nextOrder(),
			Parent = list,
		})
		local function tile(i: number, title: string, value: string, frac: number, ink: Color3)
			local card = UIKit.button({
				Name = "LabPage" .. i,
				Text = "",
				BackgroundColor3 = C.PanelLight,
				Size = UDim2.new(1 / 3, -6, 1, 0),
				Position = UDim2.fromScale((i - 1) / 3, 0),
				Parent = band,
			}, function()
				jump(i + 1)
			end)
			UIKit.stroke(card, C.Edge)
			UIKit.gradient(card, Color3.new(1, 1, 1), ink:Lerp(Color3.new(1, 1, 1), 0.54), 35)
			UIKit.label({
				Text = title,
				TextColor3 = C.Muted,
				Size = UDim2.fromScale(1, 0.28),
				Position = UDim2.fromScale(0, 0.08),
				MaxTextSize = 13,
				Parent = card,
			})
			UIKit.label({
				Text = value,
				TextColor3 = ink,
				Font = UIKit.Fonts.Title,
				Size = UDim2.fromScale(1, 0.49),
				Position = UDim2.fromScale(0, 0.35),
				MaxTextSize = 31,
				Parent = card,
			})
			UIKit.meter(card, frac, ink)
		end
		tile(
			1,
			"STORAGE",
			string.format("%d / %d", #s.StoredCapsules, s.MaxStoredCapsules),
			#s.StoredCapsules / math.max(1, s.MaxStoredCapsules),
			C.Accent
		)
		tile(
			2,
			"BUSY STAFF",
			string.format("%d / %d", busy, #s.Scientists),
			busy / math.max(1, #s.Scientists),
			Color3.fromRGB(155, 191, 255)
		)
		tile(
			3,
			"COINS / MIN",
			"+" .. Format.abbreviate(s.IncomePerSecond * 60),
			placed / math.max(1, s.MutantSlots),
			C.Yellow
		)
		if blocked > 0 then
			row(nextOrder(), string.format("%d blocked", blocked), C.Yellow, "Check the queue for the reason.", {
				{
					Text = "Review",
					Color = C.Yellow,
					OnClick = function()
						jump(2)
					end,
				},
			})
		elseif #s.StoredCapsules == 0 then
			row(nextOrder(), "Ready for a sample", C.Text, "Carry a capsule to the glowing intake pad in your lab.", {
				{
					Text = "Field Codex",
					Color = C.Blue,
					OnClick = function()
						ClientState.PanelRequested:Fire("Codex")
					end,
				},
			})
		else
			row(
				nextOrder(),
				string.format("Assigned samples   /   %d", busy),
				C.Text,
				"Review the queue for countdowns and waiting samples.",
				{ {
					Text = "Queue",
					Color = C.Blue,
					OnClick = function()
						jump(2)
					end,
				} }
			)
		end
		header(nextOrder(), "Research team")
		for i, sci in s.Scientists do
			local busyNow = sci.ResearchingCapsuleId ~= nil
			row(
				nextOrder(),
				string.format("%02d    %s Scientist    /    Lv. %d", i, rarityName(sci.Rarity), sci.Level),
				if busyNow then C.Accent else C.Text,
				if busyNow then "Research in progress" else "Idle   •   Ready for a capsule",
				{ {
					Text = "Manage",
					Color = C.Blue,
					OnClick = function()
						jump(3)
					end,
				} }
			)
		end
		header(nextOrder(), "Containment")
		row(
			nextOrder(),
			string.format("%d of %d pods occupied", placed, s.MutantSlots),
			C.Yellow,
			"Place mutants in your lab to generate coins.",
			{
				{
					Text = "Mutants",
					Color = C.Blue,
					OnClick = function()
						ClientState.PanelRequested:Fire("Mutants")
					end,
				},
			}
		)
		return
	elseif category == 4 then
		header(
			nextOrder(),
			string.format(
				"+%s coins/min    •    %d/%d pods    •    Offline limit %s",
				Format.abbreviate(s.IncomePerSecond * 60),
				placed,
				s.MutantSlots,
				Format.time(s.OfflineIncomeCapSeconds or 0)
			)
		)
		row(nextOrder(), "Manage your collection", C.Text, "Place or store mutants in the collection.", {
			{
				Text = "Mutants",
				Color = C.Blue,
				OnClick = function()
					ClientState.PanelRequested:Fire("Mutants")
				end,
			},
		})
		local pods: { [number]: any } = {}
		for _, m in s.Mutants do
			if m.Placed and m.Slot then
				pods[m.Slot] = m
			end
		end
		for i = 1, s.MutantSlots do
			local m = pods[i]
			if m then
				row(
					nextOrder(),
					string.format("POD %02d    %s", i, m.StageName or m.Species),
					rarityColor(m.Rarity),
					string.format("Lv. %d    •    +%s coins/min", m.Level or 1, Format.abbreviate(m.Income * 60)),
					{}
				)
			else
				header(nextOrder(), string.format("POD %02d    /    Available", i))
			end
		end
		return
	elseif category == 2 then
		local queue = UIKit.label({
			Size = UDim2.new(1, -8, 0, 35),
			LayoutOrder = nextOrder(),
			Text = "Research queue",
			MaxTextSize = 17,
			TextColor3 = C.Accent,
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = list,
		})
		UIKit.meter(queue, #s.StoredCapsules / math.max(1, s.MaxStoredCapsules), C.Accent)
		if #s.StoredCapsules == 0 then
			UIKit.empty(
				list,
				nextOrder(),
				"Queue clear",
				"Find capsules in the Contaminated Forest, then deposit them in your lab."
			)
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

		return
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

-- "Tier1Boss" -> "Tier 1 boss"
local function bossName(bossKey: string?): string
	if not bossKey then
		return ""
	end
	local tier = string.match(bossKey, "^Tier(%d+)Boss$")
	return if tier then "Tier " .. tier .. " boss" else bossKey
end

local BUY_BLOCK_TEXT: { [string]: string } = { Level = "Level too low", Boss = "Boss needed", Coins = "Need coins" }

-- Shop filter: tiers up to the player's own tier + 1 by default ("All tiers" shows the rest).
local shopShowAll = false
-- Two-click sell confirmation: the first click arms it, the second (within 5 s) sends SellGear.
local pendingSell: { Key: string, At: number }? = nil

-- A view of the snapshot shaped like saved data, so the shared GearLogic rules can label buttons.
-- (Display only: the server checks the same rules on its own data.)
local function gearData(s: any): any
	return {
		Level = s.Level,
		Coins = coins(),
		DefeatedBosses = s.DefeatedBosses or {},
		Materials = s.Materials or {},
		Equipment = {
			WeaponLevels = s.WeaponLevels,
			EquippedMelee = s.EquippedMelee,
			EquippedRanged = s.EquippedRanged,
			OwnedArmor = s.OwnedArmor,
			EquippedArmor = s.EquippedArmor,
		},
	}
end

local function sellButton(kind: string, itemId: string, price: number, enabled: boolean): ButtonSpec
	local key = kind .. ":" .. itemId
	local armed = pendingSell ~= nil and pendingSell.Key == key and os.clock() - pendingSell.At < 5
	return {
		Text = if armed then "Confirm " .. Format.abbreviate(price) else "Sell " .. Format.abbreviate(price),
		Color = C.Red,
		Enabled = enabled,
		OnClick = function()
			if armed then
				pendingSell = nil
				fire("SellGear", kind, itemId)
			else
				pendingSell = { Key = key, At = os.clock() }
				ClientState.Changed:Fire(ClientState.Snapshot) -- redraw with the armed button
			end
		end,
	}
end

local function drawShop(s: any)
	local d = gearData(s)
	local playerTier = math.clamp(math.ceil(s.Level / 10), 1, 4)
	local maxTier = if shopShowAll then 4 else math.min(4, playerTier + 1)
	infoLabel.Text = string.format(
		"Rating %d. Buy/sell at the shop counter; equip only in safe zones. Showing tiers 1-%d.",
		s.Rating,
		maxTier
	)
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end
	if category <= 2 then
		local bar = UIKit.frame({
			LayoutOrder = nextOrder(),
			Size = UDim2.new(1, -8, 0, 36),
			BackgroundTransparency = 1,
			Parent = list,
		})
		for i, name in { "Nearby tiers", "All tiers" } do
			local all = i == 2
			local filter = UIKit.button({
				Name = "Filter" .. i,
				Text = name,
				MaxTextSize = 14,
				Size = UDim2.fromScale(0.486, 1),
				Position = UDim2.fromScale((i - 1) * 0.51, 0),
				Parent = bar,
			}, function()
				shopShowAll = all
				list.CanvasPosition = Vector2.zero
				redraw()
			end)
			UIKit.tab(filter, shopShowAll == all)
		end
	end
	if category == 1 then
		-- Weapons ---------------------------------------------------------------------------------
		for _, kind in { "Melee", "Ranged" } do
			local equippedId = if kind == "Melee" then s.EquippedMelee else s.EquippedRanged
			local equippedDps = if equippedId
				then CombatMath.weaponDps(equippedId, s.WeaponLevels[equippedId] or 1, CombatConfig)
				else 0
			header(nextOrder(), kind .. " weapons")
			for _, weaponId in CombatConfig.WeaponOrder do
				local weapon = CombatConfig.Weapons[weaponId]
				local level = s.WeaponLevels[weaponId]
				if weapon.Kind == kind and (weapon.Tier <= maxTier or level) then
					local dps = CombatMath.weaponDps(weaponId, level or 1, CombatConfig)
					local diff = dps - equippedDps
					local req = weapon.Requirements
					local details = string.format(
						"T%d %s | %.0f dmg every %.2fs = %.0f DPS (%s%.0f vs equipped) | range %d | lvl %d%s",
						weapon.Tier,
						weapon.Archetype,
						CombatMath.weaponDamage(weaponId, level or 1, CombatConfig),
						weapon.Cooldown,
						dps,
						if diff >= 0 then "+" else "",
						diff,
						weapon.Range,
						req.MinLevel,
						if req.BossKey then ", " .. bossName(req.BossKey) else ""
					)
					local buttons: { ButtonSpec } = {}
					if level then
						local isEquipped = weaponId == equippedId
						table.insert(buttons, {
							Text = if isEquipped then "Equipped" else "Equip",
							Color = C.Blue,
							Enabled = not isEquipped,
							OnClick = function()
								fire("EquipWeapon", weaponId)
							end,
						})
						local cost, materialId, materialCount = GearLogic.upgradeCost(weapon, level, CombatConfig)
						local haveMaterial = not materialId or (d.Materials[materialId] or 0) >= materialCount
						local materialText = ""
						if materialId then
							local info = MaterialConfig.Materials[materialId]
							materialText =
								string.format(" +%d %s", materialCount, if info then info.DisplayName else materialId)
						end
						table.insert(buttons, {
							Text = if cost
								then string.format("Lv%d: %s%s", level + 1, Format.abbreviate(cost), materialText)
								else "MAX",
							Color = C.Green,
							Enabled = cost ~= nil and coins() >= cost and haveMaterial,
							OnClick = function()
								fire("UpgradeWeapon", weaponId)
							end,
						})
						if weapon.Cost > 0 then
							table.insert(
								buttons,
								sellButton(
									"Weapon",
									weaponId,
									GearLogic.sellPrice(weapon.Cost, CombatConfig),
									not isEquipped
								)
							)
						end
					else
						local ok, reason = GearLogic.canBuyWeapon(d, weaponId, CombatConfig)
						table.insert(buttons, {
							Text = if ok
								then "Buy " .. Format.abbreviate(weapon.Cost)
								else (BUY_BLOCK_TEXT[reason or ""] or "Locked") .. " (" .. Format.abbreviate(
									weapon.Cost
								) .. ")",
							Color = C.Green,
							Enabled = ok,
							OnClick = function()
								fire("BuyItem", weaponId)
							end,
						})
					end
					local title = weapon.DisplayName
						.. (if level then string.format("  Lv%d/%d", level, weapon.MaxLevel) else "")
					actionRow(nextOrder(), title, UIKit.rgb(weapon.Color), details, buttons)
				end
			end
		end
	elseif category == 2 then
		-- Armor -----------------------------------------------------------------------------------
		header(nextOrder(), "Armor")
		local current = CombatConfig.Armor[s.EquippedArmor] or CombatConfig.Armor.None
		for _, armorId in CombatConfig.ArmorOrder do
			local armor = CombatConfig.Armor[armorId]
			local owned = armorId == "None" or s.OwnedArmor[armorId] == true
			if armor.Tier <= maxTier or owned then
				local equipped = s.EquippedArmor == armorId
				local details = string.format(
					"T%d %s | +%d HP (%+d), %d defense = -%d%% damage (%+d%%) | speed %+d%% | lvl %d%s",
					armor.Tier,
					armor.Style,
					armor.BonusHealth,
					armor.BonusHealth - current.BonusHealth,
					armor.Defense,
					math.floor(armor.DamageReduction * 100 + 0.5),
					math.floor((armor.DamageReduction - current.DamageReduction) * 100 + 0.5),
					math.floor(armor.MoveBonus * 100 + 0.5),
					armor.MinLevel,
					if armor.BossKey then ", " .. bossName(armor.BossKey) else ""
				)
				local buttons: { ButtonSpec } = {}
				if owned then
					table.insert(buttons, {
						Text = if equipped then "Equipped" else "Equip",
						Color = C.Blue,
						Enabled = not equipped,
						OnClick = function()
							fire("EquipArmor", armorId)
						end,
					})
					if armorId ~= "None" then
						table.insert(
							buttons,
							sellButton("Armor", armorId, GearLogic.sellPrice(armor.Cost, CombatConfig), not equipped)
						)
					end
				else
					local ok, reason = GearLogic.canBuyArmor(d, armorId, CombatConfig)
					table.insert(buttons, {
						Text = if ok
							then "Buy " .. Format.abbreviate(armor.Cost)
							else (BUY_BLOCK_TEXT[reason or ""] or "Locked") .. " (" .. Format.abbreviate(
								armor.Cost
							) .. ")",
						Color = C.Green,
						Enabled = ok,
						OnClick = function()
							fire("BuyItem", armorId)
						end,
					})
				end
				actionRow(nextOrder(), armor.DisplayName, UIKit.rgb(armor.Color), details, buttons)
			end
		end
	elseif category == 3 then
		-- Consumables -----------------------------------------------------------------------------
		header(nextOrder(), "Consumables")
		for _, itemId in CombatConfig.ConsumableOrder do
			local item = CombatConfig.Consumables[itemId]
			local count = s.Consumables[itemId] or 0
			local effect = if item.Boost
				then string.format("PvE boost, cooldown %ds, level %d", item.Cooldown, item.MinLevel)
				elseif item.InstantHeal > 0 then string.format(
					"Heals %d instantly, level %d",
					item.InstantHeal,
					item.MinLevel
				)
				else string.format("Heals %d/s for %ds", item.HealPerSecond, item.HealDuration)
			row(nextOrder(), string.format("%s  (x%d)", item.DisplayName, count), C.Text, effect, {
				{
					Text = "Buy " .. Format.abbreviate(item.Cost),
					Color = C.Green,
					Enabled = coins() >= item.Cost and count < item.MaxStack and s.Level >= item.MinLevel,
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
	else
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
end
local function catalog(s: any, pack: boolean)
	local items = if pack then s.Backpacks else s.Carriers
	local current, selected = nil, nil
	for _, item in items do
		if item.Equipped then
			current = item
		end
		if item.Id == selection then
			selected = item
		end
	end
	local active = selected or current or items[1]
	if not active then
		header(1, "No equipment available.")
		return
	end
	local count = if pack then #(s.Team or {}) else (tonumber(player:GetAttribute("CarriedCount")) or 0)
	infoLabel.Text = string.format(
		if compact
			then "%s %d/%d   •   Safe zone only   •   Buy at Equipment Shop"
			else "%s %d/%d   •   Equip in safe zones outside combat   •   Buy at Equipment Shop",
		if pack then "Team" else "Capsules",
		count,
		if pack then s.TeamCapacity or 1 else s.CarryCapacity or 1
	)
	local choices: { TextButton } = {}
	local function inspect(item: any)
		selection = item.Id
		for index, b in choices do
			local picked = items[index].Id == item.Id
			b.BackgroundColor3 = if picked then Color3.fromRGB(17, 69, 79) else C.PanelLight
			local edge = b:FindFirstChildOfClass("UIStroke")
			if edge then
				edge.Color = if picked then C.Accent else C.Edge
			end
		end
		local req = "Tier " .. item.Tier .. "  •  Lv. " .. item.MinLevel
		if item.BossKey then
			req ..= "  •  " .. bossName(item.BossKey)
		end
		local enabled = not item.Equipped and (item.Owned or item.BuyBlock == nil)
		local text = if item.Equipped
			then "Equipped"
			elseif item.Owned then "Equip"
			elseif item.BuyBlock then BUY_BLOCK_TEXT[item.BuyBlock] or "Locked"
			else "Buy  " .. Format.abbreviate(item.Cost)
		Showcase.draw(
			preview,
			item,
			pack,
			if current then current.Capacity else item.Capacity,
			req,
			text,
			enabled,
			function()
				if not enabled then
					return
				end
				if item.Owned then
					fire(if pack then "EquipBackpack" else "EquipCarrier", item.Id)
				else
					fire(if pack then "BuyBackpack" else "BuyCarrier", item.Id)
				end
			end
		)
	end
	for i, item in items do
		local ink = if item.Grade == "Elite" then C.Yellow elseif item.Equipped then C.Accent else C.Muted
		local b = UIKit.button({
			Name = "Inspect" .. i,
			Text = "",
			Size = UDim2.new(1, -9, 0, if compact then 46 else 66),
			LayoutOrder = i,
			Parent = list,
		}, function()
			inspect(item)
		end)
		choices[i] = b
		UIKit.stroke(b, C.Edge)
		local inset = if compact then 7 else 54
		if not compact then
			emblem(b, ink, pack)
		end
		UIKit.label({
			Text = item.DisplayName,
			TextColor3 = if item.Grade == "Elite" then C.Yellow else C.Text,
			Position = UDim2.new(0, inset, 0.07, 0),
			Size = UDim2.new(1, -inset - 6, 0.45, 0),
			MaxTextSize = 17,
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = b,
		})
		local status = if item.Equipped
			then "Equipped"
			elseif item.Owned then "Owned"
			else Format.abbreviate(item.Cost) .. " coins"
		UIKit.label({
			Text = string.format(
				"%d %s   •   %s",
				item.Capacity,
				if item.Capacity == 1 then "slot" else "slots",
				status
			),
			TextColor3 = ink,
			Position = UDim2.new(0, inset, 0.52, 0),
			Size = UDim2.new(1, -inset - 6, 0.38, 0),
			MaxTextSize = 14,
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = b,
		})
	end
	inspect(active)
end

local function drawGear(s: any)
	infoLabel.Text = "Equip in safe zones outside combat. Buy gear at the Equipment Shop."
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end

	if category == 4 then
		-- Progression
		local level = UIKit.label({
			Text = string.format("Level %d / %d    •    Tier %d", s.Level, s.MaxLevel or 40, s.Tier or 1),
			TextColor3 = C.Accent,
			LayoutOrder = nextOrder(),
			Size = UDim2.new(1, -9, 0, 40),
			MaxTextSize = 18,
			Parent = list,
		})
		UIKit.meter(level, s.Level / math.max(1, s.MaxLevel or 40), C.Accent)
		for _, tier in s.Tiers or {} do
			local unlocked = tier.LevelMet and tier.BossMet
			local needs = {}
			if not tier.LevelMet then
				table.insert(needs, "level " .. tier.MinLevel)
			end
			if not tier.BossMet then
				table.insert(needs, "defeat the " .. bossName(tier.RequiredBossKey))
			end
			local details = if unlocked
				then (if tier.Implemented then "Unlocked" else "Unlocked (area coming in a future update)")
				else "Needs " .. table.concat(needs, " and ")
			row(
				nextOrder(),
				string.format("Tier %d: %s", tier.Tier, tier.Name),
				if unlocked then C.Green else C.Muted,
				details,
				{}
			)
		end

		return
	end
	-- Backpacks
	local equipped: any = nil
	for _, backpack in s.Backpacks or {} do
		if backpack.Equipped then
			equipped = backpack
		end
	end
	if category <= 2 then
		catalog(s, category == 1)
	else
		-- Enchantments
		local bonuses = s.ActiveBonuses or {}
		header(nextOrder(), string.format("Enchantments (%d/%d)", #(s.Enchantments or {}), s.MaxEnchantments or 0))
		row(
			nextOrder(),
			"Active bonuses (equipped backpack only)",
			C.Text,
			if #bonuses > 0 then table.concat(bonuses, ", ") else "None. Apply an enchantment to your backpack.",
			{}
		)
		if #(s.Enchantments or {}) == 0 then
			UIKit.empty(list, nextOrder(), "No enchantments yet", "Defeat enemies and bosses for a chance to find one.")
		end
		local backpackNames: { [string]: string } = {}
		for _, backpack in s.Backpacks or {} do
			backpackNames[backpack.Id] = backpack.DisplayName
		end
		for _, enchant in s.Enchantments or {} do
			local id = enchant.Id
			local where = if enchant.AppliedTo
				then "On " .. (backpackNames[enchant.AppliedTo] or "?")
				else "Not applied"
			local onEquipped = equipped ~= nil and enchant.AppliedTo == equipped.Id
			local buttons: { ButtonSpec } = {}
			if not onEquipped and equipped then
				local targetId = equipped.Id
				table.insert(buttons, {
					Text = if enchant.AppliedTo then "Move here" else "Apply",
					Color = C.Green,
					OnClick = function()
						fire("ApplyEnchantment", id, targetId)
					end,
				})
			end
			if enchant.AppliedTo then
				table.insert(buttons, {
					Text = "Remove",
					Color = C.Red,
					OnClick = function()
						fire("RemoveEnchantment", id)
					end,
				})
			end
			row(
				nextOrder(),
				enchant.Name,
				if onEquipped then C.Green else C.Text,
				enchant.Effect .. "   " .. where,
				buttons
			)
		end
	end
end
local DRAWERS: { [string]: (any) -> () } =
	{ Mutants = drawMutants, Scientists = drawScientists, Shop = drawShop, Gear = drawGear }

redraw = function()
	local name = openPanel
	local snapshot = ClientState.Snapshot
	if not name then
		return
	end
	UIKit.emblem(panel, name, C.Accent)
	titleLabel.Text = TITLES[name] or name
	wallet.Text = Format.abbreviate(coins()) .. " coins"
	local labels = pages[name]
	compact = panel.AbsoluteSize.Y < 360
	local top = if labels then (if compact then 105 else 114) else 68
	infoLabel.Size = UDim2.new(1, 0, 0, if compact and labels then 22 else 30)
	infoLabel.Position = UDim2.fromOffset(0, 34)
	list.Position = UDim2.fromOffset(0, top)
	local compare = name == "Gear" and category <= 2
	preview.Visible = compare
	local split = if compact then 0.41 else 0.54
	preview.Position = UDim2.new(split, 4, 0, top)
	preview.Size = UDim2.new(1 - split, -4, 1, -top)
	list.Size = UDim2.new(if compare then split else 1, 0, 1, -top)
	if not compare then
		UIKit.clearList(preview)
	end
	for i, b in tabs do
		b.Visible = labels ~= nil
		b.Position = UDim2.new((i - 1) * 0.25, 0, 0, if compact then 58 else 67)
		if labels then
			b.Text = labels[i]
			UIKit.tab(b, i == category)
		end
	end
	UIKit.clearList(list)
	table.clear(timerLabels)
	if not snapshot then
		header(1, "Loading your data...")
		return
	end
	DRAWERS[name](snapshot)
end

function InventoryController.Toggle(name: string)
	if openPanel == name or not DRAWERS[name] then
		openPanel = nil
		panel.Visible = false
		UIKit.clearList(preview)
		return
	end
	if not DRAWERS[name] then
		return
	end
	category = 1
	selection = nil
	list.CanvasPosition = Vector2.zero
	openPanel = name
	panel.Visible = true
	redraw()
end

local function build()
	local screen = UIKit.getScreen()
	panel = UIKit.frame({
		Name = "Panel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UIKit.FieldWindowSize,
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
	UIKit.padding(panel, 14)

	titleLabel = UIKit.label({
		Size = UDim2.new(0.75, -52, 0, 34),
		TextXAlignment = Enum.TextXAlignment.Left,
		MaxTextSize = 26,
		Parent = panel,
	})
	UIKit.masthead(panel, titleLabel, C.Accent)
	wallet = UIKit.label({
		Size = UDim2.new(0.25, 0, 0, 32),
		Position = UDim2.new(0.75, -52, 0, 1),
		TextColor3 = C.Yellow,
		MaxTextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = panel,
	})
	for i = 1, 4 do
		tabs[i] = UIKit.button({
			Name = "Category" .. i,
			Size = UDim2.new(0.25, -6, 0, 40),
			Position = UDim2.new((i - 1) * 0.25, 0, 0, 67),
			Text = "Category",
			MaxTextSize = 15,
			Parent = panel,
		}, function()
			category = i
			selection = nil
			list.CanvasPosition = Vector2.zero
			redraw()
		end)
	end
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
		Size = UDim2.new(1, 0, 0, 32),
		Position = UDim2.fromOffset(0, 36),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.Muted,
		Font = Enum.Font.Gotham,
		MaxTextSize = 16,
		Parent = panel,
	})

	preview = UIKit.frame({ Name = "Showcase", Visible = false, Parent = panel })
	UIKit.corner(preview, 12)
	UIKit.stroke(preview, C.Edge)
	preview.BackgroundColor3 = Color3.new(1, 1, 1)
	UIKit.gradient(preview, Color3.fromRGB(37, 76, 97), C.Panel, 80)
	list = Instance.new("ScrollingFrame")
	list.Size = UDim2.new(1, 0, 1, -74)
	list.Position = UDim2.fromOffset(0, 72)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 4
	list.ScrollBarImageColor3 = C.Accent
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
end

function InventoryController.Start()
	build()
	panel:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if openPanel then
			redraw()
		end
	end)
	ClientState.PanelRequested:Connect(InventoryController.Toggle)
	ClientState.Changed:Connect(function()
		if openPanel then
			redraw()
		end
	end)
	-- Coins change often (passive income) and affect which buttons are enabled.
	local lastCoinRedraw = 0
	player:GetAttributeChangedSignal("Coins"):Connect(function()
		if openPanel then
			wallet.Text = Format.abbreviate(coins()) .. " coins"
		end
		if openPanel and openPanel ~= "Mutants" and openPanel ~= "Gear" and os.clock() - lastCoinRedraw > 1 then
			lastCoinRedraw = os.clock()
			redraw()
		end
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, who: Player)
		local name = prompt:GetAttribute("OpensPanel")
		if who == player and type(name) == "string" and openPanel ~= name then
			ClientState.PanelRequested:Fire(name)
		end
	end)
	-- Count down research timers once per second without rebuilding the list.
	task.spawn(function()
		while true do
			task.wait(1)
			local now = workspace:GetServerTimeNow()
			for _, entry in timerLabels do
				local left = math.max(0, entry.FinishAt - now)
				entry.Label.Text = entry.Prefix .. Format.time(left)
				entry.Label.TextColor3 = if left <= 10 then C.Yellow else C.Muted
			end
		end
	end)
end

return InventoryController
