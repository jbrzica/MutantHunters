--!strict
--[[
	MutantConfig
	============
	Mutation types, their income multipliers and placeholder visuals, plus the species list.

	A mutant's income per second =
	    RarityConfig.Rarities[rarity].BaseIncome
	  * BiomeConfig.Tiers[tier].ValueMultiplier
	  * MutantConfig.Mutations[mutation].IncomeMultiplier

	The first two numbers are multiplied together once, when the mutant is created, and stored as
	the mutant's "BaseIncome". The mutation multiplier is applied when income is paid.

	Visual fields (Color, Material, Effect) are read by MutantService to build the placeholder model.
	  Material must be the name of a Roblox Enum.Material (e.g. "Neon", "Ice", "Metal").
	  Effect is one of: "None", "Sparkles", "Smoke", "Fire", "Light", "Flicker".
]]

export type MutationId = "Normal" | "Golden" | "Toxic" | "Frozen" | "Glitch" | "Void" | "Celestial"

export type MutationInfo = {
	Index: number,
	DisplayName: string,
	IncomeMultiplier: number,
	Weight: number, -- chance to roll this mutation (relative)
	Color: { number }?, -- nil = keep the species color
	Material: string,
	Effect: string,
}

export type SpeciesInfo = {
	Name: string,
	Color: { number },
	Scale: number,
}

local MutantConfig = {}

MutantConfig.MutationOrder = { "Normal", "Golden", "Toxic", "Frozen", "Glitch", "Void", "Celestial" } :: { string }

MutantConfig.Mutations = {
	Normal = {
		Index = 1,
		DisplayName = "Normal",
		IncomeMultiplier = 1,
		Weight = 80,
		Color = nil,
		Material = "SmoothPlastic",
		Effect = "None",
	},
	Golden = {
		Index = 2,
		DisplayName = "Golden",
		IncomeMultiplier = 1.25,
		Weight = 10,
		Color = { 255, 200, 40 },
		Material = "Metal",
		Effect = "Sparkles",
	},
	Toxic = {
		Index = 3,
		DisplayName = "Toxic",
		IncomeMultiplier = 1.5,
		Weight = 5,
		Color = { 90, 255, 60 },
		Material = "Neon",
		Effect = "Smoke",
	},
	Frozen = {
		Index = 4,
		DisplayName = "Frozen",
		IncomeMultiplier = 1.75,
		Weight = 3,
		Color = { 160, 220, 255 },
		Material = "Ice",
		Effect = "Light",
	},
	Glitch = {
		Index = 5,
		DisplayName = "Glitch",
		IncomeMultiplier = 2,
		Weight = 1.4,
		Color = { 255, 0, 220 },
		Material = "ForceField",
		Effect = "Flicker",
	},
	Void = {
		Index = 6,
		DisplayName = "Void",
		IncomeMultiplier = 2.5,
		Weight = 0.5,
		Color = { 25, 0, 40 },
		Material = "Neon",
		Effect = "Fire",
	},
	Celestial = {
		Index = 7,
		DisplayName = "Celestial",
		IncomeMultiplier = 3,
		Weight = 0.1,
		Color = { 255, 255, 235 },
		Material = "Neon",
		Effect = "Sparkles",
	},
} :: { [string]: MutationInfo }

-- Scientist luck makes rare mutations more likely. Weight is multiplied by
-- luck ^ ((Index - 1) * LuckExponentPerStep). Normal (Index 1) is never boosted.
MutantConfig.LuckExponentPerStep = 0.5

--[[
	GROWTH (v4): mutant levels 1..MaxLevel and three visible evolution stages.
	  * XP comes from PvE fights while the mutant is in the deployed team, and from lab training
	    (coins). XpToNext(level) = floor(XpBase * level ^ XpExponent).
	  * Evolution: Stage 1 -> 2 needs level 8 + 3 Adaptation Gel, Stage 2 -> 3 needs level 16 +
	    3 Apex Cores, plus coins (x the tier value multiplier). All materials drop from PvE content;
	    nothing needs Robux and no duplicate fusion exists.
	  * Income and companion power grow a little per level/stage (bounded: Lv20 stage 3 = x2.9 income).
]]
MutantConfig.Growth = {
	MaxLevel = 20,
	XpBase = 40,
	XpExponent = 1.5,
	IncomePerLevel = 0.04, -- +4% lab income per level above 1
	StageIncome = { 1, 1.3, 1.65 },
	PowerPerLevel = 0.05, -- +5% companion damage/health per level above 1
	StagePower = { 1, 1.2, 1.45 },
	Evolution = {
		[2] = { Level = 8, Material = "AdaptationGel", Amount = 3, Coins = 600 },
		[3] = { Level = 16, Material = "ApexCore", Amount = 3, Coins = 3000 },
	},
	-- Training in the lab: TrainXp XP for TrainCoins * tier value multiplier * (1 + level / 5) coins.
	TrainXp = 60,
	TrainCoins = 80,
	-- Combat XP per enemy kill for each deployed team member (x enemy tier).
	KillXp = 12,
	BossKillXp = 150,
}

--[[
	Species per tier, per rarity (LEGACY v0.1-v0.3 names, kept only so old saves and the old egg
	pools still resolve; new mutants use SpeciesConfig ids). A capsule of rarity R from tier T becomes one random species
	from Species[T][R]. If a tier has no entry, Species[1] is used as a fallback so future tiers
	work before their species are designed.
]]
MutantConfig.Species = {
	[1] = {
		Common = {
			{ Name = "Sludge Rat", Color = { 120, 110, 90 }, Scale = 0.8 },
			{ Name = "Spore Toad", Color = { 140, 160, 80 }, Scale = 0.9 },
		},
		Uncommon = {
			{ Name = "Moss Hound", Color = { 70, 120, 60 }, Scale = 1.0 },
			{ Name = "Glowbug Swarm", Color = { 200, 230, 90 }, Scale = 0.8 },
		},
		Rare = {
			{ Name = "Thornback Boar", Color = { 110, 70, 50 }, Scale = 1.15 },
			{ Name = "Acid Newt", Color = { 150, 220, 50 }, Scale = 0.9 },
		},
		Epic = {
			{ Name = "Fungal Stag", Color = { 170, 100, 140 }, Scale = 1.3 },
		},
		Legendary = {
			{ Name = "Blight Owl", Color = { 90, 80, 120 }, Scale = 1.2 },
		},
		Mythic = {
			{ Name = "Rotwood Treant", Color = { 80, 60, 40 }, Scale = 1.5 },
		},
		Exotic = {
			{ Name = "Prismatic Wisp", Color = { 200, 255, 255 }, Scale = 1.1 },
		},
	},
} :: { [number]: { [string]: { SpeciesInfo } } }

return MutantConfig
