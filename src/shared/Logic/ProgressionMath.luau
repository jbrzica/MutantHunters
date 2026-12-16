--!strict
--[[
	ProgressionMath (pure logic)
	============================
	XP curve, level ups and tier unlock rules.
]]

local ProgressionMath = {}

--[[
	Finds the level band (ProgressionConfig.Bands) that contains `level`. nil if outside every band.
]]
function ProgressionMath.bandFor(level: number, config: any): any?
	if not config.Bands then
		return nil
	end
	for _, band in config.Bands do
		if level >= band.FromLevel and level <= band.ToLevel then
			return band
		end
	end
	return nil
end

-- Tier band a level belongs to (1-4). Levels above every band count as the last band.
function ProgressionMath.tierForLevel(level: number, config: any): number
	local band = ProgressionMath.bandFor(level, config)
	if band then
		return band.Tier
	end
	local bands = config.Bands
	return if bands and #bands > 0 then bands[#bands].Tier else 1
end

--[[
	XP needed to go from `level` to `level + 1`. Returns math.huge at max level.

	Band curve: a band's XP budget (TargetHours * EstimatedXpPerHour) is split across its level-ups,
	each needing InBandGrowth times more than the previous one. The last band has one level-up less
	(MaxLevel itself has no "next level").
	Configs without Bands (old style) use floor(XpBase * level ^ XpExponent).
]]
function ProgressionMath.xpToNext(level: number, config: any): number
	if level >= config.MaxLevel then
		return math.huge
	end
	local band = ProgressionMath.bandFor(level, config)
	if not band then
		return math.floor(config.XpBase * (level ^ config.XpExponent))
	end
	local lastLevelUp = math.min(band.ToLevel, config.MaxLevel - 1)
	local steps = lastLevelUp - band.FromLevel + 1
	local growth = config.InBandGrowth or 1
	local weightSum = 0
	for i = 0, steps - 1 do
		weightSum += growth ^ i
	end
	local budget = band.TargetHours * band.EstimatedXpPerHour
	local share = (growth ^ (level - band.FromLevel)) / weightSum
	return math.max(1, math.floor(budget * share))
end

-- Total XP needed to go from level 1 to `level`.
function ProgressionMath.totalXpToReach(level: number, config: any): number
	local total = 0
	for l = 1, math.min(level, config.MaxLevel) - 1 do
		total += ProgressionMath.xpToNext(l, config)
	end
	return total
end

--[[
	Keeps an old save valid when the curve or MaxLevel changes: the LEVEL is never lowered (except
	down to MaxLevel), and XP inside the level is capped just below the next level-up.
	Returns (level, xp).
]]
function ProgressionMath.clampProgress(level: number, xp: number, config: any): (number, number)
	local newLevel = math.clamp(math.floor(level), 1, config.MaxLevel)
	local newXp = math.max(0, math.floor(xp))
	if newLevel >= config.MaxLevel then
		return newLevel, 0
	end
	local needed = ProgressionMath.xpToNext(newLevel, config)
	if newXp >= needed then
		newXp = needed - 1
	end
	return newLevel, newXp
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

--[[
	Has the player met a tier's requirements (level + previous boss), ignoring whether the tier is
	built yet? Used by the UI to show "Tier 2 unlocked (coming soon)".
	Returns (true, "Ok") or (false, "UnknownTier" | "Level" | "Boss").
]]
function ProgressionMath.meetsTierRequirements(
	tier: number,
	level: number,
	defeatedBosses: { [string]: boolean },
	biomeConfig: any
): (boolean, string)
	local info = biomeConfig.Tiers[tier]
	if not info then
		return false, "UnknownTier"
	end
	if level < info.MinLevel then
		return false, "Level"
	end
	if info.RequiredBossKey and not defeatedBosses[info.RequiredBossKey] then
		return false, "Boss"
	end
	return true, "Ok"
end

-- Highest tier whose requirements are met (built or not).
function ProgressionMath.highestUnlockedTier(
	level: number,
	defeatedBosses: { [string]: boolean },
	biomeConfig: any
): number
	local best = 1
	for tier = 2, biomeConfig.MaxTier do
		if ProgressionMath.meetsTierRequirements(tier, level, defeatedBosses, biomeConfig) then
			best = tier
		else
			break
		end
	end
	return best
end

return ProgressionMath
