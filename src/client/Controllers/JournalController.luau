--!strict
--[[
	JournalController
	=================
	Two pieces of UI for the cave storyline:

	  DIALOGUE  bottom of the screen. Opens when the server sends "Dialogue" (after the player used an
	            NPC's Talk prompt). Shows the NPC's lines one page at a time and, on the last page,
	            the Accept / Claim button the quest state allows.
	  JOURNAL   panel (J key or HUD button): Quests (objectives with progress), Clues + chapters, and
	            Eggs (with an Open button; the server only allows it in safe zones).

	Every button only sends a REQUEST (QuestAction / OpenEgg). The server re-checks distance to the
	quest giver, quest state, egg ownership and the safe zone, then answers with a new snapshot.
	Secret courses and hidden rewards never appear here.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Util.Net)
local Types = require(Shared.Types)

local Client = script.Parent.Parent
local ClientState = require(Client.ClientState)
local UIKit = require(Client.UIKit)

local JournalController = {}

local C = UIKit.Colors

local dialogueFrame: Frame
local dialogueName: TextLabel
local pageLabel: TextLabel
local dialogueText: TextLabel
local dialogueButtons: Frame
local dialogue: any = nil -- the last view the server sent
local page = 1

local panel: Frame
local panelTitle: TextLabel
local list: ScrollingFrame
local tab = "Quests"
local tabs: { [string]: TextButton } = {}
local open = false
local order = 0 -- LayoutOrder of the next list entry (keeps rows in the order they are drawn)

local function nextOrder(): number
	order += 1
	return order
end

---------------------------------------------------------------------------------------------------
-- Dialogue
---------------------------------------------------------------------------------------------------

local function closeDialogue()
	dialogue = nil
	dialogueFrame.Visible = false
end

local function addDialogueButton(text: string, color: Color3, order: number, onClick: () -> ())
	UIKit.button({
		Size = UDim2.fromScale(0.3, 1),
		BackgroundColor3 = color,
		Text = text,
		LayoutOrder = order,
		MaxTextSize = 18,
		Parent = dialogueButtons,
	}, onClick)
end

local function drawDialogue()
	if not dialogue then
		return
	end
	UIKit.clearList(dialogueButtons)
	local lines = dialogue.Lines
	dialogueName.Text = string.format("%s - %s", tostring(dialogue.Name), tostring(dialogue.Title))
	pageLabel.Text = string.format("%d / %d", page, #lines)
	local text = lines[page] or ""
	if page == #lines and dialogue.QuestName and dialogue.Status == "Available" then
		text ..= "\n\nQuest: " .. dialogue.QuestName .. " - " .. tostring(dialogue.Summary)
	end
	dialogueText.Text = text

	if page > 1 then
		addDialogueButton("Back", C.PanelLight, 0, function()
			page -= 1
			drawDialogue()
		end)
	end
	if page < #lines then
		addDialogueButton("Next", C.Blue, 1, function()
			page += 1
			drawDialogue()
		end)
	else
		local questId = dialogue.QuestId
		if questId and dialogue.Status == "Available" then
			addDialogueButton("Accept", C.Green, 1, function()
				Net.get("QuestAction"):FireServer("Accept", questId)
				closeDialogue()
			end)
		elseif questId and dialogue.Status == "ReadyToClaim" then
			addDialogueButton("Claim reward", C.Green, 1, function()
				Net.get("QuestAction"):FireServer("Claim", questId)
				closeDialogue()
			end)
		end
	end
	addDialogueButton("Close", C.Gray, 9, closeDialogue)
end

local function onDialogue(view: any)
	if type(view) ~= "table" or type(view.Lines) ~= "table" or #view.Lines == 0 then
		return
	end
	dialogue = view
	page = 1
	dialogueFrame.Visible = true
	drawDialogue()
end

local function buildDialogue(screen: ScreenGui)
	dialogueFrame = UIKit.frame({
		Name = "Dialogue",
		AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.fromScale(0.7, 0.54),
		Position = UDim2.fromScale(0.5, 0.97),
		BackgroundTransparency = 0.1,
		Visible = false,
		Parent = screen,
	})
	local size = Instance.new("UISizeConstraint")
	size.MinSize = Vector2.new(280, 164)
	size.MaxSize = Vector2.new(720, 230)
	size.Parent = dialogueFrame
	UIKit.corner(dialogueFrame, 10)
	UIKit.padding(dialogueFrame, 14)
	dialogueName = UIKit.label({
		Size = UDim2.fromScale(1, 0.2),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.Yellow,
		MaxTextSize = 18,
		Parent = dialogueFrame,
	})
	dialogueName.Size = UDim2.fromScale(0.8, 0.2)
	UIKit.masthead(dialogueFrame, dialogueName, C.Yellow)
	pageLabel = UIKit.label({
		Size = UDim2.fromScale(0.18, 0.19),
		Position = UDim2.fromScale(0.82, 0),
		TextColor3 = C.Accent,
		MaxTextSize = 15,
		Parent = dialogueFrame,
	})
	dialogueText = UIKit.label({
		Size = UDim2.fromScale(1, 0.5),
		Position = UDim2.fromScale(0, 0.22),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		Font = Enum.Font.Gotham,
		MaxTextSize = 18,
		Parent = dialogueFrame,
	})
	dialogueButtons = UIKit.frame({
		Size = UDim2.fromScale(1, 0.24),
		Position = UDim2.fromScale(0, 0.76),
		BackgroundTransparency = 1,
		Parent = dialogueFrame,
	})
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	layout.Padding = UDim.new(0.02, 0)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = dialogueButtons
end

---------------------------------------------------------------------------------------------------
-- Journal panel
---------------------------------------------------------------------------------------------------

local function row(text: string, color: Color3?, height: number?): TextLabel
	local heading = color == C.Yellow
	local card = UIKit.label({
		Size = UDim2.new(1, -8, 0, (height or 26) + 10),
		BackgroundTransparency = if heading then 0 else 0.32,
		BackgroundColor3 = if heading then C.PanelLight else C.Panel,

		Text = text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = color or C.Text,
		Font = if heading then UIKit.Fonts.Body else Enum.Font.Gotham,
		MaxTextSize = if heading then 17 else 15,
		LayoutOrder = nextOrder(),
		Parent = list,
	})
	UIKit.corner(card, 7)
	UIKit.padding(card, 6)
	return card
end

local function drawQuests(journal: Types.JournalView)
	if #journal.Quests == 0 then
		UIKit.empty(list, nextOrder(), "No active quests", "Explore the cave and talk to the people you meet.")
	end
	for _, quest in journal.Quests do
		row(quest.Name .. (if quest.Ready then "  (return to " .. tostring(quest.GiverName) .. ")" else ""), C.Yellow)
		row(quest.Summary, C.Muted, 40)
		for _, line in quest.Lines do
			local mark = if line.Done then "✓   " else "○   "
			local count = if line.Goal > 1 then string.format(" (%d/%d)", line.Progress, line.Goal) else ""
			local objective = row(mark .. line.Text .. count, if line.Done then C.Green else C.Text, 32)
			if line.Goal > 1 then
				UIKit.meter(objective, line.Progress / line.Goal, if line.Done then C.Green else C.Accent)
			end
		end
		local questId = quest.Id
		UIKit.button({
			Size = UDim2.new(0.4, 0, 0, 36),
			BackgroundColor3 = C.Red,
			Text = "Abandon",
			MaxTextSize = 14,
			LayoutOrder = nextOrder(),
			Parent = list,
		}, function()
			Net.get("QuestAction"):FireServer("Abandon", questId)
		end)
	end
	if #journal.Completed > 0 then
		row("Completed: " .. table.concat(journal.Completed, ", "), C.Muted, 44)
	end
end

local function drawClues(journal: Types.JournalView)
	row("Chapters: " .. (if #journal.Chapters > 0 then table.concat(journal.Chapters, ", ") else "-"), C.Yellow, 40)
	if #journal.Titles > 0 then
		row("Titles: " .. table.concat(journal.Titles, ", "), C.Green)
	end
	if #journal.Clues == 0 then
		UIKit.empty(list, nextOrder(), "No clues yet", "Clues you collect will appear here.")
	end
	for _, clue in journal.Clues do
		row(clue, C.Text, 60)
	end
end

local function drawEggs(journal: Types.JournalView)
	row(
		string.format("Eggs %d/%d  |  Species hatched: %d", #journal.Eggs, journal.MaxEggs, journal.SpeciesHatched),
		C.Yellow
	)
	if #journal.Eggs == 0 then
		UIKit.empty(list, nextOrder(), "No eggs in storage", "Once you find an egg, open it in the hub or your lab.")
	else
		row("Open eggs in the hub or your lab.", C.Muted)
	end
	for _, egg in journal.Eggs do
		row(string.format("%s  (%s)", egg.Name, egg.Family))
		local eggId = egg.Id
		UIKit.button({
			Size = UDim2.new(0.4, 0, 0, 36),
			BackgroundColor3 = C.Green,
			Text = "Open",
			MaxTextSize = 14,
			LayoutOrder = nextOrder(),
			Parent = list,
		}, function()
			Net.get("OpenEgg"):FireServer(eggId)
		end)
	end
end

local function redraw()
	if not open then
		return
	end
	UIKit.clearList(list)
	order = 0
	panelTitle.Text = "Field Journal"
	for name, button in tabs do
		UIKit.tab(button, name == tab)
	end
	local snapshot = ClientState.Snapshot
	local journal = snapshot and snapshot.Journal
	if not journal then
		row("Loading...", C.Muted)
		return
	end
	tabs.Quests.Text = string.format("Quests   %d", #journal.Quests)
	tabs.Clues.Text = string.format("Clues   %d", #journal.Clues)
	tabs.Eggs.Text = string.format("Eggs   %d", #journal.Eggs)
	if tab == "Quests" then
		drawQuests(journal)
	elseif tab == "Clues" then
		drawClues(journal)
	else
		drawEggs(journal)
	end
end

local function setOpen(value: boolean)
	open = value
	panel.Visible = value
	redraw()
end

local function buildPanel(screen: ScreenGui)
	panel = UIKit.frame({
		Name = "Journal",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UIKit.FieldWindowSize,
		Position = UDim2.fromScale(0.5, 0.5),
		Visible = false,
		Parent = screen,
	})
	local size = Instance.new("UISizeConstraint")
	size.MinSize = Vector2.new(300, 260)
	size.MaxSize = Vector2.new(620, 560)
	size.Parent = panel
	UIKit.corner(panel, 10)
	UIKit.padding(panel, 13)
	panelTitle =
		UIKit.label({ Size = UDim2.new(1, -50, 0, 34), TextXAlignment = Enum.TextXAlignment.Left, Parent = panel })
	UIKit.masthead(panel, panelTitle, C.Yellow)
	UIKit.button({
		Size = UDim2.fromOffset(40, 34),
		Position = UDim2.new(1, -40, 0, 0),
		BackgroundColor3 = C.Red,
		Text = "X",
		Parent = panel,
	}, function()
		setOpen(false)
	end)
	for i, name in { "Quests", "Clues", "Eggs" } do
		tabs[name] = UIKit.button({
			Size = UDim2.new(0.32, 0, 0, 36),
			Position = UDim2.new((i - 1) * 0.34, 0, 0, 40),
			BackgroundColor3 = C.PanelLight,
			Text = name,
			MaxTextSize = 16,
			Parent = panel,
		}, function()
			tab = name
			list.CanvasPosition = Vector2.zero
			redraw()
		end)
	end
	list = Instance.new("ScrollingFrame")
	list.Size = UDim2.new(1, 0, 1, -84)
	list.Position = UDim2.fromOffset(0, 84)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 4
	list.ScrollBarImageColor3 = C.Yellow
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 4)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
end

function JournalController.Start()
	local screen = UIKit.getScreen()
	buildDialogue(screen)
	buildPanel(screen)
	Net.get("Dialogue").OnClientEvent:Connect(onDialogue)
	ClientState.PanelRequested:Connect(function(name: string)
		if name == "Journal" then
			setOpen(not open)
		elseif open then
			setOpen(false) -- another panel opened: keep only one panel on screen
		end
	end)
	ClientState.Changed:Connect(redraw)
end

return JournalController
