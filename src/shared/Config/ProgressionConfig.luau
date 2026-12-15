--!strict
--[[
	ProgressionConfig
	=================
	XP and levels. XP needed to go from level L to L+1 = floor(XpBase * L ^ XpExponent).
	Example: level 1 -> 2 needs 100 XP, level 4 -> 5 needs 800 XP, level 9 -> 10 needs 2700 XP.
]]

local ProgressionConfig = {}

ProgressionConfig.MaxLevel = 60
ProgressionConfig.XpBase = 100
ProgressionConfig.XpExponent = 1.5

return ProgressionConfig
