# Studio setup (for both developers)

Everything here is manual. The code cannot do it, and no agent did it for you. Keep the place
**private** the whole time.

## 1. Tools (once per computer)
1. Install **Roblox Studio**.
2. Install **Rojo 7** (the project uses 7.7) and the Rojo Studio plugin (README.md §2).
3. Optional, for the checks: the `luau` CLI, `luau-lsp`, `stylua`, and Lune (README.md §6).

## 2. Open the game
```bash
rojo serve default.project.json
```
In Studio: open a **new Baseplate**, then Plugins → Rojo → **Connect** (`localhost:34872`). The code
syncs in (the template's Baseplate and SpawnLocation are removed automatically when the server starts). Press **Play**. On the first run the server builds the generated
world in `Workspace.Runtime` (a few seconds).

Alternative without live sync:
```bash
rojo build default.project.json -o build/MutantHunters.rbxlx
```
then open `build/MutantHunters.rbxlx` in Studio.

Expected Output on Play: `[Mutant Hunters] Server started with 22 services`, a `[MapBuilder]`
summary with no problems, and `[DevService] Studio + mock store: developer commands enabled`.

## 3. Testing helpers (Studio only)
* **MENU → Settings → DEV** is available only in Studio with the mock store. It starts events, runs simulated purchases and grants test coins or XP.
* **Fast movement + jump** toggles movement speed 192 and jump power 210. The setting persists across a character respawn. Switching it off reapplies normal equipment and carry effects.
* **Unlock map (test)** sets the mock hunter to the level cap, grants biome access and opens the test routes. Stop and start Play for a fresh profile before testing progression gates.
* `GameConfig.Debug` has more Studio-only switches (starting coins / level, all backpacks). Set
  them back before committing.
* Events in Studio run on a 10x faster schedule (`EventConfig.Schedule.StudioScale`).
* Multiplayer: Test → Clients and Servers → **Local Server** with 2-4 players.
* Mobile: Test → **Device** emulator; check the smallest phone and a tablet, both in landscape.

## 4. Real saving (only when you want to test it)
1. File → **Publish to Roblox** as a **private** experience (not public, no sponsored ads).
2. Game Settings → Security → **Enable Studio Access to API Services** (needed for DataStores in Studio).
3. Set `GameConfig.Data.UseMockInStudio = false` while testing, and set it back to `true` afterwards.
   With real data the DEV panel is **off** (it only works on the mock store).
4. The data store name is `GameConfig.Data.DataStoreName`. Changing it starts everyone from scratch.

## 5. Place configuration (Creator Dashboard)
* Places → (the place) → Settings → **Max Players = 16** (the code expects 16 labs).
* Keep the experience **private** until the owners decide to release it.
* Communication / chat settings: the game shows only Roblox display names and has no custom chat.

## 6. Turning on purchases (owners only, when ready)
Nothing can be bought today: every id in `src/shared/Config/MonetizationConfig.luau` is `nil`.
1. Creator Dashboard → the experience → Monetization → **Developer Products**: create
   "Field Notes (2x XP, 30 min)" and "Bounty Contract (1.5x coins, 30 min)"; **Passes**: create
   "Field Agent" and "Lab Decor Kit". Choose prices yourselves.
2. Copy each numeric id into the matching `Id = nil` in MonetizationConfig. Never guess an id.
3. Publish privately and test a purchase with a test account. Check in the Output that the receipt is
   granted once, and that rejoining doesn't grant it again.
4. Build the pass perk visuals first (the agent badge and lab decor only set an attribute today).
5. Paid items must never skip level or boss gates or touch ranked (see the tests in `tests/Meta.spec.luau`).

## 7. Arena cross-server matchmaking (later)
`ArenaConfig.CrossServerEnabled = false`. Turning it on needs a published place, MemoryStore and
TeleportService access, and the steps in docs/ARENA.md. Same-server ranked works without it.

## 8. Before you commit
```bash
luau tests/run.luau
```
```bash
stylua src tests tools
```
Then update TODO.md and DEVELOPMENT_LOG.md (AGENTS.md "Before finishing a task").
