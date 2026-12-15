# World Testing (v0.3)

TESTING.md covers the v0.1/v0.2 game. This file covers the v0.3 world, the cave, quests, eggs and the 16-player server.

**Important:** everything below the "Automated" section is a checklist for the developers to run **in Roblox Studio**. As of this commit **none of it has been run in Studio**. The automated checks are listed with what they cover and what they cannot see.

## 1. Automated (run from the project root)

```bash
luau tests/run.luau                                   # unit tests: must end with "0 failed"
rojo sourcemap default.project.json -o sourcemap.json
luau-lsp analyze --definitions=<globalTypes.d.luau> --sourcemap=sourcemap.json --platform=roblox src
stylua --check src tests tools
rojo build default.project.json -o build/MutantHunters.rbxlx
luau tools/balance_report.luau                        # balance tables incl. region loot and rewards/hour
luau tools/world_report.luau                          # tiers, routes, regions, cave, NPCs, quests, courses
lune run tools/map_smoke_test.luau .                  # optional, needs Lune (and the sourcemap above)
```

### Unit tests for v0.3
* **World.spec:**
  * hub surrounded by Tier 1
  * region order and tier directions
  * level ranges chain with no gaps
  * cave below the surface and Tier 1 only
  * rooms inside their layer
  * region scaling applied once; guardians and bosses never scaled
  * every enemy and drop key exists
  * only the Rot King counts for progression
  * shortcut ends are never safe
  * 4+ hub exits; world graph; every route checks level AND previous boss; future routes closed
  * pushOutside; Northern Ridge separated
  * exactly 4 reserved areas with no content; loot tables total 100; world table matches the brief
  * rewards-per-hour model; guarded capsule reservation
  * 4 layers, dead ends with a purpose, every room reachable, walkable ramps, story gates
  * at most 2 secret courses; parkour gaps fair
* **Quest.spec:**
  * config integrity (givers, objects, courses, landmarks, eggs, cooldowns)
  * NPCs spread out; dialogue ≤ 140 characters; cave not required for tiers
  * prerequisites; ordered objectives; activation sequences reset; discover counts once
  * **claim exactly once**; progress survives a save/load round trip
  * no progress stored in advance; full chain unlocks in order; Sanctum gate
  * exclusive branch; repeatable cooldown; hidden rewards once (cradle needs the Warden)
  * NPC offer order
  * parkour: in order, skip, teleport, no start, fall keeps progress, expiry
  * eggs: Exiled is a family; hatch once; full storage refused; species exist
* **DataSchema.spec:** v3 migration from v1 and v2, defaults, sanitize of the Quests, Story and Collection data, repair on load.
* **Config.spec:** 16 labs, 16 distinct plots, a 17th player gets no lab, a freed lab is reused.

### Lune map smoke test (headless MapBuilder and WorldGenerator)
It runs the **real** MapBuilder and WorldGenerator code against Lune's Roblox instance library. It checks:
* the generated build runs with no warnings
* `MH_Generated` and `MH_Runtime` attributes are set
* 16 labs in Runtime.PlayerBases, every door facing the plaza, with no overlapping lab zones
* stations found; capsule, cave, enemy, guardian, arena, NPC and course markers found; no marker problems
* a rebuild replaces the old generated World
* **authored mode**: the hand-built World is the same instance with the same descendant count, hand-built parts are kept, terrain is not written, labs are rebuilt in Runtime
* a missing lab plot gives a clear error
* Generated mode refuses to delete an authored World
* a foreign `Workspace.Runtime` is not deleted

What it **cannot** see: physics, real terrain voxels (Terrain calls are stubbed), Touched/ProximityPrompt events, the client, DataStores, networking, performance.

### Results of the last run
See DEVELOPMENT_LOG.md (v0.3 entry) for the exact numbers of the commit that added this file.

## 2. First launch of v0.3 in Studio

1. `rojo serve`, then connect from Studio. Alternatively, open `build/MutantHunters.rbxlx`.
2. With the default `WorldConfig.MapMode = "Auto"` and an empty place, the server generates the greybox world. The Output window should show `[MapBuilder]` lines with no errors.
3. **Game Settings → Places → Max Players = 16** on the Creator Dashboard for the published place. The code can't set this.
4. Play Solo once and walk from the hub to each region, the cave entrance and a gate.

## 3. Manual checklist (Studio)

Tick each item in DEVELOPMENT_LOG.md when done. Use **Local Server** with 2-3 players for the multiplayer items.

### World and regions
- [ ] Hub spawn is safe; the 16 labs ring the plaza with doors facing it; the shop, scientist, sell, backpack and enchant stations work.
- [ ] Leaving the hub by each of the 4 exits puts you in Tier 1 Outer (HUD: region name + recommended levels).
- [ ] Inner (B) and Deep (C) feel harder. Enemy HP and damage match ZONE_BALANCE.md (check one of each).
- [ ] Region signs are readable; reserved areas are empty and not a safe zone.
- [ ] Tier 2-4 gates: a low-level player is pushed back out with a clear message, at the main gate and anywhere else along the tier border (walk along it, try jumping, try a ridge).
- [ ] Extraction: time the three routes back to the hub with a full backpack (WORLD_DESIGN.md target 20-30 s / 35-45 s).

### Gate bypass from alternate routes (security)
- [ ] Walk into a locked tier from **every** direction (gate, ridge, cliff, water). The tier check is zone-based, so all must eject.
- [ ] Get pushed out next to another locked zone. You must land at the hub spawn, and carried capsules must follow the anti-teleport rule.
- [ ] Without CH4, enter the Sanctum (layer 4) via the Sentinel arena tunnel → sent back to (-120,-136,-170) with the gate message.
- [ ] Without `WardenDefeated`, enter the reward chamber → sent back.
- [ ] Before Q6, use a shortcut pad → "It's jammed...". After Q6, try it **carrying a capsule** and then **combat-tagged** → refused both times.
- [ ] Exploit test: give a test account Q6 shortcuts but no CH4. The shortcuts must still never put you inside the Sanctum.

### Cave
- [ ] Both entrances lead in; the hidden one has no sign. All 4 layers are reachable; ramps are walkable; no gaps in the terrain.
- [ ] HUD shows the cave layer name. Enemies wake when you get near and sleep when you leave (watch the server script performance).
- [ ] Containment Guardian, Containment Sentinel and Exiled Warden: phase 2 triggers; leaving for 12 s resets them; credit and drops go to the right players.
- [ ] Sealed doors are closed with signs. You cannot pass them.

### Quests (single player)
- [ ] Wren offers Q1; Accept → journal shows the quest; the climb counts (HUD "3/5"); the notes only count after the climb.
- [ ] Q2 terminals in the wrong order → "Wrong order..." and reset.
- [ ] Q3 discoveries count once each, in any order, including the radio tower top.
- [ ] Claim gives coins, XP, the egg and the clue; a **second claim** (spam the button) gives nothing.
- [ ] Branch: accept one branch quest → the other disappears from the NPC; abandon → it comes back.
- [ ] Feeding Round: claim, then try again → cooldown line.
- [ ] Full chain to Q8: the title is saved; the Warden kill opens the chamber; the cradle pays once.

### Quest claim across death and reconnect
- [ ] Die halfway through an objective list: finished objectives stay done; an unfinished parkour run is cancelled (start at pad 1).
- [ ] Complete all objectives, **leave the game before claiming**, rejoin → the quest shows "ready to claim"; claim works once.
- [ ] Claim, then leave **immediately** (within 1 s), rejoin → the reward is there and the quest is Claimed. It must not be both missing and claimable, and must not be claimable twice. This needs real DataStores (a private published place with API access) to be meaningful.
- [ ] Two servers: join server A, claim, leave, join server B quickly → session locking must prevent a stale load (v0.2 ProfileStore behaviour).

### Eggs
- [ ] Received eggs appear in the journal Eggs tab. "Open" outside a safe zone is refused; in the hub or lab it hatches one mutant with the family tag.
- [ ] Fill storage to 30 → a quest with an egg reward refuses to claim and stays claimable.
- [ ] Dying in PvP never removes eggs (secured on receipt).

### Parkour
- [ ] Each course is completable with the default character (jump height). Platforms are fair on **mobile** (touch jump).
- [ ] Skipping pads gives no progress; falling keeps progress; a teleport (Studio: move the character with the Move tool) cancels the run.

### 16 players (Local Server, 8+ clients if your PC allows it, otherwise a private published test with friends)
- [ ] Each player gets their own lab. With Max Players = 16 Roblox never sends a 17th player; if it ever did (e.g. Studio with a higher limit), that player gets "All laboratories are taken. You can still explore." and no lab, and nothing breaks.
- [ ] A lab is freed and reused after a player leaves.
- [ ] Server memory and script activity in the Developer Console stay stable for 10 minutes with everyone in different regions.
- [ ] Capsule count never exceeds 100 (`Workspace.Runtime.Capsules`).

### Mobile (device emulator: a small phone and a tablet)
- [ ] HUD place name, Journal button, dialogue box and journal tabs fit and are tappable.
- [ ] The dialogue Next/Accept/Claim buttons don't overlap the jump button.

### Authored map (when the team starts building in Studio)
- [ ] Follow MAP_BUILDING_GUIDE.md: set `MapMode = "Authored"` and place the markers. Play: no `[MapBuilder]` problems in Output.
- [ ] Stop the game: the authored World is **unchanged** (save a copy first and compare part counts).
- [ ] Rojo sync does not delete hand-built parts (`$ignoreUnknownInstances` on Workspace).
