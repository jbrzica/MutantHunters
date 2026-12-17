# Game Design: Mutant Hunters (final design)

This describes the game as implemented on `feature/full-game-foundation`. Numbers live in
`src/shared/Config/`; this page names the file instead of copying every value. Spoilers for the
hidden content are only in SECRET_CONTENT.md.

## Pitch
A co-op creature-hunting RPG with a lab tycoon and a ranked creature arena. Hunt in four connected
zones, carry mutant capsules home, research them into original mutants, train and evolve them, take
them into the field as your team, and test your best three in ranked 1v1 battles. 16 players per
server, PC and mobile. **The open world is PvE only.** The only PvP is the ranked arena.

## Core loop
1. **Prepare** in the hub (safe): buy gear, manage scientists and your team, accept quests.
2. **Hunt** in a zone: fight creatures, elites, guardians and bosses; find capsules (natural spawns,
   drops, guarded capsules, hidden "lucky" sites, events).
3. **Carry** capsules in your **Capsule Carrier** (1 to 10 slots, `EquipmentConfig.Carriers`).
   If you die, what you carried stays in an owner-only **recovery cache** for 90 s
   (`GameConfig.RecoveryCacheSeconds`); nobody else can take it.
4. **Deposit** at your lab, **research** with scientists, **collect** the mutant.
5. **Earn**: lab mutants produce coins (offline income capped at 90 min).
6. **Team up**: your **Backpack** holds your mutant team (1 to 10 slots). Team mutants deploy
   when you fight, gain XP, level 1 to 20 and evolve at Lv 8 and Lv 16 with catalysts.
7. **Progress**: hunter level 1 to 40 across four tiers; each tier gate needs a level and the
   previous tier's main boss.

## World (WORLD_DESIGN.md)
| Tier | Zone | Levels | Main boss |
|---|---|---|---|
| 1 | Mutant Forest (around the hub) | 1-10 | Brambleback Warden |
| 2 | Toxic Wasteland (east) | 11-20 | Furnace Maw |
| 3 | Crystal Expanse (west) | 21-30 | Prism Revenant |
| 4 | Forbidden Summit (north mesa) | 31-40 | ZERO Designate |

Each tier has three difficulty regions (A / B / C) with region scaling, at least 3 ordinary enemy
archetypes (melee, charger, ranged), an elite, a capsule guardian, 2 minibosses, a main boss,
visible and hidden capsule sites, a parkour course, a field-research NPC with quests, and hazards
that warn before they hurt. Under Tier 1 lies the optional cave storyline (CAVE_DESIGN.md).
Gear never unlocks zones; only level + boss do (`ProgressionService:CanEnterTier`).

## Rarity and value
| Rarity | Chance | | Tier | Value multiplier |
|---|---|---|---|---|
| Common | 55% | | 1 | x1 |
| Uncommon | 27% | | 2 | x2.5 |
| Rare | 12% | | 3 | x5 |
| Epic | 4.5% | | 4 | x10 |
| Legendary | 1.2% | | | |
| Mythic | 0.27% | | | |
| Exotic | 0.03% | | | |

Luck raises the rarer weights (`RarityConfig`, `LootTables`). The tests check that every table
sums to 100. Mutations (7, `MutantConfig.Mutations`) multiply income x1 to x3.

## Mutants (SpeciesConfig, CreatureFactory)
* **28 original species**: 24 regular species across the four zones, plus 4 hidden Exiled species
  (SECRET_CONTENT.md). Each has a role (Attacker, Tank, Support, Healer, Scout), an arena affinity
  (Bio, Alloy, Flux, Crystal) and three visibly different evolution stages.
* Models are built procedurally from primitive parts by `Shared/Art/CreatureFactory`, with no
  meshes or asset ids. They are animated by `CreatureAnimator`. The renders are in `docs/gallery/`.
* In the field the team fights through `CompanionService`: one server scheduler, with diminishing
  returns per extra mutant and a bonus for role variety. Healers heal, tanks guard, supports boost.
* The Codex (I key) shows the collection index (silhouettes until a species is discovered;
  Exiled species stay hidden) and the zone map.

## Lab and scientists
Your private lab (16 plots around the hub) stores capsules, runs research and displays mutants.
Scientists have Speed / Luck / Efficiency, can be upgraded to level 20, and are hired with coins.
Lab upgrade levels are prepared in `LabConfig` but **disabled** (`UpgradesEnabled = false`).

## Combat and gear (CombatConfig, BALANCING.md)
* Hunter HP = 100 + 12 x (level - 1). Armor Defense: damage taken = damage x 100 / (100 + Defense),
  at most 80% reduction, minimum 1 damage.
* 30 weapons in 6 archetypes (Blade, Striker, Maul; Rapid, Bolter, Launcher) across 4 tiers plus elite
  overflow items. Levels 1-5; levels 3+ need the tier's material. 15 armors, consumables (medkits,
  serum, two field boosts). Elite items overlap the next tier without replacing it (tested).
* Enemy behaviours: Melee, Charger (telegraphed dash), Ranged (telegraphed shot, needs line of
  sight, keeps distance), and boss shield Nodes.
* Bosses use data-driven attack rotations (`BossLogic`): Slam, Rush, Cone, Lanes, Beam, Burst,
  Sweep and Adds. Every attack shows its area for at least 1 s. Phases add attacks and speed.
  Shields need their nodes destroyed. Breaking a shield or an attack recovery opens a damage window.
  * Brambleback Warden: slam, rush, sprout adds, heartwood shield at 60% / 30%.
  * Furnace Maw: cone, vent lanes with safe lanes, slam, adds in phase 2.
  * Prism Revenant: floats; beam, burst ring, rotating prism-core shields at 75 / 50 / 25%.
  * ZERO Designate: 3 phases, sweeps with safe gaps, lanes, rush, phase-target shields.
* **Co-op**: boss HP x(1 + 0.6 per extra active contributor), at most 5 counted. Loot is
  individual: everyone who did at least the participation share of the *unscaled* HP is rewarded.

## Quests and story (QUEST_DESIGN.md, CAVE_STORYLINE.md)
20 quests: the cave chapters, plus chapter 5 "Field Reports" with 3 quests per tier 2-4 (survey,
parkour climb, boss). Claims are exactly once (`QuestLogic`).

## Server events (EventConfig)
One event at a time, every 15-25 minutes, announced 45 s ahead, always in a tier that someone on
the server can enter. Events: **Mutation Outbreak** (elites), **Containment Breach** (a co-op
miniboss), **Capsule Storm** (waves of extra capsules), **Exiled Signal** (tier 2+, find the
source), **Toxic Night** (darker, stronger hazards). Each player who qualifies is rewarded once per
event. No progression ever waits for an event.

During Capsule Storm and Toxic Night, the banner counts time spent outdoors in the event tier.
The Hub and caves do not count. Normal goals are 60 and 120 seconds respectively. The shorter
Studio cycles use 18 and 36 seconds with the default test settings. Capsule Storm spreads its
four waves across the active period. TRACK points to a recent unclaimed storm capsule and moves
on when the capsule is collected. Mutation Outbreak follows the next living elite when one falls.

## Ranked arena (docs/ARENA.md)
Turn-based 1v1: 3 mutants a side, simultaneous hidden choices, energy, guard, switch, 4 affinities
(x1.2 / x0.85), a 25-turn cap with tiebreaks. Ranked stats are normalized per species, so rarity,
level and paid items give no advantage; free loaner mutants cover every role. Ranks run Iron to
Titanium with divisions IV-I, then Overlord; Dominion (next 250) and Apex (top 50) need enough
competition. Hidden MMR, 8-week seasons, cosmetic season titles. Practice against a bot never
changes rank. Same-server matchmaking works; cross-server matchmaking is designed but disabled
(`ArenaConfig.CrossServerEnabled = false`).

## Tutorial, settings, UI
* A tutorial with 6 objectives (`TutorialConfig`) that can be skipped or restarted, is saved, and
  gives no rewards.
* Settings (O key): reduced motion, music and effects volume (the game has no sounds yet).
* Theme: dark slate panels, warm text, teal for interaction, amber for danger. Colours always come
  with a text label.

## Monetization (MonetizationConfig): built, disabled
Two boosts (2x XP / 1.5x PvE coins for 30 min, extendable to 6 h, never stacking) and two cosmetic
passes. **All ids are empty**, so nothing can be bought until the owners create the products in the
Creator Dashboard. Paid items never skip level or boss gates, never give RP and never affect ranked
battles. There are no randomized paid items.

## Not in this build
Trading, open-world PvP, cross-server arena matchmaking (designed, disabled), lab upgrades
(disabled), achievements and non-arena leaderboards, sound and music, pass perk visuals, and an
authored (hand-built) map. The map is generated greybox.
