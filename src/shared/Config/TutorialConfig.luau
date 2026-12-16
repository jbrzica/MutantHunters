--!strict
--[[
	TutorialConfig
	==============
	The first-run objective tracker (TutorialLogic + PlayerMetaService + TutorialController).
	Steps complete in order. Each step is done when its fact reaches the target; facts are built
	by the server from saved data and the player's live zone, so progress survives rejoining and
	nothing the client says can complete a step.

	Facts (PlayerMetaService.facts):
	  InField           1 while outside every safe zone
	  EnemiesKilled     Stats.EnemiesKilled
	  CapsulesDeposited Stats.CapsulesDeposited
	  TeamSize          number of mutants in the backpack team
	  NpcsMet           number of story NPCs talked to
	  Level             hunter level

	The player can skip at any time (Settings / the tracker) and restart it later. No rewards are
	given, so restarting cannot be farmed.
]]

export type Step = { Id: string, Text: string, Fact: string, Target: number }

local TutorialConfig = {}

TutorialConfig.Steps = {
	{ Id = "LeaveHub", Text = "Leave the hub through any gate.", Fact = "InField", Target = 1 },
	{
		Id = "FirstKill",
		Text = "Defeat a mutated creature (Attack button or click).",
		Fact = "EnemiesKilled",
		Target = 1,
	},
	{
		Id = "FirstCapsule",
		Text = "Pick up a capsule and carry it back to your lab.",
		Fact = "CapsulesDeposited",
		Target = 1,
	},
	{ Id = "TeamUp", Text = "Open Mutants and add one to your backpack team.", Fact = "TeamSize", Target = 1 },
	{ Id = "MeetNpc", Text = "Talk to a researcher in the field or the cave.", Fact = "NpcsMet", Target = 1 },
	{ Id = "Level3", Text = "Reach hunter level 3.", Fact = "Level", Target = 3 },
} :: { Step }

TutorialConfig.TickSeconds = 2 -- how often the server re-checks the current step

return TutorialConfig
