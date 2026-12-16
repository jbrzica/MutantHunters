# Architecture

## 1. Big picture

```
            ┌───────────────────── SERVER (authoritative) ─────────────────────┐
 client ──► │ RemoteService (rate limit, pcall) ──► Service handler            │
 request    │      validates: types, distance, zone, ownership, alive, cooldown│
            │      changes saved data (PlayerDataService) ──► MarkDirty        │
            │                                                   │              │
            │      DataSync (snapshot, batched 0.2s) ◄──────────┘              │
            └──────────────────────────────────────────────────────────────────┘
 client ◄── DataSync snapshot / player attributes (Coins, Zone, PvPStatus, ...) / Notify / HitEffect
```

* **The server owns all game state.** The client sends *intent* only ("attack in this direction", "place mutant X"). It never sends amounts, damage, loot, XP, ownership or prices.
* The client receives a **snapshot** (a display copy of its own data, built by `SnapshotBuilder`) and some **player attributes** for values that change often.

## 2. Folder → Roblox mapping (`default.project.json`)

| Folder | Roblox location | Runs on |
|---|---|---|
| `src/shared` | `ReplicatedStorage.Shared` | both |
| `src/server` | `ServerScriptService.Server` | server |
| `src/client` | `StarterPlayer.StarterPlayerScripts.Client` | client |
| `src/character/Health.server.luau` | `StarterCharacterScripts.Health` | replaces default regen (empty script) |

Project settings: `Players.CharacterAutoLoads = false` (the server spawns characters only after data loads), `Workspace.StreamingEnabled = false` (small greybox map; simpler for a first version), `FallenPartsDestroyHeight = -100`.

## 3. Layers

1. **Config** (`shared/Config`): plain tables of numbers. No logic beyond tiny helpers (`MapLayout.GetLabPlacement`).
2. **Pure logic** (`shared/Logic`, `server/Data/{DataSchema,ProfileStore,MockStore}`): **no Roblox APIs and no `require`**. Config and random numbers are passed in as arguments. This is what makes them testable with the plain `luau` CLI.
3. **Services** (`server/Services`): Roblox glue. They call pure logic, touch Instances, handle remotes.
4. **World** (`server/World`): builds the map and models from Parts at server start.
5. **Client** (`client`): UI and input only.

## 4. Services and start order

`server/Main.server.luau` requires every service, calls `Init()` on all, then `Start()` on all, in this order:

```
RemoteService → PlayerDataService → MapService → ZoneService → EconomyService →
ProgressionService → BaseService → MutantService → ResearchService → PvPService →
EquipmentService → CapsuleService → CombatService → InventoryService → EnemyService → QuestService
```

**Rule: a service may only `require` services earlier in this list.** Later services talk back to earlier ones through **Signals** (e.g. `PlayerDataService.PlayerReady`, `ZoneService.ZoneChanged`, `CombatService.EnemyDamaged`, `BaseService.LabAssigned`). This guarantees no circular requires.

| Service | Responsibility |
|---|---|
| RemoteService | Creates remotes (`Net.createAll`), per-player token-bucket rate limits, `xpcall` around handlers, rejection logging, `Notify` |
| PlayerDataService | Load/save with session locking, autosave, shutdown, `GetData` (nil while loading/leaving), `MarkDirty` → batched `DataSync`, spawns character after load |
| MapService | Builds the map once (`MapBuilder.build`: Authored/Generated world + `Workspace.Runtime`) and exposes refs (labs, stations, spawns by region, guardians, arenas, NPC/object/course/shortcut markers, problems) |
| ZoneService | Every 0.2 s finds each player's zone (box checks: labs, `MH_Zone` overrides, hub, cave gated areas and layers, boss arenas, reserved areas, tier regions C/B/A); `ZoneChanged`, `IsInSafeZone`, `GetZoneAt`, `GetPlayersInLab`; sets `Region` / `CaveLayer` attributes |
| EconomyService | `AddCoins` / `TrySpend` (server only), `Coins` attribute + leaderstats |
| ProgressionService | XP/levels, boss-defeated flags, tier gating (ejects under-level players from locked tiers) |
| BaseService | Lab allocation (`LabLogic.pickFreeLab`: lowest free of 16, one per player), door state, ejecting intruders, spawn in lab |
| MutantService | Places mutant models on pedestals, place/store/sell, passive income loop (online only) |
| ResearchService | Research loop: assign idle scientists, complete finished research atomically, scientist upgrade/hire |
| PvPService | All PvP rules: exit protection, 60 s post-death + 120 s killer protection, combat tags, rating check (incl. enchantments), spawn-camp protection, carried-capsule count, HUD attributes |
| EquipmentService | Backpacks (buy, equip, capacity) and enchantments (apply, move, remove, drops, overflow coins), walk speed, `LoadoutChanged` signal |
| CapsuleService | Capsule ledger (state machine), world spawns, multi-capsule pickup up to backpack capacity, carried bundle visual, drop/death policy/deposit, anti-teleport for carriers, despawn |
| CombatService | Weapon tools, attack validation, server-side hit detection, damage/armor, deaths, respawn |
| InventoryService | Shop purchases, armor equip (loadout lock), weapon upgrades, consumables, loot selling |
| EnemyService | Enemy spawning from markers with region scaling (`WorldLogic.scaleEnemy`), activation range, guardians (reserved capsule), mini-bosses/bosses (phase 2, reset), loot tables, `EnemyKilled` signal |
| QuestService | v0.3 cave storyline: NPCs, quest actions, quest objects, parkour checkpoints, landmarks, hidden rewards, shortcuts, story gates, eggs (QUEST_ARCHITECTURE.md) |

`server/Util/Loadout.luau` is a small helper (no service) that turns saved data into backpack capacity, active enchantment bonuses, max health and combat rating. Every service that needs those numbers uses it, so they are always recalculated from saved data and can never drift.

Future services (not built; see ROADMAP): `MonetizationService`, matchmaking/parties, world events.

## 4b. World, map modes and Runtime (v0.3)

* `server/World/MapBuilder.luau` decides the **map mode** (`WorldConfig.MapMode`: `Auto` / `Generated` / `Authored`). Generated: `World/WorldGenerator.luau` builds a greybox `Workspace.World` (attribute `MH_Generated`) and carves cave terrain once (only into empty terrain). Authored: a hand-built `Workspace.World` is **never modified**; only its CollectionService markers (`World/Markers.luau`, tags `MH_*`) are read.
* Everything the server creates while running lives in `Workspace.Runtime` (attribute `MH_Runtime`): `Capsules`, `Enemies`, `PlayerBases` (16 labs), `QuestObjects` (NPCs, objects, shortcut pads), `Events`, `Stations` (prompt anchors). A Runtime folder the game didn't create is never deleted (it errors instead).
* World rules are pure: `WorldLogic` (zones, region scaling, routes, pushOutside, guarded capsules, rewards/hour), `QuestLogic`, `ParkourLogic`, `EggLogic`, `LabLogic.pickFreeLab`. Configs: `WorldConfig`, `CaveConfig`, `QuestConfig`, `EggConfig`, `LootTables`, `MapLayout`.
* Docs: WORLD_DESIGN.md, MAP_BUILDING_GUIDE.md, CAVE_DESIGN.md, QUEST_ARCHITECTURE.md.

## 5. Capsules (the core loop)

`shared/Logic/CapsuleLedger.luau` is the single source of truth for capsules that exist **in the world** (not yet stored).

```
WORLD ──pickup──► CARRIED ──deposit──► STORED ──scientist──► RESEARCHING ──done──► CONSUMED
  ▲                  │                 (saved data)          (saved data)        (id remembered)
  └──drop/death/disconnect/teleport-cheat
```

* `canTransition` lists the only allowed transitions; everything else is refused.
* The ledger keeps `carriedBy[userId] = { ids in pickup order }` (v0.2: several capsules per player). Lists are never empty: a player who carries nothing has no entry.
* **Pickup** checks (distance, alive, exit protection, backpack capacity read on the server from saved data, pickup cooldown after a voluntary drop) are done and then `ledger:tryPickup(id, userId, now, capacity)` assigns the carrier **in the same synchronous block** (no `task.wait`/yield between the check and the assignment). Two players pressing at the same time: the second one gets "Someone else grabbed it first!". A full backpack returns `BackpackFull`.
* Carried capsules have **no world part**. One bundle part (rarest colour, count label) is welded above the head and parented to the character. Dropped capsules get new world parts, spread `DropSpreadStuds` apart.
* **Drops**: voluntary = latest capsule; death = `CapsuleLossPolicy.select` with `PvPConfig.DeathCapsuleLoss` (or the stricter `UnattributedDeathPolicy` if the player took no enemy/player damage in the last 15 s); disconnect, character removed without dying, teleport cheat = all. Capsules kept through a death stay carried and the bundle is rebuilt on the new character.
* **Deposit**: for each carried capsule (rarest first, while lab storage has room) `ledger:tryDeposit` and the insert into `data.StoredCapsules` happen in the same non-yielding loop, then `MarkDirty`. Each id is removed from the world ledger and put into `consumedIds`, so it can never be picked up again.
* **Research completion** (`ResearchLogic.completeFinished`): removes the capsule from storage and adds the mutant in one non-yielding call. Since both live in the same saved document, a save always contains either the capsule or the mutant, never both and never neither.
* `ResearchLogic.repair` runs on load: deletes `CONSUMED`/unknown-state capsules (never revives them) and reverts invalid `RESEARCHING` entries to `STORED`.

## 5b. Backpacks, enchantments, progression (v0.2)

* Pure modules: `BackpackLogic` (ownership, requirements, `canBuy`, `canEquip`, `repair`), `EnchantLogic` (`grant`, `apply` = move by changing one field, `remove`, `getActiveBonuses` for the equipped backpack only with caps, `rollDrop`, `repair`), `EquipmentProgression.checkOverlap` (Elite rules), `CapsuleLossPolicy`, `LabLogic`, `ProgressionMath` (tier bands, `clampProgress`, `highestUnlockedTier`).
* Saved data v2: `Equipment.OwnedBackpacks`, `Equipment.EquippedBackpack`, `Enchantments[id] = { Id, Type, Level, AppliedTo, ObtainedAt, Source }`, `Lab.UpgradeLevel`, `Progression.HighestTierUnlocked`.
* Load pipeline (`PlayerDataService.prepare`, mirrored in `tests/DataSchema.spec.luau`): migrate → reconcile → sanitize → `BackpackLogic.repair` → `EnchantLogic.repair` → `ProgressionMath.clampProgress` → `ResearchLogic.repair` → `MutantLogic.repairSlots` → (v0.3) `QuestLogic.repair` → `EggLogic.repair`.
* Enchantment effects are applied where the stat is used: CombatService (max health, damage reduction, PvE damage, regeneration), EquipmentService (walk speed), InventoryService (loot value, healing), ProgressionService (XP), MutantService (income). Nothing is cached, so changing the equipped backpack takes effect immediately.

## 6. Persistence (`server/Data`)

* `DataSchema`: `CURRENT_VERSION`, `createDefault`, ordered `MIGRATIONS`, `reconcile` (adds missing fields, keeps existing values), `sanitize` (clamps numbers, removes invalid entries).
* `ProfileStore` (pure): load/save using an **adapter** with an `update(key, transformFunction)` API.
  * `DataStoreAdapter` wraps `DataStore:UpdateAsync` (real Roblox).
  * `MockStore` is an in-memory adapter (Studio + tests). It can simulate failures (`failNext`).
* **Session lock**: the stored record is `{ Data, Lock = { JobId, Time } }`. Load succeeds only if there is no lock, it's ours, or it's older than `SessionLockTimeoutSeconds` (300 s). On the final attempt a lock may be stolen (the other server will get `LockLost` on its next save and kick the player instead of overwriting).
* **Save only while owning the lock**; `release = true` on leave/shutdown clears it.
* **Never default data on error**: if loading fails after all retries, the player is kicked with a message. A new profile is created only when the key truly doesn't exist.
* Autosave every 60 s (staggered), save on leave, `BindToClose` saves everyone (with a timeout).
* Schema versioning: bump `CURRENT_VERSION`, add a migration function, add a test in `tests/DataSchema.spec.luau`.

The cross-server duplication test in `tests/ProfileStore.spec.luau` simulates two servers fighting over the same key.

## 7. PvP and combat

* `shared/Logic/PvPRules.luau` is a pure function set: given two player "states" (level, rating, timers, zone flags), `canAttack` returns ok or a reason. `PvPService` builds those states from live data.
* Combat rating = `sqrt(effectiveHealth × DPS)` (`CombatMath`), multiplied by `1 + Σ enchantment value × RatingWeight`, so gear and enchantments matter, not just level. The rating used is `max(snapshot taken on leaving the hub, current)` so swapping gear outside the hub can't dodge the 1.5× ratio rule; armor, backpacks and enchantments can only be changed in a safe zone and not while in combat.
* Death timers (`PvPRules.deathTimers`): general protection (60 s, longer if spawn-camped) is stored on the victim; killer protection (120 s) is stored on the killer as `KillCooldowns[victimId]`. Both start at the moment of death.
* Hits are found **on the server** (melee: overlap box in front + line-of-sight ray; ranged: raycast). The client only provides a direction. Cooldowns are enforced on the server with a small tolerance (`AttackTolerance = 0.85`).
* Damage in safe zones is always 0.

## 8. Networking

* `shared/Util/Net.luau` is the single list of remotes. ToServer handlers are registered with `RemoteService:OnEvent`, which applies a rate limit (`GameConfig.RateLimits`) and validates nothing else: **each handler validates its own arguments** with `shared/Util/Validate.luau`.
* Snapshots: `MarkDirty(player)` queues a snapshot; they are sent at most every 0.2 s. Coins are an attribute (they change every second from income, a full snapshot each second would be wasteful).

## 9. Cleanup

* `shared/Util/Cleaner.luau` collects connections/instances/functions; services keep one Cleaner per player (and CapsuleService one per character) and clean on leave/death.
* `PlayerLeaving` fires before data is saved and released, so services can drop capsules, end research timers and so on while data is still available.

## 10. Testing strategy

* Pure modules → automated tests in `tests/` (run with `luau tests/run.luau`). `tests/TestKit.luau` is a minimal describe/it/expect runner with a deterministic RNG.
* Services → manual Studio tests (TESTING.md). They were type-checked with `luau-lsp` against the official Roblox type definitions.

## 11. Known architectural limits

* Single place, single tier implemented (16 players per server). Tiers 2–4 exist in configs and as closed greybox areas with gates.
* Enemy AI is a simple server loop with an activation range (enemies with no player within 160 studs sleep). The generated map has 48 enemy spawn markers plus 3 guardians and 4 bosses (Tier 1 + cave). For many more, add staggered updates.
* Quest and parkour code depends on Touched and ProximityPrompt on the server; none of it has run in Studio yet.
* `StreamingEnabled = false`. If the map grows a lot, enable streaming and make the client tolerate missing parts (LabController/EffectsController already use `FindFirstChild`).
