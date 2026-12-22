--!strict
--[[
	CodexController
	===============
	The field codex (I key or the CODEX button), two tabs:

	  INDEX  every species in SpeciesConfig.IndexOrder. Discovered ones show their name, role, how
	         many you own and a 3D preview from the real procedural model, with stage 1 / 2 / 3
	         buttons to preview the evolutions. Undiscovered ones are a dark silhouette marked "???".
	         Exiled (secret) species are not even shown as a silhouette until discovered.
	  MAP    the four zones in order with level range, the gate requirement and whether you
	         meet it, plus where you are now. Hidden cave routes are never listed.

	All data comes from the snapshot (Index, Tiers, Level) and player attributes (Zone, Tier).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CreatureFactory = require(Shared.Art.CreatureFactory)
local WorldConfig = require(Shared.Config.WorldConfig)
local CombatConfig = require(Shared.Config.CombatConfig)
local BiomeConfig = require(Shared.Config.BiomeConfig)

local Client = script.Parent.Parent
local ClientState = require(Client.ClientState)
local UIKit = require(Client.UIKit)
local PreviewCamera = require(Client.PreviewCamera)

local player = Players.LocalPlayer
local C = UIKit.Colors

local CodexController = {}

local panel: Frame
local indexPage: Frame
local mapPage: Frame
local grid: ScrollingFrame
local viewport: ViewportFrame
local detail: TextLabel
local progressLabel: TextLabel
local discovery: Frame
local tabs: { [string]: TextButton } = {}
local stageButtons: { TextButton } = {}
local mapList: Frame
local tab = "Index"
local selected: string? = nil
local previewStage = 1
local previewKey = ""

local function entryFor(speciesId: string): any?
	local snapshot = ClientState.Snapshot
	if not snapshot or not snapshot.Index then
		return nil
	end
	for _, entry in snapshot.Index do
		if entry.SpeciesId == speciesId then
			return entry
		end
	end
	return nil
end

-- Builds the preview model. Undiscovered species become a flat dark silhouette.
local function showPreview(speciesId: string, discovered: boolean)
	local key = speciesId .. "|" .. tostring(discovered) .. "|" .. previewStage
	if key == previewKey then
		return
	end
	previewKey = key
	for _, child in viewport:GetChildren() do
		if child:IsA("Model") then
			child:Destroy()
		end
	end
	local model = CreatureFactory.build(speciesId, { Stage = if discovered then previewStage else 1 })
	if not discovered then
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				part.Color = Color3.fromRGB(12, 14, 16)
				part.Material = Enum.Material.SmoothPlastic
				part.Transparency = if part.Transparency >= 1 then 1 else 0
			elseif part:IsA("Decal") or part:IsA("ParticleEmitter") or part:IsA("Light") then
				part:Destroy()
			end
		end
	end
	model:PivotTo(CFrame.Angles(0, math.rad(-140), 0))
	model.Parent = viewport
	PreviewCamera.fit(viewport)
end

local function refreshDetail()
	local entry = if selected then entryFor(selected) else nil
	if not entry then
		detail.Text = "Select an entry."
		return
	end
	if entry.Discovered then
		detail.Text = string.format(
			"%s\n%s  |  home zone T%d  |  owned %d",
			entry.Name or entry.SpeciesId,
			entry.Role or "?",
			entry.HomeTier,
			entry.Count
		)
	else
		detail.Text = "???\nNot discovered yet. Open capsules from tier " .. entry.HomeTier .. " to find it."
	end
	for i, button in stageButtons do
		button.Visible = entry.Discovered
		UIKit.tab(button, i == previewStage)
	end
	viewport.Size = UDim2.new(0.46, 0, 0.7, if entry.Discovered then -42 else -4)
	showPreview(entry.SpeciesId, entry.Discovered)
end

local filter = 1
local function redrawIndex()
	UIKit.clearList(grid)
	local snapshot = ClientState.Snapshot
	if not snapshot or not snapshot.Index then
		return
	end
	local found, total = 0, 0
	if selected then
		local current = entryFor(selected)
		if not current or filter == 3 and current.Discovered or filter == 2 and not current.Discovered then
			selected = nil
		end
	end
	local firstVisible: string? = nil
	for order, entry in snapshot.Index do
		local secret = entry.Origin == "Exiled" and not entry.Discovered
		total += if secret then 0 else 1
		found += if entry.Discovered then 1 else 0
		if
			not secret and (filter == 1 or (filter == 2 and entry.Discovered) or (filter == 3 and not entry.Discovered))
		then
			firstVisible = firstVisible or entry.SpeciesId
			selected = selected or firstVisible
			local button = UIKit.button({
				Size = UDim2.fromScale(0.31, 0.1),
				LayoutOrder = order,
				Text = if entry.Discovered then (entry.Name or entry.SpeciesId) else string.format("#%03d", order),
				BackgroundColor3 = if entry.SpeciesId == selected
					then C.Accent
					elseif entry.Discovered then C.PanelLight
					else C.Panel,
				TextColor3 = if entry.SpeciesId == selected
					then C.Panel
					elseif entry.Discovered then C.Text
					else C.Muted,
				MaxTextSize = 14,
				Parent = grid,
			}, function()
				selected = entry.SpeciesId
				previewStage = 1
				redrawIndex()
			end)
			button.Name = "Entry" .. order
		end
	end
	progressLabel.Text = string.format("%d / %d discovered", found, total)
	discovery.Size = UDim2.fromScale(found / math.max(1, total), 1)
	grid:SetAttribute("Progress", progressLabel.Text)
	selected = selected or firstVisible
	if not firstVisible then
		viewport.Visible = false
		for _, b in stageButtons do
			b.Visible = false
		end
		detail.Text = if filter == 2 then "Research a capsule to discover a species." else "No entries in this filter."
	else
		viewport.Visible = true
		refreshDetail()
	end
end

local function bossName(bossKey: string?): string
	if not bossKey then
		return "none"
	end
	local info = CombatConfig.Bosses[bossKey]
	return if info then info.DisplayName else bossKey
end

local function redrawMap()
	UIKit.clearList(mapList)
	local snapshot = ClientState.Snapshot
	if not snapshot then
		return
	end
	local here = player:GetAttribute("Zone")
	local hereTier = tonumber(string.match(if type(here) == "string" then here else "", "^Tier(%d)"))
	for order, tier in snapshot.Tiers do
		local open = tier.LevelMet and tier.BossMet and tier.Implemented
		local levels = WorldConfig.RecommendedLevels[tier.Tier]
		local low = levels and levels.A
		local high = levels and levels.C
		local levelText = if low and high
			then string.format("Lv %d-%d", low[1], high[2])
			else "Lv " .. tier.MinLevel .. "+"
		local need = {}
		if not tier.LevelMet then
			table.insert(need, "level " .. tier.MinLevel)
		end
		if not tier.BossMet then
			table.insert(need, "defeat " .. bossName(tier.RequiredBossKey))
		end
		local card = UIKit.frame({
			Size = UDim2.fromScale(1, 0.22),
			LayoutOrder = order,
			BackgroundColor3 = if tier.Tier == hereTier then C.PanelLight else C.Panel,
			Stroke = if open then C.Accent else C.Edge,
			Parent = mapList,
		})
		UIKit.corner(card, 6)
		UIKit.padding(card, 5)
		UIKit.label({
			Size = UDim2.fromScale(1, 0.5),
			Text = string.format(
				"T%d  %s   %s%s",
				tier.Tier,
				tier.Name,
				levelText,
				if tier.Tier == hereTier then "   (you are here)" else ""
			),
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = card,
		})
		UIKit.label({
			Size = UDim2.fromScale(1, 0.46),
			Position = UDim2.fromScale(0, 0.52),
			Text = if open
				then "OPEN - zone boss: " .. bossName(
					BiomeConfig.Tiers[tier.Tier] and BiomeConfig.Tiers[tier.Tier].BossKey
				)
				else "LOCKED - needs " .. table.concat(need, " and "),
			TextColor3 = if open then C.Green else C.Amber,
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = card,
		})
	end
end

local function redraw()
	for name, button in tabs do
		UIKit.tab(button, name == tab)
	end
	progressLabel.Visible = tab == "Index"
	indexPage.Visible = tab == "Index"
	mapPage.Visible = tab == "Map"
	if tab == "Index" then
		redrawIndex()
	else
		redrawMap()
	end
end

local function build(screen: ScreenGui)
	local body: Frame
	panel, body = UIKit.window("Codex", "Field Codex", screen)
	panel.Size = UIKit.FieldWindowSize
	progressLabel = UIKit.label({
		Size = UDim2.new(0.46, 0, 0, 36),
		Position = UDim2.fromScale(0.54, 0),
		TextColor3 = C.Text,
		MaxTextSize = 16,
		Parent = body,
	})
	discovery = UIKit.meter(progressLabel, 0, C.Accent)
	for i, name in { "Index", "Map" } do
		tabs[name] = UIKit.button({
			Size = UDim2.new(0.24, 0, 0, 36),
			Position = UDim2.fromScale((i - 1) * 0.26, 0),
			Text = string.upper(name),
			BackgroundColor3 = C.Gray,
			Parent = body,
		}, function()
			tab = name
			redraw()
		end)
	end

	indexPage = UIKit.frame({
		Size = UDim2.new(1, 0, 1, -44),
		Position = UDim2.fromOffset(0, 44),
		BackgroundTransparency = 1,
		Parent = body,
	})
	grid = Instance.new("ScrollingFrame")
	grid.Size = UDim2.new(0.52, 0, 1, -37)
	grid.Position = UDim2.fromOffset(0, 37)
	local filters: { TextButton } = {}
	for i, label in { "All", "Found", "Missing" } do
		local b = UIKit.button({
			Name = "Filter" .. i,
			Size = UDim2.new(0.17, -4, 0, 31),
			Position = UDim2.fromScale((i - 1) * 0.17, 0),
			Text = label,
			MaxTextSize = 13,
			Parent = indexPage,
		}, function()
			filter = i
			selected = nil
			previewStage = 1
			grid.CanvasPosition = Vector2.zero
			for j, button in filters do
				UIKit.tab(button, i == j)
			end
			redrawIndex()
		end)
		filters[i] = b
		UIKit.tab(b, filter == i)
	end
	grid.BackgroundTransparency = 1
	grid.BorderSizePixel = 0
	grid.ScrollBarThickness = 4
	grid.ScrollBarImageColor3 = C.Accent
	grid.AutomaticCanvasSize = Enum.AutomaticSize.Y
	grid.CanvasSize = UDim2.new()
	grid.Parent = indexPage
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.new(0.31, 0, 0, 42)
	layout.CellPadding = UDim2.new(0.02, 0, 0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid

	viewport = Instance.new("ViewportFrame")
	viewport.Size = UDim2.new(0.46, 0, 0.7, -42)
	viewport.Position = UDim2.fromScale(0.54, 0)
	viewport.BackgroundColor3 = C.PanelLight
	viewport.BorderSizePixel = 0
	viewport.Ambient = Color3.fromRGB(150, 150, 160)
	viewport.LightColor = Color3.fromRGB(255, 245, 230)
	viewport.LightDirection = Vector3.new(-1, -1, -1)
	viewport.Parent = indexPage
	UIKit.corner(viewport, 12)
	UIKit.stroke(viewport, C.Edge)
	local camera = Instance.new("Camera")
	camera.FieldOfView = 40
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	PreviewCamera.watch(viewport)

	for i = 1, 3 do
		stageButtons[i] = UIKit.button({
			Size = UDim2.new(0.145, 0, 0, 34),
			Position = UDim2.new(0.54 + (i - 1) * 0.155, 0, 0.7, -38),
			Text = "Stage " .. i,
			BackgroundColor3 = C.Gray,
			MaxTextSize = 14,
			Parent = indexPage,
		}, function()
			previewStage = i
			refreshDetail()
		end)
	end
	detail = UIKit.label({
		Size = UDim2.fromScale(0.46, 0.28),
		Position = UDim2.fromScale(0.54, 0.71),
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		MaxTextSize = 16,
		Parent = indexPage,
	})

	mapPage = UIKit.frame({
		Size = UDim2.new(1, 0, 1, -44),
		Position = UDim2.fromOffset(0, 44),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = body,
	})
	mapList = UIKit.frame({ Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = mapPage })
	local mapLayout = Instance.new("UIListLayout")
	mapLayout.Padding = UDim.new(0.02, 0)
	mapLayout.SortOrder = Enum.SortOrder.LayoutOrder
	mapLayout.Parent = mapList

	-- Opened from the field menu or keyboard.
end

function CodexController.Start()
	build(UIKit.getScreen())
	ClientState.PanelRequested:Connect(function(name: string)
		if name == "Codex" then
			panel.Visible = not panel.Visible
			if panel.Visible then
				redraw()
			end
		else
			panel.Visible = false
		end
	end)
	ClientState.Changed:Connect(function()
		if panel.Visible then
			redraw()
		end
	end)
end

return CodexController
