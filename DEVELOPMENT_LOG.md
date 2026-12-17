# Development log

Newest entries at the top. Record **what changed, why, and how it was verified**.

## 2026-12-17 — Arena controls, model framing and ranked disconnects

- In two local ranked trials the remaining player got a win, while the departing player had zero losses at profile release. Two removal callbacks could finish the match in either order. The profile release signal now settles the result with the departing profile before saving. A lost connection before the first turn resolves aborts the match. A later exit counts as a forfeit. The result retains the rival name and reports the actual RP delta after applying the rank floor. Mock servers skip external season leaderboard reads and writes.
- On the iPhone 7 simulator the new battle panel has 40-pixel move and reserve controls clear of the joystick and jump button. The center shows both active creatures, flanked by team health and energy. The turn log scrolls. Forfeiting requires a second press within three seconds. The camera fits visible part corners in both the arena and the codex.
- Played a 25-turn practice match through the UI, switched creatures and confirmed zero ranked matches and zero RP. Verified a separate deliberate forfeit. In solo Studio Play, tools/studio_preview_check.luau tested 28 species at three stages in three aspect ratios, 252 checks in all.
- Both modes of tools/studio_arena_check.luau passed on a local Studio server with two simulated players. The early leave produced no result or RP. After a resolved turn the winner gained 45 RP once and the departing profile registered one loss before save. A stale input left the next turn unlocked. The existing two-player campus test passed all 15 checks. A separate local service harness reloaded 12 mock pairs across both sides and three initial rating values.
- 377 CLI tests passed alongside Selene, type analysis, formatting checks for the changed files and a Rojo build. No live leaderboard or account data was used.

## 2026-12-17 — Phone controls and field guide

- The iPhone 7 preset clipped three of four store descriptions. The new grid fits four cards with scroll fallback and keeps all four purchase controls disabled. Settings now has separate level bars and 38-pixel main controls at 666 × 374. The help explains where to change wind and water volume. Switching between desktop and touch updates hints in the menu, hotbar, carry panel and help.
- Enlarged journal tabs, codex stage selectors and inventory panels. Switched among all journal tabs and the four-tier map. A local fixture revealed Voltkit and changed the index from 0/24 to 1/24. Previewed all three stages. Checked the default Gear, Mutants, Lab and Shop pages. No text overflow was reported on these views.
- A fresh mock session showed step 1. Entering Tier 1 advanced the guide to step 2. Simulated taps skipped and restarted the guide. Effects changed from 80% to 70% in the sound group and server record. A simulated ranged hit produced a beam and flash, then only a beam under reduced motion. Settings survived a respawn. A new ProfileStore test covers skip, restart, progress and settings across three mock loads. Live DataStores were not used.
- Verified 373 CLI tests, Selene, Luau type analysis, a Rojo build and 15 checks using a Studio test server with two simulated players.

## 2026-12-17 — World events and objective tracking

- In Studio the 108-second Toxic Night previously required 120 seconds of outdoor activity. Capsule Storm used its live interval of 60 seconds during a 72-second run and only emitted two of four waves. EventLogic now snapshots duration and time goals when an event begins, and schedules each wave from the start time. Live timings and rewards are unchanged. Timed goals and elite placement exclude the caves, including 17 underground Tier 1 enemy markers.
- The banner now displays server-counted time. TRACK follows a remaining storm capsule or living outbreak elite. Tracking uses the original drop part, which is destroyed on pickup. Repeated signal interactions are ignored after a successful claim. The Studio event queue also rejects a second request or a locked event.
- Started all five events through Settings → DEV across local mock sessions. Checked TRACK and the time counter on the iPhone 7 simulator. Observed four waves of four capsules each, collected a marked capsule with E and saw the marker move. A full Studio Toxic Night paid out once and restored the clock from 0.5 to 13.75. Its progress stayed at 46 seconds while in Cave 1. Timed event goals in Studio are 18 and 36 seconds. A separate interrupted storm awarded nothing in the Hub and did not spawn its next wave.
- Used synthetic combat service damage to test outbreak and breach credit. The four outbreak markers decreased to three, then zero. The breach ended after one defeat. Held E twice at the Tier 2 signal, confirmed one find and a single payout. Shortened the end timers of the outbreak and signal after qualifying to test cleanup. Event models, progress and banner attributes cleared. World capsules still use their normal independent lifetime.
- Added five CLI regression tests. All 372 passed with Selene, Luau LSP, formatting and a Rojo build. Repeated the 15-check two-client session successfully.

## 2026-12-17 — Hunter equipment and grips

- The machete pointed into the ground in Studio and its pommel floated above the hand. Aligned the melee heads, end caps and claw grips, added separate silhouettes for the six tool families and fitted the Spore Blaster to the glove. The hotbar now previews melee and ranged tips in the same direction. Added hand shells, strap details and chest vents. No damage, ability, ownership or economy changes.
- In an idle R15 Play session the client equipped all 30 temporary tools with no weapon IDs. The new Studio check verified hand distance and direction, blade and maul cap placement, welds and physics flags on 365 parts. Checked 98 outfit parts for welds and physics flags. Switched the real starter pair using 1 and 2, inspected their models and confirmed both previews. Other avatar proportions, R6 and combat animation timing need separate coverage.
- All 367 CLI tests, 15 two-client checks, Selene, Luau LSP, formatting and Rojo build passed. Also ran Selene and Luau LSP on the Studio check.

## 2026-12-17 — Campus arrival and outfitter

- The opening path now has two hand-shaped branches, layered foliage, blossoms, stone and a short guardrail. Raised the sun and warmed the paving to bring the hunter out of shadow. Added the outfitter, stock cases, a helix on the institute sign and windows on the ridge refinery. The original shop counter, prompt and routes stay in place.
- The initial shoulder view adapts to Studio resizing during startup and lets the default camera resume on movement, zoom, camera change or reduced motion. In Play, the field of view went from 61° at 1736 × 764 to 70° at the simulated iPhone 17 Pro size and back. Pressing W restored 70° and a zero camera offset. In a separate fresh session, zooming in with the wheel did the same. Pressing E by the outfitter opened a panel. The README image is a Studio Play capture with the HUD hidden.
- Checked all 38 campus routes. After 16,313 seconds in one mock session, the server still had 150 of 150 enemies and 16 labs, with no active event models and daytime lighting restored. A fresh solo session also had all 150 enemies. Passed all 15 two-client checks, 367 CLI tests, Selene, Luau LSP and a Rojo build.

## 2026-12-17 — Studio survey controls

- Two optional actions in Settings → DEV use the existing server-validated Studio and mock-store guard. The movement toggle remembers each character's jump settings. Switching it off reapplies normal equipment and carry bonuses. Test map access uses the level and biome services and updates only the in-memory story data.
- Checked all 367 CLI tests, Selene, Luau LSP and a Rojo build. Clicked both buttons in Studio. The server reported speed 192, jump power 210, level 40 and all tiers open. Respawning kept the test movement. Toggling off restored speed 16 and jump power 50. A new Play session was level 1 with only Tier 1 accessible and no shortcuts. All 150 enemies were present.

## 2026-12-17 — Wild encounter art and missing enemies

- In a solo Studio session, 33 of 150 enemy models lost their physical parts. The former -100 destruction plane intersected the lower cave levels. Lowering it alone left some surface enemies under the map. The exported place now uses -320. Ground-level forest enemies in the generated map start above the rounded terrain before settling. Their home markers, combat rules and rewards are unchanged.
- Added a server-side population check in `tools/studio_wildlife_check.luau`. The new Rojo build reported 150 models out of 150 expected, 24 forest inhabitants on the surface, and the Exiled Warden at the bottom of the cave system. A second check after travel found zero missing roots.
- Added four custom field forms, including a slime and a rat. The other mobile enemies and bosses use the existing creature rigs with regional tints. The forest boss has extra growths on the shell and claws. The client draws up to ten nearby rigs, prioritizes bosses, limits animation detail by range and restores the proxy when a rig retires. Three objective types keep their original art.
- Ran 367 CLI tests, Selene and Luau LSP, then built the place with Rojo. In Studio, built and posed all 46 field profiles and checked 2,465 parts for collision, touch and query flags. Verified the shield stayed visible while the proxy was hidden. Moving away restored the original body. With 16 temporary local copies, only 10 detailed rigs were active. All 10 masked late-arriving decoration parts. Removing tags restored all 16 base models and the local count returned to baseline. Repeated the 15-check two-client test successfully.

## 2026-12-17 — Two-client integration check

- Added `tools/studio_duo_check.luau` outside the Rojo tree. The Studio-only launcher checks for a local place and an idle simulator, installs temporary probes and removes them after the test. The server requires the in-memory store.
- Ran the formatted launcher against the Expedition build with two Studio clients. All 15 checks passed. Both clients loaded a HUD, spawned separately and received distinct profiles and labs. An owner opened and closed the door from the client. The visitor was ejected when locked, admitted while open and removed on closing. On disconnect the owner's lab was released without disturbing the other lab.
- Used synthetic server damage on the Tier 1 boss. Two active contributors increased health by 60 percent with the same remaining health fraction. Both received a single kill, coins and a boss flag. The next tier still required the minimum level. This does not measure manual input, dodging or encounter balance.

## 2026-12-17 — Expedition environments and research feedback

- Added local lab interiors, capped at two nearby labs with separate entry and exit distances. A challenger needs a three-stud advantage to replace a visible lab. Fixed collisions between generated specimen positions and the bench footprint. Authored placements are unchanged.
- Bench lights and samples reflect server research state. Details unload away from the lab. Shortened label range and added interior wall panels. The last Play session populated all eight slots with synthetic finished research. A spatial check found canopy overlap in eight rooms before trimming and zero afterwards.
- Added layered foliage, a stepped waterfall, the north mill facade, canyon shards and a polar observatory. Local weather respects reduced motion and effects volume. Added details to the hunter, Voltkit and Cinderjaw. Display animals glance toward nearby players.
- Ran 364 CLI tests, including four distance selection tests and a layout test. Full source passed Selene and Luau LSP. Rojo built the place. The arena simulation ran 4,000 deterministic bot matches. Economy simulation estimated 4.0, 5.7, 10.4 and 24.8 hours per tier under its assumptions.
- In Studio solo Play, checked all 38 routes without jumping, 16 labs and 84 species-stage builds. Observed one set of 11 glass tubes in the lab and none in the forest. Both local audio files loaded. Mock profile checks covered overspend and negative spend rejection, equal credit and debit, zero damage at the hub, 4 damage in the field, a rare sample, one completed research job with placement and subsequent income. Verified Tier 2 was gated at the start and all four tiers opened after injecting level and boss progress.
- Used the Studio iPhone 17 Pro and iPhone 7 profiles. The small HUD clipped the maximum-level label. The shorter text was retested at 666 × 374 with no overflowing HUD text. These are simulated views. Open items include live co-op and the existing Studio warning for asset 203785492.
- The README screenshot is a Studio capture with the HUD hidden and the lab sign anonymized.

## 2026-12-16 — Terraced research campus

### What changed
* Extended the existing generated map on `feature/hub-visual-overhaul`. No save migration, new dependencies or paid assets. Kept the gameplay services, zone unlock checks, lab ownership and five interactive counters.
* The generated arrival is on the promenade. A brief shoulder view frames the animated helix, first lab and arena. Respawns use the assigned lab. The owner marker and local door now find labs in `Runtime.PlayerBases`.
* Added the southern gardens, a westbound radio trail, three forest approaches, and ascending terrain with adapted landmarks, canyons, routes, hazards and parkour. The decorative horizon echoes the concept, while the actual industrial region remains east and the crystal region west.
* Added field-suit cosmetics, a new Spore Blaster appearance, six lab displays, two animated specimens, a five-slot HUD, MENU, and a compact RANKS panel sorted by level on the current server. The arena leaderboard is independent.
* Project assets are generated from the source at Play. The default place opens with a bare edit view. A pre-existing authored World still takes priority in Auto mode.

### Checks performed
* 359 Luau tests passed. Luau LSP analysis of src returned no errors. Selene and StyLua checked the changed gameplay sources.
* Opened the Rojo export in desktop Studio and used MCP in solo Play with MockStore. The 22 services started. Counted 16 complete labs, 5 station markers, 8 display anchors, 128 enemy and 129 capsule spawn markers.
* Ran `tools/studio_campus_check.luau` in the server context. All 38 routes succeeded with a 2-stud radius, 5-stud high agent and jumping disabled. Also sampled Terrain on 14 paths and fixed overhanging rock at both canyon exits. A route result measures geometry only.
* Clicked MENU, RANKS, close, and slot two to equip and unequip. Activated the arena prompt and observed the arena panel. Verified the camera offset resets, the owner door is passable, death respawns the player at the lab, and ReducedMotion pauses the helix.
* Built and posed all 84 species-stage combinations in Studio, checked cosmetic collision flags and inspected real screenshots. Observed the 70-part field outfit on R15. A synthetic classic rig passed a repeat-fit and weld check. No full R6 playthrough.
* The isolated MCP module context could not read the running MapService cache. Counts above were measured directly from live tagged instances. The Studio log also reports a content type mismatch for asset 203785492 during startup. The literal ID is absent from the source and the exported place.
* Open checks include multiplayer ownership, a complete progression playthrough, phones, gamepads and performance at capacity. No live data, upload or publishing. The optional Lune smoke suite was not run.

## 2026-12-16: Final design, Stage H: codex, zone atmosphere, final docs and morning handoff
Last stage of the FINAL MASTER PROMPT run. Start with docs/MORNING_HANDOFF.md.

### Built
* `CodexController` (I key, CODEX button): **Index** tab shows every discovered species as a 3D
  preview of the real `CreatureFactory` model with Stage 1/2/3 buttons; undiscovered species are a
  black silhouette with "???", undiscovered Exiled species are hidden. **Map** tab shows one card per
  tier (level range, open/locked reason, boss name, "you are here").
* `BiomeConfig.Atmosphere` + `AtmosphereController`: a local Atmosphere and colour grading per zone,
  tweened over 2 s (instant with Reduced motion). It does nothing if the place already has its own
  Atmosphere, so an authored map keeps its look.
* Help text in Settings lists every key binding.
* Docs: GAME_DESIGN.md rewritten for the final design; new docs/IMPLEMENTATION_STATUS.md,
  docs/ASSET_CATALOG.md, docs/TEST_REPORT.md, docs/STUDIO_SETUP.md, docs/MORNING_HANDOFF.md; README
  updated (PvE, keys, configs, test count, build path).

### Verified (outside Roblox only)
* `luau tests/run.luau`: 356 passed, 0 failed. luau-lsp: 0 errors. `stylua --check`: clean.
  `rojo build`: OK. Lune map / animator / weapon smoke tests: 0 failures. No `rbxassetid` in `src`.
* The codex and atmosphere were type-checked only. **NOT RUN — requires Roblox Studio.**

## 2026-12-16: Final design, Stage G: server events, disabled monetization, tutorial, settings, UI theme

Branch `feature/full-game-foundation`. Not merged, no PR.

### Server events (`EventConfig`, `EventLogic` (pure), `EventService`, `EventController`)
* One event at a time, every 15-25 min (first one ~8 min after start; Studio runs use x0.1 delays so a full cycle can be watched). Each event is announced 45 s ahead, picks a tier that at least one player on the server can enter (weighted by how many can), and cleans up everything it created when it ends, even with no participants.
* **Mutation Outbreak**: the tier's elites spawn at 4 enemy spawn points for 5 min. **Containment Breach**: one of the tier's minibosses at a random spot, a co-op fight that ends when it falls. **Capsule Storm**: 4 waves of 4 capsules with the `LootTables.Event` weights (no paid odds). **Exiled Signal** (tier 2+ only): a beacon to search for, with a hold prompt that the server checks for distance and zone. **Toxic Night**: night lighting and x1.5 hazard damage in one tier.
* Participation (kills of event enemies, seconds spent in the event tier, or finding the signal) is tracked per event instance. The reward (coins and XP x tier value, plus the tier material) is claimed exactly once per player per event (`EventLogic.claim`, then a grant with no yield).
* `EnemyService:SpawnEventEnemy / ClearEvent / SetHazardScale`. Event enemies never respawn, and `EnemyKilled` carries the event tag.
* Client: a non-blocking banner (top-right) with a countdown and a TRACK toggle (compass direction and distance). It only reads the attributes on `Workspace.Runtime.Events`.

### Monetization: built, but disabled (`MonetizationConfig`, `MonetizationLogic` (pure), `MonetizationService`)
* Every product and pass `Id` is nil, so nothing can be bought or granted, the store shows "Not available yet", and `ProcessReceipt` answers NotProcessedYet for every receipt. No made-up ids.
* Ready for real ids: 2 boosts (2x XP / 1.5x coins for 30 min, extended up to 6 h, never stacked; coin boosts only multiply kills, quests and events, never selling or lab income), and 2 cosmetic passes (their perks only set an attribute, and no visuals are built yet).
* Receipt flow: grant and record the receipt with no yield in between, then save (`PlayerDataService:SaveNow`), and report PurchaseGranted only after the save succeeds. Receipts are idempotent and receipts older than 60 days are pruned. Data: `Purchases.Boosts` was added to the unreleased v4 shape (default, reconcile and sanitize, with a test).
* Dev tools (`DevService`, the dev panel): Studio only **and** only on the in-memory mock store. They offer start event, `[TEST]` mock purchases, coins and XP. Ordinary players never see the panel.

### Tutorial and settings (`TutorialConfig`, `TutorialLogic`, `SettingsLogic` (pure), `PlayerMetaService`, `MetaController`)
* 6 objectives (leave the hub, first kill, first capsule deposited, team a mutant, meet an NPC, level 3). They are evaluated on the server from saved data and the live zone, saved in `data.Tutorial`, and can be skipped or restarted. There are no rewards, so they cannot be farmed.
* Settings: reduced motion (drops the hit flash), and music / effects volume on the SoundGroups "Music" / "Effects". There are no sounds yet, and the panel says so. The server stores only known keys, type-checked and clamped. O key or the SETTINGS button; a short help text.
* UI theme: UIKit colours are now dark slate, warm text, teal accent and amber warnings. The old key names are kept, so every screen picks up the theme. New `UIKit.window` (titled panel with an accent bar and close button), `UIKit.stroke`, `UIKit.setEnabled` (disabled state with a reason), and `UIKit.Fonts`.

### Verified (outside Roblox only)
* `luau tests/run.luau`: **356 passed, 0 failed** (new: Event.spec, Meta.spec; DataSchema.spec covers Boosts).
* `luau-lsp analyze` (Roblox definitions): 0 errors. `stylua --check`: clean. `rojo build`: OK. Lune map / animator / weapon smoke tests: 0 failures.
* **NOT RUN, requires Roblox Studio**: every event end to end (spawns, beacons, lighting restore, rewards), the receipt flow (needs real product ids on a published place), the tutorial tracker, the settings and store windows on phone layouts, and the dev panel.

## 2026-12-16: Final design, Stage E: tiers 2-4, enemy behaviours, the four bosses

Branch `feature/full-game-foundation`. Not merged, no PR.

### World (generated map)
* `server/World/TierWorld.luau` builds Toxic Wasteland (T2, east), Crystal Expanse (T3, west, two canyons with bridges) and Forbidden Summit (T4, north mesa on three terraces at y 80 / 100 / 120), plus the T2->T3 ridge and the T3->T4 summit trail. The terrain is greybox, made only from Terrain fills and Parts at runtime in `Workspace.Runtime`.
* `WorldGenerator.buildGameplay` now places markers for every tier: 13 boss arenas, guardians, enemy groups, capsule regions, 6 hidden ("lucky") capsule sites, 3 field-research NPC camps and quest objects. Gates (`buildConnections`) are force fields that are solid only for players who may not pass. The zone ejection in `ProgressionService` still enforces the gates server-side.
* 13 environmental hazards (`WorldConfig.Hazards`): acid pools, vent pulses, crystal and frost pulses, with a visible warning phase before damage (`WorldLogic.hazardPhase / inHazard`, ticked every 0.5 s on the server).

### Enemies and bosses
* T2-T4 each have 3 ordinary archetypes (Melee, Charger, Ranged), an elite, a capsule guardian, 2 minibosses and a main boss (`CombatConfig`, real stats instead of T1 scaling). New behaviours in `EnemyService`: **Charger** (telegraphed dash), **Ranged** (telegraphed shot that needs line of sight; keeps its distance), **Node** (shield pylons).
* Bosses use a data-driven attack rotation (`BossLogic`, pure and tested): Slam, Rush, Cone, Lanes (safe lanes are never adjacent), Beam, Burst, Sweep (always has gaps) and Adds. Each attack shows a telegraph (`server/World/Telegraph.luau`) for at least 1 s before damage. Phases unlock attacks and speed them up.
  * **Brambleback Warden** (T1, id `Tier1Boss` kept): slam, rush with a recovery window, sprout adds, and a heartwood shield at 60% / 30% (destroy 2 nodes; the boss takes 15% damage until then).
  * **Furnace Maw** (T2): cone, vent lanes, slam, adds in phase 2.
  * **Prism Revenant** (T3): hovers, beam, burst, rotating prism-core shields at 75 / 50 / 25%.
  * **ZERO Designate** (T4): 3 phases, sweeps with gaps, lanes, rush, phase-target shields at 66% / 33%.
* Adds and shield nodes give no rewards, never respawn and are removed on boss death or reset.
* **Co-op scaling**: boss max HP x(1 + 0.6 per extra active contributor), at most 5 counted. It is rescanned every 2 s and keeps the HP fraction. Participation for loot uses the unscaled HP, so a group is not punished.
* `CombatService:DamageEnemy` respects a `DamageTaken` model attribute (shields, recovery windows).
* `ModelFactory.createEnemy` gives every `Look` its own primitive silhouette (Crawler, Quadruped, Spitter, Brute, Floater, Sentinel, Crystal, Warden, Reptile, Revenant, Apex). The Body ball stays the only hitbox; decorations are massless and do not collide or block raycasts.
* `client/Controllers/BossBarController.luau`: a boss bar for the nearest boss within 140 studs (HP, phase x/y, shield state, co-op multiplier). It only reads.

### Quests, loot, economy
* Chapter CH5 "Field Reports": 3 NPCs and 9 quests (3 per tier), including one parkour climb per tier (`CaveConfig.SurfaceCourses`) and a boss kill per tier. New tier loot materials, boss trophies and relics in `EconomyConfig.LootItems`; enchantment drop entries for every new enemy and boss.
* `tools/economy_sim.luau` now uses the real T2-T4 enemies, skips adds and nodes, and places quests without a `Tier` field by their required level. Cumulative progression: 4.0 / 9.7 / 20.1 / 44.9 h (targets 4 / 10 / 21 / 46). See BALANCING.md.

### Verified (outside Roblox only)
* `luau tests/run.luau`: **331 passed, 0 failed** (new: Boss.spec; World/ProgressionTiers/Quest specs extended for tiers 2-4).
* `luau-lsp analyze` (Roblox definitions): 0 errors. `stylua --check`: clean. `rojo build`: OK.
* Lune: `tools/map_smoke_test.luau` 0 failures (per tier: >=25 enemy spawns, >=28 capsule spawns, 2 lucky sites for T2+; 13 arenas, 9 guardians, 11 NPCs, 9 courses). `tools/animator_smoke.luau` 84 rigs, 0 failures. `tools/weapon_smoke.luau` 30 weapons, 0 failures.
* `luau tools/economy_sim.luau`, `luau tools/arena_sim.luau`, `luau tools/balance_report.luau`.
* **NOT RUN, requires Roblox Studio**: everything that moves. This covers boss attacks and telegraph timing, charger dashes and ranged line of sight in real terrain, hazard damage, shield nodes and the ForceField bubble, co-op rescaling, the enemy silhouettes (the offsets were checked by reading the code only), the boss bar, the generated terrain of tiers 2-4 (walkability of ramps, the canyon bridges, the summit trail), and gate force fields.

## 2026-12-16: Final design, Stages C, F and D: companions, ranked arena, gear catalog and economy retune

Branch `feature/full-game-foundation`. Not merged, no PR.

### Stage C: mutant team in combat, evolution, lab income
* `CompanionService` deploys the backpack team when PvE combat starts and recalls it when combat ends or the hunter enters parkour. One 0.5 s server loop serves all players (nearest enemy, damage through `CombatService:DamageEnemy`, heal pulses, tank guard, support boost). Contributions have diminishing returns (`CompanionLogic`, 0.82^k) so 10 slots are not 10x damage; role diversity adds up to +20%.
* Client: `CompanionController` renders the team locally (LOD caps, formation behind the hunter); `Shared/Art/CreatureAnimator` animates the procedural creatures (attack/hit/reveal/recall clips via `workspace:BulkMoveTo`).
* Team UI (team/unteam, train, evolve, favourite, sell), evolution catalysts (`MaterialConfig`: Adaptation Gel, Apex Core), offline lab income capped at 90 min.

### Stage F: ranked 1v1 mutant arena (the only PvP)
* Pure rules: `BattleLogic` (3 mutants per side, normalized role stats, energy 3/+1/max 5, affinity x1.2/x0.85, 25-turn limit) and `RankLogic` (Iron..Titanium IV-I, Overlord, Dominion/Apex caps, hidden MMR, RP clamps, Gold floor, anti-farm, 8-week seasons, exactly-once results). `tools/arena_sim.luau` balance run: species win rates 39-63%.
* `ArenaService`: practice vs bot, same-server ranked queue, turn deadlines, forfeit/abort on leave, BindToClose aborts, season roll and title claims, OrderedDataStore leaderboard. **Cross-server matchmaking is not implemented** (`CrossServerEnabled = false`), see docs/ARENA.md.
* `ArenaController` (K key / HUD button): lobby with team picker (owned, discovered, loaners), queue, battle screen (viewport, HP, energy, timer, moves, switches, log), result screen.

### Stage D: gear catalog and economy retune
* **30 weapons** (`CombatConfig.Weapons`): Blade / Striker / Maul and Rapid / Bolter / Launcher in every tier plus elite overflow items; levels 1-5 (+15%), upgrades to level 3+ need the tier's material (Bark Resin, Slag Plate, Prism Shard, Zero Isotope, dropped by that tier's enemies). Two weapon slots (`Equipment.EquippedMelee/EquippedRanged`, unreleased v4 shape, repaired by `GearLogic.repair`).
* **15 armors**: Light / Balanced / Heavy per tier + elites, Defense with `damage x 100 / (100 + Defense)`, armor speed bonus/penalty, 80% total reduction cap, minimum 1 damage, whole-number damage.
* **Consumables**: Field/Nano Medkit, Adrenal Shot (+15% damage) and Shell Tonic (+10% reduction) boosts (PvE only, server attributes).
* `GearLogic` (pure): level + boss gates, upgrade cost, sell rules (starter and equipped gear protected), slot validation, load repair (old level-10 weapons clamped to 5 with a coin refund).
* Shop UI: tier filter, DPS/HP comparison against the equipped item, lock reasons, two-click sell confirm. `Shared/Art/WeaponArt` gives every archetype its own silhouette.
* **Economy retune** driven by the new `tools/economy_sim.luau` (see BALANCING.md): lab income cut ~60x and compressed, mutation multipliers 1-3, saved mutants resynced on load, T1 enemy coins 10-30 and HP x2.5, player HP +12/level, XP curve calibrated so tiers take 4 / 6 / 11 / 25 h, T3/T4 prices x0.3 / x0.18.

### Verified (outside Roblox only)
* `luau tests/run.luau`: **303 passed, 0 failed** (new: Arena.spec, Companion.spec, Gear.spec).
* `luau-lsp analyze` (Roblox definitions): 0 errors. `stylua --check`: clean. `rojo build`: OK.
* Lune: `tools/map_smoke_test.luau` 0 failures, `tools/animator_smoke.luau` 84 rigs 0 failures, `tools/weapon_smoke.luau` 30 weapons 0 failures.
* `luau tools/economy_sim.luau`, `luau tools/arena_sim.luau`, `luau tools/balance_report.luau` (0 overlap violations).
* **NOT RUN, requires Roblox Studio**: companion deploy/recall and animation, arena remotes/UI/leaderboard/leave paths, weapon hold angle (`WeaponArt` TIP/Grip), equip/sell flows, boosts, armor speed, all kill times in live play.

## 2026-12-16: Final design, Stage A: PvE-only world, data v4, capsule carrier, mutant team

Branch `feature/full-game-foundation` (from v0.3 `b3f1454`). Implements the final master prompt, which replaces older design decisions. Not merged, no PR.

### Changed
* **Open-world PvP removed.** `PvPService`, `PvPRules`, `PvPConfig`, `CapsuleLossPolicy` and their tests are deleted. `CombatStateService` keeps only PvE combat state (combat tag 8 s, boss 20 s, `CombatStarted`/`CombatEnded` signals for future companion deploy/recall, `CombatStatus` HUD text). Player hits are ignored by `CombatService`. The only PvP will be the ranked mutant arena (Stage F).
* **Capsule Carrier** (`CarrierLogic`, `EquipmentConfig.Carriers`): capsules are carried by the carrier (starts at 1 slot, 10 carriers up to 10 slots, same tier ranges as backpacks). The **backpack is now the mutant team** (`TeamLogic`, `data.Team`, `SetTeam` remote; lab-placed mutants cannot be in the team).
* **Death never loses capsules to other players**: all carried capsules drop as an owner-only recovery cache for 90 s, then despawn. A voluntary drop is reserved for its owner for 90 s, then public.
* **In-flight persistence**: every carried capsule is mirrored in `data.Carrier.InFlight` in the same step as the ledger change; disconnect keeps them (`Ledger.releaseCarried`), the next join restores them (`Ledger.restoreCarried`, ids are never created twice).
* **Rarity table** 55/27/12/4.5/1.2/0.27/0.03 and final colours; Tier 2 value multiplier 2.5; backpack prices to the final economy ranges.
* **Data v4** (`DataSchema` migration 3→4, `LoadPipeline`): carriers granted from owned backpacks (old capsule capacity is kept), species ids for old mutants, index remap, mutant level/xp/stage/favorite, materials, tutorial, settings, arena and purchase records. `tests/DataSchema.spec` runs the real `LoadPipeline`.
* **Mutant growth** (`MutantGrowth`): levels 1-20, evolution at Lv8/Lv16 with catalysts and coins, income/power multipliers.

### Verified (outside Roblox only)
* `luau tests/run.luau`: **246 passed, 0 failed** (PvP tests removed, v4 and ledger tests added).
* `luau-lsp analyze` (Roblox definitions): 0 errors. `stylua`: clean. `rojo build`: OK. `lune run tools/map_smoke_test.luau .`: 0 failures. `lune run tools/creature_dump.luau`: 0 problems.
* **NOT RUN, requires Roblox Studio**: recovery cache pickup/despawn, disconnect/rejoin restore, the order of `CharacterRemoving` vs `PlayerRemoving` on leave (guarded with `IsDescendantOf(Players)`), HUD text.

## 2026-12-15: v0.3 world progression update (16 players, world graph, regions, cave storyline)

Branch `feature/world-progression-v03`, created from the v0.2 branch `claude/friendly-cray-85b282` at commit **`9c0a86b`**. It is a **stacked** branch: its PR targets the v0.2 branch and must be merged only **after** v0.2 (PR #1). Neither PR was merged by the agent; `main` is untouched.

### Built
* **16-player servers**: `MapLayout.MaxPlayers = 16`, 16 lab plots around the hub plaza, `LabLogic.pickFreeLab` (lowest free lab, reuse after leave; a 17th player gets a message and no lab). Max Players must still be set in the Creator Dashboard.
* **World graph** (`WorldConfig`, `WorldLogic`): hub in the middle with 4 exits, Tier 1 ring around it, Tier 2 east, Tier 3 west, Tier 4 north/high (T2-T4 built closed), named connections and routes, every route checks level + previous boss, 4 empty reserved areas.
* **Difficulty regions** A/B/C in Tier 1 with region scaling applied once at spawn, per-region enemy groups, capsule rarity tables per region and source (`LootTables`), guardians with a 30 s reserved capsule for fighters, the Spore Matriarch mini-boss, boss phase 2 and 12 s reset, enemy activation range.
* **Map modes** (`MapBuilder`, `WorldGenerator`, `Markers`): Auto/Generated/Authored. Authored worlds are read through CollectionService markers and never modified; runtime objects live in `Workspace.Runtime`; Rojo ignores unknown Workspace instances. Clear errors instead of silent damage (missing plots, refusing to delete an authored World or a foreign Runtime folder).
* **Cave "The Exiled Experiments"** (`CaveConfig`): 4 layers, 34 rooms (14 meaningful dead ends), 2 entrances (one hidden), 2 sealed future exits, cave enemies, Containment Guardian, Containment Sentinel, Exiled Warden, story-gated Sanctum and reward chamber, 2 shortcuts.
* **Quests** (`QuestConfig`, `QuestLogic`, `ParkourLogic`, `QuestService`): 8 NPCs, 4 chapters, 8 clues, 11 quests (main chain, an exclusive branch, a 20 h repeatable), objective types Talk/Discover/Find/Kill/Parkour/Activate, server-validated parkour, 3 hidden rewards (2 secret courses + the cradle), exactly-once claims.
* **Eggs** (`EggConfig`, `EggLogic`): 7 egg types, Mystery/Exiled families (not rarities), secured on receipt (provisional), opened in safe zones.
* **Data v3**: migration 2 → 3 adds `Quests`, `Story`, `Collection`, two stats; repair on load.
* **Client**: JournalController (dialogue box, journal with Quests/Clues/Eggs tabs, J key and HUD button), HUD place name with region/level/cave layer and parkour progress.
* **Tools**: `tools/world_report.luau`, extended `tools/balance_report.luau`, `tools/map_smoke_test.luau` (Lune).
* **Docs**: WORLD_DESIGN, MAP_BUILDING_GUIDE, ZONE_BALANCE, WORLD_TESTING, CAVE_DESIGN, CAVE_STORYLINE, NPC_DATABASE, QUEST_DESIGN, QUEST_ARCHITECTURE, SECRET_CONTENT (developer-only); README, ARCHITECTURE, GAME_DESIGN, BALANCE, TESTING, TODO, AGENTS updated.

### Verified (outside Roblox only)
* `luau tests/run.luau`: **252 passed, 0 failed** (was 185 in v0.2).
* `luau-lsp analyze` with the official Roblox definitions: **0 errors**. `stylua --check src tests tools`: clean. `rojo build`: OK.
* `lune run tools/map_smoke_test.luau .` (Lune 0.11.2, built from crates.io): **32 checks passed, 0 failures**. It runs the real MapBuilder/WorldGenerator headless; terrain calls are stubbed, no physics, no events.
* `luau tools/balance_report.luau`, `luau tools/world_report.luau`: run.
* **Not verified:** nothing from v0.3 ran in Roblox Studio (no Touched, ProximityPrompts, physics, terrain voxels, client UI, DataStores or networking). Selene not run (no network for its definitions).

### Bugs found and fixed during the work
* **Authored World was modified**: station ProximityPrompts were parented inside the hand-built World (5 new descendants per build). Found by the Lune smoke test. Prompts now sit on anchor parts in `Runtime.Stations`; checkpoints without CanTouch are reported, not changed.
* `ZoneService:Init` called MapService (breaks the Init rule) → zone boxes are built in `Start`.
* `WorldLogic.pushOutside` had a strict-mode type error (mixed table comparison) → rewritten with typed arrays.
* Lab plot marker facing was inconsistent between WorldGenerator and MapBuilder → the marker's Front face is now defined as the door side (generator yaw + π, MapBuilder reads `LookVector`); the smoke test checks every door faces the plaza.

### Security review (self-review)
* Quest claim: `eggRoomOk` → `QuestLogic.claim` (records the claim + story unlocks) → `grantRewards` in the same frame, no yields → one profile write. Second claims return `AlreadyClaimed` (tested).
* Egg opening removes the egg and adds the mutant in one non-yielding call; only in safe zones; MaxMutants checked.
* Parkour completion is decided on the server from ordered, speed-checked touches near the server-side character position.
* Gates are zone-based (tier and story), so alternate routes, shortcuts and future doors are checked the same way. Shortcuts also refuse carriers, combat-tagged players and safe-zone destinations.
* Kill credit comes from server damage records; only `Progression = true` bosses count for tier unlocks; quests never unlock tiers.
* Secrets never reach the client before they are found (`SnapshotBuilder` skips hidden claim keys).

### Decisions made (provisional; change freely)
1. **Eggs are secured on receipt** (not carried/droppable). See QUEST_DESIGN.md §5.
2. **Generated greybox by default** (`MapMode = "Auto"`) so the game runs before the team builds the real map.
3. **StreamingEnabled stays false.**
4. **T2-T4 are built closed** (ground, gate, signs, distant landmarks), no gameplay.
5. Rewards-per-hour assumptions (trip 90/130/170 s, death 5/12/20 %) are guesses until measured.
6. Two extraction routes are too long by calculation (~56-57 s vs a 35-45 s target); left as a TODO P1 instead of reshaping the map without Studio testing.
7. Branch choice can be undone by abandoning before claiming.
8. Title is saved but has no display UI yet.

## 2026-12-15: v0.2 progression update (backpacks, enchantments, tiers, PvP timers)

Branch `claude/friendly-cray-85b282` (the environment's isolated feature branch, used instead of `feature/progression-v02`). `main` is untouched; v0.1 stays recoverable from commit `39b2101`.

### Built
* **Backpacks** (`EquipmentConfig`, `BackpackLogic`, `EquipmentService`): 15 backpacks over 4 tiers, capacities 1–10, starter Scavenger Pouch (1). Coin purchases at the Equipment Shop with level + boss requirements, equip only in safe zones / out of combat / never smaller than the carried count. Permanent, saved, never dropped.
* **Multi-capsule carrying** (`CapsuleLedger` rewrite, `CapsuleService` rewrite): `carriedBy` is a list per player, pickup up to the equipped capacity, one bundle visual above the head, drop latest / death policy / drop all, multi-deposit rarest-first limited by lab storage, anti-teleport kept.
* **Overlapping progression** (`EquipmentProgression.checkOverlap` + `EquipmentConfig.Catalog`): Elite backpacks 4/7/9 and representative Elite entries for melee, ranged, armor and scientists. A test fails if an Elite item beats the next tier's best.
* **Enchantments** (`EnchantmentConfig`, `EnchantLogic`): 9 effects × levels I–III, one slot per backpack, active only on the equipped backpack, move/remove in safe zones out of combat, enemy/boss drops with overflow coins, rating weights, Robux prepared but disabled. Effects wired into Combat, Inventory, Progression, Mutant and Equipment services.
* **Progression**: 40 levels in 4 bands with target hours (`ProgressionConfig.Bands`), tier unlocks at 11/21/31 + previous boss, one-time unlock notifications, planned Tier 2–4 content definitions (`BiomeConfig.Content`), lab levels 1–4 prepared (`LabConfig`, disabled).
* **PvP v0.2** (`PvPConfig`, `PvPRules`, `PvPService`): min level 3, 60 s general + 120 s killer protection starting together, protected players cannot attack, 60 s combat tag for both fighters and after dropping your last capsule, revenge clears killer protection, ratings include enchantments.
* **Data v2** (`DataSchema`): migration 1 → 2 adds backpacks, enchantments, lab and progression containers; load pipeline repairs backpacks/enchantments and caps level at 40. v0.1 data is kept (tested).
* **UI**: Gear panel (`P` / Gear button): progression, all backpacks with buy/equip, enchantments with apply/move/remove, active bonuses. HUD: `Level X Tier Y`, `Bag x/y`, backpack banner with coloured rarities, combat-tag and killer-protection timers.
* Docs: GAME_DESIGN, ARCHITECTURE, BALANCE, TESTING (v0.2 + multiplayer checklists), README, ROADMAP, AGENTS, TODO.

### Verified (outside Roblox only)
* `luau tests/run.luau`: **185 passed, 0 failed** (was 101). Mutation check: setting the T1 Elite capacity to 6 made 2 tests fail, as it should.
* `luau-lsp analyze` with the official Roblox definitions: **0 errors**. `stylua --check`: clean. `rojo build`: OK. `luau tools/balance_report.luau`: 0 overlap violations.
* **Not verified:** nothing from v0.2 was run in Roblox Studio. Selene not run (no network for its definitions).

### Security review (self-review of this change)
* Ownership transfers (pickup, deposit loop, buy backpack, apply/remove enchantment) have no yields between check and change.
* Capacity, prices, requirements, bonuses and ratings are read from server data/config; the client sends only ids.
* **Found and fixed:** the post-spawn anti-teleport grace (needed because BaseService moves a respawned character from the hub to its lab) could have been abused to teleport a freshly picked-up capsule home. Any pickup now ends the grace.
* **Found and fixed:** with `OneRandom`, resetting your character would have been a cheap teleport home with most capsules. Deaths with no enemy/player damage in the last 15 s now use `UnattributedDeathPolicy = "All"`.
* Enchantment apply is a single field write (`AppliedTo`), so an enchantment can't be on two backpacks; `EnchantLogic.repair` fixes any bad saved state on load.
* Kill-cooldown tables are rebuilt without expired entries (no unbounded growth).

### Decisions made (provisional unless the developers confirmed them)
1. Tier unlock levels are the **first level of each band** (11 / 21 / 31). A band holds the level-ups made from its levels, so "Tier 1 = levels 1–10, 4 h" means about 4 h to reach level 11.
2. `EstimatedXpPerHour` per band (2,700 / 6,000 / 13,500 / 27,000) and the ×1.12 in-band growth are guesses. Measure and adjust.
3. Backpack prices and level requirements, Elite capacities 4/7/9, all enchantment numbers and drop chances: provisional.
4. **Death capsule loss = `OneRandom`** (temporary default as requested). Known risk: with big backpacks, dying costs only one capsule and you respawn at home with the rest. Mitigated for resets/self-kills (see above). Recommendation: switch to `Percentage` (0.5) before bigger backpacks are common.
5. Killer protection replaced the old 300 s same-target cooldown. If a victim attacks their killer, the killer may fight back.
6. Depositing in your own lab does **not** start the 60 s "recently carried" vulnerability (it used to). Dropping your last capsule does, plus a 60 s combat tag.
7. Voluntary drop drops the **latest** capsule, one per press.
8. Buying backpacks needs the Equipment Shop counter; equipping and enchanting work in any safe zone (hub or labs).
9. Lab storage stays 6 (lab level 1). Deposits store what fits, rarest first; the rest stays carried.
10. Enchantment Regeneration works everywhere but pauses while PvP combat-tagged (not boss-tagged).
11. An enchantment drop when the bag (60) is full is converted to coins.

## 2026-12-15: Foundation build (M1–M8)

### Built
* **M1** Rojo project, server/client bootstraps with fixed start order, shared configs, typed snapshot, default data schema with versioning, Signal/Cleaner, test runner.
* **M2** Greybox world generated from code (`MapBuilder`): hub safe zone, 12 labs, Tier 1 Contaminated Forest (trees, toxic pools, 21 capsule spawns, parkour summit, boss arena), locked gates for Tiers 2–4. Only basic Parts; no asset IDs.
* **M3** `BaseService`: one lab per player (lowest free index), no duplicates, door access, ejecting intruders, cleanup on leave, sign + "YOUR LAB" marker.
* **M4** `CapsuleLedger` state machine + `CapsuleService`: weighted rarities, unique ids, secure pickup (no yield between check and assignment), carry welded above head, voluntary/death/disconnect/anti-teleport drops, deposits into saved data atomically, despawn of dropped capsules, mobile ProximityPrompts.
* **M5** Research (`ResearchLogic` + `ResearchService`), mutants with mutations and pedestal display, passive income while online, scientist upgrade/hire, HUD, Mutants/Lab/Shop panels.
* **M6** Two weapons with server-side hit detection, armor, consumables, XP/levels, Sludge Crawler NPC, Rot King boss with telegraphed slam, loot, all PvP protections (`PvPRules`).
* **M7** `ProfileStore` with adapters (DataStore `UpdateAsync` / in-memory mock), session locking, retries, migrations, autosave, leave/shutdown saves, kick on load failure.
* **M8** 101 unit tests, luau-lsp type check with Roblox definitions (0 errors), StyLua formatting, Rojo build, documentation.

### Verified
Only outside Roblox: unit tests, type checking, formatting, place build. **Nothing has been run in Roblox Studio.** See TESTING.md.

### Bugs found and fixed during self-review
* `ResearchLogic.repair` revived `CONSUMED` capsules as `STORED` (would duplicate a mutant). Now deletes them.
* Session lock allowed saving when no lock existed. Now saving requires owning the lock (`LockLost` → kick).
* `PlayerReady` fired before the profile was marked ready, so listeners got `nil` data. Fixed order.
* Income tick marked data dirty every second (full snapshot each second). Coins now replicate via attribute.
* `CapsuleService` reused one cleaner table for players and characters (collisions); drop position was read after the weld was destroyed. Both fixed.
* Several strict-mode type errors found by luau-lsp (untyped tables, nil-able Humanoid, literal-union arrays).
* `Player:LoadCharacter` replaced with `LoadCharacterAsync` (verified in the official API dump that `LoadCharacter` is deprecated).

### Assumptions (decisions made without asking; change freely)
1. **No offline progress.** Research timers pause when you leave (`ScientistConfig.PauseResearchWhileOffline = true`) and income is online-only.
2. **Capsules never rest in safe zones.** If one would land in the hub/labs (e.g. death on the border), it's moved to a random free forest spawn point.
3. **Exit-protected players may still fight NPCs**; exit protection only blocks PvP and capsule pickup.
4. **PvP needs a reason**: only vulnerable targets (carrying, recently carried, boss fight, combat-tagged) can be attacked. The rating-ratio check applies even against carriers.
5. **Players below level 5 are fully immune**, even while carrying. Known alt-account risk (TODO P1).
6. **Disconnecting while carrying drops the capsule** at the last known position. No extra combat-log penalty yet.
7. **Combat rating snapshot**: the rating used for PvP is `max(rating when leaving the hub, current rating)`, and armor can only be changed in safe zones out of combat, to prevent gear switching.
8. **Lab door**: closed by default; only the owner passes (client-side collision off for the owner) and the server ejects non-owners from closed labs.
9. **Characters spawn only after data loads** (`CharacterAutoLoads = false`) and appear in their own lab.
10. **Studio uses an in-memory mock DataStore** by default, so testers don't need API access and can't damage real data.
11. **Tier gating** is enforced (level + previous boss), but only Tier 1 is built.
12. **Hiring** gives random scientist rarities up to Legendary; Mythic/Exotic scientists aren't hireable with coins (reserved for future events).
13. Future services named in the brief but not needed yet: `LootService` (covered by `LootRoller`), `MonetizationService`, separate `InputController` for mobile (HUD buttons cover it).

### Tooling notes
* Selene couldn't download Roblox definitions in the build environment (network/TLS), so it was not run. luau-lsp with the official Roblox definitions was used instead.

## 2026-12-16 | Generated campus preview
Based on 9a9ead0. WorldGenerator and HubKit build paving, gardens, reactor north of spawn, service kiosks and arena. MapBuilder adds lab glazing, lighting, roof and benches in generated mode. ArenaController routes the portal through the existing panel signal. Authored terrain is protected by writeTerrain. No new asset dependencies or data changes.
Rojo 7.7.0 build succeeded. BioHubPreview Play with MockStore started 22 services. MCP reported 934 SafeHub descendants, Institute, MH_ArenaPortal, Lab_1.Roof and player at (-90, 3.2, -121). Selene on four modules reported zero errors and four warnings. Studio reported asset type mismatch for 203785492. MCP screenshots showed HUD over white in preview, so visual acceptance, camera, interaction, performance and multiplayer QA remain open. No standalone Luau suite or type check. Original Place1 was not modified.
