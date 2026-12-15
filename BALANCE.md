# Balance

All numbers live in `src/shared/Config/`. Print current tables with `luau tools/balance_report.luau`. The values below were produced by that script; if you change configs, rerun it.

## Rarity table (`RarityConfig`)
| Rarity | Weight | Base income/s | Research time | Research XP |
|---|---|---|---|---|
| Common | 55 | 1 | 30 s | 10 |
| Uncommon | 27 | 3 | 60 s | 20 |
| Rare | 12 | 8 | 2 min | 45 |
| Epic | 4.5 | 25 | 4 min | 100 |
| Legendary | 1.2 | 80 | 8 min | 250 |
| Mythic | 0.25 | 300 | 15 min | 700 |
| Exotic | 0.05 | 1200 | 30 min | 2000 |

Research time is multiplied by the tier's `ResearchTimeMultiplier` (1 / 1.25 / 1.5 / 2) and divided by scientist speed.

### Luck
`weight_i × luck^((i−1) × 0.5)` where i is the rarity index (Common = 1).

| Luck | Common | Uncommon | Rare | Epic | Legendary | Mythic | Exotic |
|---|---|---|---|---|---|---|---|
| 1 (normal spawn) | 55.0% | 27.0% | 12.0% | 4.5% | 1.2% | 0.25% | 0.05% |
| 2.5 (parkour summit) | 35.2% | 27.3% | 19.2% | 11.4% | 4.8% | 1.58% | 0.50% |
| 3 (boss drop) | 31.0% | 26.4% | 20.3% | 13.2% | 6.1% | 2.20% | 0.76% |

**Watch out:** luck 3 makes Exotic ~15× more likely. Boss drops are where rare mutants will come from. If the economy inflates, lower `CombatConfig.Bosses.Tier1Boss.CapsuleLuck` or `RarityConfig.LuckExponentPerStep`.

## Mutations (`MutantConfig`)
Expected income multiplier from mutations at luck 1: **≈ 1.42×**.
Tier multipliers: 1 / 2.2 / 5 / 10. Mutation multipliers: 1 / 2 / 3 / 4 / 6 / 10 / 20.
Best possible Tier 1 mutant: Exotic Celestial = 1200 × 20 = **24,000 coins/s**. That is the economy ceiling to keep in mind for prices.

## Economy (`EconomyConfig`, `ScientistConfig`)
* Start: 100 coins, 2 medkits, 1 Common scientist.
* 8 placed mutants, 6 capsule storage, 150 mutants max, 1e15 coin cap.
* Sell mutant = 300 s of its income.
* Scientist upgrade (Common): 100, 135, 182, 246, 332 ... (×1.35 per level, × rarity cost multiplier).
* Hire: 2,500 → 7,500 (max 3 scientists).
* Research completion bonus: 10 s of the new mutant's income.
* Loot: Mutant Goo 8, Spore Gland 25, Rot King Crown Shard 400.

Rough early game: a fresh player with Common mutants earns 1–3 coins/s per mutant. First armor (600) needs a few runs plus enemy coins (10 each). The first hire (2,500) is a medium-term goal. **Not playtested**: these are starting points.

## Progression (`ProgressionConfig`)
XP to next level = `floor(100 × level^1.5)`.

| Level | XP to next | Total XP to reach next |
|---|---|---|
| 1 | 100 | 100 |
| 2 | 282 | 382 |
| 3 | 519 | 901 |
| 5 | 1,118 | 2,819 |
| 10 | 3,162 | 14,264 |
| 20 | 8,944 | 76,072 |

Reaching **level 5 (PvP unlock)** takes 2,819 XP total, about 150 Sludge Crawlers or a mix of research and kills. That gives new players a meaningful PvP-free learning period. Tier 2 needs level 10.

## Combat (`CombatConfig`)
| | Damage | Cooldown | DPS (lvl 1) | Range |
|---|---|---|---|---|
| Toxic Machete | 18 | 0.6 s | 30 | 8 |
| Spore Blaster | 11 | 0.5 s | 22 | 120 |

+12% damage per weapon level (max 10 → ×2.08).
Rating = `sqrt(effectiveHP × bestDPS)`; effective HP = maxHealth / (1 − reduction).
A level-5 player with Hazmat + two level-10 weapons has more than 1.5× the rating of a fresh level-5 player, so the ratio rule blocks that fight unless the weaker player is vulnerable (carrying).

Sludge Crawler: 60 HP, 8 dmg/1.2 s, 15 XP, 10 coins, 25% capsule drop (luck 1.2).
Rot King: 1,500 HP, slam 30 dmg r16 every 8 s (1.5 s warning), 3 capsules at luck 3, rewards for ≥5% damage.

## PvP (`PvPConfig`)
Min level 5 · rating ratio 1.5 · post-death protection 180 s · same-target cooldown 300 s · exit protection 10 s · carry vulnerability 60 s · combat tag 15 s · boss tag 20 s · spawn camp: 3 deaths in 600 s → +120 s protection.

## Tuning tips
* Change **one** value at a time and write it in DEVELOPMENT_LOG.md.
* Income too fast? Lower `BaseIncome` for high rarities first, not Common.
* Players stuck early? Lower `XpBase` or raise enemy XP.
* PvP too rare? Lower `MaxRatingRatio` is the *wrong* direction (it blocks more fights); raise it to 1.75 or shorten protections.
