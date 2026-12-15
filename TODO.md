# TODO

Priority: **P0** = blocks playtesting · **P1** = needed before inviting testers · **P2** = before public release · **P3** = later.

## P0: v0.2 Studio session
- [ ] Press Play: no start-up errors, Output says `Server started with 15 services`.
- [ ] Run TESTING.md "v0.2: backpacks" and "v0.2: enchantments" (single player).
- [ ] Run TESTING.md "v0.2: manual multiplayer checklist" with a 2–3 player Local Server.
- [ ] Check the carried bundle (x2, x3 label) stays above the head and is rebuilt after respawn with kept capsules.
- [ ] Check the Gear panel and the bigger status box on the phone emulator (smallest phone).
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
- [ ] Test real DataStores on a private published place (session lock with two servers, shutdown saves).
- [ ] Combat-logging penalty: leaving during PvP combat currently only drops the carried capsule. Consider a short "combat log" timer that keeps the character in the world for N seconds.
- [ ] Alt-account abuse: players below level 3 can never be attacked, even while carrying, so a level-1 alt could farm capsules risk-free in Tier 1 (smaller window since v0.2: level 3 ≈ 30 min). Options: allow attacking low-level *carriers* by anyone, or limit low-level players to the starter backpack. Decide and implement.
- [ ] Lab upgrades: enable `LabConfig`, add the upgrade remote/UI, and make pedestal and scientist limits read `LabLogic.getLimits` (only storage does now).
- [ ] Enchantment UI: choose which backpack to apply to (now: always the equipped one; move = equip the other backpack, then "Move here").
- [ ] Sound effects and basic animations (all optional, free Roblox-made assets only, after the owners decide on asset policy).
- [ ] Tutorial arrows/hints for the first run (gate → capsule → lab).
- [ ] Info board content in the hub (currently a sign).
- [ ] Studio debug panel (give coins/level, spawn capsule of rarity X), only when `RunService:IsStudio()`.

## P2
- [ ] Tier 2 zone (configs exist: `BiomeConfig.Tiers[2]`, set `Implemented = true`, add `MapLayout` data and a `MapBuilder` section, enemies, boss).
- [ ] MonetizationService (MarketplaceService `ProcessReceipt` with idempotent receipt handling saved in player data; cosmetics first). Must not bypass progression gates.
- [ ] Analytics events (AnalyticsService) for the core loop funnel.
- [ ] Server-side movement sanity beyond carriers (general speed/teleport detection, fly detection).
- [ ] Rebalance after playtests (BALANCE.md).
- [ ] Offline income decision (currently none; research pauses offline).

## P3
- [ ] Parties/friends, trading (needs extremely careful dup protection), leaderboards (OrderedDataStore), quests, daily rewards.
- [ ] Enable StreamingEnabled when the map grows.
- [ ] Replace greybox with real art.

## Done
- [x] v0.2: backpacks + multi-capsule carrying, Elite overlap rules, enchantments, 40 levels / 4 tiers, PvP v0.2 timers, death loss policy, data v2 migration, Gear panel and HUD (code + 185 unit tests; Studio pending).
- [x] M1 Project foundation (Rojo project, bootstraps, configs, schema, Signal/Cleaner, tests).
- [x] M2 Greybox world (hub, 12 labs, Tier 1 forest, spawns, parkour, boss arena).
- [x] M3 Base allocation and access control.
- [x] M4 Capsule extraction (ledger state machine, carry/drop/deposit, anti-dup).
- [x] M5 Research, mutants, income, scientist upgrade/hire, HUD and panels.
- [x] M6 Combat, NPC, boss, PvP rules and protections.
- [x] M7 Persistence (session locking, retries, migrations, mock store).
- [x] M8 Static checks + unit tests + docs (Studio testing still pending, see P0).
