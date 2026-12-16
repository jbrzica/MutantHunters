# Mutant Arena (ranked 1v1)

The arena is the **only** PvP in Mutant Hunters. The open world is PvE only.

## How a match works
* Each side picks **3 different species**: any species the player owns, has discovered (Index count > 0)
  or one of the six free loaners (`BattleConfig.Loaners`). The server rebuilds the list (`ArenaService:AllowedSpecies`).
* Stats are **normalized**: role base stats (`BattleConfig.RoleStats`) plus a small per-species offset.
  Mutant level, rarity, gear and premium items have **no effect** in the arena.
* Both players choose an action in secret each turn (12 s, `TurnSeconds`). No choice = Pass.
  Order: switches, guards, then moves by priority and speed (ties broken by the seeded RNG).
* Energy: starts at 3, +1 per turn, max 5. Moves cost 0–3 energy and may have cooldowns.
* Affinity triangle: Bio > Alloy > Flux > Crystal > Bio. Strong = ×1.2, weak = ×0.85.
* The match ends when one side has no mutants left, at the 25-turn limit (higher total HP fraction wins,
  otherwise draw) or by forfeit.

## Ranks
* Visible RP. Iron, Bronze, Silver, Gold, Platinum, Diamond, Titanium, each with divisions IV–I
  (100 RP each), then Overlord (2400 RP). **Dominion**: next 250 Overlord players. **Apex**: top 50.
  Dominion and Apex only show when the season leaderboard has at least `CappedMinEligible` (300)
  eligible players (Overlord RP and 20+ season matches), so a tiny population can't give everyone the top title.
* Hidden MMR (Elo, K 32) drives matchmaking and the size of RP changes. RP gain/loss is clamped.
* Rank floor from Gold: you can't drop below the start of a tier you reached (Gold and above).
* Anti-farm: the same two players only gain RP from 2 matches per 24 h; rematch cooldown 120 s.
* Seasons last 8 weeks from a fixed epoch (`ArenaConfig.SeasonEpoch`). At the roll RP is halved
  (capped at 1200) and the old season's title reward can be claimed once.

## Server rules (ArenaService)
* Server authoritative: clients send `ArenaAction(battleId, turn, kind, arg)` only. The server checks the
  battle id, the turn number, energy, cooldowns, alive units and switch targets (`BattleLogic.validate`).
* Results are applied **exactly once**: `RankLogic.applyResult` records `Processed[matchId]`.
* Leave before turn 2 = aborted, nobody gains or loses RP. Leaving later = forfeit; the loss is applied to
  the leaving player's data before their final save (`PlayerLeaving` fires before the save).
* Server shutdown (`BindToClose`) aborts all matches: no RP changes.
* Players can only queue from a safe zone and not while combat-tagged.
* Leaderboard: `OrderedDataStore "ArenaSeason<N>"`. Only eligible players are written; the top 300 are read
  every 120 s. A failed read keeps the cached list.

## Not implemented (honest status)
* **Cross-server matchmaking (MemoryStore + TeleportService) is NOT implemented.** `ArenaConfig.CrossServerEnabled`
  is `false`; ranked queues only match players in the same server. A dedicated arena place and its teleport flow
  need a real second place in the Creator Dashboard, which code can't create.
* Nothing here has been run in Roblox Studio. `luau tests/run.luau` covers BattleLogic and RankLogic (Arena.spec);
  `luau tools/arena_sim.luau` runs 4000 bot matches for balance (`build/arena_sim.txt`).
  The ArenaService remotes, DataStore leaderboard, UI and leave/forfeit paths are **NOT RUN — requires Roblox Studio**.

## Balance snapshot (bot vs bot, 4000 matches)
* Average 18.4 turns, 23.7% reach the turn limit.
* Species win rates 39–63%, roles 44–53%. Bots are simple; real players will shift this. Re-run the sim after any
  move or stat change.

## Files
* `src/shared/Config/BattleConfig.luau`: roles, moves, statuses, affinity, loaners.
* `src/shared/Config/ArenaConfig.luau`: ranks, RP/MMR, seasons, matchmaking.
* `src/shared/Logic/BattleLogic.luau`, `src/shared/Logic/RankLogic.luau`: pure rules (tested).
* `src/server/Services/ArenaService.luau`: queue, matches, deadlines, results, leaderboard.
* `src/client/Controllers/ArenaController.luau`: lobby, team picker, battle and result screens (K key).
