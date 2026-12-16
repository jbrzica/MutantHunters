# Morning handoff: full game foundation

Read this first. It says what was built overnight, how to run it, what is actually verified, and what
only you can do.

## 1. Summary
* The game is now a **co-op PvE creature game**: four tiers with bosses, 28 original species that
  grow, evolve and fight beside you, a lab that researches capsules into mutants, field quests,
  server events, an opt-in mutant arena (the only PvP), a tutorial, settings, a codex and a store.
* Everything is made in code. There are **no asset IDs, no sounds and no paid assets**.
* The store is **switched off in practice**: every product and pass has `Id = nil`, so buttons say
  "Not available yet." Nothing can charge anyone until you add real IDs.
* **Nothing on this branch has been run in Roblox Studio.** Studio isn't available where this was
  built. What *was* run: 356 unit tests, a full type check, a Rojo build, three headless Lune tests
  and three simulations (section 4). A successful build is not proof that the gameplay works.

## 2. Branches and commits
Nothing is merged. `main` is untouched. The branches are stacked:

| Branch | Head | State |
|---|---|---|
| `claude/friendly-cray-85b282` (v0.2) | 9c0a86b | draft PR #1, not merged |
| `feature/world-progression-v03` (v0.3) | b3f1454 | draft PR #2 (stacked on #1), not merged |
| `feature/full-game-foundation` (this work) | branch head | pushed, **no PR** |

Commits on `feature/full-game-foundation`, oldest first:

| Commit | Content |
|---|---|
| 2948f22 | Species catalog (28 species), procedural creature factory, offline renderer |
| da4c518 | Stage A: PvE-only world, save data v4, capsule carrier, mutant team, growth |
| f0b436d | Stage C 1/2: team UI, training, evolution, catalysts, offline lab income |
| 703b448 | Stage C 2/2: companions (server scheduler, procedural animation) |
| 3e2397c | Stage F 1/3: arena battle engine, ranked ladder, balance simulation |
| 1bc2849 | Stage F 2/3: ArenaService (practice, same-server ranked, leaderboard) |
| e02b5d2 | Stage F 3/3: arena screen, docs/ARENA.md |
| 7c79ff2 | Stage D: gear catalog T1-T4, GearLogic, economy retune and simulation |
| b76d50e | Stage E: tiers 2-4 world, enemy behaviours, 4 bosses with mechanics, hazards, co-op scaling, field quests |
| 610c94c | Stage G: server events, disabled monetization, tutorial, settings, UI theme |
| branch head | Stage H: codex (species index + map), zone atmosphere, final docs, this handoff |

Run `git log --oneline feature/full-game-foundation` to see the exact hashes.

## 3. How to run it (both developers)
1. Get the branch:
   ```bash
   git fetch origin feature/full-game-foundation
   ```
   ```bash
   git checkout feature/full-game-foundation
   ```
2. Install the tools once: `rokit install` (README.md §2).
3. Start live sync:
   ```bash
   rojo serve default.project.json
   ```
4. In Studio: **New → Baseplate**, Plugins → Rojo → **Connect**, then **Play**.
5. In the Output window you should see "Server started with 22 services" and no red errors. If you
   see red errors, copy the first one into a TODO item; that is the most useful thing to fix first.
6. Work through the 12-step checklist in [TEST_REPORT.md](TEST_REPORT.md) §3. Use the **DEV** panel
   (bottom left, Studio only) to start events and give yourself coins and XP.
7. Before committing anything:
   ```bash
   luau tests/run.luau
   ```
   The last line must be `356 passed, 0 failed` (or more tests, still 0 failed).

Splitting the work: one person plays the checklist and writes down what breaks; the other fixes
issues in the order the first person finds them. Swap every session so both of you know both sides.

## 4. What was run here
| Check | Result |
|---|---|
| `luau tests/run.luau` | 356 passed, 0 failed |
| `luau-lsp analyze` with the Roblox type definitions | 0 errors |
| `stylua --check src tests tools` | clean |
| `rojo build default.project.json -o build/MutantHunters.rbxlx` | OK |
| Lune `map_smoke_test` (builds the whole generated world headless) | 0 failures |
| Lune `animator_smoke` (84 creature rigs: 28 species × 3 stages) | 0 failures |
| Lune `weapon_smoke` (30 weapon models) | 0 failures |
| `tools/economy_sim.luau` | time to finish each tier: 4.0 / 9.7 / 20.1 / 44.9 h (targets 4 / 10 / 21 / 46 h) |
| `tools/arena_sim.luau` | 4000 bot matches: species win rates 39.5-63.2 %, roles 44.4-53.1 % |
| `grep rbxassetid src` | nothing found (no asset IDs) |
| Roblox Studio play test | **NOT RUN — requires Roblox Studio** |
| Multiplayer, phone layouts, real DataStores, MemoryStore, purchases | **NOT RUN — requires Studio / live services** |

## 5. Status per feature and asset
✅ built and verified outside Roblox · 🟡 built, still needs Studio · ⬜ not built · ❌ blocked on you.
The full table with evidence is [IMPLEMENTATION_STATUS.md](IMPLEMENTATION_STATUS.md).

| Feature / asset | Status | What is left |
|---|---|---|
| PvE-only world (no open-world PvP) | ✅ | — |
| Save data v4 with migrations from v1-v3 | ✅ | real DataStore test (🟡) |
| 28 species, 3 stages, procedural models | ✅ | look at them in Studio |
| Creature animation | 🟡 | motion quality needs eyes |
| Capsule carrier + recovery cache | 🟡 | pick up / drop / cache in play |
| Mutant team and companions | 🟡 | deploy, follow, attack in play |
| Mutant levels and evolution | ✅ | — |
| Lab research, scientists, offline income | 🟡 | UI in play |
| Lab upgrades | 🟡 | built but **off** (`LabConfig.UpgradesEnabled = false`) |
| Gear: 30 weapons, 15 armors, consumables, materials | ✅ | weapon hold angles in Studio |
| Economy balance | ✅ | real playtime vs simulation |
| Tier 1 world, cave storyline, quests, eggs | 🟡 | walk it in Studio |
| Tiers 2-4 world, enemies, guardians, minibosses | 🟡 | terrain walkability, enemy AI |
| 4 bosses with telegraphed mechanics | 🟡 | fight each one |
| Co-op scaling and loot | 🟡 | 2-player test |
| Hazards | 🟡 | damage in play |
| Zone atmosphere | 🟡 | colours in play |
| Arena: practice and same-server ranked | 🟡 | 2-player test |
| Arena: cross-server queue | ❌ | designed, **off**; needs MemoryStore + Teleport in a published place |
| Arena leaderboard screen | ⬜ | server side exists, no screen |
| 5 server events | 🟡 | run each with the DEV panel |
| Store (boosts, passes) | 🟡 / ❌ | logic tested with mock receipts; **needs your product IDs** |
| Pass perk visuals | ⬜ | perks only set an attribute |
| Tutorial (6 steps, skippable) | 🟡 | play through it |
| Settings (motion, shake, numbers, volume) | 🟡 | check in play |
| Codex (species index + map) | 🟡 | check in play |
| UI theme and all screens | 🟡 | phone layouts in the device emulator |
| Dev panel (Studio + mock store only) | 🟡 | check it is hidden in a live server |
| Hand-built map | ⬜ | generated greybox only (MAP_BUILDING_GUIDE.md) |
| Sound and music | ⬜ | no audio (no fake IDs); volume settings are ready |
| Logo / game icon | ⬜ | not made |
| Achievements, non-arena leaderboards | ⬜ | not built |
| Creature gallery images | ✅ | `docs/gallery/` (see below) |

Visual previews (offline renders of the procedural creatures, not Studio screenshots):
[tier 1](gallery/tier1.png), [tier 2](gallery/tier2.png), [tier 3](gallery/tier3.png),
[tier 4](gallery/tier4.png), [exiled](gallery/exiled.png). There are no in-game screenshots,
because the game hasn't been run in Studio.

## 6. Things only you can do
1. **Max Players = 16**: Creator Dashboard → the place → Places → Max Players. Code can't set it.
2. **Publish privately** when you want to test live services (File → Publish to Roblox, keep it
   private). Do not make it public.
3. **Real saving in Studio** (optional): Game Settings → Security → Enable Studio Access to API
   Services, then set `GameConfig.Data.UseMockInStudio = false`. Use a test place, not a live one.
4. **Store products**: create the developer products (XpBoost30, CoinBoost30) and game passes
   (FieldAgent, LabDecor) in the Creator Dashboard, then put the real numeric IDs into
   `MonetizationConfig.luau`. Until then they stay disabled. Steps: [STUDIO_SETUP.md](STUDIO_SETUP.md).
   Never type made-up IDs; test purchases only in Studio, where Roblox doesn't charge.
5. **Cross-server arena** (later): needs a published place with MemoryStore and TeleportService, then
   `ArenaConfig.CrossServerEnabled = true`. Read [ARENA.md](ARENA.md) first.
6. **Icon, thumbnails, sounds**: make or license them yourselves and upload them under your account.

## 7. Bugs
No bug has been confirmed, because nothing has run in Studio. These are the risks to check first
(also in TEST_REPORT.md §4):
* Tier 2-4 terrain and enemy decorations were placed from code only; expect offsets and spots you
  can fall through.
* Weapons may be held at the wrong angle (`WeaponArt` / `Tool.Grip`).
* Toxic Night changes the time of day for the whole server and restores it afterwards.
* Capsule Storm skips capsules when the world capsule cap is reached.
* The codex and atmosphere screens were type-checked but never shown on a screen.

## 8. Next steps, in order
1. Studio checklist (TEST_REPORT.md §3), one player, then two players.
2. Fix what breaks; add a test for anything that was a logic bug.
3. Phone layouts in the device emulator.
4. Product IDs, then a private published test of purchases and saving.
5. Then the P1 list in TODO.md (leaderboard screen, pass perks, achievements, sounds, icon).
