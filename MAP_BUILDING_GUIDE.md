# Map Building Guide (Studio)

How to build the world by hand in Roblox Studio **without code touching your work**, and how gameplay finds things in it. Written for beginners. Read "Safety rules" first.

## 1. How the map works

The game reads the map through **markers**: ordinary Parts with a **CollectionService tag** and a few **Attributes**. Code never needs to know where your mountains are. It only needs the markers.

There are two **map modes** (`src/shared/Config/WorldConfig.luau`, `WorldConfig.MapMode`):

| Mode | What happens at server start |
|---|---|
| `"Generated"` | Code builds a greybox `Workspace.World` (attribute `MH_Generated = true`) and rebuilds it every start. |
| `"Authored"` | Your hand-built `Workspace.World` is used **as it is**. Code only reads markers inside it. |
| `"Auto"` (default) | If `Workspace.World` exists **without** the `MH_Generated` attribute it is Authored, otherwise Generated. |

Things the server creates while the game runs (lab buildings, capsules, enemies, NPC models, quest objects, shortcut pads) go in **`Workspace.Runtime`**. Never build anything there yourself: it is deleted and recreated every start.

## 2. Safety rules (read this)

1. **Code never deletes or changes an authored `Workspace.World`.** It only deletes a World that has `MH_Generated = true`. In "Generated" mode with a hand-built World, the server **stops with an error** instead of deleting it.
2. **Terrain:** generated mode only writes terrain if the place has **no terrain at all** (`Terrain:CountCells() == 0`). Sculpted terrain is never overwritten.
3. **Don't name anything `Runtime`** in Workspace (the server refuses to start rather than delete it).
4. **Rojo does not own Workspace.** `default.project.json` only syncs scripts, and Workspace has `"$ignoreUnknownInstances": true`. `rojo serve` never deletes your World. **Never add `World` or `Terrain` to `default.project.json`.**
5. **`rojo build` makes a fresh place file without your World.** Use it for testing scripts only. Never publish a rojo-built file over the real place.
6. **Back up before big edits** (section 10).
7. Missing or wrong markers are printed at server start as one list starting `[MapBuilder] Authored world has N marker problem(s)`. Missing **required** markers (hub spawn, the 16 lab plots, the five main stations) stop the server with `[MapBuilder] the world cannot be used:` and the list.

## 3. Folder layout (recommended)

Only markers matter to the code, but keep this structure so both developers find things:

```
Workspace
  World                      (Model or Folder. NO MH_Generated attribute)
    SafeHub                  Buildings, Shops, BasePlots (lab plot markers), SpawnPoints
    Biomes
      Tier1                  Terrain decorations, Paths, CapsuleSpawnPoints, EnemySpawnPoints,
                             GuardianMarkers, BossArenas
      Tier2 / Tier3 / Tier4
    CaveNetwork              Entrances, Tunnels, NPCMarkers, QuestMarkers, ParkourCourses,
                             RewardChambers, ShortcutMarkers
    ReservedExpansionAreas   (only MH_Reserved markers, nothing else)
    Connections              (MH_Gate markers)
  Runtime                    (created by the server, never edit)
```

Terrain itself stays in `Workspace.Terrain` (that is how Roblox stores it). The tree above is only grouping.

## 4. Adding a marker (step by step)

1. In the Explorer, right-click the folder, choose **Insert Object → Part**.
2. Rename it (any name, e.g. `CapsuleSpawn_B_07`).
3. Properties: **Anchored = true**, **CanCollide = false**, **Transparency = 1** (or 0.5 while building), **CanQuery = false**.
4. **Tag it.** View → **Tag Editor**, select the part, type the tag (e.g. `MH_CapsuleSpawn`) and press Enter. Or select it and use Properties → **Tags**.
5. **Add attributes.** Properties panel → bottom → **Add Attribute** (the + button). Choose the type exactly as listed below (**string**, **number** or **boolean**). Names are case-sensitive.
6. Place the part where the thing should be: **on the ground**, the part's position is used.

## 5. Every marker

Types: `string`, `number`, `boolean`. "Required" means the server stops without it. "Reported" means a missing one is listed as a problem and that feature stays off.

### Hub and labs

| Tag | Instance | Attributes | Notes |
|---|---|---|---|
| `MH_HubSpawn` | **SpawnLocation** | - | Required. Where players appear. Set Duration = 0, Neutral = true. |
| `MH_LabPlot` | Part | `LabIndex` number (1-16) | Required: all 16. Size about 40 × 1 × 40. **Top face = lab floor height. The part's Front face points where the door goes (toward the plaza).** Studio shows Front with the "Show Orientation" / move-gizmo arrows. Rotate only by 90° steps. Keep the plot flat and empty: the server builds the lab building on it. |
| `MH_Station` | Part (the counter) | `StationId` string | Required: `WeaponShop`, `BackpackShop`, `EnchantStation`, `ScientistStation`, `SellStation`. Optional: `Leaderboards`, `QuestCenter`, `MutantIndex`. The server adds the prompt to this part. Must be inside the hub (safe zone). |

### Gameplay spawns

| Tag | Attributes | Notes |
|---|---|---|
| `MH_CapsuleSpawn` | `Tier` number, `Region` string (`A`/`B`/`C`), optional `Luck` number (default 1), optional `Cave` boolean | Reported if none exist. Region decides the loot table. Cave = true puts it in the cave pool. |
| `MH_EnemySpawn` | `EnemyId` string, `Tier` number, `Region` string | One enemy per marker. EnemyId must exist in `CombatConfig.Enemies` (e.g. `ToxicSlime`, `SporeBeast`, `ExiledHusk`). It is scaled for its Region. |
| `MH_Guardian` | `GuardId` string, `EnemyId` string, `Tier` number, `Region` string | EnemyId must be a guardian (`CapsuleGuardian`, `CorruptedGuardian`, `ContainmentGuardian`). Drops one reserved capsule. |
| `MH_BossArena` | `BossId` string, `Tier` number, `Region` string | Centre of the arena floor. BossId: `Tier1Boss` (Rot King), `SporeMatriarch`, `ContainmentSentinel`, `ExiledWarden`. Reported if a configured boss has no marker. |

### Cave and quests

| Tag | Attributes | Notes |
|---|---|---|
| `MH_NPC` | `NpcId` string | The NPC stands on this part (its Front face is the way it looks). Ids: `LostResearcher`, `FormerTechnician`, `TunnelCartographer`, `RogueScientist`, `ExiledCaretaker`, `SilentEngineer`, `ForgottenGuardian`, `LastResearcher`. |
| `MH_QuestObject` | `ObjectId` string | The server puts a glowing object with a prompt here. Ids are in `QuestConfig.Objects` (e.g. `Notes_Page`, `Terminal_1`, `Sanctum_Cradle`). Reported if missing. |
| `MH_Landmark` | `LandmarkId` string, `Radius` number | Being within Radius studs counts as "discovered" (`LM_RadioTower`, `LM_Waterfall`, `LM_BrokenBridge`, `LM_BlueMushrooms`). |
| `MH_ParkourCheckpoint` | `CourseId` string, `Index` number | A touch pad. **Index 1 = start, highest = finish, no gaps.** Make it a box about 1 stud above the platform, as wide as the platform, 3 high, CanCollide = false. Courses: see CAVE_DESIGN.md. |
| `MH_Shortcut` | `ShortcutId` string, `End` string (`A` or `B`) | Both ends needed. Never put an end inside the hub or a lab. Ids: `SC_ServiceLift`, `SC_CollapseBridge`. |

### Zones and areas

| Tag | Attributes | Notes |
|---|---|---|
| `MH_Zone` | `ZoneName` string, optional `Safe` boolean, `Tier` number, `Region` string, `CaveLayer` number, `StoryGate` string, `GateMessage` string | Optional override box. Checked **before** the config zones (after labs). Rotate only by 90°. Use it when your hand-built geography doesn't match the boxes in WorldConfig/CaveConfig. **If you cover a story-gated area (cave layer 4 = `CH4`, reward chamber = `WardenDefeated`), copy the StoryGate attribute or the gate disappears.** |
| `MH_Reserved` | `ReservedId` string | Marks a reserved area. Put **nothing** else inside. |
| `MH_Gate` | `ConnectionId` string | A world-graph connection (ids in `WorldConfig.Connections`). Informational for now. |

**Zones by default come from config.** Tier regions, cave layers, boss arenas and reserved areas are boxes in `WorldConfig.luau` / `CaveConfig.luau`. If you build the world at the same coordinates, nothing else is needed. If you move things, either edit those boxes (a code change, then run the tests) or add `MH_Zone` override parts.

## 6. Terrain, mountains and cliffs

* Use **Home → Editor (Terrain Editor)**: Generate is NOT needed. Use **Add**, **Subtract**, **Grow**, **Smooth**, **Flatten** and **Paint**.
* Suggested materials (match the greybox): region A Grass, B LeafyGrass, C Mud with Rock cliffs, boundary mountains Rock/Basalt, river Water.
* Keep the plateau for region C at y ≈ 16 with ramps (players walk up slopes under about 40°).
* Boundary mountains should be at least 70 studs high so nobody leaves the world.
* Avoid accidental safe pockets: everything outside the hub box is a danger zone, but a hole a player can hide in near the hub exit is still bad for PvP.

## 7. Cave tunnels and dead ends

1. Fill a large rock block with the Terrain Editor (**Add**, material Rock/Slate) where the cave goes.
2. **Subtract** the rooms and tunnels (sphere brush, size 14-30). Keep tunnels at least **14 studs wide and high** (mobile camera + fights).
3. Ramps between layers: keep slopes under 30° (the tests check the config layout).
4. Every dead end needs a purpose: an NPC, a quest object, a course, a landmark, a sealed door or a shortcut end (CAVE_DESIGN.md lists them).
5. Light: add `PointLight`s (Brightness 1-2, Range 20-30) to small glowing parts. Avoid hundreds of lights (mobile).
6. Put the cave markers (NPC, objects, courses, shortcut ends, enemy/guardian/boss/capsule spawns with `Cave = true`) in `World.CaveNetwork`.

## 8. Linked parkour and secret rewards

* Platforms: Anchored parts, at most **6 studs gap edge to edge** and **5 studs rise** per jump (the default jump reaches about 7 high / 8 far; the test for the config courses uses these limits).
* One `MH_ParkourCheckpoint` per platform with Index 1..N in order. The server only counts them in order and checks the speed between them (no teleporting).
* A quest parkour is finished when its last pad is reached while the quest needs it (the quest is in `QuestConfig`).
* A **secret** course is finished the same way; its one-time reward is in `QuestConfig.HiddenRewards` (`Course = "<CourseId>"`). Secrets are listed only in SECRET_CONTENT.md: no signs, no journal entry.

## 9. Gates, safe zones, bosses and shortcuts

* The generated safe zone follows `MapLayout.HubZone` from x = -150 to 150 and z = -150 to 300. The north, east and west gates have interior baffles. The south garden path turns west toward the radio tower. The 16 lab plots now use individual elevations and door directions. Check the matching approaches with `tools/studio_campus_check.luau` in a generated Play session.
* Tier gates: build a visible gate at each `WorldConfig.Connections` position. The real gate is the server's zone check, so a gap in your wall cannot skip it.
* Boss arena: a flat floor at least `radius × 2` across (Rot King 88 studs), a wall ring with an entrance, and room to dodge the red slam circles.
* Shortcut ends: a flat area at least 8 × 8 studs.

## 10. Save, back up, share, export, import

What Rojo handles: **only the scripts** in `src/`. Everything you build in Studio (Workspace.World, Terrain, Lighting changes, models) lives **only in the place**. GitHub does not store it. There is no reverse sync from Studio to GitHub.

* **Team Create** (both developers in one place): edits are shared live. Publish regularly (**File → Publish to Roblox**) so a version is saved on Roblox.
* **Version history:** the Creator Dashboard keeps place versions (open the place's settings on create.roblox.com and look for the version history; you can restore an older version). Check the current Roblox docs if the menu has moved.
* **Local backup of the whole place** (includes Terrain): **File → Save to File As…** → `MutantHunters_World_YYYY-MM-DD.rbxl`. Keep these outside the git repository (or in a private drive); they are big binary files.
* **Export just the World folder:** right-click `Workspace.World` → **Save to File…** → `.rbxm`. Terrain is **not** inside it; terrain only travels in the full `.rbxl` place file (or through Team Create).
* **Import a model:** right-click `Workspace` → **Insert from File…** → choose the `.rbxm`. Check its tags and attributes survived (Tag Editor).
* **Sharing with the other developer without Team Create:** send the `.rbxl` place file. They open it and use `rojo serve` + the Rojo plugin to get the current scripts.
* **Before merging scripts that change markers or config boxes:** start a test server in the real place and read the `[MapBuilder]` output.

## 11. Testing an authored map

1. Keep `WorldConfig.MapMode = "Auto"` (or set `"Authored"` to be strict).
2. Make sure `Workspace.World` has **no** `MH_Generated` attribute.
3. Play (F5). The Output shows `[MapService] map built in …` and any marker problems.
4. Check the manual list in WORLD_TESTING.md, section "Authored map preservation".
5. Stop. Your World must be unchanged (Studio play never saves runtime changes, but confirm the World folder still has all its children).