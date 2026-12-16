# Zone Balance (v0.3, PROVISIONAL)

All numbers here are first guesses to be tuned after real play. They live in config files, never in services. Print the current tables with:

```bash
luau tools/balance_report.luau
```

## 1. Difficulty regions

Every tier has three regions: **A Outer**, **B Inner**, **C Deep**. Tier 1:

| Region | Recommended levels | Enemies (`WorldConfig.EnemyGroups`) |
|---|---|---|
| A Outer Forest | 1-3 | Toxic Slime, Mutant Rat, Spore Creature |
| B Inner Forest | 4-7 | Spore Beast, Radioactive Stalker, Mutated Wolf, Capsule Guardian, Spore Matriarch (mini-boss) |
| C Deep Forest | 8-10 | Elite Spore Beast, Experimental Golem, Corrupted Guardian, **The Rot King** (Tier 1 boss) |

Tiers 2-4 already have recommended ranges (Tier 2: 11-13 / 14-17 / 18-20, Tier 3: 21-30, Tier 4: 31-40) in `WorldConfig.RecommendedLevels`.

## 2. Region scaling (applied once)

`WorldConfig.RegionScaling`, the brief's table:

| Region | Health | Damage | XP | Density | Loot (coins) |
|---|---|---|---|---|---|
| A | ×1.0 | ×1.0 | ×1.0 | ×1.0 | ×1.0 |
| B | ×1.8 | ×1.5 | ×1.7 | ×1.2 | ×1.3 |
| C | ×3.0 | ×2.3 | ×2.7 | ×1.4 | ×1.7 |

How it is applied (no double multiplication):

* `WorldLogic.scaleEnemy` makes a **copy** of the enemy's base stats once, when it spawns, and marks it `ScaledForRegion`. Calling it again on that copy changes nothing (tested).
* Base stats in `CombatConfig.Enemies` are written for the Outer region of the enemy's own tier. **Tier difficulty is NOT a multiplier**: higher tiers use stronger enemy types.
* Guardians, mini-bosses and bosses have `RegionScaling = false`: they are tuned by hand.
* Density multiplies the configured spawn counts (`WorldLogic.spawnCount`, at least 1).
* Capsule **rarity** is not scaled by the Loot multiplier: each region has its own table (below), so there is no "luck × table" stacking for world capsules (their Luck is 1).

## 3. Capsule rarity tables

`src/shared/Config/LootTables.luau`. All seven rarities appear in every table and every table totals 100 (a test checks this).

World capsules (exactly the brief's table):

| Region | Common | Uncommon | Rare | Epic | Legendary | Mythic | Exotic |
|---|---|---|---|---|---|---|---|
| A | 55 | 27 | 12 | 4.5 | 1.2 | 0.25 | 0.05 |
| B | 40 | 29 | 20 | 8 | 2.4 | 0.5 | 0.1 |
| C | 25 | 28 | 28 | 13 | 4.8 | 1 | 0.2 |

Other sources each have their own table: `EnemyDrop` (A/B/C, slightly worse than world capsules because enemies are farmable), `Guardian` (A/B/C, better), `MiniBoss`, `Boss`, `Quest`, `QuestParkour`, `Hidden`, `Event` (no guaranteed Exotic). Egg tables are in `EggConfig` (Exiled is a family, not a rarity).

Expected mutant base income of one capsule (coins/s, before mutation and scientist bonuses), from `balance_report`:

| Source | A | B | C |
|---|---|---|---|
| World capsule | 5.75 | 9.49 | 15.82 |
| Enemy drop | 4.44 | 7.30 | 11.82 |
| Guardian | 11.57 | 21.20 | 30.00 |

Mini-boss 25.86, Boss 34.50, Quest 12.26, Quest parkour 14.39, Hidden 18.79, Event 13.42.

Bosses still add their `CapsuleLuck` on top of the Boss/MiniBoss table (the Rot King's luck 3 is from v0.2). Review this if boss capsules feel too strong.

## 4. Spawn budgets (16 players)

| Pool | Spawn points | Max alive | Interval |
|---|---|---|---|
| Tier 1 A | 16 | 10 | 6 s |
| Tier 1 B | 12 | 7 | 7 s |
| Tier 1 C | 9 | 5 | 8 s |
| Cave (all layers) | 6 | 4 | 9 s |

Hard cap: `WorldConfig.MaxWorldCapsules = 100` (natural + drops). Enemy groups before density: A 12, B 9, C 5 regular surface enemies (the generated map has 48 enemy spawn markers in total, including cave enemies), 3 guardians and 4 boss arenas.

## 5. Rewards per hour (rough model)

`WorldLogic.rewardsPerHour`: trips per hour × capsules kept per trip × value. Inputs are guesses (trip time includes walking out, searching and walking back; death chance includes PvP; "OneRandom" death loss means one carried capsule is lost per death):

| Region | Backpack | Trip | Death chance | Capsules/h | Mutant income added per hour |
|---|---|---|---|---|---|
| A | 1 slot | 90 s | 5% | 38.0 | +219 coins/s |
| A | 3 slots | 90 s | 5% | 118.0 | +679 coins/s |
| B | 1 slot | 130 s | 12% | 24.4 | +231 coins/s |
| B | 3 slots | 130 s | 12% | 79.8 | +757 coins/s |
| C | 1 slot | 170 s | 20% | 16.9 | +268 coins/s |
| C | 3 slots | 170 s | 20% | 59.3 | +938 coins/s |

What this shows:

* Deeper regions pay more per hour **only** with a bigger backpack. With one slot the long walk eats the better odds. This matches the v0.2 backpack design (capacity is the upgrade).
* **The real limit is research.** Capsules become mutants only through scientists (v0.2 research times and storage limits), so these "income per hour" numbers are an upper bound. A player with 1 scientist cannot process 118 capsules an hour.
* Quests are one-time (exactly-once claims) and the only repeatable quest has a 20-hour cooldown, so quests cannot be farmed for income.

## 6. Bosses and guardians

| Encounter | Where | HP | Rewards |
|---|---|---|---|
| Capsule Guardian | T1 Inner (east plinth) | 450 | 1 guarded capsule (Guardian B table) |
| Corrupted Guardian | T1 Deep (west plateau) | 800 | 1 guarded capsule (Guardian C table) |
| Containment Guardian | cave layer 2 (Specimen Vault) | 600 | guarded capsule + quest kill (Q4) |
| Spore Matriarch (mini-boss) | T1 Inner, west clearing | 900 | 2 capsules (MiniBoss table), enchant 30% |
| Containment Sentinel (cave mini-boss) | cave layer 3 arena | 1200, phase 2 below 40% | 2 capsules (MiniBoss table), quest kill (Q7), enchant 35% |
| The Rot King (Tier 1 boss) | T1 Deep arena | 1500, phase 2 below 50% | 3 capsules (Boss table, luck 3), enchant 60%, **counts for the Tier 2 unlock** |
| Exiled Warden (optional cave boss) | cave layer 4 | 2600, phase 2 below 50% | 3 capsules (MiniBoss table), enchant 50%, opens the reward chamber (story flag) |

Shared rules (`WorldConfig`):
* `BossResetSeconds = 12`: a boss or guardian with no valid target for 12 s heals to full and forgets damage.
* `GuardedReserveSeconds = 30` and `GuardianEligibleFraction = 0.1`: a guarded capsule is reserved for 30 s for the players who dealt at least 10% of the guardian's max health. After that anyone may take it.
* Only bosses with `Progression = true` (the Rot King) count for tier unlocks. Mini-bosses and cave bosses never unlock biomes.

All are meant to be soloable at their recommended level (not verified in play yet). Only the Rot King has `Progression = true`.

## 7. Enchantment drops

`EnchantmentConfig.Drops` now has an entry for every enemy and boss: 1% (Toxic Slime, Mutant Rat) up to 5% (Experimental Golem); guardians 8-12%; mini-bosses 30-35%; Warden 50%; Rot King 60%. Deeper enemies have better odds and level weights.

## 8. Things to measure in Studio

* Real trip times per region and extraction route (WORLD_DESIGN.md says the two long routes are about 56-57 s; the target is 35-45 s).
* Time to kill each enemy with starter / mid / Tier 1 elite weapons.
* Whether one player at level 8-10 can solo the Rot King and the Warden.
* Capsule competition with 16 players (is "found per trip" near 2?).
