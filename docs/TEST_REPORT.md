# Test report: feature/full-game-foundation

Environment: Linux container with no Roblox Studio and no live Roblox services. Everything below
marked RUN was executed in that environment on 2026-12-16 against the final commit of this branch.

## 1. Automated checks (RUN)
| Command | Result |
|---|---|
| `luau tests/run.luau` | **356 passed, 0 failed** (26 spec files) |
| `rojo sourcemap default.project.json -o sourcemap.json` then `luau-lsp analyze --definitions=<globalTypes.d.luau> --sourcemap=sourcemap.json --platform=roblox src` | **0 errors** |
| `stylua --check src tests tools` | clean |
| `rojo build default.project.json -o build/MutantHunters.rbxlx` | builds (proves the file layout, **not** gameplay) |
| `lune run tools/map_smoke_test.luau .` | 0 failures. Builds the generated world headlessly: 13 arenas, 9 guardians, 11 NPCs, 9 courses; enemy spawns T1 48 / T2 27 / T3 28 / T4 25; capsule spawns 37 / 29 / 29 / 28; 2 hidden sites in each of T2-T4 |
| `lune run tools/animator_smoke.luau .` | 84 rigs (28 species x 3 stages), 0 failures |
| `lune run tools/weapon_smoke.luau .` | 30 weapons built, 0 failures |
| `luau tools/economy_sim.luau` | tier times 4.0 / 5.7 / 10.4 / 24.8 h (cumulative 44.9 h); see BALANCING.md |
| `luau tools/arena_sim.luau` | 4000 bot matches, average 18.4 turns, 23.7% reach the turn limit; species 39.5-63.2%, roles 44.4-53.1% |
| `luau tools/balance_report.luau` | 0 elite-overlap violations |
| `selene src` | NOT RUN (needs network for its Roblox definitions) |

### What the unit tests cover
XP and level gates, tier unlocks, XP curve; stat and armor formulas; weapon and gear rules (overlap,
upgrade costs, protected selling, level/boss gates); capsule ledger (pickup, carry, drop, deposit,
duplicate and race cases, in-flight restore); carrier and team capacity, including downgrade;
rarity and loot table totals; mutant growth and evolution; research jobs; lab limits; enchantments;
quests (exactly-once claims, parkour validation); world layout (zones, gates, routes, nothing
inside reserved areas or terrain features); boss attack shapes, lane and gap safety, phases,
shields, co-op scaling; battle rules and rank maths (divisions, Dominion/Apex caps, seasons,
idempotent results, anti-farming); events (scheduling, tier choice, once-per-event claims);
tutorial and settings; monetization (receipt idempotency, boost caps, everything disabled without
ids); data migrations v1→v4, repair and sanitize; session lock rules (ProfileStore with MockStore);
rate limiter. Invalid payloads are tested where the rule lives in a pure module (settings, quest
actions, arena actions).

## 2. Studio checklist from the initial build

This list records the coverage still pending on December 16. For subsequent local runs see the [development log](../DEVELOPMENT_LOG.md), [arena tests](ARENA.md) and [remaining work](../TODO.md).

1. **Start-up**: press Play on an empty baseplate with the Rojo-synced project. Expect `Server started with 22 services`, `[MapBuilder]` with no problems, no red errors.
2. **First five minutes**: tutorial card shows objective 1; leave the hub; kill a Tier 1 creature; pick up a capsule (E); carry it home; deposit; research finishes; team the mutant (M). The tutorial advances each step.
3. **Combat**: melee and ranged on each weapon archetype (check how the weapon sits in the hand); enemies never hurt you in the hub; hazards warn, then damage.
4. **Bosses** (DEV panel → +XP to reach the level; defeat each previous boss): every attack's telegraph shows ≥ 1 s before damage; lanes and sweeps leave reachable safe areas; shields drop when the nodes die; adds vanish on boss reset or death; the boss bar shows phase and shield.
5. **Co-op** (Test → Clients and Servers → Local Server, 2 players): both hit a boss; the boss bar shows "Co-op health x1.6"; both get rewards; one player alone after the other leaves still finishes it.
6. **Death / recovery**: die while carrying; only you can pick up the recovery cache for 90 s.
7. **World routes**: walk every gate (T1→T2 east gate, T2→T3 ridge, T3 canyon bridges, T3→T4 summit trail, T4 terrace ramps). Locked tiers push you out.
8. **Events**: DEV panel → start each of the 5 events; the banner and TRACK work; Exiled Signal prompt; Toxic Night lighting returns to normal; rewards arrive once; nothing is left behind.
9. **Arena**: practice match end to end; 2-player ranked on a Local Server; forfeit; leave mid-match; RP changes once.
10. **UI on devices**: Device emulator with the smallest phone and a tablet in landscape. Every window (inventory, mutants, lab, journal, arena, settings, store, codex) fits, scrolls and closes; no overlap with the jump button.
11. **Persistence** (needs API access, STUDIO_SETUP.md §4): rejoin keeps coins, team, carried capsules, tutorial step and settings.
12. **Performance**: Local Server with 4-8 players; watch the server heartbeat and memory in the Developer Console while bosses, companions and events run.

## 3. NOT RUN — requires live services or dashboard setup
* Real DataStore saves with two servers (session lock steal / release).
* Arena leaderboard (OrderedDataStore) and cross-server matchmaking (disabled by design).
* Purchases: needs real product / pass ids on a published private place. Test the receipt flow with a Studio test purchase **only after** ids exist; until then every buy button says "Not available yet".
* 16-player stress test on a real server.

## 4. Known issues / risks (not verified bugs)
* Enemy silhouettes and Tier 2-4 terrain were placed from code only; expect offsets to tune.
* `EventService` changes `Lighting.ClockTime` for Toxic Night for everyone on the server (the event is server-wide), and restores it afterwards.
* Weapon hold angles may need flipping (`WeaponArt` TIP / `Tool.Grip`).
* Capsule Storm capsules are ordinary drops; if the world capsule cap is reached, some are not spawned (by design, logged nowhere).
