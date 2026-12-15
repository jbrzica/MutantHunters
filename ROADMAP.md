# Roadmap

## Phase 0: Foundation (done in code, needs Studio verification)
M1–M8: project structure, greybox world, labs, capsule extraction, research/economy, combat/PvP, persistence, tests and docs. **Next step: first Studio playtest** (TODO.md P0).

## Phase 1: Playable vertical slice (Tier 1)
Goal: 2–4 friends can play Tier 1 for 30 minutes and want to come back.
* Fix all P0 issues from the first Studio sessions.
* Onboarding: arrows/hints for the first extraction, info board.
* Feedback: sounds, hit flashes, capsule pickup/deposit effects, research-complete celebration.
* Studio-only debug panel for faster testing.
* Decide alt-account and combat-logging rules (TODO P1).
* First balance pass with real playtime data.

## Phase 2: Depth
* Tier 2 (Toxic Swamp or similar): new map section, 2 new enemy types, Tier 2 boss, Tier 2 species. Configs are already shaped for this (`BiomeConfig`, `MutantConfig.Species[2]`).
* More weapons (one per tier) and armor.
* Scientist traits (e.g. "+mutation luck for Toxic").
* Lab upgrades (more pedestals/storage with coin costs).
* `LootService` if loot tables grow (currently `LootRoller` + configs is enough).

## Phase 3: Release prep
* Real DataStore testing with several servers; data backup/recovery plan.
* Monetization (cosmetics, convenience with caps; never bypass level/boss gates, no paid PvP power), `ProcessReceipt` idempotency.
* Analytics funnel (join → first capsule → first deposit → first mutant → level 5 → Tier 2).
* Performance pass: NPC count, server heartbeat, mobile frame rate. Consider `StreamingEnabled`.
* Moderation/report basics, privacy settings, age-appropriate content review.

## Phase 4: Live game
* Tiers 3–4, events (limited mutations), leaderboards, quests/dailies, parties. Trading only with a dedicated anti-duplication design and audit logs.
