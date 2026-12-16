# Balance (v0.1-v0.3 notes)

> **Superseded for the final design by [BALANCING.md](BALANCING.md)** (Stage D retune: lab income, rarity income curve, enemy rewards, gear catalog, XP curve). The tables below describe the older numbers and are kept for history.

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
* 8 placed mutants, 6 capsule storage (lab level 1, `LabConfig`), 150 mutants max, 1e15 coin cap.
* Sell mutant = 300 s of its income.
* Scientist upgrade (Common): 100, 135, 182, 246, 332 ... (×1.35 per level, × rarity cost multiplier).
* Hire: 2,500 → 7,500 (max 3 scientists).
* Research completion bonus: 10 s of the new mutant's income.
* Loot: Mutant Goo 8, Spore Gland 25, Rot King Crown Shard 400.

Rough early game: a fresh player with Common mutants earns 1–3 coins/s per mutant. First armor (600) needs a few runs plus enemy coins (10 each). The first hire (2,500) is a medium-term goal. **Not playtested**: these are starting points.

## Progression (`ProgressionConfig`), v0.2, PROVISIONAL curve
40 levels in 4 bands. Each band has a target play time and an **estimated** XP per hour; the band's total XP (= hours × XP/h) is split over its 10 level-ups, growing ×1.12 per level. Output of `luau tools/balance_report.luau`:

| Tier | Levels | First level-up | Last level-up | Band total | Target | Est. XP/h |
|---|---|---|---|---|---|---|
| 1 | 1–10 | 615 | 1,706 | 10,794 | 4 h | 2,700 |
| 2 | 11–20 | 2,051 | 5,688 | 35,996 | 6 h | 6,000 |
| 3 | 21–30 | 8,462 | 23,466 | 148,495 | 11 h | 13,500 |
| 4 | 31–40 | 45,683 | 113,110 | 674,997 | 25 h | 27,000 |

Total XP to level 40: 870,282. Tier unlocks: level 11 / 21 / 31 plus the previous tier's boss.
**PvP unlock (level 3)** needs 1,304 XP (≈ 87 Sludge Crawlers at 15 XP, or a mix with research), about 30 minutes.
The XP/hour estimates are guesses. After the first playtests, measure real XP/hour per tier and set `EstimatedXpPerHour` to it; the curve then hits the target hours automatically. v0.1 saves keep their level; XP above the new requirement is capped.

## Backpacks (`EquipmentConfig`), v0.2
| Backpack | Tier | Grade | Capacity | Cost | Level | Boss |
|---|---|---|---|---|---|---|
| Scavenger Pouch | 1 | Standard | 1 | starter | 1 | – |
| Forest Satchel | 1 | Standard | 2 | 1,500 | 2 | – |
| Hunter Rucksack | 1 | Standard | 3 | 6,000 | 5 | – |
| Rot-Hide Hauler | 1 | **Elite** | 4 | 60,000 | 8 | Tier 1 |
| Hazard Duffel | 2 | Standard | 3 | 25,000 | 11 | Tier 1 |
| Wasteland Field Pack | 2 | Standard | 4 | 60,000 | 13 | Tier 1 |
| Expedition Pack | 2 | Standard | 5 | 150,000 | 16 | Tier 1 |
| Toxic Titan Hauler | 2 | **Elite** | 7 | 1,500,000 | 18 | Tier 2 |
| Facility Cargo Pack | 3 | Standard | 6 | 600,000 | 21 | Tier 2 |
| Hardshell Carrier | 3 | Standard | 7 | 1,500,000 | 24 | Tier 2 |
| Vault Pack | 3 | Standard | 8 | 4,000,000 | 27 | Tier 2 |
| Containment Hauler | 3 | **Elite** | 9 | 40,000,000 | 28 | Tier 3 |
| Void Sack | 4 | Standard | 8 | 15,000,000 | 31 | Tier 3 |
| Rift Pack | 4 | Standard | 9 | 40,000,000 | 34 | Tier 3 |
| Singularity Pack | 4 | Standard | 10 | 120,000,000 | 38 | Tier 3 |

Capacities are **confirmed**, except the Elite ones (4 / 7 / 9, provisional). **All prices are provisional.**
Overlap rule (tested in `EquipmentProgression.spec`): Elite > best standard of its tier, Elite < best standard of the next tier, Elite ≥ worst standard of the next tier, best item never decreases from tier to tier. The same rule is checked for the melee/ranged/armor/scientist catalog (`EquipmentConfig.Catalog`). Current violations: **0**.

**Balance warning:** with lab storage 6 (level 1) a 7+ slot backpack can carry more than one deposit fits. Deposits store what fits (rarest first) and the rest stays in the backpack. Lab upgrades (storage 10 / 14 / 20) are prepared in `LabConfig` but disabled.

## Enchantments (`EnchantmentConfig`), v0.2, all values PROVISIONAL
| Type | I | II | III | Rating weight |
|---|---|---|---|---|
| Regeneration (HP/s, paused in PvP combat) | 0.5 | 1 | 2 | 0.03 per HP/s |
| Swiftness (move speed) | +3% | +6% | +10% | 0.5 |
| Plating (damage reduction) | +2% | +4% | +7% | (counted through effective HP) |
| Vitality (max health) | +10 | +20 | +35 | (counted through effective HP) |
| Haggler (loot value) | +10% | +20% | +35% | 0 |
| Scholar (XP) | +5% | +10% | +20% | 0 |
| Hunter (damage vs enemies) | +5% | +10% | +18% | 0 (PvE only) |
| Medic (consumable healing) | +10% | +20% | +35% | 0.1 |
| Investor (mutant income) | +3% | +6% | +10% | 0 |

Caps: move speed +15%, extra damage reduction +15%, total damage reduction 90%. Only 1 slot per backpack, so in practice one enchantment is active.
Drops: Sludge Crawler 2% (I/II/III = 85/14/1%), Rot King 60% per participant (55/37/8%). Investor drops less often (weight 6 vs 10). Bag limit 60; overflow pays 150 / 600 / 2,500 coins.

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

## PvP (`PvPConfig`), v0.2
Min level **3** · rating ratio 1.5 (provisional) · general post-death protection **60 s** · killer protection **120 s** (both start at death) · exit protection 10 s · carry vulnerability 60 s after the last capsule · combat tag **60 s** · boss tag 20 s · spawn camp: 3 deaths in 600 s → +120 s protection.

Death capsule loss (`DeathCapsuleLoss`, **provisional**): `OneRandom` (default) / `Percentage` (`Percent`, `Rounding`, `MinimumDrop`) / `All`. Deaths with no enemy/player damage in the last `RecentDamageSeconds` (15) use `UnattributedDeathPolicy` (`All`).
**Recommendation:** with backpacks of 5+ slots, `OneRandom` makes dying cheap (you respawn at home with the rest). Consider `Percentage` with `Percent = 0.5` once players own bigger backpacks.

## World regions, loot tables, eggs (v0.3), all PROVISIONAL
See **ZONE_BALANCE.md**: region scaling A/B/C (HP ×1/1.8/3, damage ×1/1.5/2.3, XP ×1/1.7/2.7, density ×1/1.2/1.4, loot ×1/1.3/1.7), capsule rarity tables per region and source (`LootTables`), guardians, bosses, spawn budgets for 16 players, and a rewards-per-hour model (`luau tools/balance_report.luau`). Egg rarity weights are in `EggConfig` (eggs make Tier 1 value mutants).

## Tuning tips
* Change **one** value at a time and write it in DEVELOPMENT_LOG.md.
* Income too fast? Lower `BaseIncome` for high rarities first, not Common.
* Players stuck early? Lower that band's `TargetHours` (band XP = hours × `EstimatedXpPerHour`) or raise enemy XP.
* PvP too rare? Lower `MaxRatingRatio` is the *wrong* direction (it blocks more fights); raise it to 1.75 or shorten protections.
