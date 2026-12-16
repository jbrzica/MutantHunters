--!strict
--[[
	BossBarController
	=================
	A large boss health bar at the top of the screen while you are near a boss (or miniboss).

	It only *reads* what the server already replicates:
	  * the boss model's Humanoid Health / MaxHealth
	  * model attributes set by EnemyService: BossPhase, BossPhases, Shielded, CoopScale
	Nothing here can change game state.

	The nearest model tagged "Boss" within SHOW_RANGE studs is shown. Checking a handful of
	tagged models a few times per second is cheap, so no events are needed.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Client = script.Parent.Parent
local UIKit = require(Client.UIKit)

local player = Players.LocalPlayer
local C = UIKit.Colors

local SHOW_RANGE = 140 -- studs; arenas are 30-44 studs in radius, so this covers the approach too
local REFRESH = 0.2 -- seconds between updates

local BossBarController = {}

local frame: Frame
local nameLabel: TextLabel
local fill: Frame
local hpLabel: TextLabel
local infoLabel: TextLabel

local function build(screen: ScreenGui)
	frame = UIKit.frame({
		Name = "BossBar",
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromScale(0.42, 0.085),
		Position = UDim2.fromScale(0.5, 0.11),
		BackgroundTransparency = 0.2,
		Visible = false,
		Parent = screen,
	})
	local size = Instance.new("UISizeConstraint")
	size.MaxSize = Vector2.new(620, 80)
	size.MinSize = Vector2.new(240, 46)
	size.Parent = frame
	UIKit.corner(frame)
	UIKit.padding(frame, 4)

	nameLabel = UIKit.label({ Size = UDim2.fromScale(1, 0.34), Text = "", Parent = frame })
	local back = UIKit.frame({
		Size = UDim2.fromScale(1, 0.34),
		Position = UDim2.fromScale(0, 0.36),
		BackgroundColor3 = C.PanelLight,
		Parent = frame,
	})
	UIKit.corner(back, 4)
	fill = UIKit.frame({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.Red, Parent = back })
	UIKit.corner(fill, 4)
	hpLabel = UIKit.label({ Size = UDim2.fromScale(1, 1), Text = "", ZIndex = 2, Parent = back })
	infoLabel = UIKit.label({
		Size = UDim2.fromScale(1, 0.28),
		Position = UDim2.fromScale(0, 0.72),
		Text = "",
		TextColor3 = C.Muted,
		Parent = frame,
	})
end

-- The nearest living Boss-tagged model within range, or nil.
local function nearestBoss(): Model?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return nil
	end
	local best: Model? = nil
	local bestDistance = SHOW_RANGE
	for _, tagged in CollectionService:GetTagged("Boss") do
		local primary = if tagged:IsA("Model") then tagged.PrimaryPart else nil
		if primary then
			local humanoid = tagged:FindFirstChildOfClass("Humanoid")
			if humanoid and humanoid.Health > 0 then
				local distance = (primary.Position - root.Position).Magnitude
				if distance < bestDistance then
					best = tagged :: Model
					bestDistance = distance
				end
			end
		end
	end
	return best
end

local function number(model: Model, name: string, default: number): number
	local value = model:GetAttribute(name)
	return if type(value) == "number" then value else default
end

local function refresh()
	local boss = nearestBoss()
	if not boss then
		frame.Visible = false
		return
	end
	local humanoid = boss:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		frame.Visible = false
		return
	end
	frame.Visible = true
	nameLabel.Text = boss.Name
	local ratio = if humanoid.MaxHealth > 0 then math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1) else 0
	fill.Size = UDim2.fromScale(ratio, 1)
	hpLabel.Text = string.format("%d / %d", math.ceil(humanoid.Health), math.floor(humanoid.MaxHealth))

	local shielded = boss:GetAttribute("Shielded") == true
	-- the bar turns teal while the shield is up so it is obvious damage is reduced
	fill.BackgroundColor3 = if shielded then Color3.fromRGB(60, 200, 200) else C.Red

	local parts = {}
	local phases = number(boss, "BossPhases", 1)
	if phases > 1 then
		table.insert(parts, string.format("Phase %d/%d", number(boss, "BossPhase", 1), phases))
	end
	if shielded then
		table.insert(parts, "SHIELDED - destroy the nodes")
	end
	local scale = number(boss, "CoopScale", 1)
	if scale > 1.01 then
		table.insert(parts, string.format("Co-op health x%.1f", scale))
	end
	infoLabel.Text = table.concat(parts, "   ")
end

function BossBarController.Start()
	build(UIKit.getScreen())
	task.spawn(function()
		while true do
			local ok, err = pcall(refresh)
			if not ok then
				warn("[BossBar] " .. tostring(err))
			end
			task.wait(REFRESH)
		end
	end)
end

return BossBarController
