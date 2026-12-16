# World Design (terraced campus)

How the Mutant Hunters world fits together: topology, connections, height, the hub and its 16 labs, the cave, the reserved areas, extraction and where the world will grow.

Directions used in every doc and config: **-Z = north** ("up" on the developer sketch), **+X = east**. Y = 0 is the surface ground in Tier 1. Exact numbers live in `src/shared/Config/MapLayout.luau`, `WorldConfig.luau` and `CaveConfig.luau`. Run `luau tools/world_report.luau` for a readable dump of them.

## Server capacity

* **16 players, 16 labs.** One constant: `MapLayout.MaxPlayers = 16`. Every lab loop, lab zone, spawn budget and test reads it.
* Code does **not** change the real Roblox limit. Also set it by hand: **Creator Dashboard → your experience → Places → (the place) → Settings → Max Players = 16**. Do this on every place that uses this code.
* Spawn budgets (`WorldConfig.CapsuleRegions`, `EnemyGroups`, `MaxWorldCapsules = 100`) are sized for a full 16-player server.

## Topology

```
                 [Reserved: CentralUpper]          [Reserved: UpperRight]
                        TIER 4  (furthest north, terraces at 80, 100, 120)
                          ^                ^
              T3_T4_Path  |                |  T2_T4_Alt (FUTURE, locked; same gate rules)
                          |                |
[Reserved: OuterLeft]   TIER 3 <--ridge--> TIER 2   [Reserved: OuterRight]
   (west, x<-420)         ^  T2_T3_Ridge     ^   (east, x>420)
                          |                  | T1_T2_Gate
                          +---- TIER 1 ------+
                               (C deep north, B middle, A on three sides)
                                    HUB (16 labs, safe)
                          CAVE NETWORK under Tier 1 (4 layers)
```

| Area | Where | Bounds (min, max) | Generated world |
|---|---|---|---|
| Hub | lower centre | (-150, -20, -150) to (150, 250, 300) | yes |
| Tier 1 Contaminated Forest | north, east and west of the hub | x -420..420, z -620..300 | yes |
| Tier 2 | east | x 420..920 | industrial plateau |
| Tier 3 | west | x -920..-420 | crystal canyons |
| Tier 4 | furthest north and highest (y 60-600) | z -1250..-850 | snow terraces and giant crystal |
| Cave network | under Tier 1, y -18 to -215 | 4 layers | yes |

### World graph (`WorldConfig.Connections`)

| Id | Kind | From → To | Status |
|---|---|---|---|
| Hub_T1_North / East / South / West | Open | Hub → T1 | north, east, west and the westbound garden trail |
| T1_T2_Gate | Gate | T1 → T2 | ascend from the deep plateau |
| T2_T3_Ridge | Gate | T2 → T3 (Northern Ridge) | check destination unlock |
| T3_T4_Path | Gate | T3 → T4 | check destination unlock |
| T2_T4_Alt | AltGate | T2 → T4 | FUTURE, locked |
| Cave_T1_Main | Cave | T1 → Cave | open (entrance at (240, 0, -270), region A) |
| Cave_T1_Sinkhole | Cave | T1 → Cave | open, hidden (behind the waterfall area, (-240, 0, -140)) |
| Cave_T2_Sealed | Cave | Cave → T2 | FUTURE (blast door in layer 2) |
| Cave_T3_Concealed | Cave | Cave → T3 | FUTURE (rusted vent in layer 3) |

**Every route checks the destination.** `WorldLogic.canUseConnection` and the zone check both use `tierAccess`: the destination tier's minimum level AND the previous tier's final boss. The alternative T2→T4 route grants nothing the main path wouldn't. Even a route nobody thought of (a glitch, a wall climb) ends in the same server zone check: `ProgressionService` pushes the player a few studs back out of a locked tier zone (not to the hub, so it is not a free trip home).

### Elevation

* Hub and T1 Outer/Inner: y = 0.
* T1 Deep plateau (region C): y = 16, reached by three ramps (west trail, central bridge, east ravine). The Rot King arena is on the plateau.
* T2 rises to 40 from the east road at z = -540. The ridge climbs west to T3 at 64. Each crystal canyon drops to 50.
* The summit trail at x = -490 leads north to the first terrace at 80. The next two terraces are at 100 and 120.
* Distant scenery on the north wall frames the arrival view. The panorama puts the factory on the left and crystals on the right. Follow the marked paths to the actual playable areas in the east and west.
* Cave: layer 1 floor y -50, layer 2 -95, layer 3 -140 (collapse pit -165), layer 4 -190.

## The hub

* The 300 × 300 plaza leads to safe gardens in the south. The safe zone extends to z = 300. Three 28-stud gates and their baffles lead into the forest. The radio trail runs west through x = -150 at z = 235.
* Each player arrives on the promenade facing the Institute. Respawning places the player in their assigned lab. The generated view releases its shoulder offset as the player moves, zooms or turns.
* **16 labs** occupy staggered plots and terraces from y = 0 to 12. Each building is 36 studs wide. Use `MapLayout.GetLabPlacement` for the center and door direction. The runtime labs live under `Workspace.Runtime.PlayerBases`.
* Gear, Backpacks and Enchantments are in the west. Scientists and Sell Station are in the east. The portal opens the arena panel. MENU provides the journal and codex. RANKS sorts current players by level and shows coins. Arena rating is separate.
* The institute, animated creatures in the gardens and lab windows, and field suit are visual. The existing server services still own inventory, research, currency, combat and progression.
* Visitors can't steal: labs keep the v0.2 rules (owner-only deposit pad, door control, only the owner's capsules are stored).

## Tier 1 regions

| Region | Name | Where | Recommended levels | Ground |
|---|---|---|---|---|
| A | Outer Forest | west, north and east of the campus | 1-3 | grass |
| B | Inner Forest | north band + west/east strips | 4-7 | leafy grass, giant mushrooms |
| C | Deep Forest | the northern plateau, z -620..-460 | 8-10 | mud, crystals |

The central southern approach belongs to the safe gardens. Region A runs along both sides of those gardens. Difficulty grows going north and outward. Zones are checked C, then B, then A, so the deeper box wins where they touch. Scaling is in ZONE_BALANCE.md.

Landmarks on the surface: the **Radio Tower** (south-west, quest parkour), the **Waterfall** (west, near the hidden sinkhole), the **Central Bridge** over the river, the **Spore Matriarch** clearing (region B, west), the **Rot King arena** (region C, centre north) and two **guardian plinths** (B east, C west).

## Reserved areas

Four areas from the developer sketch (red marks), `WorldConfig.ReservedAreas`:

| Id | Box |
|---|---|
| Reserved_OuterLeft | (-1080, -18, -500) to (-940, 400, -100) |
| Reserved_CentralUpper | (-160, -18, -830) to (160, 400, -740) |
| Reserved_OuterRight | (940, -18, -300) to (1080, 400, 100) |
| Reserved_UpperRight | (700, -18, -1150) to (1000, 600, -850) |

They contain flat ground and an invisible `MH_Reserved` marker **only**. A test fails if any spawn, NPC, object, course, shortcut or arena is placed inside one, or if one overlaps a tier or the cave. Zones inside them are not safe.

## Extraction

Three marked routes from the deep plateau back to the hub (`WorldConfig.ExtractionRoutes`):

| Route | Kind | Path |
|---|---|---|
| T1_West_Trail | Long (safer: cover rocks, gentle ramp) | plateau west → Matriarch clearing → west hub exit |
| T1_Central_Bridge | Short (exposed bridge, passes the Rot King plateau edge) | plateau → central bridge → north hub exit |
| T1_East_Ravine | Long | plateau east → guardian ravine → east hub exit |

Targets from the brief: long 35-45 s, short 20-30 s. **Not measured in Studio yet.** Path length along the waypoints at walk speed 16: central bridge ≈ 330 studs ≈ 21 s (inside the target), west trail ≈ 890 studs ≈ 56 s and east ravine ≈ 915 studs ≈ 57 s (both **too long**: shorten them or move their start points before balancing; listed in TODO.md). The cave adds two more ways in and out (main entrance, hidden sinkhole), and the Service Lift shortcut once unlocked (never while carrying, see CAVE_DESIGN.md).

## Tiers 2-4 (Stage E)

Built by `server/World/TierWorld.luau` (terrain) and `WorldGenerator.buildGameplay` (markers), all from
`WorldConfig`. Greybox only; the owners can replace any of it with an authored map.

| Tier | Zone | Where | Surface (A / B / C) | Landmarks |
|---|---|---|---|---|
| 2 | Toxic Wasteland | east of T1, entered through the T1 east gate | 16 / 16 / 16 | slag heaps, 3 smokestacks (the middle one is the parkour climb), acid basin, pipe runs |
| 3 | Crystal Expanse | west, reached over the northern ridge from T2 | 16 / 16 / 16 | two canyons (x -580 and x -750) with three bridges each, the Crystal Spire climb, resonance pylons |
| 4 | Forbidden Summit | north mesa, reached by the summit trail from T3 | 80 / 100 / 120 | terraces joined by ramps, the giant crystal, the ZERO complex around the final arena |

Every tier has 3 ordinary enemy archetypes, an elite, a capsule guardian, 2 miniboss arenas, a main boss
arena, visible capsule regions, 2 hidden capsule sites, a parkour course, a field-research NPC with
3 quests, and hazards that warn before they hurt (`WorldConfig.Hazards`). Routes between tiers are
gates checked by `ProgressionService` zone ejection (level + previous tier's boss), as for T1.

## Expansion plan

* All four tiers are built. New content goes into WorldConfig (markers) and TierWorld (terrain).
* The cave already has a sealed T2 exit (layer 2 blast door) and a concealed T3 exit (layer 3 vent). They stay closed for now.
* Reserved areas stay empty until the owners decide what goes there.
* World events (Experimental Capsule Crash) have a loot table (`LootTables.Event`) but no service yet.