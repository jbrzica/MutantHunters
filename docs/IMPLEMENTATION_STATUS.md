# Implementation status: Full game foundation (FINAL MASTER PROMPT)

This file is the **source of truth for progress**. Update it at every milestone. Legend:
* ✅ done and verified as stated
* 🟡 implemented, verification partial (see note)
* ⬜ not started
* ❌ blocked

Branch: `feature/full-game-foundation`, created from `feature/world-progression-v03` @ `b3f1454`. That branch is stacked on v0.2, `claude/friendly-cray-85b282` @ `9c0a86b`. Nothing is merged; `main` is untouched.

## 0. Audit (2026-12-16)

**Tooling available:** luau 0.7xx CLI, rojo 7.7.0, stylua, luau-lsp + official Roblox definitions, Lune 0.11.2 (headless Roblox instance library), python3 + numpy + PIL (used for an offline creature preview renderer), ImageMagick.

**Not available:** Roblox Studio, Blender, any asset upload, MemoryStore/DataStore/Teleport live services, selene definitions (no network).

**Working before this branch** (unit-tested, not Studio-tested):
* Capsule ledger with pickup/carry/drop/deposit and anti-duplication
* Research with scientists; mutants with income
* Data persistence with session locks and migrations v1→v3
* Combat: melee/ranged, enemies, the Tier 1 boss
* Tier gates (level + boss)
* Enchantments
* 16 labs; world graph with Tier 1 regions; generated/authored map modes
* Cave with 8 NPCs and 11 quests, parkour, eggs, journal UI

**Conflicts with the final prompt** (the final prompt wins):
| Old | New | Plan |
|---|---|---|
| Open-world PvP (PvPService, combat tags, rating checks, death capsule loss to killers) | PvE only; PvP only in the ranked turn-based arena | Remove the player-target code path in CombatService; PvPService replaced by SafetyService rules (no player damage anywhere); PvP config kept only for migration |
| Backpack = capsule capacity | Backpack = mutant team slots (1–10); new **Capsule Carrier** = capsule capacity | Data v4: keep `OwnedBackpacks` (same capacity table), add `OwnedCarriers` granted to match old backpacks (no capacity lost) |
| Death drops capsules to the world for anyone | Owner-only recovery cache for 90 s | CapsuleLossPolicy → recovery cache in CapsuleService |
| Species = 9 placeholder names, sphere models | 24 + 4 original species with 3 evolution stages, real procedural models | SpeciesConfig + CreatureFactory (shared, client and server); data v4 maps old species to new ids |
| Only Tier 1 built | 4 playable tiers | Build T2–T4 regions, enemies, minibosses, bosses |
| Rarity Mythic 0.25 / Exotic 0.05 | 0.27 / 0.03 | RarityConfig |

## 1. Checklist (one release, stages in dependency order)

### Stage A: Core rules, data, safety
- ⬜ Data v4 migration (carrier, loadout, mutant level/stage/xp/assignment/favorite/origin, materials, tutorial, settings, arena, purchases, lab level, research results)
- ⬜ Remove open-world PvP (no player damage in the world, the hub is fully safe)
- ⬜ Single stat module (HP = 100 + 12·(L−1), mitigation = dmg·100/(100+def), min damage)
- ⬜ Rarity table, tier economy multipliers 1 / 2.5 / 5 / 10

### Stage B: Creatures (art centrepiece)
- ⬜ SpeciesConfig: 28 species (24 + 4 Exiled), roles, affinities, palettes, PvE stats, battle stats, moves
- ⬜ CreatureFactory: procedural original models, 3 visible stages, rigged segments
- ⬜ Procedural animator (idle / move / attack / hit / recall / reveal)
- ⬜ Offline preview renderer + gallery images (`docs/gallery/`)
- ⬜ In-game developer gallery (Studio only)

### Stage C: Loadout, companions, carrier, research, lab, evolution
- ⬜ Capsule Carrier (capacity, owner-only death cache, deposit)
- ⬜ Backpack loadout (equip/unequip, validation, capacity downgrade)
- ⬜ CompanionService (server combat scheduler, roles, bounded) + client presentation and LOD
- ⬜ Mutant levels 1–20, evolution Lv8/Lv16 with catalysts
- ⬜ Lab levels 1–4 with visuals, research jobs, collect, income with an offline cap

### Stage D: Gear, economy, progression
- ⬜ Weapons 3–4 per tier (6 archetypes), armor 3 per tier, consumables, materials
- ⬜ Upgrades with credits and materials, selling with protection
- ⬜ XP curve and balancing simulation tool

### Stage E: World
- ⬜ Tiers 2–4 playable: regions, enemies (3+ archetypes each), elite, 2 minibosses, main boss with mechanics
- ⬜ Boss mechanics: Brambleback Warden, Furnace Maw, Prism Revenant, ZERO Designate
- ⬜ Co-op contribution and individual rewards
- ⬜ Parkour per tier, capsule sites, gates from every direction
- ⬜ Lighting and atmosphere per zone

### Stage F: Arena
- ⬜ BattleLogic (simultaneous turns, energy, guard, switch, affinities, 25-turn cap)
- ⬜ RankLogic (RP divisions, hidden MMR, Dominion/Apex caps, seasons)
- ⬜ ArenaService: local queue, practice bot, MemoryStore cross-server queue (config-gated)
- ⬜ Arena UI

### Stage G: Events, monetization, tutorial, UI
- ⬜ 5 server events
- ⬜ MonetizationService (disabled until IDs are configured, receipt idempotency, mock in Studio)
- ⬜ Tutorial (persistent, skippable)
- ⬜ UI theme and screens: HUD, inventory, loadout, index, lab, vendors, journal, map, arena, settings

### Stage H: Docs and handoff
- ⬜ docs/GAME_DESIGN.md, BALANCING.md, ASSET_CATALOG.md, TEST_REPORT.md, STUDIO_SETUP.md

## 2. Verification log
(append: date, what ran, result)
