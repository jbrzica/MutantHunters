# Implementation status

Source of truth for progress. Legend:
* ✅ built and verified **outside Roblox** (unit tests / type check / build / headless Lune smoke test)
* 🟡 built; only partly verifiable here (it needs Studio, live services or a person to look at it)
* ⬜ not built
* ❌ blocked by something outside the repo (dashboard ids, live services)

**Campus update, 2026-12-17.** The campus and arena changes have been merged into `main`. See the [development log](../DEVELOPMENT_LOG.md) for the latest results and the [arena guide](ARENA.md) for screenshots and repeatable checks. The foundation checklist below includes earlier entries from the December 16 build.

## Build history

The original `feature/full-game-foundation` followed `feature/world-progression-v03` (b3f1454) and the v0.2 base (9c0a86b). The original checks used Luau CLI, Rojo 7.7.0, StyLua, luau-lsp, Lune 0.11 and an offline Python/PIL creature renderer. The December 17 checks added Roblox Studio on Windows, Selene and two simulated clients.

## Checklist
| Area | Feature | Status | Evidence / note |
|---|---|---|---|
| Rules | Open-world PvP removed (PvE only; arena is the only PvP) | ✅ | PvP code paths deleted; `CombatService` only damages players from enemies/hazards |
| Rules | Single stat formulas (HP 100+12(L-1), Defense mitigation, min 1 dmg) | ✅ | `CombatMath`, Gear.spec |
| Rules | Rarity 55/27/12/4.5/1.2/0.27/0.03, tier value x1/2.5/5/10 | ✅ | tests check totals |
| Data | Save schema v4 (carrier, team, mutant growth, materials, tutorial, settings, arena, purchases + Boosts) | ✅ | DataSchema.spec migrations v1→v4, idempotent, repair |
| Data | Session locking, autosave, `SaveNow` for receipts | 🟡 | logic tested with MockStore; real DataStores NOT RUN |
| Creatures | 28 original species, 3 stages, procedural models | ✅ | `creature_dump`, `animator_smoke` (84 rigs), gallery renders in `docs/gallery/` |
| Creatures | Procedural animation (idle/move/attack/hit/recall/reveal) | 🟡 | headless smoke only; motion quality needs eyes in Studio |
| Creatures | In-game developer gallery | ⬜ | the Codex index (3D preview, stage 1-3) covers most of it |
| Carrier | Capsule Carrier 1-10, owner-only 90 s recovery cache, in-flight persistence | 🟡 | ledger + CarrierLogic tests; pickup/despawn NOT RUN |
| Backpack | Mutant team 1-10 slots, validation, capacity downgrade | ✅ | TeamLogic tests |
| Companions | Server scheduler, roles, diminishing returns, client LOD | 🟡 | Companion.spec; deploy/recall NOT RUN |
| Mutants | Levels 1-20, evolution Lv8/Lv16 with catalysts | ✅ | MutantGrowth tests |
| Lab | Research, scientists, income, 90 min offline cap | 🟡 | tests; UI NOT RUN |
| Lab | Lab upgrade levels 1-4 | 🟡 | config + LabLogic exist, **disabled** (`LabConfig.UpgradesEnabled = false`) |
| Gear | 30 weapons, 15 armors, consumables, materials, upgrades, protected selling | ✅ | Gear.spec, overlap check 0 violations |
| Economy | Economy simulation tool, XP curve, BALANCING.md | ✅ | `tools/economy_sim.luau`: 4.0 / 9.7 / 20.1 / 44.9 h vs 4 / 10 / 21 / 46 h |
| World | Tier 1 regions, cave storyline, quests, parkour, eggs (v0.3) | 🟡 | World/Quest specs, map smoke; NOT RUN in Studio |
| World | Tiers 2-4 playable (regions, enemies, elites, guardians, 2 minibosses, boss, capsule sites, parkour, NPC quests) | 🟡 | Boss/World specs, map smoke (per-tier spawn counts); terrain walkability NOT RUN |
| World | Gates from every direction (zone ejection) | ✅ | World.spec route chain; physical gates NOT RUN |
| World | Hazards with warning phase | 🟡 | WorldLogic tests; damage in play NOT RUN |
| World | Zone atmosphere (local Atmosphere + colour grading per zone) | 🟡 | type-checked; looks NOT RUN |
| World | Authored (hand-built) map | ⬜ | generated greybox only; MAP_BUILDING_GUIDE.md explains how to author |
| Enemies | Melee / Charger / Ranged / Node behaviours, silhouettes per Look | 🟡 | config tests; AI and visuals NOT RUN |
| Bosses | Brambleback Warden, Furnace Maw, Prism Revenant, ZERO Designate with telegraphed mechanics, phases, shields, adds | 🟡 | BossLogic tests (shapes, lanes, gaps, phases, shields); fights NOT RUN |
| Co-op | Capped boss HP scaling, contribution-based individual loot | 🟡 | BossLogic co-op tests; live NOT RUN |
| Arena | BattleLogic, RankLogic, seasons, titles, idempotent results | ✅ | Arena.spec, `arena_sim` (4000 bot matches: species 39.5-63.2%, roles 44.4-53.1%) |
| Arena | Practice bot, same-server ranked, leaderboard write | 🟡 | Completed practice and ranked disconnect tests with simulated clients. Live leaderboard writes remain untested. |
| Arena | Cross-server queue (MemoryStore + Teleport) | ❌ | designed, **disabled** (`ArenaConfig.CrossServerEnabled = false`), docs/ARENA.md |
| Arena | Leaderboard view in the UI | ⬜ | server reads and caches the top 300; no client screen yet |
| Events | 5 server events, once-per-event rewards, cleanup | 🟡 | Event.spec; run them with the Studio DEV panel |
| Monetization | Products/passes, idempotent receipts, save-before-grant, boosts | 🟡 | Meta.spec (mock receipts, duplicates, caps); **disabled**: no ids |
| Monetization | Real product / pass ids | ❌ | owners must create them in the Creator Dashboard (STUDIO_SETUP.md) |
| Monetization | Pass perk visuals (agent badge, lab decor) | ⬜ | perks only set an attribute |
| Tutorial | Persistent, skippable, 6 objectives | 🟡 | Meta.spec; UI NOT RUN |
| UI | Theme (slate / teal / amber), window kit, disabled states | 🟡 | applies to every screen via UIKit colours; looks NOT RUN |
| UI | HUD, inventory/shop, mutants/team, lab, journal, arena, boss bar, event banner, settings, store, codex (index + map) | 🟡 | Checked the core panels and battle screen in Studio on simulated phones. Physical phones remain untested. |
| UI | Sound and music | ⬜ | no audio assets (no fake ids); the volume settings drive SoundGroups for future sounds |
| Dev | Studio-only dev panel (events, mock purchases, coins, XP) | 🟡 | gated by Studio **and** mock data store |
| Endgame | Achievements, non-arena leaderboards, timed challenges | ⬜ | not built |
| Docs | GAME_DESIGN, BALANCING, ASSET_CATALOG, TEST_REPORT, STUDIO_SETUP, MORNING_HANDOFF | ✅ | this commit |

## Verification log
| Date | What ran | Result |
|---|---|---|
| 2026-12-16 | `luau tests/run.luau` | 356 passed, 0 failed |
| 2026-12-16 | `luau-lsp analyze` (Roblox definitions, sourcemap) | 0 errors |
| 2026-12-16 | `stylua --check src tests tools` | clean |
| 2026-12-16 | `rojo build default.project.json -o build/MutantHunters.rbxlx` | OK |
| 2026-12-16 | Lune `map_smoke_test` / `animator_smoke` / `weapon_smoke` | 0 / 0 / 0 failures |
| 2026-12-16 | `economy_sim`, `arena_sim`, `balance_report` | ran; numbers in BALANCING.md and docs/ARENA.md |
| 2026-12-17 | Luau CLI | 377 passed, 0 failed |
| 2026-12-17 | Roblox Studio with mock profiles | 15 campus checks, two ranked disconnect scenarios and 252 camera framing checks passed |
