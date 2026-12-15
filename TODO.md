# TODO

Priority: **P0** = blocks playtesting · **P1** = needed before inviting testers · **P2** = before public release · **P3** = later.

## P0: first Studio session
- [ ] Open in Studio, press Play, fix any start-up errors (nothing has been run in Studio yet).
- [ ] Run the TESTING.md checklist sections 3.1–3.4 with a 2-player Local Server; log failures here.
- [ ] Check the NPC rig (legless Humanoid, `HipHeight`) moves and attacks properly; adjust `ModelFactory.createEnemy`.
- [ ] Check the carried capsule weld doesn't affect character movement (Massless part above head).
- [ ] Check the owner can walk through their closed lab door (client-side `CanCollide = false`) and others can't.
- [ ] Check mobile layout in the device emulator (right-side buttons vs jump button, panels on small screens).

## P1
- [ ] Test real DataStores on a private published place (session lock with two servers, shutdown saves).
- [ ] Combat-logging penalty: leaving during PvP combat currently only drops the carried capsule. Consider a short "combat log" timer that keeps the character in the world for N seconds.
- [ ] Alt-account abuse: players below level 5 can never be attacked, even while carrying, so a level-1 alt could farm capsules risk-free in Tier 1. Options: allow attacking low-level *carriers* by anyone, or block capsule pickup below level 5 outside Tier 1. Decide and implement (tier gating already blocks low levels from Tier 2+).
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
- [x] M1 Project foundation (Rojo project, bootstraps, configs, schema, Signal/Cleaner, tests).
- [x] M2 Greybox world (hub, 12 labs, Tier 1 forest, spawns, parkour, boss arena).
- [x] M3 Base allocation and access control.
- [x] M4 Capsule extraction (ledger state machine, carry/drop/deposit, anti-dup).
- [x] M5 Research, mutants, income, scientist upgrade/hire, HUD and panels.
- [x] M6 Combat, NPC, boss, PvP rules and protections.
- [x] M7 Persistence (session locking, retries, migrations, mock store).
- [x] M8 Static checks + unit tests + docs (Studio testing still pending, see P0).
