# Cave Design: "The Exiled Experiments" (v0.3)

The central cave network under Tier 1 is **optional content**. It never gates tier progression and gear never unlocks it. All numbers are in `src/shared/Config/CaveConfig.luau`. Print the whole layout with `luau tools/world_report.luau`.

## 1. Layers

| Layer | Name | Region (enemy scaling and loot) | Floor y | Access |
|---|---|---|---|---|
| 1 | Forgotten Entrance | A | -50 | two surface entrances in Tier 1 Outer |
| 2 | Abandoned Research Tunnels | B | -95 | ramp from L1_Descent |
| 3 | Exiled Depths | C | -140 | ramp from L2_Descent |
| 4 | Exiled Sanctum | C | -190 | **story gate CH4** (Q7 reward). Without it you are sent back to (-120,-136,-170) |

Inside layer 4, the **Exiled Reward Chamber** is a second gated area that needs the `WardenDefeated` flag.

Each layer has its own zone box (`CaveConfig.Layers[].Zone`). ZoneService sets the player attributes `Region` and `CaveLayer`, so the HUD shows "Exiled Depths (layer 3)" and the recommended level. Cave zones are **not safe zones**: PvP rules are the same as in the forest.

## 2. Layout (top view, -Z = north)

```
 Layer 1 (y -50)                          Surface entrances
   L1_EchoPocket*   L1_BlueMushrooms*        Entrance_Main (240,0,-270) -> L1_Mouth
        |                 |                  Entrance_Sinkhole (-240,0,-160, hidden) -> L1_RootHollow
   L1_RootHollow -- L1_Junction -- L1_Fork -- L1_Mouth
        |               |                       |
   L1_Descent      L1_NotesShaft*          L1_SupplyRoom*
        |
 Layer 2 (y -95)
   L2_Descent -- L2_SpecimenVault -- L2_Landing -- L2_Hub -- L2_ControlRoom -- L2_EastTunnel -- L2_SealedT2Exit*
        |                               |            |   \
        |                    L2_CartographerNook*  L2_MaintenanceBay*  L2_BridgeChasm -- L2_ContainmentLab*
 Layer 3 (y -140)
   L3_GuardianPost* -- L3_CaretakerHollow* -- L3_Landing -- L3_NestCaverns -- L3_ConcealedT3Exit*
        |                                       |
   L3_SentinelArena                        L3_Collapse (pit, parkour) -- L3_EngineerRefuge* -- L3_PowerRoom
        |
 Layer 4 (y -190)
   L4_ArchiveVault* -- L4_Antechamber -- L4_LastResearcherCell*
                            |
                       L4_BossHall -- L4_RewardChamber (WardenDefeated)
```
`*` = dead end (14 in total). Every dead end holds something: an NPC, a quest object, a sealed future exit, a secret course or a supply capsule. This rule makes exploring worthwhile.

There are 34 rooms and 33 tunnels. Tunnels are 14 × 14 studs. Tunnels between floors at different heights become ramps.

## 3. Room kinds

* **Room**: a junction or corridor space. Enemies and natural capsules spawn here.
* **DeadEnd**: a side room with a landmark (BlueMushrooms, CollapsedCrates, ResearchCamp, DrippingStone, DeadLights, BlastDoor, ScratchedArrows, BrokenContainment, HangingRoots, VentGrate, HummingCables, StoneSentry, CandleCell, Archive).
* **Chamber**: a larger space with a feature: BridgeChasm (parkour), SpecimenVault (guardian), NestCaverns (eggs), Collapse (a pit 25 studs deep with a parkour crossing), RewardChamber.
* **Arena**: a boss room. L3_SentinelArena is 70 × 70; L4_BossHall is 90 × 90.

Clues name landmarks ("the room with the stone soldier"), never coordinates.

## 4. Enemies and encounters

| Where | What |
|---|---|
| L1_Fork, L1_Junction, L1_RootHollow | Sludge Crawler ×2/×1/×2 (region A) |
| L2_Hub, L2_EastTunnel, L2_Landing | Tunnel Lurker ×2/×2/×1 (region B) |
| L3_NestCaverns, L3_Landing, L4_Antechamber | Exiled Husk ×3/×2/×2 (region C) |
| L2_SpecimenVault | Containment Guardian (Q4 kill, guarded capsule) |
| L3_SentinelArena | Containment Sentinel, mini-boss (Q7 kill) |
| L4_BossHall | Exiled Warden, optional cave boss (Q8 kill, sets `WardenDefeated`) |

Enemy AI only runs when a player is within `WorldConfig.EnemyActivationRange` (160 studs). An empty cave costs almost nothing on the server. Bosses and guardians that have been hurt keep updating, so their 12-second reset still runs.

## 5. Capsules in the cave

Six natural capsule spawn points: L1_SupplyRoom, L1_Junction, L2_EastTunnel, L2_Landing, L3_NestCaverns and L3_Landing. At most 4 are alive at once, with one spawning every 9 s. The rarity table follows the layer's region. A cave trip is long, so capsules carried out of the cave are at risk on the way back to the hub. That risk is intended.

## 6. Future exits (built closed)

| Door | Room | Connection | Sign |
|---|---|---|---|
| Door_T2Exit | L2_SealedT2Exit | Cave_T2_Sealed | "BLAST DOOR - SEALED / Toxic air beyond." |
| Door_T3Exit | L3_ConcealedT3Exit | Cave_T3_Concealed | "A vent grate, rusted shut. / Cold air from the west." |

When Tier 2 or Tier 3 is built, these can open as alternative routes. **Before opening one**, make sure that leaving through it puts the player in a zone with the same tier gate as the tier's main gate: ZoneService and ProgressionService eject the player from a locked tier wherever they enter it. Also add a test in `tests/World.spec.luau` that the connection is listed in `WorldConfig.Connections`.

## 7. Shortcuts

| Shortcut | Ends | Unlocked by |
|---|---|---|
| SC_ServiceLift "Service Lift" | L3_PowerRoom ↔ surface (-240,0,190), Tier 1 Outer, **not the hub** | Q6 |
| SC_CollapseBridge "Restored Catwalk" | L3_Landing ↔ L3_EngineerRefuge (skips the Collapse jumps) | Q6 |

You cannot use a shortcut:
* while carrying capsules (so it can't be used for instant extraction)
* while combat-tagged
* when the far end is a safe zone (neither end is one)
* when the far end is in a zone your tier or story progress doesn't allow

There is a 5-second cooldown per player (`SHORTCUT_COOLDOWN` in QuestService).

## 8. Performance (16 players)

* Terrain is carved once at server start: about 280 FillBlock and 54 FillBall calls, counted by the smoke test. On an authored map, terrain is never written if it already has cells.
* 17 regular cave enemies (CaveConfig.EnemySpawns) plus a guardian and two bosses. All of them sleep while no player is near.
* NPCs have no Humanoid (anchored parts only).
* `StreamingEnabled` stays false in v0.3, because the zone, checkpoint and NPC code expects every part to exist on the server and the client. Turning streaming on is a TODO, and the client UI must be reviewed before doing it.

## 9. Changing the cave

* **Generated map:** edit `CaveConfig` (rooms, tunnels, placements). Then run:
  ```bash
  luau tests/run.luau
  luau tools/world_report.luau
  lune run tools/map_smoke_test.luau .
  ```
  World.spec checks that every NPC, object, course and shortcut is placed inside an existing room, and that no shortcut end is in a safe zone.
* **Authored map:** build the cave in Studio and place the tagged markers (MAP_BUILDING_GUIDE.md). The layer zone boxes in CaveConfig are still used, unless you add `MH_Zone` override parts.
