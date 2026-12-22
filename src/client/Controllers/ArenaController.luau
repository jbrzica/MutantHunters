--!strict
--[[
	ArenaController
	===============
	The ranked 1v1 mutant arena screen (K key or the HUD "Arena" button). Four views:

	  LOBBY      rank, record, season timer, title claims and a team picker (3 different species
	             from the "Allowed" list the server sends: owned + discovered + free loaners).
	             Buttons: Practice (vs a bot, no RP) and Ranked (same-server queue).
	  SEARCHING  waiting for an opponent, with Cancel.
	  BATTLE     both active mutants in a 3D viewport, HP bars, energy counters, a turn timer, the four
	             move buttons (energy cost, cooldown), switch buttons and the battle log.
	  RESULT     Win / Loss / Draw / Aborted and the RP change (ranked only).

	Everything here only DISPLAYS what the server sends (ArenaQueueStatus / ArenaUpdate) and sends
	REQUESTS (ArenaQueue, ArenaAction...). The server validates energy, cooldowns, the turn number,
	team ownership and resolves every turn itself (BattleLogic), so editing this UI cannot cheat.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Util.Net)
local BattleConfig = require(Shared.Config.BattleConfig)
local SpeciesConfig = require(Shared.Config.SpeciesConfig)
local CreatureFactory = require(Shared.Art.CreatureFactory)

local Client = script.Parent.Parent
local ClientState = require(Client.ClientState)
local UIKit = require(Client.UIKit)
local PreviewCamera = require(Client.PreviewCamera)

local ArenaController = {}

local C = UIKit.Colors

-- Affinity colours (also used as text hints: Bio > Alloy > Flux > Crystal > Bio).
local AFFINITY_COLOR: { [string]: Color3 } = {
	Bio = Color3.fromRGB(90, 200, 110),
	Alloy = Color3.fromRGB(170, 180, 195),
	Flux = Color3.fromRGB(240, 190, 60),
	Crystal = Color3.fromRGB(120, 200, 240),
}

local panel: Frame
local title: TextLabel
local body: Frame
local open = false
local forfeitButton: TextButton
local confirmUntil = 0

local summary: any = nil -- last summary from the server
local queueState = "Idle"
local queueMessage: string? = nil
local battle: any = nil -- last ArenaUpdate view
local showingResult = false
local picked: { string } = {} -- team picker selection (species ids, in order)

-- Battle view widgets that the heartbeat updates (timer) or that are reused between redraws.
local timerLabel: TextLabel? = nil
local viewport: ViewportFrame? = nil
local viewportKey = "" -- "<mySpecies>|<foeSpecies>" currently shown, so we only rebuild on change

---------------------------------------------------------------------------------------------------
-- Small helpers
---------------------------------------------------------------------------------------------------

local function speciesName(id: string): string
	local species = SpeciesConfig.Species[id]
	return if species then species.Name else id
end

local function speciesLine(id: string): string
	local species = SpeciesConfig.Species[id]
	if not species then
		return id
	end
	return string.format("%s  (%s, %s)", species.Name, tostring(species.Role), tostring(species.Affinity))
end

local function bar(parent: Instance, pos: UDim2, size: UDim2, fraction: number, color: Color3)
	local back = UIKit.frame({ Position = pos, Size = size, BackgroundColor3 = C.PanelLight, Parent = parent })
	UIKit.corner(back, 4)
	local fill = UIKit.frame({
		Size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1),
		BackgroundColor3 = color,
		Parent = back,
	})
	UIKit.corner(fill, 4)
end

local function statusText(status: any): string
	if type(status) ~= "table" then
		return ""
	end
	local parts = {}
	for name, turns in status do
		table.insert(parts, string.format("%s %d", tostring(name), tonumber(turns) or 0))
	end
	table.sort(parts)
	return table.concat(parts, ", ")
end

local function formatDuration(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	local days = seconds // 86400
	local hours = (seconds % 86400) // 3600
	if days > 0 then
		return string.format("%dd %dh", days, hours)
	end
	return string.format("%dh %dm", hours, (seconds % 3600) // 60)
end

local function clearBody()
	if timerLabel then
		timerLabel:Destroy()
		timerLabel = nil
	end
	forfeitButton.Visible = false
	title.Size = UDim2.new(1, -88, 0, 34)
	if not battle or battle.Over then
		viewport = nil
		viewportKey = ""
	end
	for _, child in body:GetChildren() do
		if child ~= viewport then
			child:Destroy()
		end
	end
end

---------------------------------------------------------------------------------------------------
-- Lobby
---------------------------------------------------------------------------------------------------

local redraw: () -> ()

local function drawLobby()
	local s = summary
	if not s then
		UIKit.label({ Size = UDim2.fromScale(1, 0.1), Text = "Loading...", TextColor3 = C.Muted, Parent = body })
		return
	end
	local rank = UIKit.frame({
		Name = "Season",
		Size = UDim2.fromScale(0.64, 0.145),
		BackgroundColor3 = C.PanelLight,
		Parent = body,
	})
	UIKit.corner(rank, 9)
	UIKit.gradient(rank, Color3.new(1, 1, 1), Color3.fromRGB(178, 185, 225), 20)
	UIKit.label({
		Position = UDim2.fromOffset(7, 0),
		Size = UDim2.new(0.62, -7, 0.08, 0),
		Text = string.format("%s  -  %d RP", tostring(s.Label), tonumber(s.Rp) or 0),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.Yellow,
		Parent = body,
	})
	UIKit.label({
		Size = UDim2.new(0.62, -7, 0.06, 0),
		Position = UDim2.new(0, 7, 0.08, 0),
		Text = string.format(
			"Season %d ends in %s  |  W %d  L %d  D %d  |  season matches %d",
			tonumber(s.Season) or 0,
			formatDuration((tonumber(s.SeasonEndsAt) or 0) - os.time()),
			tonumber(s.Wins) or 0,
			tonumber(s.Losses) or 0,
			tonumber(s.Draws) or 0,
			tonumber(s.SeasonMatches) or 0
		),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.Muted,
		Font = Enum.Font.Gotham,
		MaxTextSize = 15,
		Parent = body,
	})
	UIKit.button({
		Size = UDim2.fromScale(0.34, 0.14),
		Position = UDim2.fromScale(0.66, 0),
		BackgroundColor3 = C.Gray,
		Text = "Claim season titles",
		MaxTextSize = 15,
		Parent = body,
	}, function()
		Net.get("ArenaClaimTitles"):FireServer()
	end)

	-- Selected team
	local width = 1 / BattleConfig.TeamSize
	for i = 1, BattleConfig.TeamSize do
		local id = picked[i]
		local slot = UIKit.label({
			Size = UDim2.new(width, -5, 0.055, 0),
			Position = UDim2.fromScale((i - 1) * width, 0.155),
			BackgroundTransparency = 0,
			BackgroundColor3 = if id then C.Blue else C.PanelLight,
			Text = string.format("%02d    %s", i, if id then speciesName(id) else "Open slot"),
			TextColor3 = if id then C.Text else C.Muted,
			MaxTextSize = 15,
			Parent = body,
		})
		UIKit.corner(slot, 5)
	end
	if queueMessage then
		UIKit.label({
			Size = UDim2.fromScale(1, 0.05),
			Position = UDim2.fromScale(0, 0.21),
			Text = queueMessage,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = C.Muted,
			Font = Enum.Font.Gotham,
			MaxTextSize = 14,
			Parent = body,
		})
	end

	-- Species picker
	local list = Instance.new("ScrollingFrame")
	list.Name = "Roster"
	list.ScrollBarImageColor3 = C.Accent
	list.Size = UDim2.fromScale(1, 0.54)
	list.Position = UDim2.fromScale(0, 0.27)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 6
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.Parent = body
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(0.32, 0, 0, 40)
	grid.CellPadding = UDim2.new(0.01, 0, 0, 6)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = list
	local loaner: { [string]: boolean } = {}
	for _, id in (s.Loaners or {}) :: { string } do
		loaner[id] = true
	end
	for i, id in (s.Allowed or {}) :: { string } do
		local index = table.find(picked, id)
		local species = SpeciesConfig.Species[id]
		local color = if index then C.Green elseif species then AFFINITY_COLOR[species.Affinity] or C.Gray else C.Gray
		UIKit.button({
			Name = "Choice" .. i,
			Text = (if index then string.format("[%d] ", index) else "") .. speciesLine(id) .. (if loaner[id]
				then "  loan"
				else ""),
			BackgroundColor3 = if index then C.Green else C.PanelLight,
			TextColor3 = if index then C.Panel else color,
			LayoutOrder = i,
			MaxTextSize = 14,
			Parent = list,
		}, function()
			local at = table.find(picked, id)
			if at then
				table.remove(picked, at)
			elseif #picked < BattleConfig.TeamSize then
				table.insert(picked, id)
			end
			redraw()
		end)
	end

	local ready = #picked == BattleConfig.TeamSize
	UIKit.button({
		Size = UDim2.fromScale(0.365, 0.16),
		Position = UDim2.fromScale(0.12, 0.84),
		BackgroundColor3 = if ready then C.Blue else C.Gray,
		Text = "Practice (no RP)",
		Parent = body,
	}, function()
		if #picked == BattleConfig.TeamSize then
			Net.get("ArenaQueue"):FireServer("Practice", table.clone(picked))
		end
	end)
	UIKit.button({
		Size = UDim2.fromScale(0.365, 0.16),
		Position = UDim2.fromScale(0.515, 0.84),
		BackgroundColor3 = if ready then C.Green else C.Gray,
		Text = "Ranked",
		Parent = body,
	}, function()
		if #picked == BattleConfig.TeamSize then
			Net.get("ArenaQueue"):FireServer("Ranked", table.clone(picked))
		end
	end)
end

local function drawSearching()
	UIKit.label({
		Size = UDim2.fromScale(1, 0.2),
		Position = UDim2.fromScale(0, 0.3),
		Text = queueMessage or "Looking for an opponent...",
		Parent = body,
	})
	UIKit.button({
		Size = UDim2.fromScale(0.4, 0.16),
		Position = UDim2.fromScale(0.3, 0.6),
		BackgroundColor3 = C.Red,
		Text = "Cancel",
		Parent = body,
	}, function()
		Net.get("ArenaCancel"):FireServer()
	end)
end

---------------------------------------------------------------------------------------------------
-- Battle
---------------------------------------------------------------------------------------------------

local function activeUnit(side: any): any
	return side and side.Units and side.Units[side.Active]
end

-- Shows both active mutants in a ViewportFrame (models built locally from the species id).
local function updateViewport(me: any, foe: any)
	local vp = viewport
	if not vp or not me or not foe then
		return
	end
	local key = tostring(me.SpeciesId) .. "|" .. tostring(foe.SpeciesId)
	if key == viewportKey then
		return
	end
	viewportKey = key
	for _, child in vp:GetChildren() do
		if child:IsA("Model") then
			child:Destroy()
		end
	end
	local mine = CreatureFactory.build(me.SpeciesId)
	local theirs = CreatureFactory.build(foe.SpeciesId)
	-- Creatures face -Z. Mine stands left facing right, theirs right facing left.
	mine:PivotTo(CFrame.new(-3.2, 0, 0) * CFrame.Angles(0, math.rad(-90), 0))
	theirs:PivotTo(CFrame.new(3.2, 0, 0) * CFrame.Angles(0, math.rad(90), 0))
	mine.Parent = vp
	theirs.Parent = vp
	PreviewCamera.fit(vp)
end

local function unitCard(parent: Instance, unit: any, isActive: boolean, pos: UDim2, size: UDim2): Frame
	local card = UIKit.frame({
		Position = pos,
		Size = size,
		BackgroundColor3 = if isActive then C.PanelLight else C.Panel,
		Parent = parent,
	})
	UIKit.corner(card, 9)
	UIKit.padding(card, 4)
	local hp = tonumber(unit.Hp) or 0
	local maxHp = math.max(1, tonumber(unit.MaxHp) or 1)
	UIKit.label({
		Size = UDim2.fromScale(1, 0.4),
		Text = string.format("%s%s  %d/%d", if isActive then "> " else "", tostring(unit.Name), hp, maxHp),
		TextColor3 = if hp <= 0 then C.Muted else AFFINITY_COLOR[unit.Affinity] or C.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		MaxTextSize = 14,
		Parent = card,
	})
	bar(
		card,
		UDim2.fromScale(0, 0.44),
		UDim2.fromScale(1, 0.18),
		hp / maxHp,
		if hp / maxHp > 0.5 then C.Green elseif hp / maxHp > 0.2 then C.Yellow else C.Red
	)
	UIKit.label({
		Size = UDim2.fromScale(1, 0.34),
		Position = UDim2.fromScale(0, 0.66),
		Text = statusText(unit.Status),
		TextColor3 = C.Muted,
		TextXAlignment = Enum.TextXAlignment.Left,
		Font = Enum.Font.Gotham,
		MaxTextSize = 12,
		Parent = card,
	})
	return card
end

local function sendAction(view: any, kind: string, arg: any)
	-- A tap from an old row must not choose an action for the next turn.
	if battle == view and not view.Over and not view.Me.Locked then
		Net.get("ArenaAction"):FireServer(view.Id, view.Turn, kind, arg)
	end
end

local function drawSide(side: any, x: number, label: string)
	local energy = tonumber(side.Energy) or 0
	UIKit.label({
		Size = UDim2.fromScale(0.27, 0.06),
		Position = UDim2.fromScale(x, 0),
		Text = string.format(
			"%s   %d/%d E%s",
			label,
			energy,
			BattleConfig.MaxEnergy,
			if side.Locked then "   READY" else ""
		),
		TextColor3 = if side.Locked then C.Green else C.Text,
		MaxTextSize = 15,
		Parent = body,
	})
	for i, unit in (side.Units or {}) :: { any } do
		local card = unitCard(
			body,
			unit,
			i == side.Active,
			UDim2.fromScale(x, 0.073 + (i - 1) * 0.136),
			UDim2.fromScale(0.27, 0.124)
		)
		if i == side.Active then
			UIKit.stroke(card, C.Accent)
		end
	end
end

local function drawLog(lines: { string })
	local log = Instance.new("ScrollingFrame")
	log.Name = "TurnLog"
	log.ScrollBarImageColor3 = C.Amber
	log.Size = UDim2.fromScale(0.78, 0.143)
	log.Position = UDim2.fromScale(0.11, 0.484)
	log.BackgroundTransparency = 1
	log.BorderSizePixel = 0
	log.ScrollBarThickness = 4
	log.ScrollingDirection = Enum.ScrollingDirection.Y
	log.Parent = body
	local count = math.max(1, #lines)
	local function resize()
		local h = log.AbsoluteSize.Y
		local lineHeight = math.max(16, math.floor(h / 2))
		log.CanvasSize = UDim2.fromOffset(0, lineHeight * count)
		log.CanvasPosition = Vector2.new(0, math.max(0, lineHeight * count - h))
		for _, line in log:GetChildren() do
			if line:IsA("TextLabel") then
				line.Size = UDim2.new(1, -6, 0, lineHeight)
				line.Position = UDim2.fromOffset(0, (line.LayoutOrder - 1) * lineHeight)
			end
		end
	end
	for i, line in if #lines > 0 then lines else { "Choose a move or switch to a teammate." } do
		UIKit.label({
			Text = line,
			LayoutOrder = i,
			MaxTextSize = 15,
			TextColor3 = if i == count then C.Text else Color3.fromRGB(177, 200, 200),
			Parent = log,
		})
	end
	log:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
	resize()
end

local function drawBattle()
	local view = battle
	local me, foe = view.Me, view.Foe
	local myUnit, foeUnit = activeUnit(me), activeUnit(foe)
	local rival = tostring(view.OpponentName)
	if view.Mode == "Ranked" then
		rival ..= " (" .. tostring(view.OpponentRank) .. ")"
	end
	title.Text = string.format("%s vs %s    %d/%d", tostring(view.Mode), rival, view.Turn, BattleConfig.MaxTurns)
	title.Size = UDim2.new(0.65, -40, 0, 34)
	timerLabel = UIKit.label({
		Name = "TurnClock",
		Size = UDim2.new(0.1, 0, 0, 34),
		Position = UDim2.fromScale(0.60, 0),
		TextColor3 = C.Yellow,
		MaxTextSize = 20,
		Parent = panel,
	})
	forfeitButton.Visible = true
	forfeitButton.Text = "Forfeit"
	confirmUntil = 0

	drawSide(me, 0, "YOU")
	drawSide(foe, 0.73, "RIVAL")
	local vp = viewport
	if not vp then
		vp = Instance.new("ViewportFrame")
		vp.Name = "Duel"
		vp.Size = UDim2.fromScale(0.433, 0.462)
		vp.Position = UDim2.fromScale(0.2835, 0)
		vp.BackgroundColor3 = Color3.fromRGB(26, 43, 52)
		vp.BorderSizePixel = 0
		vp.Ambient = Color3.fromRGB(183, 199, 205)
		vp.LightColor = Color3.fromRGB(255, 245, 230)
		vp.LightDirection = Vector3.new(-1, -1, -1)
		vp.Parent = body
		UIKit.corner(vp, 9)
		local camera = Instance.new("Camera")
		camera.FieldOfView = 35
		camera.Parent = vp
		vp.CurrentCamera = camera
		viewport = vp
		PreviewCamera.watch(vp)
	end
	updateViewport(myUnit, foeUnit)
	drawLog(view.Log or {})

	-- Lower corners belong to Roblox movement and jump controls on touch screens.
	local energy = tonumber(me.Energy) or 0
	for i, moveId in (if myUnit then myUnit.Moves else {}) :: { string } do
		local move = BattleConfig.Moves[moveId]
		if move then
			local cooldown = tonumber(myUnit.Cooldowns and myUnit.Cooldowns[moveId]) or 0
			local usable = not me.Locked and cooldown <= 0 and energy >= move.Energy and (myUnit.Hp or 0) > 0
			local col, rowIndex = (i - 1) % 2, (i - 1) // 2
			local button = UIKit.button({
				Name = "Move" .. i,
				Size = UDim2.fromScale(0.282, 0.169),
				Position = UDim2.fromScale(0.115 + col * 0.291, 0.643 + rowIndex * 0.185),
				BackgroundColor3 = if usable then C.Blue else C.Gray,
				Text = string.format(
					"%s  [%dE%s]\n%s",
					move.Name,
					move.Energy,
					if cooldown > 0 then ", cd " .. cooldown else "",
					move.Text
				),
				TextWrapped = true,
				MaxTextSize = 15,
				Parent = body,
			}, function()
				if usable then
					sendAction(view, "Move", moveId)
				end
			end)
			button.AutoButtonColor = usable
		end
	end
	local slot = 0
	for i, unit in (me.Units or {}) :: { any } do
		if i == me.Active then
			continue
		end
		local canSwitch = not me.Locked and (tonumber(unit.Hp) or 0) > 0
		local button = UIKit.button({
			Name = "Swap" .. i,
			Size = UDim2.fromScale(0.188, 0.169),
			Position = UDim2.fromScale(0.697, 0.643 + slot * 0.185),
			BackgroundColor3 = C.PanelLight,
			TextColor3 = if canSwitch then C.Text else C.Muted,
			Text = (if unit.Hp > 0 then "Switch\n" else "KO\n") .. tostring(unit.Name),
			MaxTextSize = 15,
			Parent = body,
		}, function()
			if canSwitch then
				sendAction(view, "Switch", i)
			end
		end)
		button.AutoButtonColor = canSwitch
		slot += 1
	end
end

local function drawResult()
	local view = battle
	local result = tostring(view.Result)
	local color = if result == "Win" then C.Green elseif result == "Loss" then C.Red else C.Yellow
	local resultCard = UIKit.frame({
		Name = "Result",
		Size = UDim2.fromScale(0.76, 0.49),
		Position = UDim2.fromScale(0.12, 0.12),
		BackgroundColor3 = C.PanelLight,
		Parent = body,
	})
	UIKit.corner(resultCard, 12)
	UIKit.stroke(resultCard, color, 1.5)
	UIKit.label({
		Size = UDim2.fromScale(1, 0.16),
		Position = UDim2.fromScale(0, 0.18),
		Font = UIKit.Fonts.Title,
		Text = if result == "Win" then "VICTORY" elseif result == "Loss" then "DEFEAT" else string.upper(result),
		TextColor3 = color,
		MaxTextSize = 48,
		Parent = body,
	})
	local delta = tonumber(view.RpDelta)
	local detail =
		string.format("%s vs %s  -  %s", tostring(view.Mode), tostring(view.OpponentName), tostring(view.Reason))
	if view.Mode == "Ranked" then
		detail ..= if delta then string.format("\nRP %+d", delta) else "\nNo RP change."
	end
	if summary then
		detail ..= string.format("\nRank: %s (%d RP)", tostring(summary.Label), tonumber(summary.Rp) or 0)
	end
	UIKit.label({
		Size = UDim2.fromScale(1, 0.2),
		Position = UDim2.fromScale(0, 0.36),
		Text = detail,
		Font = Enum.Font.Gotham,
		MaxTextSize = 18,
		Parent = body,
	})
	UIKit.button({
		Size = UDim2.fromScale(0.4, 0.16),
		Position = UDim2.fromScale(0.3, 0.66),
		BackgroundColor3 = C.Blue,
		Text = "Back to lobby",
		Parent = body,
	}, function()
		showingResult = false
		battle = nil
		redraw()
	end)
end

---------------------------------------------------------------------------------------------------
-- Panel
---------------------------------------------------------------------------------------------------

redraw = function()
	if not open then
		return
	end
	clearBody()
	if battle and (showingResult or battle.Over) then
		title.Text = "ARENA - RESULT"
		drawResult()
	elseif battle then
		drawBattle()
	elseif queueState == "Searching" then
		title.Text = "ARENA - SEARCHING"
		drawSearching()
	else
		title.Text = "MUTANT ARENA"
		drawLobby()
	end
end

local function setOpen(value: boolean)
	open = value
	panel.Visible = value
	if value then
		Net.get("ArenaOpen"):FireServer()
	end
	redraw()
end

local function buildPanel(screen: ScreenGui)
	panel = UIKit.frame({
		Name = "Arena",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromScale(0.92, 0.94),
		Position = UDim2.fromScale(0.5, 0.5),
		Visible = false,
		Parent = screen,
	})
	local size = Instance.new("UISizeConstraint")
	size.MinSize = Vector2.new(296, 228)
	size.MaxSize = Vector2.new(970, 690)
	size.Parent = panel
	UIKit.corner(panel, 10)
	UIKit.padding(panel, 8)
	title = UIKit.label({ Size = UDim2.new(1, -48, 0, 34), TextXAlignment = Enum.TextXAlignment.Left, Parent = panel })
	UIKit.masthead(panel, title, C.Amber)
	forfeitButton = UIKit.button({
		Name = "Forfeit",
		Size = UDim2.new(0.28, -48, 0, 34),
		Position = UDim2.fromScale(0.72, 0),
		BackgroundColor3 = C.Red,
		Text = "Forfeit",
		MaxTextSize = 15,
		Visible = false,
		Parent = panel,
	}, function()
		if not battle or battle.Over then
			return
		end
		if os.clock() < confirmUntil then
			confirmUntil = 0
			Net.get("ArenaForfeit"):FireServer(battle.Id)
		else
			confirmUntil = os.clock() + 3
			forfeitButton.Text = "Tap to confirm"
		end
	end)
	UIKit.button({
		Name = "Close",
		Size = UDim2.fromOffset(40, 34),
		Position = UDim2.new(1, -40, 0, 0),
		BackgroundColor3 = C.Red,
		Text = "X",
		Parent = panel,
	}, function()
		setOpen(false)
	end)
	body = UIKit.frame({
		Name = "Content",
		Size = UDim2.new(1, 0, 1, -40),
		Position = UDim2.fromOffset(0, 40),
		BackgroundTransparency = 1,
		Parent = panel,
	})
end

function ArenaController.Start()
	buildPanel(UIKit.getScreen())

	Net.get("ArenaQueueStatus").OnClientEvent:Connect(function(status: any)
		if type(status) ~= "table" then
			return
		end
		if type(status.Summary) == "table" then
			summary = status.Summary
			-- Drop picks the server no longer allows (e.g. a sold mutant).
			local allowed: { [string]: boolean } = {}
			for _, id in (summary.Allowed or {}) :: { string } do
				allowed[id] = true
			end
			for i = #picked, 1, -1 do
				if not allowed[picked[i]] then
					table.remove(picked, i)
				end
			end
		end
		queueState = tostring(status.State)
		queueMessage = if type(status.Message) == "string" then status.Message else nil
		if queueState == "Matched" and not open then
			setOpen(true) -- a match was found while the panel was closed
			return
		end
		redraw()
	end)

	Net.get("ArenaUpdate").OnClientEvent:Connect(function(view: any)
		if type(view) ~= "table" or type(view.Me) ~= "table" or type(view.Foe) ~= "table" then
			return
		end
		battle = view
		showingResult = view.Over == true
		if not open then
			setOpen(true)
		else
			redraw()
		end
	end)

	game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt, player)
		if prompt.Name == "MH_ArenaPortal" and player == game:GetService("Players").LocalPlayer and not open then
			ClientState.PanelRequested:Fire("Arena")
		end
	end)

	ClientState.PanelRequested:Connect(function(name: string)
		if name == "Arena" then
			setOpen(not open)
		elseif open and not (battle and not battle.Over) then
			setOpen(false) -- keep one panel on screen (but never hide a live battle)
		end
	end)

	-- Turn timer: the server sends an absolute server-time deadline.
	RunService.Heartbeat:Connect(function()
		local label = timerLabel
		if label and battle and not battle.Over then
			if confirmUntil > 0 and os.clock() >= confirmUntil then
				confirmUntil = 0
				forfeitButton.Text = "Forfeit"
			end
			local left = (tonumber(battle.Deadline) or 0) - workspace:GetServerTimeNow()
			label.Text = string.format("%ds", math.max(0, math.ceil(left)))
		end
	end)
end

return ArenaController
