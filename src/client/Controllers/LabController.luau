--!strict
--[[
	LabController
	=============
	Lets the OWNER walk through their own closed lab door.

	How it works: the door is a solid part on the server (CanCollide = true when closed). Your own
	character's physics are simulated on your computer, so if your client sets CanCollide = false
	on YOUR door, only you can pass. Other players still collide with it, and the server also
	teleports any non-owner out of a closed lab (BaseService), so this cannot be abused.

	Also adds a local "YOUR LAB" marker above your lab so you can find it.
]]

local Players = game:GetService("Players")

local player = Players.LocalPlayer

local LabController = {}

local doorConnection: RBXScriptConnection? = nil
local marker: BillboardGui? = nil

local function findLab(index: number): Model?
	local map = workspace:FindFirstChild("Map")
	local lab = map and map:FindFirstChild("Lab_" .. index, true)
	return if lab and lab:IsA("Model") then lab else nil
end

local function apply()
	if doorConnection then
		doorConnection:Disconnect()
		doorConnection = nil
	end
	if marker then
		marker:Destroy()
		marker = nil
	end
	local index = player:GetAttribute("LabIndex")
	if type(index) ~= "number" then
		return
	end
	local lab = findLab(index)
	local door = lab and lab:FindFirstChild("Door")
	if not (lab and door and door:IsA("BasePart")) then
		return
	end
	door.CanCollide = false
	doorConnection = door:GetPropertyChangedSignal("CanCollide"):Connect(function()
		if door.CanCollide then
			door.CanCollide = false
		end
	end)

	local gui = Instance.new("BillboardGui")
	gui.Name = "YourLabMarker"
	gui.Size = UDim2.fromOffset(200, 50)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 22, 0)
	gui.AlwaysOnTop = true
	gui.Adornee = door
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = "YOUR LAB"
	label.TextScaled = true
	label.Font = Enum.Font.GothamBlack
	label.TextColor3 = Color3.fromRGB(120, 255, 120)
	label.TextStrokeTransparency = 0.3
	label.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
	marker = gui
end

function LabController.Start()
	player:GetAttributeChangedSignal("LabIndex"):Connect(apply)
	-- The map is built by the server at startup; wait for it before the first apply.
	task.spawn(function()
		workspace:WaitForChild("Map", 60)
		apply()
	end)
end

return LabController
