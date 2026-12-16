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

-- Offline lab income (final design: capped at 1-2 h). Paid once when the player's lab is assigned,
-- for the time since data.Lab.LastIncomeAt (updated every income tick while online).
EconomyConfig.OfflineIncomeCapSeconds = 90 * 60 -- at most 1.5 h of income is stored while away
EconomyConfig.OfflineIncomeRate = 1 -- fraction of the online rate (1 = same rate, but capped)
EconomyConfig.OfflineIncomeMinSeconds = 60 -- shorter gaps (quick rejoin) pay nothing

-- Laboratory capacity
EconomyConfig.LabMutantSlots = 8 -- mutants that can be placed (earning) at once
EconomyConfig.MaxStoredCapsules = 6 -- capsules waiting for research
EconomyConfig.MaxMutants = 150 -- total mutants owned (placed + stored)

-- Selling a mutant pays its income per second * this many seconds (1 hour of its lab income).
EconomyConfig.MutantSellIncomeSeconds = 3600

-- Sellable loot items (dropped by enemies). Sold at the Sell Station in the hub.
EconomyConfig.LootItems = {
	MutantGoo = { DisplayName = "Mutant Goo", SellPrice = 8, MaxStack = 999 },
	SporeGland = { DisplayName = "Spore Gland", SellPrice = 25, MaxStack = 999 },
	RotKingCrown = { DisplayName = "Rot King Crown Shard", SellPrice = 400, MaxStack = 999 },
} :: { [string]: { DisplayName: string, SellPrice: number, MaxStack: number } }

return EconomyConfig
