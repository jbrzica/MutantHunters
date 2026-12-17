# TODO

Priority: **P0** = blocks playtesting · **P1** = needed before inviting testers · **P2** = before public release · **P3** = later.

## Arena controls, model framing and ranked disconnects, 2026-12-17

- [x] Play a full practice match on a small phone simulator. Check the two-client ranked result after a disconnect before and after the opening turn.
- [ ] Verify a full ranked match on physical devices and seasonal leaderboard writes in an isolated non-production environment.

## Phone controls and field guide, 2026-12-17

- [x] On the iPhone 7 simulator, inspect Gear, Lab, Mutants, Shop, the three journal tabs and the codex map and index. Check Settings and Store on both iPhone 7 and 17 Pro.
- [ ] Check the interface on physical phones, including a full journal, many owned mutants and a live rejoin on an isolated test place.

## World events and objective tracking, 2026-12-17

- [x] Align Studio event timers with the active period. Check timed rewards, tracking, interaction and cleanup across all five events.
- [ ] Play the outbreak and breach fights manually with a group. Check the hazard multiplier during Toxic Night.

## Hunter equipment and grips, 2026-12-17

- [x] Correct upside-down melee tools and detached blade end caps. Check the equipped orientation of all six families in a local R15 session.

## Campus arrival and outfitter, 2026-12-17

- [x] Clear the sight line from spawn, detail both flower beds, add the gear vendor and adapt the shoulder shot to screen size. Verify release on movement and zoom.

## Studio survey tools, 2026-12-17

- [x] Add an optional speed and jump toggle plus session-only map access to Settings → DEV. Keep live progression untouched.

## Wild encounters, 2026-12-17

- [x] Keep the four cave floors above the engine destruction plane and spawn forest enemies above rounded terrain.
- [x] Check the fresh Studio population, including the deep cave boss, and test the local creature detail limit.
- [x] Add field rigs for 46 encounter profiles, with four custom starter forms. Keep the three objective models separate.
- [ ] Play through the complete cave storyline and test low-end device performance with a full group.

## Expedition, 2026-12-17

- [x] Separate the eight specimen slots from research desks. Add nearby glass chambers, sample lights and level indicators without changing lab limits.
- [x] Check lab streaming distance thresholds, capsule completion, passive income, safe and field damage, and all four tier checks using a Studio mock profile.
- [x] Review the HUD in two simulated phone sizes. Fix the clipped maximum-level label and retest it at 666 × 374.
- [x] Add an abandoned mill, canyon formations, polar station, seasonal particles and location-based sound.
- [x] Check a full lab at eight occupied slots and remove branches entering the generated rooms.
- [x] Run a two-client Studio test for lab ownership, visitors, co-op boss scaling, rewards and session exit.
- [ ] Check physical mobile hardware, full-server performance and manual combat with two players.

## Campus redesign, 2026-12-16

- [x] Generate a terraced campus, three forest approaches, garden trail, higher terrain and connecting ramps.
- [x] Add the institute, arena portal, animated displays, lab galleries, field suit and compact controls.
- [x] Check the exported place in solo Studio with mock data, including the 38 routes in `tools/studio_campus_check.luau`.
- [x] Run a multi-client session for simultaneous arrivals, visitor access and ownership.
- [ ] Review the remaining Studio asset warning (203785492) on another installation. The literal ID is absent from the source and exported place.

## P0: remaining final-design Studio checks
- [x] Exercise the first two guide steps, skip and restart in Studio, then verify saved flags and progress with MockStore.
- [x] Inspect Settings and Store on two phone presets and verify that reduced motion suppresses the impact flash.
- [ ] Stage E bosses: fight each of the 4 bosses solo and with 2 players; every telegraph shows >= 1 s before damage, safe lanes/gaps are reachable, shields drop when the nodes die, adds despawn on reset; co-op HP multiplier appears on the boss bar.
- [ ] Stage E enemies: chargers dash along the telegraph, ranged enemies don't shoot through walls, nodes don't move; silhouettes look right (adjust `ModelFactory` decoration offsets).
- [ ] Stage E world: walk T1->T2 gate, T2->T3 ridge, T3 canyon bridges, T3->T4 summit trail and the T4 terrace ramps; hazards warn then hurt; nothing spawns inside terrain.
- [ ] Companions: team deploys on combat, attacks/heals, recalls on combat end and parkour; check server load with 16 players x 10 slots.
- [x] Complete a practice match and test ranked disconnects and one-time RP with two simulated players. Live leaderboard testing remains separate.
- [ ] Check tool poses on alternate avatar proportions and R6. Test equipping, selling and upgrading with materials at the shop.
- [ ] Armor speed and Defense, boosts (Adrenal Shot / Shell Tonic) out in the field only.
- [ ] Kill times vs BALANCING.md (normal 4-10 s, elite 15-35 s, T1 boss 60-150 s) and adjust `CombatConfig`.
- [ ] Lab income per minute display and offline income on rejoin.
- [ ] Stage H codex: I opens it; Index previews turn and switch stages; undiscovered species show "???"; Map cards show the right locked reason and "you are here".
- [ ] Stage H atmosphere: colours change when walking hub -> T1 -> T4 and back; Reduced motion makes it instant; an authored map with its own Atmosphere is left alone.
- [ ] Output says `Server started with 22 services` (the older 16-service lines below are for v0.2/v0.3).

## P0: v0.3 Studio session (nothing from v0.3 has run in Studio)
- [ ] Press Play on an empty place (MapMode Auto → Generated): no start-up errors, `[MapBuilder]` reports no problems, Output says `Server started with 16 services`.
- [ ] Set **Max Players = 16** for the place in the Creator Dashboard.
- [ ] Run WORLD_TESTING.md section 3: world/regions, **gate bypass from alternate routes**, cave, quests, **quest claim across death and reconnect**, eggs, parkour, 16 players, mobile.
- [ ] Walk every parkour course with the default character on PC and the phone emulator; adjust `CaveConfig.Courses` if a jump is unfair.
- [ ] Check the cave terrain carving: no holes to the surface, ramps walkable, rooms lit enough to see.
- [ ] Check NPC models (no Humanoid) look and stand right; the Talk prompt shows; the dialogue box and journal fit on a phone.
- [ ] Measure enemy time-to-kill per region and boss solo-ability (ZONE_BALANCE.md §8).

## P0: v0.2 Studio session
- [ ] Press Play: no start-up errors, Output says `Server started with 16 services`.
- [ ] Run TESTING.md "v0.2: backpacks" and "v0.2: enchantments" (single player).
- [ ] Run TESTING.md "v0.2: manual multiplayer checklist" with a 2–3 player Local Server.
- [ ] Check the carried bundle (x2, x3 label) stays above the head and is rebuilt after respawn with kept capsules.
- [x] Check the Gear panel and status box on the iPhone 7 emulator.
- [ ] Decide the final death capsule loss policy (`PvPConfig.DeathCapsuleLoss`), see DEVELOPMENT_LOG v0.2 decision 4.
- [ ] Measure real XP/hour in Tier 1 and update `ProgressionConfig.Bands[1].EstimatedXpPerHour`.

## P0: first Studio session (v0.1, singleplayer part done by the developers)
- [ ] Open in Studio, press Play, fix any start-up errors (nothing has been run in Studio yet).
- [ ] Run the TESTING.md checklist sections 3.1–3.4 with a 2-player Local Server; log failures here.
- [ ] Check the NPC rig (legless Humanoid, `HipHeight`) moves and attacks properly; adjust `ModelFactory.createEnemy`.
- [ ] Check the carried capsule weld doesn't affect character movement (Massless part above head).
- [ ] Check the owner can walk through their closed lab door (client-side `CanCollide = false`) and others can't.
- [ ] Check mobile layout in the device emulator (right-side buttons vs jump button, panels on small screens).

## P1
- [ ] Arena leaderboard screen (the server already reads and caches the top 300).
- [ ] Game pass perk visuals (Agent badge, lab decor); now they only set a `Perk_<name>` attribute.
- [ ] Achievements and non-arena leaderboards.
- [ ] Game logo, icon and thumbnails (made or licensed by the owners).
- [ ] Sounds and music (owners' own or Roblox-licensed assets; the volume settings are ready).
- [ ] In-world tutorial arrows/beacons (the tutorial is a card only).
- [ ] Create real product/pass IDs in the Creator Dashboard and enter them in `MonetizationConfig` (docs/STUDIO_SETUP.md).
- [ ] **Shorten the two long extraction routes** (west trail ≈ 890 studs ≈ 56 s and east ravine ≈ 915 studs ≈ 57 s at walk speed 16; target 35–45 s, WORLD_DESIGN.md). Move the Inner/Deep loot points or add a second hub exit path on each side, then re-time in Studio.
- [ ] Title display UI (titles are saved in `Story.Titles` but not shown anywhere yet).
- [ ] Decide egg security for good (`EggConfig.SecuredOnReceipt`, provisional true). `false` (carried eggs) is not implemented.
- [x] World events (Stage G: 5 events in EventConfig/EventService).
- [ ] Authored map: the team builds the real Tier 1 + cave in Studio following MAP_BUILDING_GUIDE.md and switches `MapMode` to `Authored`.
- [ ] Test real DataStores on a private published place (session lock with two servers, shutdown saves).
- [ ] Combat-logging penalty: leaving during PvP combat currently only drops the carried capsule. Consider a short "combat log" timer that keeps the character in the world for N seconds.
- [ ] Alt-account abuse: players below level 3 can never be attacked, even while carrying, so a level-1 alt could farm capsules risk-free in Tier 1 (smaller window since v0.2: level 3 ≈ 30 min). Options: allow attacking low-level *carriers* by anyone, or limit low-level players to the starter backpack. Decide and implement.
- [ ] Lab upgrades: enable `LabConfig`, add the upgrade remote/UI, and make pedestal and scientist limits read `LabLogic.getLimits` (only storage does now).
- [ ] Enchantment UI: choose which backpack to apply to (now: always the equipped one; move = equip the other backpack, then "Move here").
- [ ] Sound effects and basic animations (all optional, free Roblox-made assets only, after the owners decide on asset policy).
- [x] First-run tutorial objectives (Stage G). Still open: in-world arrows pointing at the next objective.
- [ ] Info board content in the hub (currently a sign).
- [x] Studio dev panel (Stage G: events, mock purchases, coins, XP; Studio + mock store only). Still open: spawn a capsule of rarity X.

## P2
- [x] Tier 2-4 gameplay content (Stage E: regions, enemies, minibosses, bosses, capsule regions, hazards, field quests). Still open: the sealed cave blast door as an alternative T2 route (CAVE_DESIGN.md §6).
- [x] MonetizationService built and disabled (Stage G). To turn on: create the products/passes in the Creator Dashboard, put the real ids in `MonetizationConfig`, test on a private published place. Still to build: visuals for the pass perks (agent badge, lab decor).
- [ ] Analytics events (AnalyticsService) for the core loop funnel.
- [ ] Server-side movement sanity beyond carriers (general speed/teleport detection, fly detection).
- [ ] Rebalance after playtests (BALANCE.md).
- [ ] Offline income decision (currently none; research pauses offline).

## P3
- [ ] Parties/friends, trading (needs extremely careful dup protection), leaderboards (OrderedDataStore), daily rewards.
- [ ] Story chapter 5 (flags `SidedWithScience` / `SidedWithCaretaker` are saved for it).
- [ ] Enable StreamingEnabled when the map grows. Kept **false** in v0.3: zones, checkpoints, NPCs and labs assume all parts exist; the client UI must tolerate missing parts first.
- [ ] Replace greybox with real art.

## Done
- [x] v0.3: 16-player servers and 16 labs, world graph (hub + T1 ring, T2 east, T3 west, T4 north), regions A/B/C with scaling and loot tables, guardians and mini-boss, 4 reserved areas, authored/generated map modes with markers and `Workspace.Runtime`, central cave (4 layers, 34 rooms), 8 NPCs, 11 quests, quest parkour, 2 secret courses, eggs, shortcuts, story gates, journal UI, data v3 (code + 252 unit tests + headless Lune map test; Studio pending).
- [x] v0.2: backpacks + multi-capsule carrying, Elite overlap rules, enchantments, 40 levels / 4 tiers, PvP v0.2 timers, death loss policy, data v2 migration, Gear panel and HUD (code + 185 unit tests; Studio pending).
- [x] M1 Project foundation (Rojo project, bootstraps, configs, schema, Signal/Cleaner, tests).
- [x] M2 Greybox world (hub, 12 labs, Tier 1 forest, spawns, parkour, boss arena).
- [x] M3 Base allocation and access control.
- [x] M4 Capsule extraction (ledger state machine, carry/drop/deposit, anti-dup).
- [x] M5 Research, mutants, income, scientist upgrade/hire, HUD and panels.
- [x] M6 Combat, NPC, boss, PvP rules and protections.
- [x] M7 Persistence (session locking, retries, migrations, mock store).
- [x] M8 Static checks + unit tests + docs (Studio testing still pending, see P0).

## Hub visual pass
- [ ] Verify rendered campus in Studio, lab door and capsule deposit, kiosk access, arena prompt, all exits, low-end mobile budget and two clients. Check asset 203785492.
