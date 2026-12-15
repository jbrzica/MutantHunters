# Game Design: Mutant Hunters

## Pitch
Extraction PvP + RPG + tycoon + collecting. Grab mutant capsules in dangerous zones, carry them home while other players can ambush you, research them into income-producing mutants, and grow strong enough for deeper, more valuable zones. 12 players per server, PC and mobile.

## Core loop
1. **Prepare** in the hub (safe zone): buy armor/medkits, upgrade weapons, manage scientists.
2. **Enter** a tier zone. For 10 s after leaving the hub you can't be attacked, attack, or pick up capsules (exit protection: stops gate camping and stops "touch a capsule then run back").
3. **Find** a capsule (natural spawns, parkour summit = better luck, enemies and boss drop them).
4. **Extract**: carry it (max 1, 15% slower). While carrying, and for 60 s after, you are **vulnerable** to PvP even if normally protected.
5. **Deposit** it on your lab's deposit pad.
6. **Research**: an idle scientist turns it into a mutant after a timer.
7. **Earn**: placed mutants produce coins every second (only while you are online).
8. **Upgrade** and repeat in higher tiers.

## World (greybox)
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
* Health 100 + 2 per level. No natural regen outside safe zones; 8 HP/s in safe zones.
* NPC: **Sludge Crawler** (60 HP). Boss: **The Rot King** (1,500 HP, telegraphed ground slam every 8 s, 30 dmg, radius 16, 1.5 s warning). Boss rewards go to everyone who did ≥5% damage; it drops 3 capsules with luck 3.

## PvP and anti-bullying
PvP is about **capsules and bosses**, not random ganking. A player can attack another only if **all** are true (`src/shared/Logic/PvPRules.luau`):
1. both alive and outside safe zones (hub and labs are always safe);
2. both level ≥ 5;
3. attacker has no exit protection (10 s after leaving the hub);
4. target has no exit protection and no post-death protection (180 s; +120 s extra if killed 3 times in 10 minutes = anti spawn-camp). **Picking up a capsule ends your post-death protection.**
5. target is **vulnerable**: carrying a capsule, carried one in the last 60 s, damaged a boss in the last 20 s, or was in a valid PvP fight in the last 15 s (a valid hit tags *both* players, so the defender can always fight back);
6. combat ratings within 1.5× (stronger / weaker), always, also against carriers;
7. attacker didn't kill this target in the last 300 s.

**You never lose permanent items** (mutants, coins, gear, levels). On death you only lose the capsule you carried (it drops where you died).

Disconnects: the carried capsule drops at your last position (no risk-free extraction by leaving).

## Progression
Max level 60, XP to next level = `100 × level^1.5`. XP from research (by rarity × scientist efficiency), enemies (15) and the boss. Tier entry requires level (1 / 10 / 25 / 45) and the previous tier's boss. Premium purchases (future) must never skip these gates.

## Monetization (not implemented)
Plan: cosmetic mutant skins, lab decorations, extra pedestal/storage slots with soft caps, a luck potion with strict limits. No pay-to-skip of level/boss gates, no paid PvP power beyond what's earnable. See ROADMAP.
