# Quest Design (v0.3)

This file covers the design rules for quests. For the story itself see CAVE_STORYLINE.md; for the code see QUEST_ARCHITECTURE.md.

## 1. Goals

* Give the cave a reason to explore: every dead end matters, and each NPC points to the next one by landmark.
* Teach mechanics gently: parkour first on wide platforms (Q1), then order puzzles (Q2, Q6), then fights (Q4, Q7, Q8).
* Reward **optional** progress (eggs, enchantments, a title) without replacing the capsule loop.
* Work on mobile: short dialogue lines, big buttons, the J key or a HUD button for the journal.

## 2. Rules every quest must follow

1. **The server decides everything.** The client can only say "accept/claim/abandon this quest id" or "open this egg id". Talking, using objects and shortcuts are ProximityPrompts (server events). Checkpoints are server Touched events.
2. **Claims happen exactly once.** One-time quests and hidden rewards are recorded in `Quests.Claimed` and saved with the same profile write as the reward.
3. **No farming.** Repeatable quests need `CooldownSeconds`. The only one so far is Feeding Round, every 20 h, paying 120 XP and 200 coins.
4. **No gate bypass.** Quest rewards never unlock tiers. Shortcuts check tier and story gates like walking. A story gate (`CH4`, `WardenDefeated`) is enforced by zone, so an alternate route doesn't skip it.
5. **No paid shortcuts.** Nothing in a quest can be bought, and eggs are never sold for Robux.
6. **Clues are landmarks, not coordinates.** No quest markers on the map. The journal shows the quest text and the clues.
7. **Short text.** Dialogue lines must be at most 140 characters (tested), and player messages should be short and specific ("Egg storage full. Open some eggs first.").
8. **IDs are forever.** Quest, NPC, object, clue, chapter, flag, egg and hidden-claim ids are saved. Add new ids instead of renaming old ones.

## 3. Objective types

| Type | Example | Notes |
|---|---|---|
| Talk | talk to another NPC | the giver doesn't count |
| Discover | reach 3 landmarks | any order; a 1-second server check of distance to the landmark sphere |
| Find | take the notes, recover 3 eggs | ProximityPrompt on a quest object; only reacts while a quest needs it |
| Kill | defeat the Containment Guardian | credit as in EnemyService: regular enemies the top damage dealer, guardians everyone with ≥10% of max health dealt, bosses everyone with ≥5-8% |
| Parkour | finish the chasm climb | ParkourLogic validates the run |
| Activate | terminals left → right → back | a wrong object resets the sequence ("Wrong order. The sequence starts over.") |

`Ordered = true` makes the objectives count only in order. Example: you must climb before the notes on top count. This also stops someone who reached the top another way.

## 4. Difficulty curve

| Quest | Layer | Main challenge | Suggested level |
|---|---|---|---|
| Q1 | 1 | beginner parkour | 1-3 |
| Q2 | 2 | find and sequence | 3-5 |
| Q3 | surface + 2 | travel, two climbs | 4-6 |
| Q4 | 2 | guardian fight (600 HP) | 5-7 |
| Q5, branch, QR | 3 | Exiled Husks (region C) | 7-9 |
| Q6 | 3 | getting to Kit (Collapse parkour), sequence | 8-10 |
| Q7 | 3 | Containment Sentinel (1200 HP, phase 2) | 9-10 |
| Q8 | 4 | Exiled Warden (2600 HP, phase 2) | 10 (or a group) |

These suggestions are provisional and haven't been measured in play.

## 5. Egg security (PROVISIONAL decision)

The brief left a choice: either eggs are secured as soon as they are received, or they are carried like capsules and can be lost in PvP until extracted.

**Chosen for v0.3: secured on receipt** (`EggConfig.SecuredOnReceipt = true`):
* An egg goes straight into the saved `Collection.Eggs` when the quest or hidden reward is claimed.
* It can't be dropped, stolen or lost.
* It is opened in a safe zone with the "Open" button in the journal's Eggs tab.

Why:
1. Quests are one-time. An egg lost in PvP could never be earned again, which breaks hard rule 8 in spirit ("players never lose permanent items").
2. The carried-capsule system has a lot of security code (ledger, extraction, drops). Copying it for eggs doubles the risk for little gain.
3. Players already carry capsule risk on every cave trip.

`SecuredOnReceipt = false` is **not implemented**. Switching it on needs a design review first. Until then, the setting is documentation only.

Other egg rules:
* At most 30 stored eggs. A claim that would go over the limit is refused **before** anything is recorded, so the quest stays claimable.
* Eggs open into Tier 1 value mutants, using the same rarities and mutations as capsules. "Exiled" is a family shown as a tag, not a rarity.
* Opening needs room under `EconomyConfig.MaxMutants`.

## 6. Branching

Use `ExclusiveGroup` for "choose one" quests. Accepting one locks the others in the group. Abandoning reopens the choice, and claiming makes it permanent. Write "(Choosing this closes X's request.)" in the offer so the choice is never a surprise.

## 7. Death, disconnects and PvP

* Quest progress and claims are saved data. Dying doesn't remove them.
* Dying or respawning cancels an unfinished **parkour run** (start again at pad 1). Earlier objectives stay done.
* A reconnect keeps everything that was saved. Progress made in the last seconds before a crash can be lost, like any other progress. The DataStore autosave interval is unchanged from v0.2.
* A claim happens only face to face with the giver (12 studs + 4 tolerance), so it can't happen while dead.
