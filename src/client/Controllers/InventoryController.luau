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

local InventoryController = {}

local TITLES = {
	Mutants = "Mutant Collection",
	Scientists = "Research Lab",
	Shop = "Equipment Shop",
	Gear = "Hunter Gear",
}

local pages: { [string]: { string } } = {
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
local function emblem(item: Frame, ink: Color3, pack: boolean)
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
	local hasIcon = openPanel == "Gear" and category <= 2
	local inset = if hasIcon then 52 else 4
	local ink = if equipped then C.Accent elseif titleColor == C.Yellow then C.Yellow else Color3.fromRGB(134, 182, 239)
	if hasIcon then
		emblem(item, ink, category == 1)
	end
	if equipped then
		item.BackgroundColor3 = Color3.fromRGB(17, 63, 70)
		UIKit.stroke(item, C.Accent)
	end
	local textWidth = 1 - 0.25 * #buttons
	UIKit.label({
		Size = UDim2.new(textWidth - 0.02, -inset, 0.5, 0),
		Position = UDim2.fromOffset(inset, 0),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = if equipped then C.Accent elseif hasIcon and titleColor == C.Muted then C.Text else titleColor,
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
	local ordered = table.clone(s.Mutants)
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
		row(nextOrder(), "Tier filter", C.Muted, "Higher tiers need the previous tier's boss.", {
			{
				Text = if shopShowAll then "Near tiers" else "All tiers",
				Color = C.PanelLight,
				OnClick = function()
					shopShowAll = not shopShowAll
					ClientState.Changed:Fire(ClientState.Snapshot)
				end,
			},
		})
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
local function drawGear(s: any)
	infoLabel.Text = "Equip in safe zones outside combat. Buy gear at the Equipment Shop."
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end

	if category == 4 then
		-- Progression
		header(nextOrder(), string.format("Level %d / %d   (Tier %d)", s.Level, s.MaxLevel or 40, s.Tier or 1))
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
	if category == 1 then
		if compact then
			infoLabel.Text = string.format(
				"Team %d/%d   •   Safe zone only   •   Buy at Equipment Shop",
				#(s.Team or {}),
				s.TeamCapacity or 1
			)
		else
			header(
				nextOrder(),
				string.format(
					"%s    /    Team %d of %d",
					if equipped then equipped.DisplayName else "?",
					#(s.Team or {}),
					s.TeamCapacity or 1
				)
			)
		end
		for _, backpack in s.Backpacks or {} do
			local title = string.format(
				"%s   ·   %d slot%s",
				backpack.DisplayName,
				backpack.Capacity,
				if backpack.Capacity == 1 then "" else "s"
			)
			local reqs = { "Tier " .. backpack.Tier, "level " .. backpack.MinLevel }
			if backpack.BossKey then
				table.insert(reqs, bossName(backpack.BossKey))
			end
			local details = table.concat(reqs, ", ")
			if #backpack.AppliedEnchantments > 0 then
				details ..= "   (enchanted)"
			end
			local id = backpack.Id
			local button: ButtonSpec
			if backpack.Equipped then
				button = { Text = "Equipped", Color = C.Gray, Enabled = false, OnClick = function() end } :: ButtonSpec
			elseif backpack.Owned then
				button = {
					Text = "Equip",
					Color = C.Blue,
					OnClick = function()
						fire("EquipBackpack", id)
					end,
				} :: ButtonSpec
			else
				local block = backpack.BuyBlock
				button = {
					Text = if block
							and BUY_BLOCK_TEXT[block]
							and block ~= "Coins"
						then BUY_BLOCK_TEXT[block]
						else "Buy " .. Format.abbreviate(backpack.Cost),
					Color = C.Green,
					Enabled = block == nil,
					OnClick = function()
						fire("BuyBackpack", id)
					end,
				} :: ButtonSpec
			end
			row(
				nextOrder(),
				title,
				if backpack.Grade == "Elite" then C.Yellow elseif backpack.Owned then C.Text else C.Muted,
				details,
				{ button }
			)
		end
	elseif category == 2 then
		local carried = player:GetAttribute("CarriedCount")
		-- Capsule carriers (v4: capsules are carried here, the backpack holds the mutant team)
		header(
			nextOrder(),
			string.format(
				"Capsule carrier  (%d/%d capsules carried)",
				if type(carried) == "number" then carried else 0,
				s.CarryCapacity or 1
			)
		)
		for _, carrier in s.Carriers or {} do
			local reqs = { "Tier " .. carrier.Tier, "level " .. carrier.MinLevel }
			if carrier.BossKey then
				table.insert(reqs, bossName(carrier.BossKey))
			end
			local id = carrier.Id
			local button: ButtonSpec
			if carrier.Equipped then
				button = { Text = "Equipped", Color = C.Gray, Enabled = false, OnClick = function() end } :: ButtonSpec
			elseif carrier.Owned then
				button = {
					Text = "Equip",
					Color = C.Blue,
					OnClick = function()
						fire("EquipCarrier", id)
					end,
				} :: ButtonSpec
			else
				local block = carrier.BuyBlock
				button = {
					Text = if block
							and BUY_BLOCK_TEXT[block]
							and block ~= "Coins"
						then BUY_BLOCK_TEXT[block]
						else "Buy " .. Format.abbreviate(carrier.Cost),
					Color = C.Green,
					Enabled = block == nil,
					OnClick = function()
						fire("BuyCarrier", id)
					end,
				} :: ButtonSpec
			end
			row(
				nextOrder(),
				string.format(
					"%s  -  %d capsule slot%s",
					carrier.DisplayName,
					carrier.Capacity,
					if carrier.Capacity == 1 then "" else "s"
				),
				if carrier.Owned then C.Text else C.Muted,
				table.concat(reqs, ", "),
				{ button }
			)
		end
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

local function redraw()
	local name = openPanel
	local snapshot = ClientState.Snapshot
	if not name then
		return
	end
	titleLabel.Text = TITLES[name] or name
	wallet.Text = Format.abbreviate(coins()) .. " coins"
	local labels = pages[name]
	compact = panel.AbsoluteSize.Y < 360
	local top = if labels then (if compact then 99 else 108) else 68
	infoLabel.Size = UDim2.new(1, 0, 0, if compact and labels then 22 else 30)
	infoLabel.Position = UDim2.fromOffset(0, 34)
	list.Position = UDim2.fromOffset(0, top)
	list.Size = UDim2.new(1, 0, 1, -top)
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
		return
	end
	if not DRAWERS[name] then
		return
	end
	category = 1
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
			Size = UDim2.new(0.25, -5, 0, 34),
			Position = UDim2.new((i - 1) * 0.25, 0, 0, 67),
			Text = "Category",
			MaxTextSize = 15,
			Parent = panel,
		}, function()
			category = i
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
		if openPanel and openPanel ~= "Mutants" and os.clock() - lastCoinRedraw > 1 then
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
				entry.Label.Text = entry.Prefix .. Format.time(entry.FinishAt - now)
			end
		end
	end)
end

return InventoryController
