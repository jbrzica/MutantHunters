--!strict
--[[
	EconomyMath (pure logic)
	========================
	Cost formulas. Every price the server charges is calculated here from config values, so the
	client cannot change prices and the tests can check the numbers.
]]

local EconomyMath = {}

-- Cost to upgrade a scientist from its current level to the next. nil = already max level.
function EconomyMath.scientistUpgradeCost(rarity: string, level: number, scientistConfig: any): number?
	if level >= scientistConfig.MaxLevel then
		return nil
	end
	local rarityInfo = scientistConfig.Rarities[rarity] or scientistConfig.Rarities.Common
	local cost = scientistConfig.UpgradeBaseCost
		* rarityInfo.UpgradeCostMultiplier
		* (scientistConfig.UpgradeCostGrowth ^ (level - 1))
	return math.floor(cost)
end

-- Cost to hire the next scientist when you already have `currentCount`. nil = at the maximum.
function EconomyMath.hireCost(currentCount: number, scientistConfig: any): number?
	if currentCount >= scientistConfig.MaxScientists then
		return nil
	end
	-- currentCount 1 -> hiring your 2nd scientist -> base cost
	return math.floor(scientistConfig.HireBaseCost * (scientistConfig.HireCostGrowth ^ math.max(0, currentCount - 1)))
end

-- Cost to upgrade a weapon from `level` to level + 1. nil = max level.
function EconomyMath.weaponUpgradeCost(weaponInfo: any, level: number): number?
	if level >= weaponInfo.MaxLevel then
		return nil
	end
	return math.floor(weaponInfo.UpgradeBaseCost * (weaponInfo.UpgradeCostGrowth ^ (level - 1)))
end

-- Total coins for selling every loot item in `loot` ({itemId = count}).
function EconomyMath.lootValue(loot: { [string]: number }, lootItems: { [string]: any }): number
	local total = 0
	for itemId, count in loot do
		local info = lootItems[itemId]
		if info and count > 0 then
			total += info.SellPrice * math.floor(count)
		end
	end
	return total
end

--[[
	Passive income accumulator. Income can be fractional (e.g. 2.5 coins/second) but coins are saved
	as whole numbers. Returns (wholeCoinsToAdd, newRemainder).
]]
function EconomyMath.accumulate(remainder: number, incomePerSecond: number, deltaSeconds: number): (number, number)
	local total = remainder + math.max(0, incomePerSecond) * math.max(0, deltaSeconds)
	local whole = math.floor(total)
	return whole, total - whole
end

--[[
	Offline lab income. lastAt / now are os.time() seconds from the SERVER (never the client).
	Returns (coins, secondsCounted). Pays nothing when:
	  - lastAt is 0 / missing (new or just-migrated profile),
	  - lastAt is in the future or the gap is negative (clock problems: never pay for bad times),
	  - the gap is shorter than config.OfflineIncomeMinSeconds (rejoin loops earn nothing).
	The gap is capped at config.OfflineIncomeCapSeconds.
]]
function EconomyMath.offlineIncome(incomePerSecond: number, lastAt: number?, now: number, config: any): (number, number)
	if type(lastAt) ~= "number" or lastAt ~= lastAt or lastAt <= 0 or type(now) ~= "number" then
		return 0, 0
	end
	local gap = now - lastAt
	if gap < config.OfflineIncomeMinSeconds then
		return 0, 0
	end
	local seconds = math.min(gap, config.OfflineIncomeCapSeconds)
	local rate = math.max(0, incomePerSecond) * config.OfflineIncomeRate
	if rate ~= rate or rate == math.huge then
		return 0, 0
	end
	return math.floor(rate * seconds), seconds
end
return EconomyMath
