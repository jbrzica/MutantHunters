--!strict
--[[
	EventController
	===============
	A small banner (top-right, under the HUD buttons' row) for the running server event:
	name, "starts in" / "ends in" countdown, one line of text, and a TRACK toggle that shows the
	direction and distance to the event location. It never blocks the screen.

	It reads the player’s EventStaySeconds and the attributes on Workspace.Runtime.Events
	(EventId, EventName, EventText, EventTier, EventPhase, EventEndsAt, EventLocation, EventStayGoal).
]]

local Players = game:GetService("Players")

local Client = script.Parent.Parent
local UIKit = require(Client.UIKit)

local player = Players.LocalPlayer
local C = UIKit.Colors

local EventController = {}

local banner: Frame
local title: TextLabel
local body: TextLabel
local trackLabel: TextLabel
local tracking = false

-- 8-way compass text from a flat direction (-Z is north, matching the world map).
local function compass(dx: number, dz: number): string
	local angle = math.deg(math.atan2(dx, -dz)) % 360
	local names = { "N", "NE", "E", "SE", "S", "SW", "W", "NW" }
	return names[math.floor((angle + 22.5) / 45) % 8 + 1]
end

local function build(screen: ScreenGui)
	banner = UIKit.frame({
		Name = "EventBanner",
		AnchorPoint = Vector2.new(1, 0),
		Size = UDim2.fromScale(0.26, 0.12),
		Position = UDim2.fromScale(0.985, 0.01),
		BackgroundTransparency = 0.15,
		Visible = false,
		Parent = screen,
	})
	local size = Instance.new("UISizeConstraint")
	size.MaxSize = Vector2.new(278, 82)
	size.MinSize = Vector2.new(162, 62)
	size.Parent = banner
	UIKit.corner(banner)
	UIKit.padding(banner, 5)
	local stroke = Instance.new("UIStroke")
	stroke.Color = C.Amber
	stroke.Thickness = 1.5
	stroke.Parent = banner

	title = UIKit.label({ Size = UDim2.fromScale(1, 0.3), Text = "", TextColor3 = C.Yellow, Parent = banner })
	body = UIKit.label({
		Size = UDim2.fromScale(1, 0.36),
		Position = UDim2.fromScale(0, 0.3),
		Text = "",
		TextColor3 = C.Muted,
		Parent = banner,
	})
	trackLabel = UIKit.label({
		Size = UDim2.fromScale(0.62, 0.3),
		Position = UDim2.fromScale(0, 0.7),
		Text = "",
		Parent = banner,
	})
	local trackButton: TextButton
	trackButton = UIKit.button({
		Size = UDim2.fromScale(0.36, 0.3),
		Position = UDim2.fromScale(0.64, 0.7),
		Text = "TRACK",
		Parent = banner,
	}, function()
		tracking = not tracking
		trackButton.Text = if tracking then "HIDE" else "TRACK"
	end)
end

local function refresh(folder: Instance)
	local name = folder:GetAttribute("EventName")
	if type(name) ~= "string" then
		banner.Visible = false
		return
	end
	banner.Visible = true
	local phase = folder:GetAttribute("EventPhase")
	local endsAt = folder:GetAttribute("EventEndsAt")
	local tier = folder:GetAttribute("EventTier")
	local left = if type(endsAt) == "number" then math.ceil(math.max(0, endsAt - workspace:GetServerTimeNow())) else 0
	if left <= 0 then
		banner.Visible = false
		return
	end
	local timeText = string.format("%d:%02d", math.floor(left / 60), math.floor(left % 60))
	title.Text = string.format(
		"%s  T%s  %s %s",
		name,
		tostring(tier or "?"),
		if phase == "Announce" then "starts in" else "ends in",
		timeText
	)
	local text = folder:GetAttribute("EventText")
	local goal = folder:GetAttribute("EventStayGoal")
	if phase == "Active" and type(goal) == "number" then
		local seconds = tonumber(player:GetAttribute("EventStaySeconds")) or 0
		body.Text = if seconds >= goal
			then "Time met. Reward at event end."
			else string.format("Stay outdoors in T%s  %d/%d s", tostring(tier), seconds, goal)
	else
		body.Text = if type(text) == "string" then text else ""
	end

	local location = folder:GetAttribute("EventLocation")
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if tracking and typeof(location) == "Vector3" and root and root:IsA("BasePart") then
		local delta = (location :: Vector3) - root.Position
		trackLabel.Text = string.format("%s  %d studs", compass(delta.X, delta.Z), math.floor(delta.Magnitude))
	elseif tracking then
		local id = folder:GetAttribute("EventId")
		trackLabel.Text = if phase == "Announce"
			then "Location soon"
			elseif id == "CapsuleStorm" then "No drops left"
			elseif id == "MutationOutbreak" then "Targets cleared"
			else "No location"
	else
		trackLabel.Text = ""
	end
end

function EventController.Start()
	build(UIKit.hud())
	task.spawn(function()
		local runtime = workspace:WaitForChild("Runtime", 60)
		local folder = runtime and runtime:WaitForChild("Events", 60)
		if not folder then
			warn("[EventController] Workspace.Runtime.Events not found; event banner disabled")
			return
		end
		while true do
			local ok, err = pcall(refresh, folder)
			if not ok then
				warn("[EventController] " .. tostring(err))
			end
			task.wait(0.5)
		end
	end)
end

return EventController
