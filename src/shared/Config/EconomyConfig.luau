--!strict
--[[
	EconomyConfig
	=============
	Coins, storage limits and selling.
]]

local EconomyConfig = {}

EconomyConfig.StartingCoins = 100
EconomyConfig.MaxCoins = 1e15 -- hard cap to keep numbers safe

-- How often passive income is paid (seconds). Income is still "per second"; this only sets the tick.
EconomyConfig.IncomeTickSeconds = 1

-- Laboratory capacity
EconomyConfig.LabMutantSlots = 8 -- mutants that can be placed (earning) at once
EconomyConfig.MaxStoredCapsules = 6 -- capsules waiting for research
EconomyConfig.MaxMutants = 150 -- total mutants owned (placed + stored)

-- Selling a mutant pays its income per second * this many seconds.
EconomyConfig.MutantSellIncomeSeconds = 300

-- Sellable loot items (dropped by enemies). Sold at the Sell Station in the hub.
EconomyConfig.LootItems = {
	MutantGoo = { DisplayName = "Mutant Goo", SellPrice = 8, MaxStack = 999 },
	SporeGland = { DisplayName = "Spore Gland", SellPrice = 25, MaxStack = 999 },
	RotKingCrown = { DisplayName = "Rot King Crown Shard", SellPrice = 400, MaxStack = 999 },
} :: { [string]: { DisplayName: string, SellPrice: number, MaxStack: number } }

return EconomyConfig
