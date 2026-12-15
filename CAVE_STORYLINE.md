# Cave Storyline: "The Exiled Experiments" (v0.3)

All dialogue and rewards are data in `src/shared/Config/QuestConfig.luau`. Nothing here is hard-coded in a service. Secret content is described only in SECRET_CONTENT.md (developer-only).

## 1. The story in one paragraph

Years ago a research company made mutants "stronger every year" in labs under the forest. The unstable specimens were "exiled" to the deepest tunnels, behind a guard machine, the **Exiled Warden**. Then the tunnels collapsed with the researchers inside. The player follows a trail of survivors downward and learns that the exiled creatures were never monsters: "We were the experiment." The story ends with two sealed doors (toward Tier 2 and Tier 3) that "won't hold forever". That is the hook for future chapters.

## 2. Chapters

| Chapter | Name | Unlocked by | Opens |
|---|---|---|---|
| CH1 | Echoes Below | start | Q1-Q3 |
| CH2 | The Containment | Q3 reward | Q4, Q5, the Nest branch, Feeding Round |
| CH3 | Power and Keys | Q5 reward | Q6, Q7 |
| CH4 | The Sanctum | Q7 reward | the Sanctum (layer 4) story gate, Q8 |

## 3. Quest chain

```
Q1 Scattered Notes (Wren, L1)  ->  Q2 Dead Terminals (Bram, L2)  ->  Q3 The Torn Map (Ivo, L2)  [CH2]
  ->  Q4 Specimen 7 (Voss, L2)  ->  Q5 The Lost Clutch (Maro, L3)  [CH3]
        |-> Branch_Nest (choose ONE): QB Samples for Science (Voss)  OR  QB Shelter the Young (Maro)
        |-> QR Feeding Round (Maro, repeatable every 20 h)
  ->  Q6 Restore Power (Kit, L3)  ->  Q7 Key of the Deep (Sentry Unit 0, L3)  [CH4]
  ->  Q8 The Exiled Truth (Rook, L4)  ->  reward chamber opens (WardenDefeated)
```

| Quest | What the player does | Main rewards |
|---|---|---|
| Q1 Scattered Notes | parkour up the research camp shaft, take the notes | 150 XP, 100 coins, Starter Mystery Egg, clue → Bram |
| Q2 Dead Terminals | take a fuse, then power terminals left → right → back (a wrong order resets) | 220 XP, 150 coins, Plating I, clue → Ivo |
| Q3 The Torn Map | discover radio tower top, waterfall and old bridge; climb the chasm wall; take the fragment | 300 XP, 200 coins, Cave Mystery Egg, clue → Voss, **CH2** |
| Q4 Specimen 7 | kill the Containment Guardian, retrieve the sample | 400 XP, 300 coins, Scholar I, clue → Maro |
| Q5 The Lost Clutch | recover 3 Exiled eggs from the glowing nests (quest items, not rewards) | 500 XP, 350 coins, clue → Kit, **CH3**, flag MetTheExiled |
| QB Samples for Science | take a spore cluster for Voss | 350 XP, 250 coins, Scholar II, flag SidedWithScience |
| QB Shelter the Young | take Maro's blanket, cover the nest | 350 XP, 150 coins, **Exiled Nest Egg**, flag SidedWithCaretaker |
| QR Feeding Round | drive off 5 Exiled Husks | 120 XP, 200 coins (20 h cooldown) |
| Q6 Restore Power | throw relays near-left → far-left → far-right | 600 XP, 400 coins, Swiftness I, both shortcuts, clue → Sentry |
| Q7 Key of the Deep | kill the Containment Sentinel, take the key | 800 XP, 600 coins, Deep Mystery Egg, clue → Rook, **CH4** |
| Q8 The Exiled Truth | recover the archive drive, kill the Exiled Warden | 1200 XP, 1000 coins, **Sanctum Exiled Egg**, title "Keeper of the Exiled", final clue |

### The branch choice
QB_ScienceSamples and QB_ShelterTheYoung share `ExclusiveGroup = "Branch_Nest"`. Accepting one closes the other for good; the offer text says this before the player accepts. Abandoning the active branch quest reopens the choice, because nothing is claimed yet. Once one branch is **claimed**, the other stays Locked forever. Both branches are optional, so neither is needed for Q6-Q8.

## 4. Quest-related parkour

| Course | Where | Used by | Checkpoints |
|---|---|---|---|
| PK_NotesClimb | L1 research camp shaft | Q1 (must be done before the notes: `Ordered`) | 5, beginner, wide 8×8 platforms |
| PK_RadioTower | surface, Tier 1 Outer south-west | Q3 discovery "radio tower top" (the landmark is at the top) | 9 |
| PK_MapFragment | L2 bridge chasm wall | Q3 | 7, 6×6 platforms |
| PK_CollapseTraverse | L3 Collapse pit | not a quest objective: it is the way to Kit's refuge until Q6 opens the catwalk | 8, falling keeps your progress |

Parkour rules (ParkourLogic, server-side): checkpoints count only in order; skipping does nothing; falling back to an earlier pad keeps progress; a segment faster than 55 studs/s (a teleport) cancels the run; a run expires after 10 minutes; dying cancels the run. Finishing a course only *reports* completion. Rewards come from the quest claim, so finishing twice never pays twice.

Before a long climb, each course has an easy stretch first. The jumps get harder further up.

## 5. Rewards philosophy

* Quests give one-time XP, coins, enchantments and **eggs**. Capsules from the open world stay the main progression.
* Eggs make Tier 1 value mutants (`EggConfig.Tier = 1`), so optional story content doesn't inflate income.
* Nothing in the storyline can be bought. There is no paid random reward.
* The cave never gates tier progression. A player who skips the story loses nothing that the main game requires.

## 6. Future hooks
* Final clue CL_FutureChapter points at the blast door (Tier 2 side) and the vent (Tier 3 side).
* Flags `SidedWithScience` / `SidedWithCaretaker` are saved for a later chapter to react to. They have no effect yet.
* Title "Keeper of the Exiled" is saved in `Story.Titles`. **There is no title display UI yet (TODO).**
