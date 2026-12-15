# Quest Architecture (v0.3)

## 1. Files

| File | Kind | Job |
|---|---|---|
| `src/shared/Config/QuestConfig.luau` | data | NPCs, chapters, clues, quests, quest objects, hidden rewards, distances |
| `src/shared/Config/CaveConfig.luau` | data | where NPCs, objects, landmarks, courses and shortcuts are (generated map) |
| `src/shared/Config/EggConfig.luau` | data | egg types, rarity weights, species pools, limits |
| `src/shared/Logic/QuestLogic.luau` | pure | quest state machine: status, accept, abandon, applyEvent, claim, repair |
| `src/shared/Logic/ParkourLogic.luau` | pure | checkpoint order, speed and duration checks |
| `src/shared/Logic/EggLogic.luau` | pure | grant, count, open (roll rarity, species, mutation), repair |
| `src/server/Services/QuestService.luau` | service (last in ORDER) | Roblox side: NPC models, prompts, Touched, discover loop, shortcuts, story gates, remotes |
| `src/server/Data/SnapshotBuilder.luau` | server data | builds `Snapshot.Journal` for the client (hidden claims are never included) |
| `src/client/Controllers/JournalController.luau` | client | dialogue box and journal (Quests / Clues / Eggs) |
| `tests/Quest.spec.luau` | tests | quest, parkour and egg rules |

The pure modules use no Roblox APIs and no `require`; config is passed in. That is why every rule can be tested with the plain `luau` CLI.

## 2. Saved data (DataSchema v3)

```lua
data.Quests = {
  Active      = { [questId] = { AcceptedAt, Progress = { n1, n2, ... }, Marks = { ["i:target"] = true } } },
  Claimed     = { [questId or hiddenClaimKey] = true },  -- one-time claims
  LastClaimAt = { [questId] = time },                    -- repeatable cooldown
  Completions = { [questId] = count },
}
data.Story = { Npcs, Clues, Chapters, Flags, Shortcuts, Titles, Discoveries }  -- each { [id] = true }
data.Collection = { Eggs = { [eggId] = { Id, Type, ObtainedAt, Source } }, Index = {} }
data.Stats.QuestsCompleted, data.Stats.EggsHatched
```

* Migration 2 → 3 adds these with defaults. `createDefault`, `reconcile` and `sanitize` know them, and DataSchema.spec tests them.
* On every load, `PlayerDataService.prepare` runs `QuestLogic.repair` and `EggLogic.repair`:
  * active quests whose id was removed are dropped
  * progress arrays are fixed to the objective count and clamped
  * eggs of unknown types are dropped
  * starting chapters are unlocked

`Marks` stores which targets already counted for an objective, for example which landmark or which egg. The same egg can therefore never count twice.

## 3. Quest definition fields

| Field | Required | Meaning |
|---|---|---|
| `Giver` | yes | NpcId; accept and claim happen near this NPC |
| `Chapter` | yes | chapter id it belongs to (journal grouping) |
| `Name`, `Summary` | yes | shown in dialogue and the journal |
| `Objectives` | yes | list of `{ Type, Target / Targets / Sequence, Count?, Text }` |
| `Ordered` | no | objectives count only in order |
| `Requires` | no | `{ Quests = {...}, Chapters = {...}, Level = n }`; all must be met (the quest's own `Chapter` must also be unlocked) |
| `ExclusiveGroup` | no | only one quest of the group can be active or claimed |
| `Repeatable` + `CooldownSeconds` | no | repeatable after the cooldown (Quest.spec checks the cooldown is at least 1 hour) |
| `Dialogue` | yes | `{ Offer = {lines}, Progress = line, Complete = {lines} }` |
| `Rewards` | yes | `Xp`, `Coins`, `Eggs = {eggType}`, `Enchantment = {Type, Level}`, `Clue`, `Chapter`, `Flags = {}`, `Shortcuts = {}`, `Title` |

Hidden rewards (`QuestConfig.HiddenRewards`) are `{ ClaimKey, Course | Object, RequiresFlag?, Rewards, Message }`.

## 4. Flow

```
ProximityPrompt "Talk"  -> onTalk      -> distance check -> Story.Npcs, Talk event -> npcOffer -> Dialogue (ToClient)
Client button           -> QuestAction(Accept|Claim|Abandon, questId)   [rate limit 4/s]
ProximityPrompt object  -> onObject    -> distance -> hidden reward? else Find/Activate events
Checkpoint Touched      -> onCheckpoint-> reach check -> ParkourLogic.touch -> Finished -> Parkour event / hidden reward
discoverLoop (1 s)      -> landmark spheres -> Story.Discoveries + Discover events
EnemyService.EnemyKilled-> Kill events for credited players (+ WardenDefeated flag)
ZoneService.ZoneChanged -> story gate check -> ReturnPosition / push out
Client button           -> OpenEgg(eggId) [rate limit 3/s] -> safe zone + MaxMutants -> EggLogic.open
```

## 5. Security and exactly-once rules

* **Validation in every handler:**
  * argument types: `Validate.string`, `Validate.key` against `QuestConfig.Quests`, `Validate.id`
  * data loaded and character alive
  * distance from the **server-side** position of the NPC, object or pad
  * quest status computed from saved data
  * per-player cooldowns for prompts (0.75 s) and shortcuts (5 s); remote rate limits in `GameConfig.RateLimits`
* **Claim:** first `eggRoomOk`, then `QuestLogic.claim` records the claim and returns the rewards, then `grantRewards` runs in the same frame with no yields, then `MarkDirty`.
  * The claim and the reward are saved together in one profile write.
  * A second claim returns `AlreadyClaimed`.
  * Story unlocks (clue, chapter, flags, shortcuts, title) are applied inside `QuestLogic.claim`, so they can never be missing after a claim.
* **Eggs:** `EggLogic.open` removes the egg and adds the mutant in one step with no yields. An unknown or already-opened id is rejected.
* **Parkour:** the client never reports completion. Pads must be touched in order, at believable speed (≤ 55 studs/s, ≥ 0.25 s per segment), within 10 minutes, and close to the server position of the character.
* **Kill credit** comes from EnemyService's server-side damage records, never from the client.
* **Gates:** the story gates `CH4` and `WardenDefeated` are zone checks. Any route into the zone triggers them, whether walking, a shortcut or a future door. Tier gates still apply everywhere.

Known limits (also in TODO.md):
* NPCs and objects are found by server position. A modified client can't fake distance, but can trigger a prompt from up to 12 studs + 4 tolerance away.
* The discover loop checks every player every second. That is fine for 16 players. Use a spatial query if landmarks grow past ~50.
* Abandoning a quest has no distance check on purpose (it only loses progress).

## 6. How to add an NPC

1. Add an entry to `QuestConfig.Npcs` with `Name`, `Title`, `Personality` and `Greeting` (short lines). Use a **new** id.
2. Place the NPC:
   * Generated map: add `{ NpcId, Room, Offset }` to `CaveConfig.NpcPlacements`. The room must exist.
   * Authored map: put an anchored part tagged `MH_NPC` with the attribute `NpcId` inside `Workspace.World` (MAP_BUILDING_GUIDE.md).
3. List their quests in `QuestConfig.NpcQuestOrder[npcId]`, first-offered first.
4. Run the tests and the reports:
   ```bash
   luau tests/run.luau
   luau tools/world_report.luau
   ```
   Quest.spec checks that every giver and every placed NPC exists in the config.
5. Add a row to NPC_DATABASE.md.

## 7. How to add a quest

1. Add the definition to `QuestConfig.Quests` with a **new** id. Use only the objective types in §3 and existing targets:
   * `Find` and `Activate`: the object id must be in `QuestConfig.Objects` and placed (CaveConfig.ObjectPlacements or an `MH_QuestObject` marker)
   * `Kill`: the enemy id must be in `CombatConfig`
   * `Parkour`: the course must exist
   * `Discover`: the landmark must be placed
2. Add it to the giver's `NpcQuestOrder`.
3. Rewards:
   * eggs must exist in `EggConfig.Eggs`
   * enchantments must exist in `EnchantmentConfig`
   * repeatables need `CooldownSeconds`
   * never give tier unlocks, boss keys or backpacks (backpacks must go through `BackpackLogic.meetsRequirements`)
4. Add a test in `tests/Quest.spec.luau` if the quest uses a new rule. Quest.spec and World.spec already check that the referenced ids exist.
5. Update CAVE_STORYLINE.md (and SECRET_CONTENT.md for anything hidden).
6. Test in Studio (WORLD_TESTING.md, quest section): accept, progress, die mid-way, rejoin, claim, try to claim again.

**Never rename or delete a quest id that players may have.** To retire a quest, remove its NPC offer and leave the definition in place. If a definition is deleted anyway, `repair` drops active copies on load. Claimed entries stay as harmless keys.

## 8. Client

`Snapshot.Journal` (`Types.JournalView`) contains:
* active, claimable and claimed quests with their objective lines (`QuestView`)
* unlocked clues and chapters
* the egg list and `MaxEggs`

Hidden reward claims and secret courses are filtered out in `SnapshotBuilder`. **Nothing secret is ever sent to the client before it is found.**

JournalController builds two pieces of UI:
* the dialogue box, with buttons Next / Accept / Claim / Close
* the journal panel, opened with J or the HUD button, with tabs Quests (with Abandon), Clues and Eggs (with Open)

The HUD shows the place name, the recommended level and the parkour progress (`ParkourProgress` attribute).
