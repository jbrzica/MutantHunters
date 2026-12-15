# AGENTS.md: rules for AI agents working on Mutant Hunters

Read this whole file before changing code. Then read TODO.md and the relevant section of ARCHITECTURE.md.

## Project facts
* Roblox, Luau with `--!strict`, synced by Rojo 7 (`default.project.json`). No external packages (no Wally). Keep it that way unless the owners ask.
* The project is **private**. Never publish the game, create public repositories, or upload the code anywhere.
* Servers hold **16 players** (`MapLayout.MaxPlayers`, 16 labs). The place's Max Players must be set to 16 in the Creator Dashboard; code can't set it.
* Two beginner developers maintain this. Prefer simple, readable code with comments that explain *why*. Avoid clever metaprogramming.

## Hard rules
1. **Server authority.** Never trust client-provided currency, damage, loot, XP, inventory/capsule ownership, purchase confirmations or progression unlocks. Clients send intent only (ids, a direction). Every ToServer handler validates: argument types (`Validate`), player data loaded (`GetData` not nil), alive, distance, zone, ownership, state, cooldown. Rate limiting is done by `RemoteService`.
2. **No yields between validation and state change** in anything that transfers ownership (capsule pickup/deposit, research completion, purchases). No `task.wait`, no `:WaitForChild`, no DataStore call, no remote invoke in between.
3. **No circular requires.** Services may only require services earlier in `ORDER` (`src/server/Main.server.luau`). Communicate backwards with Signals. Client controllers never require each other; they use `client/ClientState`.
4. **Pure modules stay pure.** Files in `src/shared/Logic/` and `src/server/Data/{DataSchema,ProfileStore,MockStore}.luau` must not use Roblox APIs (`game`, `workspace`, `Instance`, `Vector3`, `task`, `warn`...) and must not `require` anything. Pass config/RNG/time in as arguments. This keeps them testable with the plain `luau` CLI.
5. **Data safety.** Any change to the saved data shape needs: `DataSchema.CURRENT_VERSION` + 1, a migration in `MIGRATIONS`, `createDefault` updated, `reconcile`/`sanitize` updated, and a test. Never write default data over a profile that failed to load. Never save without owning the session lock.
6. **Don't invent Roblox APIs.** If unsure an API/property exists, check the official docs (create.roblox.com/docs). Deprecated APIs: use `LoadCharacterAsync`, `task.*`, `GetPivot/PivotTo`.
7. **Premium purchases must not bypass progression gates** (tier level requirements, boss keys).
8. **Players never lose permanent items** in PvP (backpacks, enchantments, gear, mutants, coins, levels). Only carried capsules drop, as decided by `PvPConfig.DeathCapsuleLoss`.
9. **Don't claim something works unless you ran it.** Unit tests and type checks are not Studio tests. Write in DEVELOPMENT_LOG.md what you verified and how.
10. **Gear changes** (armor, backpacks, enchantments) only in safe zones and never while combat-tagged. New acquisition paths for backpacks must call `BackpackLogic.meetsRequirements` (no skipping level/boss gates).
11. **Elite items** must pass `EquipmentProgression.checkOverlap` (the test fails otherwise). Never let gear unlock biomes.

## Commands (from project root)
```bash
luau tests/run.luau                       # unit tests, must end with "0 failed"
rojo sourcemap default.project.json -o sourcemap.json
luau-lsp analyze --definitions=<roblox globalTypes.d.luau> --sourcemap=sourcemap.json --platform=roblox src
stylua src tests                          # format
selene src                                # lint (needs internet the first time)
rojo build default.project.json -o build/MutantHunters.rbxlx
luau tools/balance_report.luau            # balance tables
```
Roblox type definitions for luau-lsp: the `globalTypes.d.luau` file published in the luau-lsp GitHub repository (scripts folder). The VS Code Luau extension downloads them automatically.

## Where to put things
* New balance number → a Config file, never a magic number in a service.
* New game rule that can be expressed without Roblox → `src/shared/Logic/` + a spec in `tests/` (register it in `tests/run.luau`).
* New remote → add its name to `src/shared/Util/Net.luau`, handle it with `RemoteService:OnEvent`, add a rate limit entry in `GameConfig.RateLimits` if it needs a different budget.
* New service → `src/server/Services/`, add it to `ORDER` after every service it requires. Provide `Init()` (own state only) and `Start()`.
* Per-player state → clean it on `PlayerDataService.PlayerLeaving` (and use a `Cleaner`).
* Capacity, enchantment bonuses, max health or rating for a player → `server/Util/Loadout.luau` (always computed from saved data; don't cache them).
* Changing the load pipeline (`PlayerDataService.prepare`) → change the copy in `tests/DataSchema.spec.luau` too.
* World and map (v0.3) → read MAP_BUILDING_GUIDE.md first. Never modify or delete an authored `Workspace.World` from code; put everything created at runtime in `Workspace.Runtime` (`MapRefs.RuntimeFolders`). New gameplay places = tagged markers (`server/World/Markers.luau`) + a fallback in `WorldGenerator`. Tier and story gates are zone checks: any new route (door, shortcut, teleport) must check `ProgressionService:CanEnterTier` and story flags.
* New NPC or quest → data only in `QuestConfig`/`CaveConfig` (QUEST_ARCHITECTURE.md). Ids are saved: never rename or reuse them. Claims are exactly once (`QuestLogic.claim` then grant with no yields).
* Secrets → SECRET_CONTENT.md only; never in UI, journal or player-facing docs.
* New client UI → a controller in `src/client/Controllers/`, add it to `ORDER` in `src/client/Main.client.luau`, build UI with `client/UIKit`, scale-based sizes with `UISizeConstraint`, test with the device emulator.

## Style
* Tabs, 120 columns (`stylua.toml`). PascalCase for services/modules and methods (`Service:DoThing`), camelCase for locals and pure-module functions.
* Every file starts with `--!strict` and a header comment explaining what it does.
* Player-facing messages: short and specific ("Not enough coins.").

## Before finishing a task
1. Tests pass, luau-lsp shows 0 errors, stylua clean.
2. Update TODO.md (tick/add items), DEVELOPMENT_LOG.md (what and why, what was verified), and docs if behaviour changed (GAME_DESIGN/BALANCE/TESTING).
3. Commit locally with a clear message. Do not push to public remotes.
