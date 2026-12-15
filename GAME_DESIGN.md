# Game Design: Mutant Hunters

## Pitch
Extraction PvP + RPG + tycoon + collecting. Grab mutant capsules in dangerous zones, carry them home while other players can ambush you, research them into income-producing mutants, and grow strong enough for deeper, more valuable zones. **16 players per server** (v0.3), PC and mobile.

## Core loop
1. **Prepare** in the hub (safe zone): buy armor/medkits, upgrade weapons, manage scientists.
2. **Enter** a tier zone. For 10 s after leaving the hub you can't be attacked, attack, or pick up capsules (exit protection: stops gate camping and stops "touch a capsule then run back").
3. **Find** a capsule (natural spawns, parkour summit = better luck, enemies and boss drop them).
4. **Extract**: carry it in your **backpack** (1 slot at the start, up to 10 with better backpacks; carrying any capsules makes you 15% slower). While carrying, and for 60 s after, you are **vulnerable** to PvP even if normally protected.
5. **Deposit** on your lab's deposit pad: every carried capsule is stored at once (rarest first) as long as lab storage has room.
6. **Research**: an idle scientist turns it into a mutant after a timer.
7. **Earn**: placed mutants produce coins every second (only while you are online).
8. **Upgrade** and repeat in higher tiers.

## World (v0.3, greybox; full design in WORLD_DESIGN.md)
* **Hub** in the middle (safe): 16 private labs around a plaza with doors facing it, the Weapon Shop, Scientist, Sell, Backpack and Enchant stations, and 4 exits into Tier 1.
* **Tier 1** surrounds the hub on all sides in three difficulty regions: **Outer (A, lv 1-3)** next to the hub, **Inner (B, lv 4-7)** further out, **Deep (C, lv 8-10)** furthest north. Deeper regions have tougher enemies (region scaling) and better capsule odds (LootTables), guardians that protect one reserved capsule, the Spore Matriarch mini-boss and the Rot King.
* **Tier 2** east, **Tier 3** west, **Tier 4** far north and high. They are built only as closed areas with gates and signs. Four empty **reserved areas** are kept for future content.
* **The cave** ("The Exiled Experiments", CAVE_DESIGN.md): 4 layers under Tier 1, 8 NPCs, an 11-quest storyline with chapters, clues, quest parkour, a branch choice, a repeatable job, two cave bosses, eggs and unlockable shortcuts. It is optional and never gates tiers.
* **Eggs**: quest and secret rewards. They are secured on receipt and opened in a safe zone into a mutant. "Mystery" and "Exiled" are families, not rarities.

### v0.2 world (replaced in v0.3)
* **Hub** (300×300, safe): 12 labs in two rows, Shop counter, Scientist counter, Sell counter, Info board, the gate east to Tier 1, locked gates west for Tiers 2–4.
* **Labs**: one per player, assigned on join, freed on leave. Door closed by default: only the owner passes. Owner can open it (prompt at the door panel or the Door button). Non-owners inside a closed lab are teleported to its entrance. 8 mutant pedestals, 2 research benches, deposit pad.
* **Tier 1: Contaminated Forest**: 70 trees, toxic pools, 21 capsule spawn points, 8 enemy spawns, a parkour spiral with a summit capsule (luck 2.5), the **Rot King** boss arena (needs no key; defeating it sets `Tier1Boss`, which will be required for Tier 2).

## Capsules
| Rarity | Chance (luck 1) |
|---|---|
| Common | 55% |
| Uncommon | 27% |
| Rare | 12% |
| Epic | 4.5% |
| Legendary | 1.2% |
| Mythic | 0.25% |
| Exotic | 0.05% |

Luck multiplies the weight of rarer tiers (`weight × luck^((index-1) × 0.5)`). Each capsule has a unique server id and a strict state machine (see ARCHITECTURE §5). Dropped capsules stay in the world for 180 s; capsules that would land in a safe zone are moved to a random free spawn point instead.

## Backpacks (v0.2)
* A **permanent** item: never lost on death, never dropped in PvP. Only adds **capsule capacity**, no other stats. One capsule = one slot. Maximum capacity 10.
* Everyone owns the **Scavenger Pouch** (1 slot). Others are bought with **coins** at the Equipment Shop (stand at the counter) and need a level and, from Tier 2 on, the previous tier's boss. Requirements live in `EquipmentConfig` and are checked by `BackpackLogic.meetsRequirements`, which every future acquisition path (rewards, Robux) must call, so nothing skips progression gates.
* Equip/change only **in a safe zone and not in combat**, and never to a backpack with fewer slots than the capsules you carry.
* Carried capsules are shown as one glowing bundle above your head (colour of the rarest one, "x3" label). The HUD shows `Backpack 2/4: Epic, Common`.

| Tier | Standard backpacks (capacity) | Elite (capacity) |
|---|---|---|
| 1 | Scavenger Pouch 1, Forest Satchel 2, Hunter Rucksack 3 | Rot-Hide Hauler 4 |
| 2 | Hazard Duffel 3, Wasteland Field Pack 4, Expedition Pack 5 | Toxic Titan Hauler 7 |
| 3 | Facility Cargo Pack 6, Hardshell Carrier 7, Vault Pack 8 | Containment Hauler 9 |
| 4 | Void Sack 8, Rift Pack 9, Singularity Pack 10 | (none) |

### Overlapping progression (Elite gear)
Tiers overlap: the best gear of one tier can be better than the weakest gear of the next tier, but **an Elite item never beats the best standard item of the next tier**, and Elite items are much more expensive and need the tier boss. `EquipmentProgression.checkOverlap` enforces this for backpacks, melee weapons, ranged weapons, armor and scientists (`EquipmentConfig.Catalog` has representative definitions for each; only the v0.1 items are implemented). Elite gear never unlocks biomes: biome access is level + boss only.

## Enchantments (v0.2)
* Separate items (`data.Enchantments`), up to 60 owned. Each backpack has **one enchantment slot** that does not use capsule capacity.
* **Only the equipped backpack's enchantment is active.** Applying moves the item (it can never be on two backpacks or be duplicated); you can move it to another owned backpack or remove it, but only in a safe zone and out of combat.
* Dropped by enemies (Sludge Crawler 2%) and bosses (Rot King 60% per participant). If your enchantment bag is full you get coins instead. Robux purchases are prepared in config but **disabled**.

| Enchantment | Effect (I / II / III) |
|---|---|
| Regeneration | +0.5 / 1 / 2 HP/s anywhere, paused while PvP combat-tagged |
| Swiftness | +3 / 6 / 10% move speed (total capped at +15%) |
| Plating | +2 / 4 / 7% damage reduction (capped at +15%) |
| Vitality | +10 / 20 / 35 max health |
| Haggler | +10 / 20 / 35% loot sell value |
| Scholar | +5 / 10 / 20% XP |
| Hunter | +5 / 10 / 18% damage vs enemies (never vs players) |
| Medic | +10 / 20 / 35% healing from consumables |
| Investor | +3 / 6 / 10% mutant income |

Combat-relevant enchantments raise your **combat rating** (`EnchantmentConfig.Types[*].RatingWeight`), so the 1.5× fair-fight rule accounts for them.

## Mutants
* Species by tier and rarity (`MutantConfig.Species`). Mutation rolled on research: Normal ×1 (80%), Golden ×2 (10%), Toxic ×3 (5%), Frozen ×4 (3%), Glitch ×6 (1.4%), Void ×10 (0.5%), Celestial ×20 (0.1%). Scientist luck improves mutation odds.
* Income = rarity base income × tier multiplier (1 / 2.2 / 5 / 10) × mutation multiplier.
* 8 placed in the lab earn income. Up to 150 owned. Selling gives 300 s of that mutant's income.

## Scientists
Start with one Common scientist. Stats: Speed (shorter research), Luck (better mutations), Efficiency (more XP). Upgrade up to level 20. Hire up to 3 total (2,500 then 7,500 coins), random rarity (Common 70%, Uncommon 22%, Rare 6.5%, Epic 1.3%, Legendary 0.2%; Mythic/Exotic not hireable with coins). Research pauses while you are offline (no offline income or progress, by design for now).

## Combat
* Weapons: **Toxic Machete** (melee, 18 dmg, 0.6 s, range 8) and **Spore Blaster** (ranged, 11 dmg, 0.5 s, range 120). Upgrades: +12% damage per level, up to 10.
* Armor: Scrap Vest (+20 HP, −10% damage, lvl 2), Hazmat Suit (+50 HP, −20%, lvl 6). Change only in a safe zone and not in combat.
* Consumables: Medkit (+40 instant, 8 s cooldown), Regen Serum (5/s for 12 s, 20 s cooldown). New players get 2 medkits.
* Health 100 + 2 per level (+ Vitality). No natural regen outside safe zones (except the Regeneration enchantment); 8 HP/s in safe zones.
* NPC: **Sludge Crawler** (60 HP). Boss: **The Rot King** (1,500 HP, telegraphed ground slam every 8 s, 30 dmg, radius 16, 1.5 s warning). Boss rewards go to everyone who did ≥5% damage; it drops 3 capsules with luck 3.

## PvP and anti-bullying
PvP is about **capsules and bosses**, not random ganking. A player can attack another only if **all** are true (`src/shared/Logic/PvPRules.luau`):
1. both alive and outside safe zones (hub and labs are always safe);
2. both level ≥ **3**;
3. attacker has no exit protection (10 s after leaving the hub) and no post-death protection (**protected players cannot attack**);
4. target has no exit protection and no **general post-death protection** (60 s; +120 s extra if killed 3 times in 10 minutes = anti spawn-camp). **Picking up a capsule ends your post-death protection.**
5. target is **vulnerable**: carrying at least one capsule, carried one in the last 60 s (the timer starts when the last capsule is dropped), damaged a boss in the last 20 s, or is **combat-tagged** (60 s; a valid hit tags *both* players, so the defender can always fight back; dropping your last capsule also tags you);
6. combat ratings within 1.5× (stronger / weaker), always, also against carriers. Ratings include armor, weapons and enchantments;
7. **killer protection**: the player who killed you cannot attack you for 120 s. It starts at the same moment as the 60 s general protection and both run at the same time. If you attack your killer, their restriction against you ends.

Gear (armor, backpacks, enchantments) can't be changed in combat or outside safe zones.

**You never lose permanent items** (backpacks, enchantments, mutants, coins, gear, levels). On death you only lose carried capsules, decided by `PvPConfig.DeathCapsuleLoss` (**provisional**):
* `OneRandom` (current default): one random carried capsule drops; the rest stay in your backpack.
* `Percentage`: a configurable share (rounding up/down/nearest, minimum 1).
* `All`: every carried capsule.

Dropped capsules lie in the world and must be picked up (they despawn after 180 s). A death with **no damage from an enemy or player in the last 15 s** (reset button, self-kill exploits) always drops **everything**, so resetting is never a cheap trip home.

Disconnects: all carried capsules drop at your last position (no risk-free extraction by leaving).

## Progression (v0.2)
40 levels in 4 tier bands (`ProgressionConfig.Bands`). XP per level grows 12% per level inside a band; the band's total XP is sized so a player with the expected XP/hour needs about:

| Tier | Levels | Target time | Unlock |
|---|---|---|---|
| 1 Contaminated Forest | 1–10 | ~4 h | always |
| 2 Toxic Wasteland | 11–20 | +6 h | level 11 **and** Rot King (Tier 1 boss) |
| 3 Underground Facility | 21–30 | +10–12 h | level 21 **and** Tier 2 boss |
| 4 The Void | 31–40 | endgame | level 31 **and** Tier 3 boss |

XP comes from enemies, bosses, research and (later) quests. Robux will never skip a level or boss milestone. **Only Tier 1 is playable**; Tiers 2–4 have definitions only (`BiomeConfig.Content`: regular/strong enemies, capsule guardians, rare capsule spawns, parkour, mini-bosses, final boss). Every rarity (Common to Exotic, including Mythic) can appear in every tier; value scales with the tier multiplier.

## Labs
Private (one per player), visitors only while the owner opens the door, nothing can be stolen. Everyone starts with one Common scientist; duplicate scientists are allowed and there is no merging. Four lab upgrade levels are **prepared but disabled** (`LabConfig`, `UpgradesEnabled = false`): mutant display slots 8/10/12/15, scientists 3/4/5/6, capsule storage 6/10/14/20, space ×1/1.25/1.5/2.

## Confirmed vs provisional (v0.2)
| Confirmed by the developers | Provisional (change freely, see BALANCE.md) |
|---|---|
| Backpack capacities T1 1/2/3, T2 3/4/5, T3 6/7/8, T4 8/9/10, max 10 | Elite capacities 4/7/9 |
| 1 enchantment slot per backpack, 9 effect types, levels I–III | All enchantment values, drop chances, caps |
| PvP min level 3, 60 s / 120 s death timers, 60 s combat tag | Rating ratio 1.5 |
| 4 tiers × 10 levels, unlock = level + previous boss | XP curve, XP/hour estimates, backpack prices |
| Permanent items never lost | Death capsule loss policy (`OneRandom` default) and the 15 s "no recent damage" rule |
| Labs private, 4 upgrade levels planned | Lab upgrade numbers and costs |

## Monetization (not implemented)
Plan: cosmetic mutant skins, lab decorations, extra pedestal/storage slots with soft caps, a luck potion with strict limits. No pay-to-skip of level/boss gates, no paid PvP power beyond what's earnable. See ROADMAP.
