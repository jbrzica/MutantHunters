# Testing

## 1. What was actually executed (and passed)

| Check | Command | Result |
|---|---|---|
| Unit tests (pure logic) | `luau tests/run.luau` | **101 passed, 0 failed** |
| Test runner sanity | a deliberately broken assertion was added, then removed | runner reported the failure (93/1), so it does detect failures |
| Type check, whole project, with official Roblox type definitions + Rojo sourcemap | `luau-lsp analyze --definitions=globalTypes.d.luau --sourcemap=sourcemap.json --platform=roblox src` | **0 errors** |
| Formatting | `stylua --check src tests` | clean |
| Place build | `rojo build default.project.json -o build/MutantHunters.rbxlx` | builds (58 ModuleScripts, 1 LocalScript, 2 Scripts) |
| Balance tables | `luau tools/balance_report.luau` | prints the tables in BALANCE.md |

**Not executed:** Selene lint (it could not download Roblox API definitions in the build environment), and **nothing was run inside Roblox Studio**. The built `.rbxlx` was never opened. All service/client behaviour below is untested until someone runs it in Studio.

### What the unit tests cover
* `Config.spec`: rarity weights sum to 100, required rarities/mutations exist, tier multipliers, map layout sanity (12 non-overlapping labs inside the hub, capsule spawns inside Tier 1).
* `WeightedRandom.spec`: luck math, probabilities, pick boundaries, zero weights, statistical distribution.
* `CapsuleLedger.spec`: every state transition, double pickup race, max 1 carried, pickup cooldown after voluntary drop, deposit only by carrier, consumed ids never reusable, spawn point occupancy.
* `ResearchLogic.spec`: assignment, durations, atomic completion (capsule removed + mutant added together), max mutants blocking, pause/resume for offline, repair (consumed capsules deleted, not revived).
* `MutantLogic.spec`: mutation roll, income formula, slots, place/unplace, slot repair.
* `EconomyMath`, `CombatMath`, `ProgressionMath`, `LootRoller`, `RateLimiter`, `ZoneMath`, `PvPRules` (every rule in the PvP spec, including vulnerability overrides).
* `DataSchema.spec`: defaults, migration, reconcile keeps existing data, sanitize clamps bad values.
* `ProfileStore.spec`: load new/existing, session lock refusal, stale lock takeover, save refused without lock (`LockLost`), failure retries, no default data on errors, and a **two-server duplication test**.

## 2. First launch in Studio (do this first)

1. Build or serve (README §3) and press **Play**.
2. Open **View → Output**. Expected: `[Mutant Hunters] Server started with 14 services` and no red errors. Lines starting with `[Rejected]` are client requests the server refused (normal when testing edge cases). `[RemoteService] ... handler error` means a bug inside a remote handler.
3. If a service errors during start-up, the red error's stack trace names the service file. Fix that first: services after it in the start order won't have started.

Things most likely to need small fixes (written without Studio):
* NPC rig (`ModelFactory.createEnemy`): a legless R15-style Humanoid with `HipHeight` 0.6. If enemies sink, float or fall over, adjust `HipHeight` or root part size.
* Capsule carried above the head (WeldConstraint to HumanoidRootPart): check that it doesn't push the character.
* UI sizes on very small phones.
* Lab door pass-through for the owner (client sets `CanCollide = false` locally).

## 3. Manual test checklist

Mark each with ✅/❌ and write failures in TODO.md.

### Milestone 2–3: world and labs
- [ ] Hub, 12 labs, gate, forest, parkour, boss arena are generated.
- [ ] You spawn in your own lab; sign above shows your name; "YOUR LAB" marker is visible.
- [ ] With 2 players (Local Server): each gets a different lab.
- [ ] Player B can't enter A's closed lab (blocked by the door; if they glitch in, they're teleported out within ~1 s).
- [ ] A opens the door (prompt or `L`): B can enter. A closes it: B is ejected.
- [ ] A leaves: A's lab sign resets; a new player gets that lab.

### Milestone 4: capsules
- [ ] Capsules appear in the forest with rarity colours; never in the hub.
- [ ] Pick up (hold E / tap). Speed drops; HUD shows "Carrying"; capsule above head.
- [ ] Can't pick up a second capsule.
- [ ] Two players press the same capsule at the same time: only one gets it.
- [ ] `G` / DROP button drops it; you can't re-grab for 2 s; another player can.
- [ ] Die while carrying: capsule drops at death spot.
- [ ] Leave the game while carrying (Local Server: close a client): capsule drops at last position.
- [ ] Drop inside the hub (shouldn't be possible) / die in a safe zone: capsule moves to a forest spawn.
- [ ] Deposit at your own pad: storage +1. At someone else's pad: refused.
- [ ] Exit protection: first 10 s after leaving the hub you can't pick up.
- [ ] Use a speed exploit simulation (set WalkSpeed to 100 on the client via the command bar in the client window): capsule is dropped with "you moved too fast".
- [ ] Dropped capsules disappear after 180 s.

### Milestone 5: research and economy
- [ ] Deposited capsule starts researching (Lab panel shows timer).
- [ ] When done: mutant appears on a pedestal, notification, XP and coin bonus.
- [ ] Coins increase every second; leaderstats shows Coins and Level.
- [ ] Place/Store/Sell in the Mutants panel (only in safe zones).
- [ ] Upgrade scientist (cost deducted, stats rise). Hire scientist (max 3).
- [ ] Leave and rejoin (needs real DataStores or same Studio session isn't enough; see §4): research did not progress while offline, no duplicate mutants.

### Milestone 6: combat and PvP
- [ ] Both weapons work on PC (click) and mobile (tap); cooldown respected.
- [ ] Sludge Crawlers chase, attack, give XP/coins/loot; respawn.
- [ ] Rot King: slam warning disc appears 1.5 s before damage; defeat gives rewards to participants; drops 3 capsules.
- [ ] Below level 5: can't attack or be attacked by players (message shown).
- [ ] Set `GameConfig.Debug.StudioStartingLevel = 6`. Two players fight outside the hub: allowed if ratings are within 1.5×.
- [ ] Give one player Hazmat + upgrades (`StudioStartingCoins = 100000`): rating ratio blocks the attack unless the weaker player carries a capsule.
- [ ] After killing B, A can't attack B for 300 s; B is protected for 180 s (HUD countdown).
- [ ] Protected player picks up a capsule: becomes vulnerable.
- [ ] No damage in the hub.
- [ ] Armor can't be changed outside the hub or while in combat.
- [ ] Medkit/Serum work and respect cooldowns.

### Milestone 7: persistence
- [ ] Studio mock: data persists while the Studio session runs (rejoin within one Local Server session).
- [ ] Real DataStores (private published place, API access on, `UseMockInStudio = false`): coins/mutants persist across sessions.
- [ ] Join the same account in two servers quickly: second server waits/kicks instead of overwriting (session lock).
- [ ] Stop the server while players are in (Studio: stop the Local Server): Output shows saves completing.

## 4. Multiplayer testing in Studio
Test tab → Clients and Servers → Local Server, 2–4 players → Start. Use the server window's Output for server logs. Closing a client window simulates a disconnect.

## 5. Mobile testing
* Emulator: Test tab → Device → choose a phone. Check: buttons don't overlap the jump button or thumbstick, panels fit, prompts are tappable, weapons fire on tap.
* Real device: publish privately (File → Publish to Roblox, keep it private), open the experience from the Roblox app on your phone while logged in as the owner. Don't make it public.

## 6. Adding tests
Pure modules only: create `tests/<Name>.spec.luau` (copy an existing one) and add it to the list in `tests/run.luau`. Requires in tests use paths like `require("../src/shared/Logic/Name")`.
