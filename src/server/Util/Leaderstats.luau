--!strict
--[[
	Leaderstats
	===========
	Roblox shows values inside a folder named "leaderstats" in the player list (top right).
	These values are DISPLAY ONLY - the real numbers live in the player's saved data on the server.
]]

local Leaderstats = {}

function Leaderstats.getFolder(player: Player): Folder
	local existing = player:FindFirstChild("leaderstats")
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "leaderstats"
	folder.Parent = player
	return folder
end

function Leaderstats.set(player: Player, name: string, value: number)
	local folder = Leaderstats.getFolder(player)
	local stat = folder:FindFirstChild(name)
	if not stat then
		local newStat = Instance.new("NumberValue")
		newStat.Name = name
		newStat.Parent = folder
		stat = newStat
	end
	(stat :: NumberValue).Value = value
end

return Leaderstats
