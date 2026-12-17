--!strict
--[[
	RankLogic (pure)
	================
	Ranked RP, divisions, hidden MMR (Elo), capped leaderboard ranks, seasons, anti-farming and
	exactly-once match results. config = ArenaConfig. Tested in tests/Arena.spec.luau.

	The ONLY way RP changes is RankLogic.applyResult(arena, result, now, config), called by the
	server with a result the server produced. It refuses a match id it has already applied.
]]

local RankLogic = {}

export type RankInfo = { Rank: string, Division: string?, Label: string, Floor: number, Next: number? }

-- Rank from RP (without capped ranks).
function RankLogic.rankFor(rp: number, config: any): RankInfo
	rp = math.max(0, math.floor(rp))
	if rp >= config.OverlordRp then
		return { Rank = "Overlord", Division = nil, Label = "Overlord", Floor = config.OverlordRp, Next = nil }
	end
	local perRank = config.DivisionRp * #config.Divisions
	local rankIndex = math.floor(rp / perRank) + 1
	local division = math.floor((rp % perRank) / config.DivisionRp) + 1
	local rank = config.Ranks[rankIndex]
	local divisionName = config.Divisions[division]
	return {
		Rank = rank,
		Division = divisionName,
		Label = rank .. " " .. divisionName,
		Floor = (rankIndex - 1) * perRank, -- rp where this rank's IV starts
		Next = (math.floor(rp / config.DivisionRp) + 1) * config.DivisionRp,
	}
end

--[[
	Capped ranks from an authoritative, sorted leaderboard position (1 = best).
	eligibleCount = how many players are eligible this season. Returns the label to show.
]]
function RankLogic.displayRank(
	rp: number,
	position: number?,
	eligible: boolean,
	eligibleCount: number,
	config: any
): string
	local base = RankLogic.rankFor(rp, config)
	if base.Rank ~= "Overlord" or not eligible or not position or eligibleCount < config.CappedMinEligible then
		return base.Label
	end
	if position <= config.ApexSlots then
		return "Apex"
	elseif position <= config.ApexSlots + config.DominionSlots then
		return "Dominion"
	end
	return base.Label
end

-- Deterministic leaderboard order: higher RP first, then lower user id (stable tie-break).
function RankLogic.compare(a: { Rp: number, UserId: number }, b: { Rp: number, UserId: number }): boolean
	if a.Rp ~= b.Rp then
		return a.Rp > b.Rp
	end
	return a.UserId < b.UserId
end

function RankLogic.expected(mmr: number, opponentMmr: number): number
	return 1 / (1 + 10 ^ ((opponentMmr - mmr) / 400))
end

-- score: 1 win, 0.5 draw, 0 loss
function RankLogic.newMmr(mmr: number, opponentMmr: number, score: number, config: any): number
	return math.floor(mmr + config.EloK * (score - RankLogic.expected(mmr, opponentMmr)) + 0.5)
end

-- RP the MMR "suggests" (used to skew gains toward true skill).
local function expectedRp(mmr: number, config: any): number
	return math.max(0, (mmr - config.StartMmr) / config.MmrRpScale + config.OverlordRp / 4)
end

function RankLogic.rpDelta(rp: number, mmr: number, score: number, placement: boolean, config: any): number
	local skew = (expectedRp(mmr, config) - rp) * config.SkewPerRp
	local delta
	if score >= 1 then
		delta = math.clamp(math.floor(config.WinRp + skew + 0.5), config.MinWinRp, config.MaxWinRp)
	elseif score <= 0 then
		delta = -math.clamp(math.floor(config.LossRp - skew + 0.5), config.MinLossRp, config.MaxLossRp)
	else
		delta = config.DrawRp
	end
	if placement and delta > 0 then
		delta = math.floor(delta * config.PlacementFactor + 0.5)
	end
	return delta
end

-- Lowest RP a player can drop to: the start of their rank, once they reached RankFloorFrom.
function RankLogic.floorFor(rp: number, config: any): number
	local info = RankLogic.rankFor(rp, config)
	local floorIndex = table.find(config.Ranks, config.RankFloorFrom) or 1
	local index = if info.Rank == "Overlord" then #config.Ranks + 1 else (table.find(config.Ranks, info.Rank) or 1)
	if index >= floorIndex then
		return info.Floor
	end
	return 0
end

function RankLogic.seasonAt(now: number, config: any): number
	if now < config.SeasonEpoch then
		return 1
	end
	return math.floor((now - config.SeasonEpoch) / config.SeasonSeconds) + 1
end

function RankLogic.seasonEndsAt(season: number, config: any): number
	return config.SeasonEpoch + season * config.SeasonSeconds
end

-- Matches against this opponent inside the farm window (recent = { {Opponent, At} }).
function RankLogic.recentVs(recent: { any }, opponentId: number, now: number, config: any): number
	local n = 0
	for _, entry in recent do
		if entry.Opponent == opponentId and now - entry.At < config.FarmWindowSeconds then
			n += 1
		end
	end
	return n
end

--[[
	New season: archive the old one, soft-reset RP, keep MMR (skill doesn't reset).
	Idempotent: does nothing if arena.Season is already `season`. Returns true if it rolled over.
]]
function RankLogic.rollSeason(arena: any, season: number, config: any): boolean
	if arena.Season >= season then
		return false
	end
	table.insert(arena.History, {
		Season = arena.Season,
		Rp = arena.Rp,
		PeakRp = arena.PeakRp,
		Wins = arena.Wins,
		Losses = arena.Losses,
		Draws = arena.Draws,
		Label = RankLogic.rankFor(arena.PeakRp, config).Label,
	})
	while #arena.History > 20 do
		table.remove(arena.History, 1)
	end
	arena.Season = season
	arena.Rp = math.min(config.SoftResetCap, math.floor(arena.Rp * config.SoftResetFactor))
	arena.PeakRp = arena.Rp
	arena.Wins, arena.Losses, arena.Draws, arena.Streak = 0, 0, 0, 0
	arena.SeasonMatches = 0
	return true
end

--[[
	Applies one ranked result exactly once.
	result = { MatchId, Opponent (user id), OpponentMmr, Score (1 / 0.5 / 0), Ranked = true }
	Returns (applied, rpDelta, reason). Reasons: "Ok" | "Duplicate" | "NotRanked" | "Farm"
]]
function RankLogic.applyResult(arena: any, result: any, now: number, config: any): (boolean, number, string)
	if type(result) ~= "table" or result.Ranked ~= true or type(result.MatchId) ~= "string" then
		return false, 0, "NotRanked"
	end
	if arena.Processed[result.MatchId] then
		return false, 0, "Duplicate"
	end
	arena.Processed[result.MatchId] = now
	local score = result.Score
	local placement = (arena.SeasonMatches or 0) < config.PlacementMatches
	local farmed = RankLogic.recentVs(arena.Recent, result.Opponent, now, config) >= config.FarmFreeMatches
	local delta = RankLogic.rpDelta(arena.Rp, arena.Mmr, score, placement, config)
	local reason = "Ok"
	if farmed then
		delta = 0 -- repeated matches vs the same opponent: no RP (not a ban, just no reward)
		reason = "Farm"
	end
	local previous = arena.Rp
	local floor = RankLogic.floorFor(previous, config)
	arena.Rp = math.max(floor, previous + delta)
	arena.PeakRp = math.max(arena.PeakRp, arena.Rp)
	arena.Mmr = RankLogic.newMmr(arena.Mmr, result.OpponentMmr or config.StartMmr, score, config)
	arena.SeasonMatches = (arena.SeasonMatches or 0) + 1
	if score >= 1 then
		arena.Wins += 1
		arena.Streak = math.max(0, arena.Streak) + 1
	elseif score <= 0 then
		arena.Losses += 1
		arena.Streak = math.min(0, arena.Streak) - 1
	else
		arena.Draws += 1
	end
	table.insert(arena.Recent, { Opponent = result.Opponent, At = now })
	while #arena.Recent > config.RecentOpponentsKept do
		table.remove(arena.Recent, 1)
	end
	-- Keep the processed list bounded (old match ids can never come back: ids contain the time).
	local count = 0
	for _ in arena.Processed do
		count += 1
	end
	if count > 200 then
		for id, at in table.clone(arena.Processed) do
			if type(at) ~= "number" or now - at > config.SeasonSeconds then
				arena.Processed[id] = nil
			end
		end
	end
	-- Report only the change that the player kept after applying the rank floor.
	return true, arena.Rp - previous, reason
end

-- Season reward titles earned (cosmetic). Claim is exactly once per season and title.
function RankLogic.seasonTitles(arena: any, config: any): { string }
	local titles = {}
	for _, reward in config.SeasonRewards do
		if arena.PeakRp >= reward.MinRp and (arena.SeasonMatches or 0) >= reward.MinMatches then
			table.insert(titles, reward.Title)
		end
	end
	return titles
end

-- Matchmaking: may these two queue entries play now?
function RankLogic.canMatch(a: any, b: any, now: number, config: any): boolean
	if a.UserId == b.UserId then
		return false
	end
	if a.LastOpponent == b.UserId and now - (a.LastMatchAt or 0) < config.RematchCooldownSeconds then
		return false
	end
	if b.LastOpponent == a.UserId and now - (b.LastMatchAt or 0) < config.RematchCooldownSeconds then
		return false
	end
	local waited = math.min(now - a.Since, now - b.Since)
	local window = math.min(config.MaxWindow, config.StartWindow + config.WidenPerSecond * math.max(0, waited))
	return math.abs(a.Mmr - b.Mmr) <= window
end

--[[
	Pairs a queue (array, oldest first) greedily: each entry with the closest-MMR legal partner.
	Returns pairs { {a, b} } and leaves unpaired entries in place. Pure: the caller removes pairs.
]]
function RankLogic.pairQueue(queue: { any }, now: number, config: any): { { any } }
	local used = {}
	local pairs_ = {}
	for i, a in queue do
		if not used[i] then
			local bestJ, bestDiff = nil, math.huge
			for j = i + 1, #queue do
				local b = queue[j]
				if not used[j] and RankLogic.canMatch(a, b, now, config) then
					local diff = math.abs(a.Mmr - b.Mmr)
					if diff < bestDiff then
						bestJ, bestDiff = j, diff
					end
				end
			end
			if bestJ then
				used[i], used[bestJ] = true, true
				table.insert(pairs_, { a, queue[bestJ] })
			end
		end
	end
	return pairs_
end

return RankLogic
