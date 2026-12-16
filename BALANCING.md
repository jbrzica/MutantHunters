# Balancing (final design, Stages D-E)

Every number lives in `src/shared/Config/`. The economy model is `tools/economy_sim.luau`
(`luau tools/economy_sim.luau`); it reads the real configs and prints its assumptions. **It is a model,
not a measurement**: routes, deaths, 16-player competition and skill will move every number.
Re-run it after changing any config and update this page. Numbers below are from the Stage E run.

## What changed in Stage D and why
| Change | Before | After | Why |
|---|---|---|---|
| Rarity lab income (coins/s, T1, Lv1) | 1 / 3 / 8 / 25 / 80 / 300 / 1200 | 0.015 / 0.025 / 0.045 / 0.08 / 0.15 / 0.28 / 0.5 | A lab of commons alone earned ~30K/h, 10x active play. The brief wants passive income capped and one lucky roll not to invalidate progression. |
| Mutation multipliers | 1 / 2 / 3 / 4 / 6 / 10 / 20 | 1 / 1.25 / 1.5 / 1.75 / 2 / 2.5 / 3 | Same reason: a Celestial was worth 20 normal mutants. |
| Saved mutants | kept their old BaseIncome | `MutantLogic.syncBaseIncome` on every load | BaseIncome is derived (rarity x tier); old saves follow the new numbers. |
| Mutant sell value | 300 s of income | 3600 s of income | Keeps selling worth a few kills after the income cut. |
| UI income | "+X/s" | "+X/min" | Small per-second values rounded to 0. |
| T1 enemy coins | 5-15 | 10-30 (elites 80-150, bosses 450-1600) | Brief: T1 kill 10-30, elite 60-150. |
| T1 enemy HP | 30-110 | 75-300 (elites 700+) | Brief: normal kill 4-10 s, elite 15-35 s, boss 60-150 s. |
| Player HP per level | +2 | +12 (100 + 12 x (level - 1)) | Brief formula. |
| Armor | DamageReduction | Defense: taken = dmg x 100 / (100 + Defense), cap 80%, min 1 damage, whole numbers | Brief formula, transparent. |
| Weapons | 2 (levels 1-10) | 30 (6 archetypes x 4 tiers + elites, levels 1-5, +15%/level, tier material from level 3) | Gear catalog. A maxed weapon never beats the next tier's best at level 1 (tested). |
| XP curve | 2.7K / 6K / 13.5K / 27K XP per hour assumed | 10K / 19.5K / 43K / 88K (from the sim) | With the old curve the sim finished T1 in 1.1 h instead of 4 h. |
| T3 / T4 gear prices | backpacks 45K-1.4M | x0.3 (T3), x0.18 (T4) | T3/T4 gear cost 3-5x what a player earns in the tier. |

## Simulated progression (free player, active play)
| Tier | Levels | Hours (target) | Normal kill | Active coins/h | Lab at tier end | Coins in tier vs gear plan |
|---|---|---|---|---|---|---|
| 1 | 1-10 | 4.0 (4) | 4.7 s | 6.1K | 2.7K/h | 29K vs 13.5K (217%) |
| 2 | 11-20 | 5.7 (6) | 4.5 s | 14.5K | 5.0K/h | ~98K vs 105K (~95%) |
| 3 | 21-30 | 10.4 (11) | 3.8 s | 29.3K | 18.7K/h | ~400K vs 315K (~127%) |
| 4 | 31-40 | 24.8 (25) | 3.6 s | 56.9K | 65K/h | ~2.2M vs 1.41M (~156%) |

Cumulative: 4.0 h / 9.7 h / 20.1 h / 44.9 h (targets 4 / 10 / 21 / ~46). Numbers are from the Stage E run.
"Gear plan" = every standard carrier and backpack of the tier, the best melee + ranged weapon upgraded to
level 3, and the balanced armor. Surplus goes to elite overflow items, lab upgrades, scientists and evolution.

**Stage E:** tiers 2-4 now have real enemies (3 ordinary archetypes, an elite and a capsule guardian each)
and 3 field quests each, so the sim uses the real T2-T4 averages instead of scaling tier 1. Boss adds and
shield nodes (`Add = true`, `Behavior = "Node"`) are left out of the averages: they give no rewards.
A quest without a `Tier` field counts in the tier whose level band contains its required level.
Known tight spot: in tier 2 the coins earned only just cover the gear plan (the Slag Harness, 12K, is
bought right at the end of the band). That is intended pressure, but watch it in playtests.

## Scenarios
* **First 15 minutes** (machete only, 100 starting coins): ~9 s per kill on a region mix (~4.5 s in region A),
  ~35 kills, ~840 coins. Field Belt carrier (350) after ~6 min, Forest Satchel (450) after ~8 min,
  first new weapon (Thorn Shiv, 900) after ~16 min.
* **First hour**: ~3K coins and ~140 kills; the Hunter Rucksack (1,600) or Scrap Vest + Bark Maul is in reach.
* **Tier transition (T1 -> T2)**: level 11 + Tier 1 boss. A T1 player has ~2x the T1 plan in coins, so they
  usually also own one T1 elite item (9-13K). The T2 blade (4.5K) and harness (6K) are buyable on arrival.
* **Endgame (T4)**: ~55K/h active + up to ~65K/h lab. The 10-slot pack (250K) takes ~2-3 h of T4 play;
  full T4 gear at level 5 is a long-term goal (upgrades to level 5 cost ~2.6x the item).

## Rules the tests enforce (`tests/Gear.spec.luau`, `tests/EquipmentProgression.spec.luau`)
* Overlap: an elite item is better than its own tier, at least the next tier's weakest, never above the next tier's best.
* Every elite item has a next-tier standard item that is at least as strong **and** costs less.
* A maxed (level 5) weapon never beats the next tier's best standard weapon at level 1.
* Every tier has Blade, Striker, Maul, Rapid, Bolter, Launcher and Light, Balanced, Heavy armor.
* Standard tier-T gear needs the tier T-1 boss; elite gear needs its own tier's boss; nothing is free except starter gear.
* Rarity weights sum to 100; damage reduction is capped at 80%; every hit deals at least 1.

## Capsule value by rarity (lab income added, coins per hour, Lv1 Normal mutant)
| Rarity | Chance | T1 | T2 | T3 | T4 |
|---|---|---|---|---|---|
| Common | 55% | 54 | 135 | 270 | 540 |
| Uncommon | 27% | 90 | 225 | 450 | 900 |
| Rare | 12% | 162 | 405 | 810 | 1,620 |
| Epic | 4.5% | 288 | 720 | 1,440 | 2,880 |
| Legendary | 1.2% | 540 | 1,350 | 2,700 | 5,400 |
| Mythic | 0.27% | 1,008 | 2,520 | 5,040 | 10,080 |
| Exotic | 0.03% | 1,800 | 4,500 | 9,000 | 18,000 |

Expected value per capsule: 96 / 240 / 481 / 961 coins per hour of lab income (T1-T4). Level, stage, mutation
and species production raise it (bounded: Lv20 stage 3 = x2.9). Offline income is capped at 90 minutes.

## Assumptions to replace with playtest data
Printed at the end of the sim output: 60% of time in combat, 6 s between kills, region mix 40/35/25%,
weapon level 2.5-3, team level 6/10/14/18 at Rare rarity, 5-6 elites/h, 0.3-0.4 boss repeats/h,
6-7 capsules/h, 2 coins of loot per kill. Change them at the top of `tools/economy_sim.luau`.

## Verified / not verified
* Verified: `luau tools/economy_sim.luau` and `luau tests/run.luau` (all pass) on the configs in this commit.
* **NOT RUN, requires Roblox Studio**: real kill times, enemy pathing, how long routes take, whether the
  boss fights feel like 60-150 s (boss HP: Brambleback Warden 6.5K, Furnace Maw 13K, Prism Revenant 25K,
  ZERO Designate 48K; +60% boss HP per extra active contributor, at most 5 counted, so x3.4 max), and every number above in live play.
