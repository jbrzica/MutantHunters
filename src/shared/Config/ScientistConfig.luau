--!strict
--[[
	ScientistConfig
	===============
	Scientists research stored capsules inside your laboratory.

	Stats (all start at the rarity's base value and grow per level):
	  Speed      - research time is divided by this. 2.0 = twice as fast.
	  Luck       - makes rarer mutations more likely (see MutantConfig.LuckExponentPerStep).
	  Efficiency - multiplies research XP and the coin bonus paid when research finishes.

	Research duration (seconds) =
	    RarityConfig.Rarities[capsuleRarity].ResearchSeconds
	  * BiomeConfig.Tiers[tier].ResearchTimeMultiplier
	  / scientistSpeed
	  * ResearchTimeScale
]]

export type ScientistRarityInfo = {
	Speed: number,
	Luck: number,
	Efficiency: number,
	UpgradeCostMultiplier: number,
	HireWeight: number, -- chance when hiring a new scientist (0 = cannot be hired with coins)
}

local ScientistConfig = {}

ScientistConfig.StarterRarity = "Common"

ScientistConfig.Rarities = {
	Common = { Speed = 1.0, Luck = 1.0, Efficiency = 1.0, UpgradeCostMultiplier = 1.0, HireWeight = 70 },
	Uncommon = { Speed = 1.15, Luck = 1.05, Efficiency = 1.1, UpgradeCostMultiplier = 1.3, HireWeight = 22 },
	Rare = { Speed = 1.35, Luck = 1.12, Efficiency = 1.2, UpgradeCostMultiplier = 1.7, HireWeight = 6.5 },
	Epic = { Speed = 1.6, Luck = 1.2, Efficiency = 1.35, UpgradeCostMultiplier = 2.2, HireWeight = 1.3 },
	Legendary = { Speed = 2.0, Luck = 1.3, Efficiency = 1.5, UpgradeCostMultiplier = 3.0, HireWeight = 0.2 },
	Mythic = { Speed = 2.5, Luck = 1.45, Efficiency = 1.75, UpgradeCostMultiplier = 4.0, HireWeight = 0 },
	Exotic = { Speed = 3.2, Luck = 1.6, Efficiency = 2.0, UpgradeCostMultiplier = 5.0, HireWeight = 0 },
} :: { [string]: ScientistRarityInfo }

-- Per-level bonuses (level 1 = no bonus). Example: level 5 speed = base * (1 + 4 * 0.05).
ScientistConfig.SpeedPerLevel = 0.05
ScientistConfig.LuckPerLevel = 0.01
ScientistConfig.EfficiencyPerLevel = 0.03
ScientistConfig.MaxLevel = 20

-- Upgrade cost from level L to L+1 = UpgradeBaseCost * rarity UpgradeCostMultiplier * UpgradeCostGrowth ^ (L - 1)
ScientistConfig.UpgradeBaseCost = 100
ScientistConfig.UpgradeCostGrowth = 1.35

-- Hiring extra scientists. Cost of the Nth scientist (N >= 2) = HireBaseCost * HireCostGrowth ^ (N - 2)
ScientistConfig.MaxScientists = 3 -- also the number of research benches built in each lab
ScientistConfig.HireBaseCost = 2500
ScientistConfig.HireCostGrowth = 3

-- Global research time multiplier. Set to 0.1 while testing to make research 10x faster.
ScientistConfig.ResearchTimeScale = 1

-- Coins paid when research finishes = new mutant's income per second * this * scientist efficiency.
ScientistConfig.CompletionBonusIncomeSeconds = 10

-- If true, research timers pause while the player is offline (no offline progress yet).
ScientistConfig.PauseResearchWhileOffline = true

return ScientistConfig
