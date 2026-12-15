# Testing

## 1. What was actually executed (and passed)

### v0.3 (2026-12-15): world, cave, quests
World, cave, quest and egg testing is described in **WORLD_TESTING.md** (automated commands, the Lune map smoke test and the full Studio checklist, including gate bypass and quest claims across death/reconnect).
* `luau tests/run.luau`: **252 passed, 0 failed**.
* `luau-lsp analyze` (official Roblox definitions): 0 errors. `stylua --check src tests tools`: clean. `rojo build`: OK.
* `lune run tools/map_smoke_test.luau .` (Lune 0.11.2): 32 checks passed, 0 failures (generated build, 16 labs, authored World unchanged, safety errors).
* `luau tools/balance_report.luau` and `luau tools/world_report.luau`: run without errors.
* **Not run: anything in Roblox Studio.**

### v0.2 (2026-12-15)
| Check | Command | Result |
|---|---|---|
| Unit tests (pure logic) | `luau tests/run.luau` | **185 passed, 0 failed** (101 in v0.1) |
| Test sanity (mutation check) | Elite T1 capacity temporarily set to 6 | 2 tests failed as expected (elite capacity + overlap rule), then restored |
| Type check with official Roblox definitions + Rojo sourcemap | `luau-lsp analyze --definitions=globalTypes.d.luau --sourcemap=sourcemap.json --platform=roblox src` | **0 errors** |
| Formatting | `stylua --check src tests` | clean |
| Place build | `rojo build default.project.json -o build/MutantHunters.rbxlx` | builds (70 ModuleScripts, 1 LocalScript, 2 Scripts) |
| Balance tables + overlap rule | `luau tools/balance_report.luau` | prints BALANCE.md tables, **0 overlap violations** |

**Not executed:** Selene (needs to download Roblox API definitions; no network for it in the build environment) and **nothing from v0.2 was run in Roblox Studio**. The v0.1 prototype passed manual singleplayer testing in Studio (reported by the developers); multiplayer, PvP and real DataStores have still never been tested. Everything in §3 is untested until someone runs it.

### v0.1
101 unit tests, luau-lsp 0 errors, StyLua clean, Rojo build. Singleplayer Studio test done by the developers.

### What the unit tests cover
* `Config.spec`: rarity weights sum to 100, required rarities/mutations exist, tier multipliers, map layout sanity.
* `WeightedRandom.spec`: luck math, probabilities, pick boundaries, zero weights, statistical distribution.
* `CapsuleLedger.spec`: every state transition, double pickup race, **capacity per player (1, 2, 4, 10)**, full backpack, drop latest / one id / many / all, pickup cooldown, deposit per capsule only by the carrier, consumed ids never reusable, spawn point occupancy, random stress test with list invariants.
* `Backpack.spec` (new): starter backpack, capacities per tier, max 10, requirements (level, boss), buying (coins, already owned), equipping (not owned, in combat, outside safe zone, smaller than carried capsules), repair of bad data.
* `CapsuleLossPolicy.spec` (new): OneRandom / Percentage (all roundings, minimum) / All, unique selection, unknown policy fallback, the "no recent damage = drop all" rule.
* `Enchant.spec` (new): all 9 effects with levels I–III, grant (unknown type, bad level, bag full), apply / move / remove (ownership, combat, safe zone, slot full, no duplicates), only the equipped backpack is active, caps, combat rating includes enchantments, drop rolls, repair, readable bonus text.
* `EquipmentProgression.spec` (new): Elite overlap rule for backpacks and the melee / ranged / armor / scientist catalog, Elite never unlocks a tier.
* `ProgressionTiers.spec` (new): 40 levels, tier bands and target hours, unlock needs level **and** boss, clamping v0.1 levels, lab levels.
* `PvPv02.spec` (new): min level 3, 60 s + 120 s timers start together, protected players cannot attack, killer protection, 60 s combat tag, carriers of ≥1 capsule are targets.
* `ResearchLogic`, `MutantLogic`, `EconomyMath`, `CombatMath`, `ProgressionMath`, `LootRoller`, `RateLimiter`, `ZoneMath`, `PvPRules` as in v0.1 (updated to the v0.2 values).
* `DataSchema.spec`: v2 defaults, **v1 → v2 migration keeps every v0.1 field**, idempotent, level 55 → 40 with XP cap, corrupted v2 data repaired.
* `ProfileStore.spec`: session lock, retries, no default data on errors, two-server duplication test.

## 2. First launch in Studio (do this first)

1. Build or serve (README §3) and press **Play**.
2. Open **View → Output**. Expected: `[Mutant Hunters] Server started with 15 services` and no red errors. Lines starting with `[Rejected]` are client requests the server refused (normal when testing edge cases). `[RemoteService] ... handler error` means a bug inside a remote handler.
3. If a service errors during start-up, the red error's stack trace names the service file. Fix that first: services after it in the start order won't have started.

Things most likely to need small fixes (written without Studio):
* NPC rig (`ModelFactory.createEnemy`): a legless R15-style Humanoid with `HipHeight` 0.6. If enemies sink, float or fall over, adjust `HipHeight` or root part size.
* Carried capsule bundle above the head (Massless part welded to HumanoidRootPart, parented to the character): check that it doesn't push the character and is rebuilt after a respawn when capsules were kept.
* UI sizes on very small phones.
* Lab door pass-through for the owner (client sets `CanCollide = false` locally).

## 3. Manual test checklist

Mark each with ✅/❌ and write failures in TODO.md.

### Milestone 2–3: world and labs
- [ ] Hub, 12 labs, gate, forest, parkour, boss arena are generated.
- [ ] You spawn in your own lab; sign above shows your name; "YOUR LAB" marker is visible.
- [ ] With 2 players (Local Server): each gets a different lab.
- [ ] Player B can't enter A's closed lab (blocked by the door; if they glitch in, they're teleported out within ~1 s).
- [ ] A opens the door (prompt or `L`): B can enter. A closes it: B is ejected.
- [ ] A leaves: A's lab sign resets; a new player gets that lab.

### Milestone 4: capsules
- [ ] Capsules appear in the forest with rarity colours; never in the hub.
- [ ] Pick up (hold E / tap). Speed drops; HUD shows "Backpack 1/1: Common"; glowing bundle above head.
- [ ] With the starter backpack you can't pick up a second capsule ("Backpack full (1/1)").
- [ ] Two players press the same capsule at the same time: only one gets it.
- [ ] `G` / DROP button drops it; you can't re-grab for 2 s; another player can.
- [ ] Die while carrying (killed by an enemy): capsule drops at death spot.
- [ ] Leave the game while carrying (Local Server: close a client): all capsules drop at last position.
- [ ] Drop inside the hub (shouldn't be possible) / die in a safe zone: capsule moves to a forest spawn.
- [ ] Deposit at your own pad: storage +1. At someone else's pad: refused.
- [ ] Exit protection: first 10 s after leaving the hub you can't pick up.
- [ ] Use a speed exploit simulation (set WalkSpeed to 100 on the client via the command bar in the client window): capsule is dropped with "you moved too fast".
- [ ] Dropped capsules disappear after 180 s.

### Milestone 5: research and economy
- [ ] Deposited capsule starts researching (Lab panel shows timer).
- [ ] When done: mutant appears on a pedestal, notification, XP and coin bonus.
- [ ] Coins increase every second; leaderstats shows Coins and Level.
- [ ] Place/Store/Sell in the Mutants panel (only in safe zones).
- [ ] Upgrade scientist (cost deducted, stats rise). Hire scientist (max 3).
- [ ] Leave and rejoin (needs real DataStores or same Studio session isn't enough; see §4): research did not progress while offline, no duplicate mutants.

### Milestone 6: combat and PvP
- [ ] Both weapons work on PC (click) and mobile (tap); cooldown respected.
- [ ] Sludge Crawlers chase, attack, give XP/coins/loot; respawn.
- [ ] Rot King: slam warning disc appears 1.5 s before damage; defeat gives rewards to participants; drops 3 capsules.
- [ ] Below level 3: can't attack or be attacked by players (message shown).
- [ ] Set `GameConfig.Debug.StudioStartingLevel = 6`. Two players fight outside the hub: allowed only if the target is vulnerable and ratings are within 1.5×.
- [ ] Give one player Hazmat + upgrades (`StudioStartingCoins = 100000`): rating ratio blocks the attack unless the weaker player carries a capsule.
- [ ] After killing B, nobody can attack B for 60 s and B can't attack; A can't attack B for 120 s (B's HUD shows "Safe from A").
- [ ] Protected player picks up a capsule: becomes vulnerable.
- [ ] No damage in the hub.
- [ ] Armor, backpacks and enchantments can't be changed outside safe zones or while in combat.
- [ ] Medkit/Serum work and respect cooldowns.

### Milestone 7: persistence
- [ ] Studio mock: data persists while the Studio session runs (rejoin within one Local Server session).
- [ ] Real DataStores (private published place, API access on, `UseMockInStudio = false`): coins/mutants persist across sessions.
- [ ] Join the same account in two servers quickly: second server waits/kicks instead of overwriting (session lock).
- [ ] Stop the server while players are in (Studio: stop the Local Server): Output shows saves completing.

### v0.2: backpacks (single player is enough)
Set `GameConfig.Debug.StudioStartingCoins = 10000000`, `StudioStartingLevel = 20` for these.
- [ ] `P` / Gear button opens the Gear panel (PC and phone emulator). It shows level, tier, every tier's unlock status, all 15 backpacks, enchantments and active bonuses.
- [ ] Buy a backpack away from the shop counter: refused ("Visit the Equipment Shop"). At the counter: coins deducted once, backpack owned.
- [ ] Locked backpacks show "Level too low" / "Boss needed"; buying them is refused by the server too.
- [ ] Equip the Hunter Rucksack (3) in the hub: HUD shows `Bag 0/3`. Pick up 3 capsules: `Backpack 3/3` with the three rarities; the 4th is refused.
- [ ] Equip outside a safe zone or while combat-tagged: refused.
- [ ] Carry 3, go to the lab, try to equip the Forest Satchel (2): refused ("Too small").
- [ ] `G` drops only the latest capsule; the banner updates; dropped capsules lie spread out and can be picked up.
- [ ] Deposit 3 at once: storage +3, rarest first. With storage 5/6 and 3 carried: 1 stored, 2 stay in the backpack with a warning.
- [ ] Rejoin (same Studio session): owned and equipped backpack persist; carried capsules are gone (never saved).
- [ ] Reset your character while carrying 3 (Esc → Reset): **all 3** drop (no recent damage).
- [ ] Get hit by a Sludge Crawler, then die while carrying 3: **one** drops (OneRandom), 2 stay; after respawn in your lab the bundle shows x2 and you can deposit them.
- [ ] Set `StudioGrantAllBackpacks = true`: every backpack owned; Singularity Pack shows 10 slots.

### v0.2: enchantments
Set `GameConfig.Debug.StudioStartingEnchantments = true` (one of each, level I).
- [ ] Apply Swiftness I to the equipped backpack in the hub: walk speed rises ~3% (check `Humanoid.WalkSpeed` in the server view), Active bonuses shows "+3% move speed".
- [ ] Apply a second enchantment to the same backpack: refused ("slot full"). Remove the first: it stays in the list as "Not applied".
- [ ] Equip another backpack: the bonus disappears (only the equipped backpack counts). "Move here" moves it, never copies it.
- [ ] Vitality I: max health +10. Regeneration: heals outside the hub, pauses while PvP combat-tagged.
- [ ] Haggler: loot sells for more. Scholar: more XP per kill. Hunter: Sludge Crawlers die faster. Investor: income/s higher in the HUD.
- [ ] Kill the Rot King: participants sometimes get an enchantment (60%) with a notification.

### v0.2: manual multiplayer checklist (Local Server, 2–3 players)
Use `StudioStartingLevel = 6` and `StudioStartingCoins = 1000000`. Players A, B (and C).
- [ ] **Simultaneous pickup:** A and B trigger the same capsule at the same moment: exactly one gets it; the other sees "Someone else grabbed it first!". Repeat 5 times.
- [ ] **Full backpack race:** A has 1/2 and triggers two capsules quickly: ends at 2/2, never 3/2.
- [ ] **Carrier target:** A carries 1 capsule; B (similar rating) can hit A; A can hit back (both tagged 60 s, timer visible on the HUD).
- [ ] **Non-carrier:** B can't hit A when A carries nothing and isn't tagged.
- [ ] **Last capsule drop tag:** A drops the last capsule: A stays vulnerable for 60 s (HUD shows the combat tag).
- [ ] **Death drop:** B kills A while A carries 3: one capsule drops at A's body (OneRandom); B can pick it up; A respawns in the lab with 2.
- [ ] **Death timers:** right after the kill nobody can hit A for 60 s and A can't attack; from 60 s to 120 s C can attack A (if A is vulnerable) but B can't; after 120 s B can again.
- [ ] **Revenge:** after 60 s A hits B: allowed; now B may hit A back even before 120 s.
- [ ] **Safe zones:** no damage in the hub or any lab, carrier or not.
- [ ] **Rating gap:** give A Hazmat + upgraded weapons + Plating/Vitality; B fresh: attacks refused with "Combat ratings are too far apart".
- [ ] **Gear lock:** A in combat can't change armor, backpack or enchantments.
- [ ] **Boss tag:** A damages the Rot King: A is vulnerable for 20 s to B.
- [ ] **Disconnect:** A carries 3 and closes the client: 3 capsules appear at A's last position; B picks them up.
- [ ] **Lab privacy:** B can't enter A's closed lab and can't deposit on A's pad; with the door open B can visit but still can't deposit or take anything.
- [ ] **Remote spam:** the client can't trigger anything the UI can't (try firing `EquipBackpack` / `ApplyEnchantment` with wrong ids from the client command bar: Output shows `[Rejected]` or nothing happens, no errors).

### v0.2: persistence (needs a private published place with API access for real DataStores)
- [ ] A v0.1 save loads in v0.2 with all coins, mutants, scientists, capsules and levels kept, plus the starter backpack (migration 1 → 2).
- [ ] Owned/equipped backpacks, enchantments and applied slots survive leave/rejoin and server shutdown.
- [ ] Two servers: session lock still refuses the second server (no duplication).

## 4. Multiplayer testing in Studio
Test tab → Clients and Servers → Local Server, 2–4 players → Start. Use the server window's Output for server logs. Closing a client window simulates a disconnect.

## 5. Mobile testing
* Emulator: Test tab → Device → choose a phone. Check: buttons don't overlap the jump button or thumbstick, panels fit, prompts are tappable, weapons fire on tap.
* Real device: publish privately (File → Publish to Roblox, keep it private), open the experience from the Roblox app on your phone while logged in as the owner. Don't make it public.

## 6. Adding tests
Pure modules only: create `tests/<Name>.spec.luau` (copy an existing one) and add it to the list in `tests/run.luau`. Requires in tests use paths like `require("../src/shared/Logic/Name")`.
