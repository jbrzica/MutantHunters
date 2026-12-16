--!strict
--[[
	ProgressionConfig
	=================
	XP and levels. 40 levels split into 4 tier bands (confirmed by the developers):

	  Tier 1: levels 1-10   target ~4 h of active play
	  Tier 2: levels 11-20  target ~6 additional hours
	  Tier 3: levels 21-30  target ~10-12 additional hours
	  Tier 4: levels 31-40  endgame

	The time targets are BALANCING ASSUMPTIONS, not time gates. The curve is built from them:
	  XP in a band = TargetHours * EstimatedXpPerHour
	and inside a band each level needs InBandGrowth times more XP than the one before.
	EstimatedXpPerHour values come from tools/economy_sim.luau (Stage D retune, see BALANCING.md):
	the simulated XP rate of an active free player in that tier. Replace them with playtest numbers.

	"XP to go from level L to L+1" lives in the band that contains L. Example: the 10 level-ups from
	level 1 to level 11 belong to Tier 1, so reaching level 11 takes ~4 hours.
]]

export type Band = {
	Tier: number,
	FromLevel: number, -- first level of the band
	ToLevel: number, -- last level of the band
	TargetHours: number,
	EstimatedXpPerHour: number,
}

local ProgressionConfig = {}

ProgressionConfig.MaxLevel = 40
ProgressionConfig.InBandGrowth = 1.12

ProgressionConfig.Bands = {
	{ Tier = 1, FromLevel = 1, ToLevel = 10, TargetHours = 4, EstimatedXpPerHour = 10000 },
	{ Tier = 2, FromLevel = 11, ToLevel = 20, TargetHours = 6, EstimatedXpPerHour = 19500 },
	{ Tier = 3, FromLevel = 21, ToLevel = 30, TargetHours = 11, EstimatedXpPerHour = 43000 },
	{ Tier = 4, FromLevel = 31, ToLevel = 40, TargetHours = 25, EstimatedXpPerHour = 88000 },
} :: { Band }

-- XP sources (for logs/analytics and so quests can plug in later).
ProgressionConfig.XpSources = { "Enemy", "Boss", "Research", "Quest" }

return ProgressionConfig
