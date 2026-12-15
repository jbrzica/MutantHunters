# NPC Database (v0.3)

Source of truth: `QuestConfig.Npcs` (name, title, personality, greeting), `QuestConfig.NpcQuestOrder` (what they offer) and `CaveConfig.NpcPlacements` (where they stand). **NpcIds are saved in player data (`Story.Npcs`). Never rename or reuse them.**

All NPCs are placeholder models: anchored parts with no Humanoid, so they can't be attacked or pushed. Each has a "Talk" ProximityPrompt (12 studs, re-checked by the server with 4 studs of tolerance). The models are created at runtime in `Workspace.Runtime.QuestObjects`, built by `ModelFactory.createNpc`.

| NpcId | Name | Title | Room (landmark) | Layer | Offers | Personality |
|---|---|---|---|---|---|---|
| LostResearcher | Dr. Wren Avila | The Lost Researcher | L1_BlueMushrooms (blue mushrooms) | 1 | Q1 | Nervous, kind, talks too fast. |
| FormerTechnician | Bram Kettle | The Former Technician | L2_MaintenanceBay (dead lights) | 2 | Q2 | Grumpy, practical, proud of his machines. |
| TunnelCartographer | Ivo Marsh | The Tunnel Cartographer | L2_CartographerNook (scratched arrows) | 2 | Q3 | Cheerful, obsessed with maps, a little confused. |
| RogueScientist | Dr. Selene Voss | The Rogue Scientist | L2_ContainmentLab (broken containment) | 2 | Q4, QB_ScienceSamples | Cold, brilliant, secretly guilty. |
| ExiledCaretaker | Old Maro | The Exiled Caretaker | L3_CaretakerHollow (hanging roots) | 3 | Q5, QB_ShelterTheYoung, QR_FeedingRound | Quiet, protective, speaks to the creatures more than to people. |
| SilentEngineer | Kit Arden | The Silent Engineer | L3_EngineerRefuge (humming cables) | 3 | Q6 | Says almost nothing; writes notes on a slate. |
| ForgottenGuardian | Sentry Unit 0 | The Forgotten Guardian | L3_GuardianPost (stone sentry) | 3 | Q7 | An old guard robot, loyal to orders nobody remembers. |
| LastResearcher | Professor Halden Rook | The Last Researcher | L4_LastResearcherCell (candle cell) | 4 | Q8 | Tired, honest, carries the whole story. |

## How the clue trail connects them

Each quest's reward clue tells the player where the next NPC is, by landmark:

Wren → Bram ("where the research lights have all died") → Ivo ("a branch that seems to go nowhere, west of the crossing") → Voss ("the broken containment chamber under the old bridge") → Maro ("behind the curtain of hanging roots") → Kit ("past the collapse") → Sentry ("the room with the stone soldier") → Rook ("the candle-lit cell").

## What an NPC says

`QuestService.onTalk` checks the player's distance and records `Story.Npcs[npcId]`, which counts as a "Talk" objective for other quests. It then asks `QuestLogic.npcOffer` for the first quest in `NpcQuestOrder` that is not Locked or Claimed, and sends one of:

| Quest status | Lines sent |
|---|---|
| none | `Greeting` |
| Available | `Dialogue.Offer` (+ Accept button) |
| Active | `Dialogue.Progress` |
| ReadyToClaim | `Dialogue.Complete` (+ Claim button) |
| Cooldown | a fixed "come back later" line |

The client's dialogue box (JournalController) shows the lines one at a time on mobile-sized buttons. Keep each line at most 140 characters (Quest.spec checks this); shorter is better on phones.

## Adding an NPC

See QUEST_ARCHITECTURE.md §6 for the step-by-step guide. In short: add an entry to `QuestConfig.Npcs`, add a placement to `CaveConfig.NpcPlacements` (generated map) or an `MH_NPC` marker with the attribute `NpcId` (authored map), list their quests in `NpcQuestOrder`, then run the tests.
