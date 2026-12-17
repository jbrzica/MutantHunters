--!strict
--[[
	ArenaService
	============
	The ranked 1v1 turn-based mutant arena (the ONLY PvP) and casual practice vs a bot.

	FLOW
	  ArenaQueue(mode, team)  team = 3 different species ids the player may use: species they own
	                          or discovered (Collection.Index) or free loaners (BattleConfig.Loaners).
	                          Must be in a safe zone, out of combat, not already queued/in a match.
	  Practice                starts at once vs the tactical bot. NEVER changes RP.
	  Ranked                  same-server queue, paired by hidden MMR with a window that widens
	                          over time (RankLogic.pairQueue): no self match, no instant rematch.
	  Turns                   both players lock a hidden action (ArenaAction) within TurnSeconds;
	                          the turn resolves early once both locked. The server re-validates
	                          everything (BattleLogic); clients only see BattleLogic.view.
	  End                     KO / 25-turn limit / forfeit / AFK. Ranked: RankLogic.applyResult on
	                          BOTH players' data, keyed by the match id (exactly once).

	FAIRNESS / FAILURES
	  * Leaving mid-match (after turn 1 resolved) = forfeit: the leaver's loss is written into the
	    data passed by PlayerLeaving, BEFORE its final save; the opponent gets the win.
	  * Leaving before any turn resolved, or a server shutdown = aborted match: no RP for anyone.
	  * Repeated matches vs the same opponent stop giving RP (RankLogic anti-farming), no bans.

	LEADERBOARD / CAPPED RANKS
	  Eligible players (Overlord + MinSeasonMatches) are written to an OrderedDataStore per season
	  after each ranked result; the top 300 are read every LeaderboardRefreshSeconds (cached).
	  Dominion / Apex come only from that list (RankLogic.displayRank). DataStores can fail (Studio
	  without API access): the arena still works, capped ranks just stay off.

	CROSS-SERVER QUEUE: ArenaConfig.CrossServerEnabled (MemoryStore + TeleportService) is OFF and
	not implemented in this build; see docs/ARENA.md. Ranked works between players in one server.
]]

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local ArenaConfig = require(Shared.Config.ArenaConfig)
local BattleConfig = require(Shared.Config.BattleConfig)
local SpeciesConfig = require(Shared.Config.SpeciesConfig)
local BattleLogic = require(Shared.Logic.BattleLogic)
local RankLogic = require(Shared.Logic.RankLogic)
local Validate = require(Shared.Util.Validate)

local PlayerDataService = require(script.Parent.PlayerDataService)
local RemoteService = require(script.Parent.RemoteService)
local ZoneService = require(script.Parent.ZoneService)
local CombatStateService = require(script.Parent.CombatStateService)

local ArenaService = {}

local CONFIGS = { Battle = BattleConfig, Species = SpeciesConfig }

type QueueEntry = {
	Player: Player,
	UserId: number,
	Mmr: number,
	Since: number,
	Team: { string },
	LastOpponent: number?,
	LastMatchAt: number?,
}
type Match = {
	Id: string,
	Mode: string, -- "Ranked" | "Practice"
	Battle: BattleLogic.Battle,
	Players: { Player? }, -- nil for the bot or a disconnected player
	Names: { string },
	UserIds: { number },
	Mmr: { number },
	Deadline: number,
	Done: boolean,
	RpDelta: { number? },
}

local queue: { QueueEntry } = {}
local matches: { [string]: Match } = {}
local matchOf: { [Player]: Match } = {}
local lastOpponent: { [number]: { Opponent: number, At: number } } = {}
local leaderboard: { { UserId: number, Rp: number } } = {}
local leaderboardPosition: { [number]: number } = {}
local leaderboardOk = false
local matchCounter = 0

local function now(): number
	return os.clock()
end

local function rankLabel(data: any, userId: number): string
	local arena = data.Arena
	local eligible = arena.Rp >= ArenaConfig.OverlordRp and arena.SeasonMatches >= ArenaConfig.MinSeasonMatches
	return RankLogic.displayRank(arena.Rp, leaderboardPosition[userId], eligible, #leaderboard, ArenaConfig)
end

-- Species this player may field: owned + discovered + loaners.
function ArenaService:AllowedSpecies(data: any): { [string]: boolean }
	local allowed: { [string]: boolean } = {}
	for _, id in BattleConfig.Loaners do
		allowed[id] = true
	end
	for id, count in data.Collection.Index do
		if SpeciesConfig.Species[id] and count > 0 then
			allowed[id] = true
		end
	end
	for _, mutant in data.Mutants do
		if SpeciesConfig.Species[mutant.SpeciesId] then
			allowed[mutant.SpeciesId] = true
		end
	end
	return allowed
end

local function validTeam(data: any, team: any): { string }?
	if type(team) ~= "table" or #team ~= BattleConfig.TeamSize then
		return nil
	end
	local allowed = ArenaService:AllowedSpecies(data)
	local seen = {}
	local clean = {}
	for i = 1, BattleConfig.TeamSize do
		local id = team[i]
		if type(id) ~= "string" or not allowed[id] or seen[id] then
			return nil
		end
		seen[id] = true
		table.insert(clean, id)
	end
	return clean
end

-- Every status message carries a fresh summary (rank, record, allowed species) so the client
-- never needs a separate request after a match ends.
local function queueStatus(player: Player, state: string, message: string?, mode: string?)
	local data = PlayerDataService:GetData(player)
	RemoteService:Fire("ArenaQueueStatus", player, {
		State = state,
		Message = message,
		Mode = mode,
		Summary = if data then ArenaService:GetSummary(data, player.UserId) else nil,
	})
end

local function removeFromQueue(player: Player)
	for i = #queue, 1, -1 do
		if queue[i].Player == player then
			table.remove(queue, i)
		end
	end
end

local function sendViews(match: Match)
	for side = 1, 2 do
		local player = match.Players[side]
		if player and player.Parent then
			local view = BattleLogic.view(match.Battle, side)
			local foePlayer = match.Players[3 - side]
			view.Mode = match.Mode
			view.Deadline = workspace:GetServerTimeNow() + math.max(0, match.Deadline - now())
			view.TurnSeconds = BattleConfig.TurnSeconds
			view.OpponentName = match.Names[3 - side]
			local foeData = foePlayer and PlayerDataService:GetData(foePlayer)
			view.OpponentRank = if foeData and foePlayer then rankLabel(foeData, foePlayer.UserId) else match.Mode
			view.RpDelta = match.RpDelta[side]
			RemoteService:Fire("ArenaUpdate", player, view)
		end
	end
end

-- Bots lock in at the start of each turn (they never see the human's choice).
local function botTurn(match: Match)
	for side = 1, 2 do
		if match.Players[side] == nil and not match.Battle.Over then
			BattleLogic.submit(match.Battle, side, BattleLogic.botAction(match.Battle, side, CONFIGS), CONFIGS)
		end
	end
end

local function writeLeaderboard(player: Player, data: any)
	-- A mock profile must never affect the public season standings.
	if PlayerDataService:IsUsingMockStore() then
		return
	end
	local arena = data.Arena
	if arena.Rp < ArenaConfig.OverlordRp or arena.SeasonMatches < ArenaConfig.MinSeasonMatches then
		return
	end
	local rp = arena.Rp
	local season = arena.Season
	local userId = player.UserId
	task.spawn(function()
		local ok, err = pcall(function()
			DataStoreService:GetOrderedDataStore("ArenaSeason" .. season):SetAsync(tostring(userId), rp)
		end)
		if not ok then
			warn("[ArenaService] leaderboard write failed: " .. tostring(err))
		end
	end)
end

--[[
	Applies a ranked result to one player's data. score: 1 / 0.5 / 0. Pure state change, no yields
	(the leaderboard write afterwards is spawned). Returns the RP delta.
]]
local function applyRanked(player: Player?, data: any?, match: Match, side: number, score: number): number?
	if not data then
		return nil
	end
	local opponentId = match.UserIds[3 - side]
	local ok, delta = RankLogic.applyResult(data.Arena, {
		MatchId = match.Id,
		Opponent = opponentId,
		OpponentMmr = match.Mmr[3 - side],
		Score = score,
		Ranked = true,
	}, os.time(), ArenaConfig)
	if not ok then
		return nil
	end
	lastOpponent[match.UserIds[side]] = { Opponent = opponentId, At = now() }
	if player then
		PlayerDataService:MarkDirty(player)
		writeLeaderboard(player, data)
	end
	return delta
end

local function endMatch(match: Match, leavingData: { [number]: any }?)
	if match.Done then
		return
	end
	match.Done = true
	local battle = match.Battle
	if match.Mode == "Ranked" and battle.Winner ~= nil then
		for side = 1, 2 do
			local player = match.Players[side]
			local data = (leavingData and leavingData[side]) or (player and PlayerDataService:GetData(player))
			local score = if battle.Winner == 0 then 0.5 elseif battle.Winner == side then 1 else 0
			match.RpDelta[side] = applyRanked(player, data, match, side, score)
		end
	end
	sendViews(match)
	for side = 1, 2 do
		local player = match.Players[side]
		if player then
			matchOf[player] = nil
			if player.Parent then
				queueStatus(player, "Idle")
			end
		end
	end
	matches[match.Id] = nil
end

local function startMatch(mode: string, a: QueueEntry, b: QueueEntry?)
	matchCounter += 1
	-- Unique id: server job id + time + counter (results are keyed by it).
	local id = string.format(
		"%s-%d-%d",
		string.sub(game.JobId ~= "" and game.JobId or HttpService:GenerateGUID(false), 1, 8),
		os.time(),
		matchCounter
	)
	local teamB = if b then b.Team else BattleConfig.Loaners
	if not b then
		-- practice bot: a fixed varied team that isn't a mirror of the player
		teamB = {}
		for _, speciesId in BattleConfig.Loaners do
			if #teamB < BattleConfig.TeamSize and not table.find(a.Team, speciesId) then
				table.insert(teamB, speciesId)
			end
		end
	end
	local battle = BattleLogic.new(id, matchCounter, a.Team, teamB, CONFIGS)
	if not battle then
		queueStatus(a.Player, "Idle", "That team is not valid.")
		return
	end
	local match: Match = {
		Id = id,
		Mode = mode,
		Battle = battle,
		Players = { a.Player, if b then b.Player else nil },
		Names = { a.Player.DisplayName, if b then b.Player.DisplayName else "Training Bot" },
		UserIds = { a.UserId, if b then b.UserId else 0 },
		Mmr = { a.Mmr, if b then b.Mmr else ArenaConfig.StartMmr },
		Deadline = now() + BattleConfig.TurnSeconds,
		Done = false,
		RpDelta = {},
	}
	matches[id] = match
	matchOf[a.Player] = match
	queueStatus(a.Player, "Matched", nil, mode)
	if b then
		matchOf[b.Player] = match
		queueStatus(b.Player, "Matched", nil, mode)
	end
	botTurn(match)
	sendViews(match)
end

local function onQueue(player: Player, mode: any, team: any)
	local data = PlayerDataService:GetData(player)
	if not data or (mode ~= "Ranked" and mode ~= "Practice") then
		RemoteService:Reject(player, "ArenaQueue", "bad arguments")
		return
	end
	if matchOf[player] then
		RemoteService:Notify(player, "You are already in a match.", "Warning")
		return
	end
	if not ZoneService:IsInSafeZone(player) or CombatStateService:IsInCombat(player) then
		RemoteService:Notify(player, "Join the arena from the hub or your lab.", "Warning")
		return
	end
	local clean = validTeam(data, team)
	if not clean then
		RemoteService:Notify(player, "Pick 3 different mutants you own, discovered or can borrow.", "Warning")
		return
	end
	removeFromQueue(player)
	local last = lastOpponent[player.UserId]
	local entry: QueueEntry = {
		Player = player,
		UserId = player.UserId,
		Mmr = data.Arena.Mmr,
		Since = now(),
		Team = clean,
		LastOpponent = if last then last.Opponent else nil,
		LastMatchAt = if last then last.At else nil,
	}
	if mode == "Practice" then
		startMatch("Practice", entry, nil)
		return
	end
	table.insert(queue, entry)
	queueStatus(player, "Searching", "Looking for an opponent in this server...", "Ranked")
end

local function onAction(player: Player, battleId: any, turn: any, kind: any, arg: any)
	local match = matchOf[player]
	if not match or not Validate.id(battleId) or match.Id ~= battleId or type(turn) ~= "number" then
		return
	end
	if turn ~= match.Battle.Turn or match.Battle.Over then
		return -- late / replayed click for an old turn
	end
	local side = if match.Players[1] == player then 1 else 2
	local action
	if kind == "Move" and type(arg) == "string" then
		action = { Kind = "Move", Move = arg }
	elseif kind == "Switch" and type(arg) == "number" then
		action = { Kind = "Switch", To = arg }
	elseif kind == "Pass" then
		action = { Kind = "Pass" }
	else
		return
	end
	local ok, reason = BattleLogic.submit(match.Battle, side, action, CONFIGS)
	if not ok then
		RemoteService:Reject(player, "ArenaAction", reason)
		return
	end
	sendViews(match) -- shows "locked" to the opponent (not the choice)
end

local function onForfeit(player: Player, battleId: any)
	local match = matchOf[player]
	if match and match.Id == battleId then
		local side = if match.Players[1] == player then 1 else 2
		BattleLogic.forfeit(match.Battle, side, "Forfeit")
		endMatch(match)
	end
end

local function onClaimTitles(player: Player)
	local data = PlayerDataService:GetData(player)
	if not data then
		return
	end
	local granted = {}
	for _, title in RankLogic.seasonTitles(data.Arena, ArenaConfig) do
		local key = data.Arena.Season .. ":" .. title
		if not data.Arena.ClaimedRewards[key] then
			data.Arena.ClaimedRewards[key] = true -- exactly once per season and title
			data.Story.Titles[title] = true
			table.insert(granted, title)
		end
	end
	if #granted > 0 then
		PlayerDataService:MarkDirty(player)
		RemoteService:Notify(player, "New title: " .. table.concat(granted, ", "), "Success")
	else
		RemoteService:Notify(player, "No new season titles yet.", "Info")
	end
end

local function onLeaving(player: Player, data: any)
	removeFromQueue(player)
	local match = matchOf[player]
	if not match then
		return
	end
	matchOf[player] = nil
	local side = if match.Players[1] == player then 1 else 2
	match.Players[side] = nil
	BattleLogic.disconnect(match.Battle, side)
	endMatch(match, { [side] = data })
end

local function refreshLeaderboard()
	local season = RankLogic.seasonAt(os.time(), ArenaConfig)
	local ok, result = pcall(function()
		local store = DataStoreService:GetOrderedDataStore("ArenaSeason" .. season)
		local pages = store:GetSortedAsync(false, 100)
		local list: { { UserId: number, Rp: number } } = {}
		for _ = 1, 3 do
			for _, item in pages:GetCurrentPage() do
				local userId = tonumber(item.key)
				if userId then
					table.insert(list, { UserId = userId, Rp = tonumber(item.value) or 0 })
				end
			end
			if pages.IsFinished then
				break
			end
			pages:AdvanceToNextPageAsync()
		end
		return list
	end)
	if ok then
		table.sort(result, RankLogic.compare)
		leaderboard = result
		table.clear(leaderboardPosition)
		for i, entry in result do
			leaderboardPosition[entry.UserId] = i
		end
		leaderboardOk = true
	elseif leaderboardOk then
		warn("[ArenaService] leaderboard refresh failed (keeping the cached list): " .. tostring(result))
	end
end

function ArenaService:GetSummary(data: any, userId: number): any
	local arena = data.Arena
	local info = RankLogic.rankFor(arena.Rp, ArenaConfig)
	local allowed = {}
	for id in ArenaService:AllowedSpecies(data) do
		table.insert(allowed, id)
	end
	table.sort(allowed)
	return {
		Rp = arena.Rp,
		Label = rankLabel(data, userId),
		NextDivisionRp = info.Next,
		Mmr = nil, -- hidden on purpose
		Wins = arena.Wins,
		Losses = arena.Losses,
		Draws = arena.Draws,
		Season = arena.Season,
		SeasonEndsAt = RankLogic.seasonEndsAt(arena.Season, ArenaConfig),
		SeasonMatches = arena.SeasonMatches,
		Allowed = allowed,
		Loaners = table.clone(BattleConfig.Loaners),
		Titles = RankLogic.seasonTitles(arena, ArenaConfig),
		LeaderboardActive = #leaderboard >= ArenaConfig.CappedMinEligible,
	}
end

function ArenaService:IsInMatch(player: Player): boolean
	return matchOf[player] ~= nil
end

function ArenaService:Start()
	RemoteService:OnEvent("ArenaQueue", onQueue)
	RemoteService:OnEvent("ArenaCancel", function(player: Player)
		removeFromQueue(player)
		queueStatus(player, "Idle", "Queue cancelled.")
	end)
	RemoteService:OnEvent("ArenaAction", onAction)
	RemoteService:OnEvent("ArenaForfeit", onForfeit)
	RemoteService:OnEvent("ArenaClaimTitles", onClaimTitles)
	RemoteService:OnEvent("ArenaOpen", function(player: Player)
		if not PlayerDataService:GetData(player) then
			return
		end
		local match = matchOf[player]
		if match then
			queueStatus(player, "Matched", nil, match.Mode)
			sendViews(match)
			return
		end
		for _, entry in queue do
			if entry.Player == player then
				queueStatus(player, "Searching", "Looking for an opponent in this server...", "Ranked")
				return
			end
		end
		queueStatus(player, "Idle")
	end)

	PlayerDataService.PlayerReady:Connect(function(player: Player, data: any)
		-- New season since the last visit: archive + soft reset (idempotent).
		if RankLogic.rollSeason(data.Arena, RankLogic.seasonAt(os.time(), ArenaConfig), ArenaConfig) then
			PlayerDataService:MarkDirty(player)
		end
	end)
	-- Only the profile release signal supplies the leaver's data before the final save.
	-- A second PlayerRemoving callback can consume the match first and drop the loss.
	PlayerDataService.PlayerLeaving:Connect(onLeaving)
	game:BindToClose(function()
		-- Shutdown is an infrastructure failure: abort every match without RP changes.
		for _, match in matches do
			match.Battle.Over = true
			match.Battle.Winner = nil
			match.Battle.Reason = "Aborted"
			match.Done = true
		end
	end)

	-- Match loop: turn timers + matchmaking (4x per second; cheap).
	task.spawn(function()
		local nextPairing = 0
		while true do
			task.wait(0.25)
			local t = now()
			for _, match in matches do
				local battle = match.Battle
				if not battle.Over and (BattleLogic.ready(battle) or t >= match.Deadline) then
					BattleLogic.resolve(battle, CONFIGS)
					match.Deadline = t + BattleConfig.TurnSeconds
					if battle.Over then
						endMatch(match)
					else
						botTurn(match)
						sendViews(match)
					end
				end
			end
			if t >= nextPairing then
				nextPairing = t + 1
				for i = #queue, 1, -1 do
					local entry = queue[i]
					if not entry.Player.Parent or t - entry.Since > ArenaConfig.QueueTimeoutSeconds then
						table.remove(queue, i)
						if entry.Player.Parent then
							queueStatus(entry.Player, "Idle", "No opponent found. Try practice or queue again.")
						end
					end
				end
				for _, pair in RankLogic.pairQueue(queue, t, ArenaConfig) do
					local a, b = pair[1] :: QueueEntry, pair[2] :: QueueEntry
					removeFromQueue(a.Player)
					removeFromQueue(b.Player)
					startMatch("Ranked", a, b)
				end
			end
		end
	end)
	if not PlayerDataService:IsUsingMockStore() then
		task.spawn(function()
			while true do
				refreshLeaderboard()
				task.wait(ArenaConfig.LeaderboardRefreshSeconds)
			end
		end)
	end
end

return ArenaService
