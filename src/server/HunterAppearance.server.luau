--!strict
-- Appearance is independent of the combat and save pipelines. Respawns bring a fresh outfit.
local Players = game:GetService("Players")
local Suit = require(script.Parent.World.HunterSuit)

local function observe(player: Player)
	local function dress(character: Model)
		if character == player.Character and character.Parent then
			Suit.fit(character)
		end
	end
	local function fallback(character: Model)
		task.delay(1.5, function()
			if not character:FindFirstChild("MH_FieldSuit") then
				dress(character)
			end
		end)
	end
	player.CharacterAppearanceLoaded:Connect(dress)
	player.CharacterAdded:Connect(fallback)
	if player.Character then
		fallback(player.Character)
	end
end
Players.PlayerAdded:Connect(observe)
for _, player in Players:GetPlayers() do
	observe(player)
end
