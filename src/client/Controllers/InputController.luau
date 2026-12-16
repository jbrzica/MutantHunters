--!strict
--[[
	InputController
	===============
	Keyboard shortcuts (PC). Mobile players use the on-screen HUD buttons instead.

	  G  drop carried capsule        M  mutant collection
	  Q  use Medkit                  N  lab / scientists panel
	  R  use Regen Serum             L  open/close your lab door
	  B  shop panel (buying still requires standing at the shop counter)
	  P  gear panel: backpacks, enchantments, tier progress

	ContextActionService ignores key presses while the player is typing in chat.
]]

local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Util.Net)

local Client = script.Parent.Parent
local ClientState = require(Client.ClientState)

local InputController = {}

local BINDINGS: { { Name: string, Key: Enum.KeyCode, Run: () -> () } } = {
	{
		Name = "MH_Drop",
		Key = Enum.KeyCode.G,
		Run = function()
			Net.get("DropCapsule"):FireServer()
		end,
	},
	{
		Name = "MH_Medkit",
		Key = Enum.KeyCode.Q,
		Run = function()
			Net.get("UseConsumable"):FireServer("Medkit")
		end,
	},
	{
		Name = "MH_Serum",
		Key = Enum.KeyCode.R,
		Run = function()
			Net.get("UseConsumable"):FireServer("RegenSerum")
		end,
	},
	{
		Name = "MH_Mutants",
		Key = Enum.KeyCode.M,
		Run = function()
			ClientState.PanelRequested:Fire("Mutants")
		end,
	},
	{
		Name = "MH_Lab",
		Key = Enum.KeyCode.N,
		Run = function()
			ClientState.PanelRequested:Fire("Scientists")
		end,
	},
	{
		Name = "MH_Shop",
		Key = Enum.KeyCode.B,
		Run = function()
			ClientState.PanelRequested:Fire("Shop")
		end,
	},
	{
		Name = "MH_Arena",
		Key = Enum.KeyCode.K,
		Run = function()
			ClientState.PanelRequested:Fire("Arena")
		end,
	},
	{
		Name = "MH_Gear",
		Key = Enum.KeyCode.P,
		Run = function()
			ClientState.PanelRequested:Fire("Gear")
		end,
	},
	{
		Name = "MH_Journal",
		Key = Enum.KeyCode.J,
		Run = function()
			ClientState.PanelRequested:Fire("Journal")
		end,
	},
	{
		Name = "MH_Codex",
		Key = Enum.KeyCode.I,
		Run = function()
			ClientState.PanelRequested:Fire("Codex")
		end,
	},
	{
		Name = "MH_Settings",
		Key = Enum.KeyCode.O,
		Run = function()
			ClientState.PanelRequested:Fire("Settings")
		end,
	},
	{
		Name = "MH_Door",
		Key = Enum.KeyCode.L,
		Run = function()
			Net.get("ToggleLabDoor"):FireServer()
		end,
	},
}

function InputController.Start()
	for _, binding in BINDINGS do
		ContextActionService:BindAction(
			binding.Name,
			function(_name: string, state: Enum.UserInputState, _input: InputObject)
				if state == Enum.UserInputState.Begin then
					binding.Run()
				end
				return Enum.ContextActionResult.Sink
			end,
			false,
			binding.Key
		)
	end
end

return InputController
