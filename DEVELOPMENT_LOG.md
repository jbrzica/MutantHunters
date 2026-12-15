# Development log

Newest entries at the top. Record **what changed, why, and how it was verified**.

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
