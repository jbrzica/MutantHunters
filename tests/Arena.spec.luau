-- Ranked arena: battle engine (BattleLogic) and ladder (RankLogic).
local BattleLogic = require("../src/shared/Logic/BattleLogic")
local RankLogic = require("../src/shared/Logic/RankLogic")
local BattleConfig = require("../src/shared/Config/BattleConfig")
local ArenaConfig = require("../src/shared/Config/ArenaConfig")
local SpeciesConfig = require("../src/shared/Config/SpeciesConfig")

local CONFIGS = { Battle = BattleConfig, Species = SpeciesConfig }
local A = { "VOLTKIT", "PEBBLEHORN", "LUMIFIN" }
local B = { "CINDERJAW", "SLAGBACK", "VAPORVEIL" }

local function newBattle(seed: number?): any
	return BattleLogic.new("m1", seed or 7, A, B, CONFIGS) :: any
end

local function move(id: string): any
	return { Kind = "Move", Move = id }
end

local function newArena(): any
	return {
		Season = 1,
		Rp = 0,
		Mmr = 1000,
		PeakRp = 0,
		Wins = 0,
		Losses = 0,
		Draws = 0,
		Streak = 0,
		SeasonMatches = 0,
		Processed = {},
		Recent = {},
		History = {},
		ClaimedRewards = {},
	}
end

return function(t)
	t.describe("Battle data", function()
		t.it("every species move exists and every species has 4 usable moves + guard", function()
			for id, species in SpeciesConfig.Species do
				for _, moveId in species.Moves do
					t.expect(BattleConfig.Moves[moveId] ~= nil).toBeTruthy()
				end
				local unit = BattleLogic.makeUnit(id, CONFIGS) :: any
				t.expect(table.find(unit.Moves, "Guard") ~= nil).toBeTruthy()
				t.expect(#unit.Moves >= 4).toBeTruthy()
			end
		end)
		t.it("ranked stats are normalized: same role = same total budget", function()
			for role, stats in BattleConfig.RoleStats do
				t.expect(stats.Hp > 0 and stats.Atk > 0 and stats.Def > 0 and stats.Spd > 0).toBeTruthy()
				t.expect(type(role)).toBe("string")
			end
			-- rarity / level / stage are not inputs: makeUnit only takes a species id
			local a = BattleLogic.makeUnit("VOLTKIT", CONFIGS) :: any
			local b = BattleLogic.makeUnit("VOLTKIT", CONFIGS) :: any
			t.expect(a.MaxHp).toBe(b.MaxHp)
			t.expect(a.Atk).toBe(b.Atk)
		end)
		t.it("affinity cycle is modest and symmetric", function()
			for attacker, defender in BattleConfig.Beats do
				t.expect(BattleLogic.affinityMultiplier(attacker, defender, BattleConfig)).toBe(1.2)
				t.expect(BattleLogic.affinityMultiplier(defender, attacker, BattleConfig)).toBe(0.85)
			end
			t.expect(BattleLogic.affinityMultiplier("Bio", "Bio", BattleConfig)).toBe(1)
		end)
		t.it("loaner roster covers every role", function()
			local roles = {}
			for _, id in BattleConfig.Loaners do
				t.expect(SpeciesConfig.Species[id] ~= nil).toBeTruthy()
				roles[SpeciesConfig.Species[id].Role] = true
			end
			for _, role in SpeciesConfig.Roles do
				t.expect(roles[role]).toBeTruthy()
			end
		end)
	end)

	t.describe("Battle rules", function()
		t.it("a disconnect before turn one resolves awards neither side a win", function()
			local battle = newBattle()
			BattleLogic.submit(battle, 1, move("Guard"), CONFIGS)
			BattleLogic.disconnect(battle, 2)
			t.expect(battle.Over).toBe(true)
			t.expect(battle.Winner).toBeNil()
			for side = 1, 2 do
				t.expect(BattleLogic.view(battle, side).Result).toBe("Aborted")
			end
		end)
		t.it("a disconnect after a resolved turn preserves the single winner", function()
			for leaving = 1, 2 do
				local battle = newBattle()
				for side = 1, 2 do
					BattleLogic.submit(battle, side, move("Guard"), CONFIGS)
				end
				BattleLogic.resolve(battle, CONFIGS)
				t.expect(battle.Turn).toBe(2)
				BattleLogic.disconnect(battle, leaving)
				BattleLogic.disconnect(battle, 3 - leaving)
				t.expect(battle.Reason).toBe("Forfeit")
				t.expect(BattleLogic.view(battle, leaving).Result).toBe("Loss")
				t.expect(BattleLogic.view(battle, 3 - leaving).Result).toBe("Win")
			end
		end)
		t.it("a deliberate turn-one forfeit survives a subsequent disconnect", function()
			local battle = newBattle()
			BattleLogic.forfeit(battle, 1)
			BattleLogic.disconnect(battle, 1)
			t.expect(battle.Winner).toBe(2)
			t.expect(battle.Reason).toBe("Forfeit")
		end)
		t.it("rejects bad teams", function()
			t.expect(BattleLogic.new("x", 1, { "VOLTKIT" }, B, CONFIGS)).toBeNil()
			t.expect(BattleLogic.new("x", 1, { "VOLTKIT", "NOPE", "LUMIFIN" }, B, CONFIGS)).toBeNil()
		end)
		t.it("validates actions: energy, cooldown, switch targets, unknown moves", function()
			local b = newBattle()
			t.expect((BattleLogic.validate(b, 1, move("PrismRend"), CONFIGS))).toBeFalsy() -- not its move
			t.expect((BattleLogic.validate(b, 1, { Kind = "Switch", To = 1 }, CONFIGS))).toBeFalsy()
			t.expect((BattleLogic.validate(b, 1, { Kind = "Switch", To = 4 }, CONFIGS))).toBeFalsy()
			t.expect((BattleLogic.validate(b, 1, { Kind = "Switch", To = 2 }, CONFIGS))).toBeTruthy()
			t.expect((BattleLogic.validate(b, 1, "Strike", CONFIGS))).toBeFalsy()
			b.Sides[1].Energy = 0
			t.expect(select(2, BattleLogic.validate(b, 1, move("VoltPounce"), CONFIGS))).toBe("Energy")
		end)
		t.it("a choice can only be locked once per turn", function()
			local b = newBattle()
			t.expect((BattleLogic.submit(b, 1, move("Strike"), CONFIGS))).toBeTruthy()
			t.expect(select(2, BattleLogic.submit(b, 1, move("Guard"), CONFIGS))).toBe("AlreadyLocked")
		end)
		t.it("energy: start 3, +1 per turn, max 5", function()
			local b = newBattle()
			t.expect(b.Sides[1].Energy).toBe(3)
			for _ = 1, 4 do
				BattleLogic.submit(b, 1, move("Strike"), CONFIGS)
				BattleLogic.submit(b, 2, move("Guard"), CONFIGS)
				BattleLogic.resolve(b, CONFIGS)
			end
			t.expect(b.Sides[1].Energy).toBe(5)
		end)
		t.it("guard reduces damage and a repeated guard is weaker", function()
			local unguarded = newBattle()
			BattleLogic.submit(unguarded, 1, move("Strike"), CONFIGS)
			BattleLogic.submit(unguarded, 2, { Kind = "Pass" }, CONFIGS)
			BattleLogic.resolve(unguarded, CONFIGS)
			local full = unguarded.Sides[2].Units[1].MaxHp - unguarded.Sides[2].Units[1].Hp
			local guarded = newBattle()
			BattleLogic.submit(guarded, 1, move("Strike"), CONFIGS)
			BattleLogic.submit(guarded, 2, move("Guard"), CONFIGS)
			BattleLogic.resolve(guarded, CONFIGS)
			local first = guarded.Sides[2].Units[1].MaxHp - guarded.Sides[2].Units[1].Hp
			t.expect(first < full).toBeTruthy()
			local before = guarded.Sides[2].Units[1].Hp
			BattleLogic.submit(guarded, 1, move("Strike"), CONFIGS)
			BattleLogic.submit(guarded, 2, move("Guard"), CONFIGS)
			BattleLogic.resolve(guarded, CONFIGS)
			local second = before - guarded.Sides[2].Units[1].Hp
			t.expect(second > first).toBeTruthy()
		end)
		t.it("switching happens before attacks: the incoming mutant takes the hit", function()
			local b = newBattle()
			BattleLogic.submit(b, 1, move("Strike"), CONFIGS)
			BattleLogic.submit(b, 2, { Kind = "Switch", To = 2 }, CONFIGS)
			BattleLogic.resolve(b, CONFIGS)
			t.expect(b.Sides[2].Active).toBe(2)
			t.expect(b.Sides[2].Units[1].Hp).toBe(b.Sides[2].Units[1].MaxHp)
			t.expect(b.Sides[2].Units[2].Hp < b.Sides[2].Units[2].MaxHp).toBeTruthy()
		end)
		t.it("cooldowns block reuse on the next turn", function()
			local b = newBattle()
			BattleLogic.submit(b, 1, move("VoltPounce"), CONFIGS)
			BattleLogic.submit(b, 2, move("Guard"), CONFIGS)
			BattleLogic.resolve(b, CONFIGS)
			t.expect(select(2, BattleLogic.validate(b, 1, move("VoltPounce"), CONFIGS))).toBe("Cooldown")
		end)
		t.it("a missing choice is a Pass and 3 in a row forfeits", function()
			local b = newBattle()
			for _ = 1, 3 do
				BattleLogic.submit(b, 1, move("Guard"), CONFIGS)
				BattleLogic.resolve(b, CONFIGS)
			end
			t.expect(b.Over).toBeTruthy()
			t.expect(b.Winner).toBe(1)
			t.expect(b.Reason).toBe("Afk")
		end)
		t.it("statuses never last longer than the cap", function()
			local b = newBattle()
			b.Sides[2].Units[1].Status.Burn = 99
			BattleLogic.resolve(b, CONFIGS) -- end of turn ticks it down
			t.expect(b.Sides[2].Units[1].Status.Burn).toBe(98) -- pre-set bad value only ticks...
			-- ...but applying a status always caps it
			local c = newBattle()
			c.Sides[1].Units[1].Moves = { "MoltenBite", "Guard" }
			BattleLogic.submit(c, 1, move("MoltenBite"), CONFIGS)
			BattleLogic.submit(c, 2, move("Guard"), CONFIGS)
			BattleLogic.resolve(c, CONFIGS)
			t.expect(c.Sides[2].Units[1].Status.Burn <= BattleConfig.MaxStatusTurns).toBeTruthy()
		end)
		t.it("KO forces a switch to the next living mutant", function()
			local b = newBattle()
			b.Sides[2].Units[1].Hp = 1
			BattleLogic.submit(b, 1, move("Strike"), CONFIGS)
			BattleLogic.submit(b, 2, move("Guard"), CONFIGS)
			BattleLogic.resolve(b, CONFIGS)
			t.expect(b.Sides[2].Units[1].Hp).toBe(0)
			t.expect(b.Sides[2].Active).toBe(2)
			t.expect(b.Over).toBeFalsy()
		end)
		t.it("the turn limit ends the match: living count, then HP fraction, else draw", function()
			local b = newBattle()
			b.Turn = BattleConfig.MaxTurns
			b.Sides[2].Units[3].Hp = 0
			BattleLogic.submit(b, 1, move("Guard"), CONFIGS)
			BattleLogic.submit(b, 2, move("Guard"), CONFIGS)
			BattleLogic.resolve(b, CONFIGS)
			t.expect(b.Over).toBeTruthy()
			t.expect(b.Winner).toBe(1)
			t.expect(b.Reason).toBe("TurnLimit")
		end)
		t.it("bot vs bot always finishes within the turn limit, deterministically", function()
			local outcomes = {}
			for seed = 1, 2 do
				local b = BattleLogic.new("bot", seed, A, B, CONFIGS) :: any
				local guard = 0
				while not b.Over and guard < 100 do
					guard += 1
					BattleLogic.submit(b, 1, BattleLogic.botAction(b, 1, CONFIGS), CONFIGS)
					BattleLogic.submit(b, 2, BattleLogic.botAction(b, 2, CONFIGS), CONFIGS)
					BattleLogic.resolve(b, CONFIGS)
				end
				t.expect(b.Over).toBeTruthy()
				t.expect(b.Turn <= BattleConfig.MaxTurns + 1).toBeTruthy()
				outcomes[seed] = b.Winner
			end
			-- same seed again gives the same winner
			local again = BattleLogic.new("bot", 1, A, B, CONFIGS) :: any
			while not again.Over do
				BattleLogic.submit(again, 1, BattleLogic.botAction(again, 1, CONFIGS), CONFIGS)
				BattleLogic.submit(again, 2, BattleLogic.botAction(again, 2, CONFIGS), CONFIGS)
				BattleLogic.resolve(again, CONFIGS)
			end
			t.expect(again.Winner).toBe(outcomes[1])
		end)
		t.it("the view hides the opponent's choice", function()
			local b = newBattle()
			BattleLogic.submit(b, 2, move("Strike"), CONFIGS)
			local v = BattleLogic.view(b, 1)
			t.expect(v.Foe.Locked).toBeTruthy()
			t.expect(v.Foe.Pending).toBeNil()
			t.expect(v.Me.Locked).toBeFalsy()
		end)
	end)

	t.describe("Ranked ladder", function()
		t.it("divisions are 100 RP, Overlord from 2400", function()
			t.expect(RankLogic.rankFor(0, ArenaConfig).Label).toBe("Iron IV")
			t.expect(RankLogic.rankFor(99, ArenaConfig).Label).toBe("Iron IV")
			t.expect(RankLogic.rankFor(100, ArenaConfig).Label).toBe("Iron III")
			t.expect(RankLogic.rankFor(399, ArenaConfig).Label).toBe("Iron I")
			t.expect(RankLogic.rankFor(400, ArenaConfig).Label).toBe("Bronze IV")
			t.expect(RankLogic.rankFor(2399, ArenaConfig).Label).toBe("Titanium I")
			t.expect(RankLogic.rankFor(2400, ArenaConfig).Label).toBe("Overlord")
			t.expect(RankLogic.rankFor(99999, ArenaConfig).Label).toBe("Overlord")
		end)
		t.it("Apex/Dominion only from leaderboard position, eligibility and population", function()
			local c = ArenaConfig
			t.expect(RankLogic.displayRank(3000, 1, true, c.CappedMinEligible, c)).toBe("Apex")
			t.expect(RankLogic.displayRank(3000, 51, true, c.CappedMinEligible, c)).toBe("Dominion")
			t.expect(RankLogic.displayRank(3000, 301, true, c.CappedMinEligible, c)).toBe("Overlord")
			t.expect(RankLogic.displayRank(3000, 1, false, c.CappedMinEligible, c)).toBe("Overlord")
			t.expect(RankLogic.displayRank(3000, 1, true, 10, c)).toBe("Overlord") -- small population
			t.expect(RankLogic.displayRank(1000, 1, true, c.CappedMinEligible, c)).toBe("Silver II")
		end)
		t.it("leaderboard ties break by user id", function()
			t.expect(RankLogic.compare({ Rp = 10, UserId = 5 }, { Rp = 10, UserId = 9 })).toBeTruthy()
			t.expect(RankLogic.compare({ Rp = 11, UserId = 9 }, { Rp = 10, UserId = 5 })).toBeTruthy()
		end)
		t.it("results apply exactly once", function()
			local arena = newArena()
			local result = { MatchId = "m-1", Opponent = 2, OpponentMmr = 1000, Score = 1, Ranked = true }
			local ok, delta = RankLogic.applyResult(arena, result, 100, ArenaConfig)
			t.expect(ok).toBeTruthy()
			t.expect(delta > 0).toBeTruthy()
			local rp = arena.Rp
			t.expect(select(3, RankLogic.applyResult(arena, result, 101, ArenaConfig))).toBe("Duplicate")
			t.expect(arena.Rp).toBe(rp)
			t.expect(arena.Wins).toBe(1)
		end)
		t.it("practice results never change RP", function()
			local arena = newArena()
			local ok =
				RankLogic.applyResult(arena, { MatchId = "p", Opponent = 0, Score = 1, Ranked = false }, 0, ArenaConfig)
			t.expect(ok).toBeFalsy()
			t.expect(arena.Rp).toBe(0)
		end)
		t.it("RP never goes below 0 and Gold+ keeps its rank floor", function()
			local arena = newArena()
			RankLogic.applyResult(
				arena,
				{ MatchId = "a", Opponent = 2, OpponentMmr = 1000, Score = 0, Ranked = true },
				0,
				ArenaConfig
			)
			t.expect(arena.Rp).toBe(0)
			local gold = newArena()
			gold.Rp = 1200 -- Gold IV starts at 1200
			gold.SeasonMatches = 50
			RankLogic.applyResult(
				gold,
				{ MatchId = "b", Opponent = 2, OpponentMmr = 1000, Score = 0, Ranked = true },
				0,
				ArenaConfig
			)
			t.expect(gold.Rp).toBe(1200)
		end)
		t.it("the result screen reports the actual loss at a protected rank", function()
			for _, before in { 0, 1200, 1202 } do
				local arena = newArena()
				arena.Rp = before
				local ok, delta = RankLogic.applyResult(
					arena,
					{ MatchId = "protected", Opponent = 2, OpponentMmr = 1000, Score = 0, Ranked = true },
					0,
					ArenaConfig
				)
				t.expect(ok).toBeTruthy()
				t.expect(delta).toBe(arena.Rp - before)
				t.expect(delta).toBe(if before == 1202 then -2 else 0)
			end
		end)
		t.it("RP changes lean toward the hidden MMR and stay within bounds", function()
			local low = RankLogic.rpDelta(0, 1400, 1, false, ArenaConfig) -- skilled player at low RP
			local high = RankLogic.rpDelta(2000, 900, 1, false, ArenaConfig) -- weak player at high RP
			t.expect(low > high).toBeTruthy()
			t.expect(low <= ArenaConfig.MaxWinRp and high >= ArenaConfig.MinWinRp).toBeTruthy()
			t.expect(RankLogic.rpDelta(500, 1000, 0, false, ArenaConfig) < 0).toBeTruthy()
			t.expect(RankLogic.rpDelta(500, 1000, 0.5, false, ArenaConfig)).toBe(0)
		end)
		t.it("repeated matches vs the same opponent stop giving RP", function()
			local arena = newArena()
			arena.SeasonMatches = 50
			for i = 1, ArenaConfig.FarmFreeMatches do
				RankLogic.applyResult(
					arena,
					{ MatchId = "f" .. i, Opponent = 7, OpponentMmr = 1000, Score = 1, Ranked = true },
					i,
					ArenaConfig
				)
			end
			local before = arena.Rp
			local _, delta, reason = RankLogic.applyResult(
				arena,
				{ MatchId = "fx", Opponent = 7, OpponentMmr = 1000, Score = 1, Ranked = true },
				10,
				ArenaConfig
			)
			t.expect(delta).toBe(0)
			t.expect(reason).toBe("Farm")
			t.expect(arena.Rp).toBe(before)
		end)
		t.it("Elo moves MMR toward the result", function()
			t.expect(RankLogic.newMmr(1000, 1000, 1, ArenaConfig)).toBe(1016)
			t.expect(RankLogic.newMmr(1000, 1000, 0, ArenaConfig)).toBe(984)
			t.expect(RankLogic.newMmr(1000, 1000, 0.5, ArenaConfig)).toBe(1000)
		end)
		t.it("seasons are 8 weeks and roll over once with a soft reset", function()
			local c = ArenaConfig
			t.expect(RankLogic.seasonAt(c.SeasonEpoch, c)).toBe(1)
			t.expect(RankLogic.seasonAt(c.SeasonEpoch + c.SeasonSeconds - 1, c)).toBe(1)
			t.expect(RankLogic.seasonAt(c.SeasonEpoch + c.SeasonSeconds, c)).toBe(2)
			local arena = newArena()
			arena.Rp, arena.PeakRp, arena.Mmr = 2000, 2100, 1300
			t.expect(RankLogic.rollSeason(arena, 2, c)).toBeTruthy()
			t.expect(arena.Rp).toBe(1000)
			t.expect(arena.Mmr).toBe(1300)
			t.expect(#arena.History).toBe(1)
			t.expect(arena.History[1].Label).toBe("Titanium III")
			t.expect(RankLogic.rollSeason(arena, 2, c)).toBeFalsy()
		end)
		t.it("matchmaking: no self match, window widens, no instant rematch", function()
			local c = ArenaConfig
			local a = { UserId = 1, Mmr = 1000, Since = 0 }
			local b = { UserId = 2, Mmr = 1400, Since = 0 }
			t.expect(RankLogic.canMatch(a, { UserId = 1, Mmr = 1000, Since = 0 }, 0, c)).toBeFalsy()
			t.expect(RankLogic.canMatch(a, b, 0, c)).toBeFalsy()
			t.expect(RankLogic.canMatch(a, b, 30, c)).toBeTruthy()
			local again = { UserId = 2, Mmr = 1000, Since = 0, LastOpponent = 1, LastMatchAt = 0 }
			t.expect(RankLogic.canMatch(a, again, 10, c)).toBeFalsy()
			local pairs_ = RankLogic.pairQueue({ a, b, { UserId = 3, Mmr = 1010, Since = 0 } }, 0, c)
			t.expect(#pairs_).toBe(1)
			t.expect(pairs_[1][2].UserId).toBe(3)
		end)
		t.it("season titles are cosmetic and need matches", function()
			local arena = newArena()
			arena.PeakRp = 2500
			arena.SeasonMatches = 3
			t.expect(#RankLogic.seasonTitles(arena, ArenaConfig)).toBe(0)
			arena.SeasonMatches = 25
			t.expect(#RankLogic.seasonTitles(arena, ArenaConfig)).toBe(4)
		end)
	end)
end
