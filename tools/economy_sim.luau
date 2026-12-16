--!nocheck
--[[
	Economy simulation (plain luau CLI, no Roblox):  luau tools/economy_sim.luau

	Answers, for a FREE player who plays actively: how many coins and XP per hour each tier gives
	(split by source), how long each 10-level band takes, when the first upgrades are affordable,
	whether a tier's gear plan is affordable before the tier ends, what lab income adds, and the
	value of a capsule by rarity. Output goes to stdout (BALANCING.md quotes it).

	It reads the real configs. Anything it cannot read from a config is an ASSUMPTION and is printed
	under "Assumptions" with its value: change those numbers here, they are guesses until playtests
	give real ones. It is a model, not a measurement: real routes, deaths, crowd competition and
	player skill will move every number.
]]

local CombatConfig = require("../src/shared/Config/CombatConfig")
local CombatMath = require("../src/shared/Logic/CombatMath")
local EquipmentConfig = require("../src/shared/Config/EquipmentConfig")
local ProgressionConfig = require("../src/shared/Config/ProgressionConfig")
local ProgressionMath = require("../src/shared/Logic/ProgressionMath")
local RarityConfig = require("../src/shared/Config/RarityConfig")
local MutantConfig = require("../src/shared/Config/MutantConfig")
local BiomeConfig = require("../src/shared/Config/BiomeConfig")
local QuestConfig = require("../src/shared/Config/QuestConfig")
local EconomyConfig = require("../src/shared/Config/EconomyConfig")
local WorldConfig = require("../src/shared/Config/WorldConfig")
local CompanionConfig = require("../src/shared/Config/CompanionConfig")
local CompanionLogic = require("../src/shared/Logic/CompanionLogic")
local SpeciesConfig = require("../src/shared/Config/SpeciesConfig")

------------------------------------------------------------------------------------------------
-- Assumptions (guesses until playtests). Indexed by tier.
------------------------------------------------------------------------------------------------
local A = {
	CombatShare = 0.6, -- share of play time spent fighting (rest: travel, lab, quests, parkour)
	OverheadPerKill = 6, -- seconds to find/reach the next enemy
	RegionMix = { A = 0.4, B = 0.35, C = 0.25 }, -- where the player fights inside a tier
	WeaponLevel = { 2.5, 3, 3, 3 }, -- average weapon level while playing the tier
	ElitesPerHour = { 5, 5, 6, 6 },
	BossKillsPerHour = { 0.4, 0.4, 0.35, 0.3 }, -- repeat main/mini-boss clears (after the first)
	CapsulesPerHour = { 7, 7, 6, 6 }, -- researched capsules per hour (world + drops)
	LootCoinsPerKill = 2, -- sellable loot value per normal kill (T1; scaled by tier value)
	QuestHoursPerTier = { 4, 6, 11, 25 }, -- quests are spread over the tier's band time
	-- Tiers 2-4 have no enemies in CombatConfig yet: T1 averages are scaled by these.
	-- (Kept for tiers whose enemies are missing; the sim prints which tiers used them.)
	EnemyHealthScale = { 1, 2.1, 4.2, 8.2 },
	EnemyXpScale = { 1, 2.2, 4.8, 9.6 },
	-- Team: mixed roles, average rarity Rare, level grows through the tier.
	TeamLevel = { 6, 10, 14, 18 },
	TeamStage = { 1, 2, 2, 3 },
	-- Lab: the best mutants of all capsules opened so far are placed (8 slots).
	LabMutantLevel = { 5, 9, 13, 17 },
	LabMutantStage = { 1, 1.5, 2, 2.5 },
}

------------------------------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------------------------------
local function fmt(n)
	if n >= 1e6 then
		return string.format("%.2fM", n / 1e6)
	elseif n >= 1e4 then
		return string.format("%.1fK", n / 1e3)
	end
	return string.format("%d", math.floor(n + 0.5))
end

-- Park-Miller RNG (deterministic, no overflow in doubles)
local seed = 12345
local function rand()
	seed = (seed * 16807) % 2147483647
	return seed / 2147483647
end

local function bestWeapon(tier, kind)
	local best, bestId = 0, nil
	for id, w in CombatConfig.Weapons do
		if w.Tier == tier and w.Kind == kind and w.Grade == "Standard" then
			local dps = CombatMath.weaponDps(id, A.WeaponLevel[tier], CombatConfig)
			if dps > best then
				best, bestId = dps, id
			end
		end
	end
	return best, bestId
end

local function enemyAverages(tier)
	local hp, xp, coins, n = 0, 0, 0, 0
	local usedTier = tier
	for _, e in CombatConfig.Enemies do
		if (e.Tier or 1) == tier and not e.Guardian and not e.Elite and not e.Add and e.Behavior ~= "Node" then
			hp += e.MaxHealth
			xp += e.Xp
			coins += e.Coins
			n += 1
		end
	end
	local scaled = false
	if n == 0 then -- no enemies authored for this tier yet: scale tier 1
		scaled = true
		usedTier = 1
		for _, e in CombatConfig.Enemies do
			if (e.Tier or 1) == 1 and not e.Guardian and not e.Elite and not e.Add and e.Behavior ~= "Node" then
				hp += e.MaxHealth
				xp += e.Xp
				coins += e.Coins
				n += 1
			end
		end
	end
	hp, xp, coins = hp / n, xp / n, coins / n
	-- region mix
	local rh, rx, rl = 0, 0, 0
	for region, share in A.RegionMix do
		local s = WorldConfig.RegionScaling[region]
		rh += share * s.Health
		rx += share * s.Xp
		rl += share * s.Loot
	end
	hp *= rh
	xp *= rx
	local value = BiomeConfig.Tiers[tier].ValueMultiplier
	if scaled then
		hp *= A.EnemyHealthScale[tier]
		xp *= A.EnemyXpScale[tier]
		coins *= value
	end
	return { Hp = hp, Xp = xp, Coins = coins, LootMult = rl, Scaled = scaled, FromTier = usedTier }
end

local function teamDps(tier)
	local team = {}
	local roles = { "Attacker", "Tank", "Healer", "Support", "Scout" }
	local cap = 0
	for _, id in EquipmentConfig.BackpackOrder do
		local b = EquipmentConfig.Backpacks[id]
		if b.Tier == tier and b.Grade == "Standard" then
			cap = math.max(cap, b.Capacity)
		end
	end
	cap = math.max(1, cap - 1) -- the player usually has the middle backpack of the tier
	for i = 1, cap do
		local role = roles[(i - 1) % #roles + 1]
		local speciesId = nil
		for id, sp in SpeciesConfig.Species do
			if sp.Role == role then
				speciesId = id
				break
			end
		end
		table.insert(team, {
			Id = "m" .. i,
			SpeciesId = speciesId,
			Rarity = "Rare",
			Tier = tier,
			Level = A.TeamLevel[tier],
			Stage = A.TeamStage[tier],
		})
	end
	local s = CompanionLogic.summarize(team, {
		Companion = CompanionConfig,
		Growth = MutantConfig.Growth,
		Rarity = RarityConfig,
		Species = SpeciesConfig,
	})
	return s.Dps, s.Boost, cap
end

-- Rolls `count` capsules of a tier and returns the lab income of the best 8 (coins/s).
local function labIncome(tier, capsulesOpened)
	local weights, total = {}, 0
	for _, id in RarityConfig.Order do
		total += RarityConfig.Rarities[id].Weight
		table.insert(weights, { id, total })
	end
	local mutWeights, mutTotal = {}, 0
	for _, id in MutantConfig.MutationOrder do
		mutTotal += MutantConfig.Mutations[id].Weight
		table.insert(mutWeights, { id, mutTotal })
	end
	local incomes = {}
	for _ = 1, capsulesOpened do
		local r = rand() * total
		local rarity = "Common"
		for _, pair in weights do
			if r <= pair[2] then
				rarity = pair[1]
				break
			end
		end
		local m = rand() * mutTotal
		local mutation = "Normal"
		for _, pair in mutWeights do
			if m <= pair[2] then
				mutation = pair[1]
				break
			end
		end
		local stage = math.floor(A.LabMutantStage[tier])
		local mutant = {
			BaseIncome = RarityConfig.Rarities[rarity].BaseIncome * BiomeConfig.Tiers[tier].ValueMultiplier,
			Mutation = mutation,
			Level = A.LabMutantLevel[tier],
			Stage = stage,
			Production = 1,
		}
		table.insert(incomes, MutantLogicIncome(mutant))
	end
	table.sort(incomes, function(a, b)
		return a > b
	end)
	local sum = 0
	for i = 1, math.min(EconomyConfig.LabMutantSlots, #incomes) do
		sum += incomes[i]
	end
	return sum
end

function MutantLogicIncome(mutant)
	local mutation = MutantConfig.Mutations[mutant.Mutation]
	local g = MutantConfig.Growth
	return mutant.BaseIncome
		* mutation.IncomeMultiplier
		* (1 + g.IncomePerLevel * (mutant.Level - 1))
		* g.StageIncome[mutant.Stage]
end

-- A quest's tier: its Tier field, else the progression band of its required level.
local function questTier(q): number
	if q.Tier then
		return q.Tier
	end
	local level = q.Requires and q.Requires.Level or 1
	for t, band in ProgressionConfig.Bands do
		if level >= band.FromLevel and level <= band.ToLevel then
			return t
		end
	end
	return 1
end

local function questTotals(tier)
	local coins, xp, count = 0, 0, 0
	for _, q in QuestConfig.Quests or {} do
		if questTier(q) == tier and q.Rewards then
			coins += q.Rewards.Coins or 0
			xp += q.Rewards.Xp or 0
			count += 1
		end
	end
	return coins, xp, count
end

local function bandXp(tier)
	local band = ProgressionConfig.Bands[tier]
	return ProgressionMath.totalXpToReach(
		band.ToLevel + 1 > ProgressionConfig.MaxLevel and band.ToLevel or band.ToLevel + 1,
		ProgressionConfig
	) - ProgressionMath.totalXpToReach(band.FromLevel, ProgressionConfig)
end

-- Coins needed for a sensible tier plan: every standard carrier + backpack of the tier, the best
-- melee + ranged weapon and the balanced armor, plus upgrading both weapons to level 3.
local function tierPlan(tier)
	local items = {}
	local total = 0
	local function add(name, cost)
		if cost > 0 then
			table.insert(items, { name, cost })
			total += cost
		end
	end
	for _, id in EquipmentConfig.CarrierOrder do
		local c = EquipmentConfig.Carriers[id]
		if c.Tier == tier then
			add(c.DisplayName, c.Cost)
		end
	end
	for _, id in EquipmentConfig.BackpackOrder do
		local b = EquipmentConfig.Backpacks[id]
		if b.Tier == tier and b.Grade == "Standard" then
			add(b.DisplayName, b.Cost)
		end
	end
	for _, kind in { "Melee", "Ranged" } do
		local _, id = bestWeapon(tier, kind)
		local w = CombatConfig.Weapons[id]
		add(w.DisplayName, w.Cost)
		for level = 1, 2 do
			add(
				w.DisplayName .. " Lv" .. (level + 1),
				math.floor(w.UpgradeBaseCost * w.UpgradeCostGrowth ^ (level - 1))
			)
		end
	end
	for _, id in CombatConfig.ArmorOrder do
		local a = CombatConfig.Armor[id]
		if a.Tier == tier and a.Style == "Balanced" and a.Grade == "Standard" then
			add(a.DisplayName, a.Cost)
		end
	end
	return total, items
end

------------------------------------------------------------------------------------------------
-- Run
------------------------------------------------------------------------------------------------
print("MUTANT HUNTERS - economy simulation (free player, active play)")
print("Model, not measurement. Assumptions are listed at the end.\n")

local results = {}
local cumulativeCapsules = 0
for tier = 1, 4 do
	local e = enemyAverages(tier)
	local hunterDps = math.max((bestWeapon(tier, "Melee")), (bestWeapon(tier, "Ranged")))
	local team, boost, teamSize = teamDps(tier)
	local dps = hunterDps * (1 + boost) + team
	local ttk = e.Hp / dps
	local kills = A.CombatShare * 3600 / (ttk + A.OverheadPerKill)
	local value = BiomeConfig.Tiers[tier].ValueMultiplier
	local killCoins = kills * e.Coins
	local lootCoins = kills * A.LootCoinsPerKill * value * e.LootMult
	local eliteCoins = A.ElitesPerHour[tier] * 80 * value
	local bossCoins = A.BossKillsPerHour[tier] * 1500 * value
	local questCoins, questXp, questCount = questTotals(tier)
	local questCoinsH = questCoins / A.QuestHoursPerTier[tier]
	local questXpH = questXp / A.QuestHoursPerTier[tier]
	local capsules = A.CapsulesPerHour[tier]
	local researchXp = 0
	local rTotal = 0
	for _, id in RarityConfig.Order do
		rTotal += RarityConfig.Rarities[id].Weight
	end
	for _, id in RarityConfig.Order do
		local r = RarityConfig.Rarities[id]
		researchXp += r.Weight / rTotal * r.ResearchXp
	end
	local researchXpH = capsules * researchXp
	local xpH = kills * e.Xp
		+ A.ElitesPerHour[tier] * 60 * e.Xp / 20
		+ A.BossKillsPerHour[tier] * 1500 * tier
		+ questXpH
		+ researchXpH
	local hours = bandXp(tier) / xpH
	cumulativeCapsules += capsules * hours
	local lab = labIncome(tier, math.floor(capsules * hours))
	local labH = lab * 3600 * 0.5 -- the lab reaches this level at the END of the tier: average half of it
	local activeH = killCoins + lootCoins + eliteCoins + bossCoins + questCoinsH
	local coinsTier = (activeH + labH) * hours
	local plan, items = tierPlan(tier)
	results[tier] = {
		Ttk = ttk,
		Hours = hours,
		Plan = plan,
		CoinsTier = coinsTier,
	}
	print(
		string.format(
			"== Tier %d (levels %d-%d) ==",
			tier,
			ProgressionConfig.Bands[tier].FromLevel,
			ProgressionConfig.Bands[tier].ToLevel
		)
	)
	if e.Scaled then
		print("  ! no tier " .. tier .. " enemies in CombatConfig yet: tier 1 enemies scaled by the assumptions")
	end
	print(
		string.format(
			"  hunter DPS %.0f (+%d%% support) + team %.0f (%d mutants) = %.0f",
			hunterDps,
			boost * 100,
			team,
			teamSize,
			dps
		)
	)
	print(string.format("  normal enemy: %.0f HP -> %.1f s to kill, %.0f kills/h", e.Hp, ttk, kills))
	print(
		string.format(
			"  coins/h: kills %s, loot %s, elites %s, bosses %s, quests %s (%d quests)  = active %s",
			fmt(killCoins),
			fmt(lootCoins),
			fmt(eliteCoins),
			fmt(bossCoins),
			fmt(questCoinsH),
			questCount,
			fmt(activeH)
		)
	)
	print(
		string.format(
			"  lab income at end of tier: %s/h (%.2f coins/s from the best 8 of %d capsules)  offline cap %s",
			fmt(lab * 3600),
			lab,
			math.floor(capsules * hours),
			fmt(lab * EconomyConfig.OfflineIncomeCapSeconds)
		)
	)
	print(
		string.format(
			"  XP/h %s (band needs %s) -> %.1f h for this tier (target %d h)",
			fmt(xpH),
			fmt(bandXp(tier)),
			hours,
			ProgressionConfig.Bands[tier].TargetHours
		)
	)
	print(
		string.format(
			"  coins earned in the tier ~%s vs tier gear plan %s (%.0f%%)",
			fmt(coinsTier),
			fmt(plan),
			coinsTier / plan * 100
		)
	)
	local spent, clock = 0, 0
	local rate = activeH + labH
	for _, item in items do
		spent += item[2]
		clock = spent / rate
		if clock > hours then
			print(string.format("    %-28s %8s  NOT affordable inside the tier (%.1f h)", item[1], fmt(item[2]), clock))
		end
	end
	print(string.format("    full plan affordable after ~%.1f h of this tier", spent / rate))
	print("")
end

print("== First 15 minutes / first hour (tier 1, starting with 100 coins) ==")
do
	local e = enemyAverages(1)
	local dps = CombatMath.weaponDps("ToxicMachete", 1, CombatConfig)
	local ttk = e.Hp / dps
	local kills15 = A.CombatShare * 900 / (ttk + A.OverheadPerKill)
	local coins15 = EconomyConfig.StartingCoins + kills15 * e.Coins + 100 -- + first quest (~100)
	print(
		string.format(
			"  machete only: %.1f s per kill, ~%d kills and ~%s coins in 15 min",
			ttk,
			math.floor(kills15),
			fmt(coins15)
		)
	)
	local cheapest = math.huge
	local cheapestName = ""
	for id, w in CombatConfig.Weapons do
		if w.Tier == 1 and w.Cost > 0 and w.Cost < cheapest then
			cheapest, cheapestName = w.Cost, w.DisplayName
		end
	end
	print(
		string.format(
			"  first weapon (%s, %s) after ~%.0f min; Field Belt carrier (%s) after ~%.0f min; Forest Satchel (%s) after ~%.0f min",
			cheapestName,
			fmt(cheapest),
			cheapest / (coins15 / 15),
			fmt(EquipmentConfig.Carriers.C1_Belt.Cost),
			EquipmentConfig.Carriers.C1_Belt.Cost / (coins15 / 15),
			fmt(EquipmentConfig.Backpacks.T1_Satchel.Cost),
			EquipmentConfig.Backpacks.T1_Satchel.Cost / (coins15 / 15)
		)
	)
	print(
		string.format(
			"  first hour: ~%s coins, ~%d kills",
			fmt(coins15 * 4 - EconomyConfig.StartingCoins * 3),
			math.floor(kills15 * 4)
		)
	)
end

print("\n== Cumulative time ==")
local cum = 0
for tier = 1, 4 do
	cum += results[tier].Hours
	print(string.format("  end of tier %d: %.1f h (targets 4 / 10 / 21 / 46 h)", tier, cum))
end

print("\n== Capsule value by rarity (lab income added, coins per hour, Lv1 Normal) ==")
local header = "  rarity      weight   T1      T2      T3      T4"
print(header)
local ev = { 0, 0, 0, 0 }
local wsum = 0
for _, id in RarityConfig.Order do
	wsum += RarityConfig.Rarities[id].Weight
end
for _, id in RarityConfig.Order do
	local r = RarityConfig.Rarities[id]
	local line = string.format("  %-10s %6.2f%%", id, r.Weight / wsum * 100)
	for tier = 1, 4 do
		local perHour = r.BaseIncome * BiomeConfig.Tiers[tier].ValueMultiplier * 3600
		ev[tier] += perHour * r.Weight / wsum
		line ..= string.format("  %6s", fmt(perHour))
	end
	print(line)
end
print(
	string.format(
		"  expected value per capsule: T1 %s/h, T2 %s/h, T3 %s/h, T4 %s/h",
		fmt(ev[1]),
		fmt(ev[2]),
		fmt(ev[3]),
		fmt(ev[4])
	)
)
print(string.format("  rarity weights sum to %.2f (must be 100)", wsum))

print("\n== Assumptions ==")
print(
	string.format(
		"  combat share %.0f%%, %d s overhead per kill, region mix A/B/C %.0f/%.0f/%.0f%%",
		A.CombatShare * 100,
		A.OverheadPerKill,
		A.RegionMix.A * 100,
		A.RegionMix.B * 100,
		A.RegionMix.C * 100
	)
)
print(
	"  weapon level per tier "
		.. table.concat(A.WeaponLevel, " / ")
		.. ", team level "
		.. table.concat(A.TeamLevel, " / ")
		.. ", team rarity Rare"
)
print(
	"  elites/h "
		.. table.concat(A.ElitesPerHour, " / ")
		.. ", boss repeats/h "
		.. table.concat(A.BossKillsPerHour, " / ")
		.. ", capsules/h "
		.. table.concat(A.CapsulesPerHour, " / ")
)
print(
	"  elite = 80 coins x tier value, boss = 1500 coins x tier value, loot = "
		.. A.LootCoinsPerKill
		.. " coins/kill x tier value"
)
print(
	"  missing-tier enemy scaling: HP x"
		.. table.concat(A.EnemyHealthScale, "/")
		.. ", XP x"
		.. table.concat(A.EnemyXpScale, "/")
)
print("  lab income: best 8 of the capsules opened in the tier, averaged at 50% over the tier")
