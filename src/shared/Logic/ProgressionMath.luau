--!strict
--[[
	ProgressionMath (pure logic)
	============================
	XP curve, level ups and tier unlock rules.
]]

local ProgressionMath = {}

-- XP needed to go from `level` to `level + 1`. Returns math.huge at max level.
function ProgressionMath.xpToNext(level: number, config: any): number
	if level >= config.MaxLevel then
		return math.huge
	end
	return math.floor(config.XpBase * (level ^ config.XpExponent))
end

--[[
	Adds XP and handles any number of level ups.
	Returns (newLevel, newXp, levelsGained). Negative / invalid amounts add nothing.
]]
function ProgressionMath.addXp(level: number, xp: number, amount: number, config: any): (number, number, number)
	if amount ~= amount or amount <= 0 or amount == math.huge then
		return level, xp, 0
	end
	local newLevel = level
	local newXp = xp + math.floor(amount)
	local gained = 0
	while newLevel < config.MaxLevel do
		local needed = ProgressionMath.xpToNext(newLevel, config)
		if newXp < needed then
			break
		end
		newXp -= needed
		newLevel += 1
		gained += 1
	end
	if newLevel >= config.MaxLevel then
		newXp = 0
	end
	return newLevel, newXp, gained
end

--[[
	Can a player enter this tier? Requires the tier's MinLevel AND the previous tier's boss defeated.
	Premium purchases must never skip this check.
	Returns (true, "Ok") or (false, reason) where reason is "UnknownTier" | "NotImplemented" | "Level" | "Boss".
]]
function ProgressionMath.canEnterTier(
	tier: number,
	level: number,
	defeatedBosses: { [string]: boolean },
	biomeConfig: any
): (boolean, string)
	local info = biomeConfig.Tiers[tier]
	if not info then
		return false, "UnknownTier"
	end
	if not info.Implemented then
		return false, "NotImplemented"
	end
	if level < info.MinLevel then
		return false, "Level"
	end
	if info.RequiredBossKey and not defeatedBosses[info.RequiredBossKey] then
		return false, "Boss"
	end
	return true, "Ok"
end

return ProgressionMath
