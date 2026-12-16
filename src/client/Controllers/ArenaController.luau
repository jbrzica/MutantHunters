--!strict
--[[
	ArenaController
	===============
	The ranked 1v1 mutant arena screen (K key or the HUD "Arena" button). Four views:

	  LOBBY      rank, record, season timer, title claims and a team picker (3 different species
	             from the "Allowed" list the server sends: owned + discovered + free loaners).
	             Buttons: Practice (vs a bot, no RP) and Ranked (same-server queue).
	  SEARCHING  waiting for an opponent, with Cancel.
	  BATTLE     both active mutants in a 3D viewport, HP bars, energy pips, a turn timer, the four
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
	timerLabel = nil
	viewport = nil
	viewportKey = ""
	for _, child in body:GetChildren() do
		child:Destroy()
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
	UIKit.label({
		Size = UDim2.fromScale(0.62, 0.08),
		Text = string.format("%s  -  %d RP", tostring(s.Label), tonumber(s.Rp) or 0),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.Yellow,
		Parent = body,
	})
	UIKit.label({
		Size = UDim2.fromScale(0.62, 0.06),
		Position = UDim2.fromScale(0, 0.08),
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
		Size = UDim2.fromScale(0.34, 0.07),
		Position = UDim2.fromScale(0.66, 0.02),
		BackgroundColor3 = C.Gray,
		Text = "Claim season titles",
		MaxTextSize = 15,
		Parent = body,
	}, function()
		Net.get("ArenaClaimTitles"):FireServer()
	end)

	-- Selected team
	local chosen = {}
	for i = 1, BattleConfig.TeamSize do
		chosen[i] = if picked[i] then speciesName(picked[i]) else "-"
	end
	UIKit.label({
		Size = UDim2.fromScale(1, 0.06),
		Position = UDim2.fromScale(0, 0.15),
		Text = string.format("Team (%d/%d): %s", #picked, BattleConfig.TeamSize, table.concat(chosen, "  |  ")),
		TextXAlignment = Enum.TextXAlignment.Left,
		MaxTextSize = 16,
		Parent = body,
	})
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
	list.Size = UDim2.fromScale(1, 0.6)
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
			Text = (if index then string.format("[%d] ", index) else "") .. speciesLine(id) .. (if loaner[id]
				then "  loan"
				else ""),
			BackgroundColor3 = if index then C.Green else C.PanelLight,
			TextColor3 = if index then C.Text else color,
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
		Size = UDim2.fromScale(0.48, 0.1),
		Position = UDim2.fromScale(0, 0.89),
		BackgroundColor3 = if ready then C.Blue else C.Gray,
		Text = "Practice (no RP)",
		Parent = body,
	}, function()
		if #picked == BattleConfig.TeamSize then
			Net.get("ArenaQueue"):FireServer("Practice", table.clone(picked))
		end
	end)
	UIKit.button({
		Size = UDim2.fromScale(0.48, 0.1),
		Position = UDim2.fromScale(0.52, 0.89),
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
		Size = UDim2.fromScale(0.4, 0.1),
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
	local height = math.max(tonumber(mine:GetAttribute("Height")) or 3, tonumber(theirs:GetAttribute("Height")) or 3)
	local camera = vp.CurrentCamera
	if camera then
		local focus = Vector3.new(0, height * 0.45, 0)
		camera.CFrame = CFrame.lookAt(focus + Vector3.new(0, height * 0.35 + 0.5, math.max(6.7, height * 1.72)), focus)
	end
end

local function unitCard(parent: Instance, unit: any, isActive: boolean, pos: UDim2, size: UDim2): Frame
	local card = UIKit.frame({
		Position = pos,
		Size = size,
		BackgroundColor3 = if isActive then C.PanelLight else C.Panel,
		Parent = parent,
	})
	UIKit.corner(card, 6)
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

local function sendAction(kind: string, arg: any)
	if not battle or battle.Over then
		return
	end
	Net.get("ArenaAction"):FireServer(battle.Id, battle.Turn, kind, arg)
end

local function drawBattle()
	local view = battle
	local me = view.Me
	local foe = view.Foe
	local myUnit = activeUnit(me)
	local foeUnit = activeUnit(foe)

	-- Header
	UIKit.label({
		Size = UDim2.fromScale(0.7, 0.06),
		Text = string.format(
			"%s vs %s (%s)  -  turn %d/%d",
			tostring(view.Mode),
			tostring(view.OpponentName),
			tostring(view.OpponentRank),
			tonumber(view.Turn) or 0,
			BattleConfig.MaxTurns
		),
		TextXAlignment = Enum.TextXAlignment.Left,
		MaxTextSize = 16,
		Parent = body,
	})
	timerLabel = UIKit.label({
		Size = UDim2.fromScale(0.12, 0.06),
		Position = UDim2.fromScale(0.7, 0),
		TextColor3 = C.Yellow,
		MaxTextSize = 18,
		Parent = body,
	})
	UIKit.button({
		Size = UDim2.fromScale(0.16, 0.06),
		Position = UDim2.fromScale(0.84, 0),
		BackgroundColor3 = C.Red,
		Text = "Forfeit",
		MaxTextSize = 14,
		Parent = body,
	}, function()
		if battle and not battle.Over then
			Net.get("ArenaForfeit"):FireServer(battle.Id)
		end
	end)

	-- Opponent team (top), viewport (middle), my team (below)
	for i, unit in (foe.Units or {}) :: { any } do
		unitCard(body, unit, i == foe.Active, UDim2.fromScale((i - 1) * 0.335, 0.07), UDim2.fromScale(0.325, 0.1))
	end
	UIKit.label({
		Size = UDim2.fromScale(0.5, 0.04),
		Position = UDim2.fromScale(0, 0.175),
		Text = string.format(
			"Opponent energy %d/%d%s",
			foe.Energy or 0,
			BattleConfig.MaxEnergy,
			if foe.Locked then "  - locked in" else ""
		),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.Muted,
		Font = Enum.Font.Gotham,
		MaxTextSize = 13,
		Parent = body,
	})
	local vp = Instance.new("ViewportFrame")
	vp.Size = UDim2.fromScale(0.66, 0.3)
	vp.Position = UDim2.fromScale(0, 0.22)
	vp.BackgroundColor3 = Color3.fromRGB(18, 24, 30)
	vp.BorderSizePixel = 0
	vp.Ambient = Color3.fromRGB(160, 160, 170)
	vp.LightColor = Color3.fromRGB(255, 245, 230)
	vp.LightDirection = Vector3.new(-1, -1, -1)
	vp.Parent = body
	UIKit.corner(vp, 6)
	local camera = Instance.new("Camera")
	camera.FieldOfView = 40
	camera.Parent = vp
	vp.CurrentCamera = camera
	viewport = vp
	updateViewport(myUnit, foeUnit)

	-- Log (right of the viewport)
	local lines = view.Log or {}
	local from = math.max(1, #lines - 4)
	local shown = {}
	for i = from, #lines do
		table.insert(shown, tostring(lines[i]))
	end
	UIKit.label({
		Size = UDim2.fromScale(0.33, 0.3),
		Position = UDim2.fromScale(0.67, 0.22),
		Text = table.concat(shown, "\n"),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Bottom,
		TextColor3 = C.Muted,
		Font = Enum.Font.Gotham,
		MaxTextSize = 13,
		Parent = body,
	})

	for i, unit in (me.Units or {}) :: { any } do
		unitCard(body, unit, i == me.Active, UDim2.fromScale((i - 1) * 0.335, 0.53), UDim2.fromScale(0.325, 0.1))
	end

	-- Energy pips
	local energy = tonumber(me.Energy) or 0
	for i = 1, BattleConfig.MaxEnergy do
		local pip = UIKit.frame({
			Size = UDim2.fromScale(0.05, 0.025),
			Position = UDim2.fromScale((i - 1) * 0.055, 0.645),
			BackgroundColor3 = if i <= energy then C.Yellow else C.PanelLight,
			Parent = body,
		})
		UIKit.corner(pip, 4)
	end
	UIKit.label({
		Size = UDim2.fromScale(0.68, 0.035),
		Position = UDim2.fromScale(0.3, 0.64),
		Text = if me.Locked then "Locked in. Waiting for the opponent..." else "Choose a move or switch.",
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = if me.Locked then C.Green else C.Text,
		Font = Enum.Font.Gotham,
		MaxTextSize = 14,
		Parent = body,
	})

	-- Moves (2x2) and switches
	local locked = me.Locked or view.Over
	for i, moveId in (if myUnit then myUnit.Moves else {}) :: { string } do
		local move = BattleConfig.Moves[moveId]
		if move then
			local cooldown = tonumber(myUnit.Cooldowns and myUnit.Cooldowns[moveId]) or 0
			local usable = not locked and cooldown <= 0 and energy >= move.Energy and (myUnit.Hp or 0) > 0
			local col = (i - 1) % 2
			local rowIndex = (i - 1) // 2
			UIKit.button({
				Size = UDim2.fromScale(0.325, 0.11),
				Position = UDim2.fromScale(col * 0.335, 0.69 + rowIndex * 0.12),
				BackgroundColor3 = if usable then C.Blue else C.Gray,
				Text = string.format(
					"%s  [%dE%s]\n%s",
					move.Name,
					move.Energy,
					if cooldown > 0 then ", cd " .. cooldown else "",
					move.Text
				),
				MaxTextSize = 13,
				Parent = body,
			}, function()
				if usable then
					sendAction("Move", moveId)
				end
			end)
		end
	end
	for i, unit in (me.Units or {}) :: { any } do
		local canSwitch = not locked and i ~= me.Active and (tonumber(unit.Hp) or 0) > 0
		UIKit.button({
			Size = UDim2.fromScale(0.32, 0.07),
			Position = UDim2.fromScale(0.68, 0.69 + (i - 1) * 0.08),
			BackgroundColor3 = if canSwitch then C.PanelLight else C.Panel,
			TextColor3 = if canSwitch then C.Text else C.Muted,
			Text = "Switch: " .. tostring(unit.Name),
			MaxTextSize = 13,
			Parent = body,
		}, function()
			if canSwitch then
				sendAction("Switch", i)
			end
		end)
	end
end

local function drawResult()
	local view = battle
	local result = tostring(view.Result)
	local color = if result == "Win" then C.Green elseif result == "Loss" then C.Red else C.Yellow
	UIKit.label({
		Size = UDim2.fromScale(1, 0.16),
		Position = UDim2.fromScale(0, 0.18),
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
		Size = UDim2.fromScale(0.4, 0.1),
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
		title.Text = "ARENA - BATTLE"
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
	title =
		UIKit.label({ Size = UDim2.fromScale(0.8, 0.06), TextXAlignment = Enum.TextXAlignment.Left, Parent = panel })
	UIKit.button({
		Size = UDim2.fromScale(0.1, 0.06),
		Position = UDim2.fromScale(0.9, 0),
		BackgroundColor3 = C.Red,
		Text = "X",
		Parent = panel,
	}, function()
		setOpen(false)
	end)
	body = UIKit.frame({
		Size = UDim2.fromScale(1, 0.92),
		Position = UDim2.fromScale(0, 0.08),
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
			local left = (tonumber(battle.Deadline) or 0) - workspace:GetServerTimeNow()
			label.Text = string.format("%ds", math.max(0, math.ceil(left)))
		end
	end)
end

return ArenaController
