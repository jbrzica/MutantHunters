--!strict
--[[
	ArenaConfig
	===========
	Ranked ladder, seasons and matchmaking numbers (RankLogic, ArenaService).

	RANKS: Iron, Bronze, Silver, Gold, Platinum, Titanium, each with divisions IV, III, II, I of
	100 RP (so a rank spans 400 RP). Overlord = 2400 RP and up (no cap).
	Capped ranks from the season leaderboard (never stored as owned flags):
	  Apex     = top ApexSlots eligible players,
	  Dominion = the next DominionSlots eligible players.
	  Eligible = Overlord and at least MinSeasonMatches ranked matches this season. Only eligible
	  players are written to the season leaderboard, so its order IS the eligible order. Capped
	  ranks only switch on once at least CappedMinEligible players are on it (small populations).
	HIDDEN MMR: Elo (start 1000). RP gains/losses lean toward the MMR so a player whose RP is below
	their skill climbs faster, and the opposite. Placement matches give 1.5x.
]]

local ArenaConfig = {}

ArenaConfig.Ranks = { "Iron", "Bronze", "Silver", "Gold", "Platinum", "Titanium" } :: { string }
ArenaConfig.Divisions = { "IV", "III", "II", "I" } :: { string }
ArenaConfig.DivisionRp = 100
ArenaConfig.OverlordRp = 2400 -- = 6 ranks x 4 divisions x 100
ArenaConfig.ApexSlots = 50
ArenaConfig.DominionSlots = 250
ArenaConfig.MinSeasonMatches = 20
ArenaConfig.CappedMinEligible = 300 -- = Apex + Dominion slots: all of them must be filled

-- RP and MMR
ArenaConfig.StartMmr = 1000
ArenaConfig.EloK = 32
ArenaConfig.WinRp = 20
ArenaConfig.LossRp = 16
ArenaConfig.DrawRp = 0
ArenaConfig.MmrRpScale = 0.4 -- maps MMR to an "expected RP": (mmr - StartMmr) / scale ... see RankLogic
ArenaConfig.SkewPerRp = 1 / 60 -- each 60 RP of (expected - actual) changes the delta by 1
ArenaConfig.MinWinRp = 10
ArenaConfig.MaxWinRp = 35
ArenaConfig.MinLossRp = 8
ArenaConfig.MaxLossRp = 30
ArenaConfig.PlacementMatches = 5
ArenaConfig.PlacementFactor = 1.5
ArenaConfig.RankFloorFrom = "Gold" -- reaching Gold IV or higher: can't drop below that rank's IV

-- Anti-farming: the same opponent pair within FarmWindowSeconds
ArenaConfig.FarmWindowSeconds = 24 * 3600
ArenaConfig.FarmFreeMatches = 2 -- after this many matches vs the same opponent: no RP change
ArenaConfig.RecentOpponentsKept = 20

-- Seasons (8 weeks). Season 1 starts at SeasonEpoch (UTC seconds). Config-driven.
ArenaConfig.SeasonEpoch = 1767225600 -- 2026-01-01 00:00 UTC
ArenaConfig.SeasonSeconds = 8 * 7 * 24 * 3600
ArenaConfig.SoftResetFactor = 0.5 -- new season RP = old RP * factor (max SoftResetCap)
ArenaConfig.SoftResetCap = 1200
-- Season rewards: cosmetic titles only (no stats, no paid rank).
ArenaConfig.SeasonRewards = {
	{ MinRp = 0, Title = "Arena Rookie", MinMatches = 5 },
	{ MinRp = 800, Title = "Silver Contender", MinMatches = 10 },
	{ MinRp = 1600, Title = "Platinum Duelist", MinMatches = 15 },
	{ MinRp = 2400, Title = "Overlord", MinMatches = 20 },
}

-- Matchmaking
ArenaConfig.StartWindow = 100 -- MMR difference allowed at once
ArenaConfig.WidenPerSecond = 15 -- + this per second waited
ArenaConfig.MaxWindow = 800
ArenaConfig.RematchCooldownSeconds = 120 -- no instant rematch vs the last opponent
ArenaConfig.QueueTimeoutSeconds = 300
ArenaConfig.LeaderboardRefreshSeconds = 120
ArenaConfig.CrossServerEnabled = false -- MemoryStore + TeleportService path (see docs/ARENA.md)

return ArenaConfig
