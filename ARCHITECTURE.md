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
CapsuleService → CombatService → InventoryService → EnemyService
```

**Rule: a service may only `require` services earlier in this list.** Later services talk back to earlier ones through **Signals** (e.g. `PlayerDataService.PlayerReady`, `ZoneService.ZoneChanged`, `CombatService.EnemyDamaged`, `BaseService.LabAssigned`). This guarantees no circular requires.

| Service | Responsibility |
|---|---|
| RemoteService | Creates remotes (`Net.createAll`), per-player token-bucket rate limits, `xpcall` around handlers, rejection logging, `Notify` |
| PlayerDataService | Load/save with session locking, autosave, shutdown, `GetData` (nil while loading/leaving), `MarkDirty` → batched `DataSync`, spawns character after load |
| MapService | Builds the map once (`MapBuilder.build`) and exposes refs (labs, counters, spawns) |
| ZoneService | Every 0.2 s finds each player's zone (box checks); `ZoneChanged`, `IsInSafeZone`, `GetPlayersInLab` |
| EconomyService | `AddCoins` / `TrySpend` (server only), `Coins` attribute + leaderstats |
| ProgressionService | XP/levels, boss-defeated flags, tier gating (ejects under-level players from locked tiers) |
| BaseService | Lab allocation (lowest free index, one per player), door state, ejecting intruders, spawn in lab |
| MutantService | Places mutant models on pedestals, place/store/sell, passive income loop (online only) |
| ResearchService | Research loop: assign idle scientists, complete finished research atomically, scientist upgrade/hire |
| PvPService | All PvP rules: protection timers, combat tags, rating check, same-target cooldown, exit protection, spawn-camp protection, HUD attributes |
| CapsuleService | Capsule ledger (state machine), world spawns, pickup/carry/drop/deposit, anti-teleport for carriers, despawn |
| CombatService | Weapon tools, attack validation, server-side hit detection, damage/armor, deaths, respawn |
| InventoryService | Shop purchases, armor equip (loadout lock), weapon upgrades, consumables, loot selling |
| EnemyService | NPC spawning, simple AI loop, the Tier 1 boss (telegraphed slam), rewards and capsule drops |

Future services (not built; see ROADMAP): `LootService` (loot tables are currently in `LootRoller` + configs), `MonetizationService`, matchmaking/parties, quests.

## 5. Capsules (the core loop)

`shared/Logic/CapsuleLedger.luau` is the single source of truth for capsules that exist **in the world** (not yet stored).

```
WORLD ──pickup──► CARRIED ──deposit──► STORED ──scientist──► RESEARCHING ──done──► CONSUMED
  ▲                  │                 (saved data)          (saved data)        (id remembered)
  └──drop/death/disconnect/teleport-cheat
```

* `canTransition` lists the only allowed transitions; everything else is refused.
* **Pickup** checks (distance, alive, exit protection, `MaxCarriedCapsules = 1`, pickup cooldown after a voluntary drop) are done and then `ledger:tryPickup` assigns the carrier **in the same synchronous block** (no `task.wait`/yield between the check and the assignment). Two players pressing at the same time: the second one gets "Someone else grabbed it first!".
* **Deposit**: `ledger:tryDeposit` and the insert into `data.StoredCapsules` happen in the same block, then `MarkDirty`. The capsule id is removed from the world ledger and put into `consumedIds`, so it can never be picked up again.
* **Research completion** (`ResearchLogic.completeFinished`): removes the capsule from storage and adds the mutant in one non-yielding call. Since both live in the same saved document, a save always contains either the capsule or the mutant, never both and never neither.
* `ResearchLogic.repair` runs on load: deletes `CONSUMED`/unknown-state capsules (never revives them) and reverts invalid `RESEARCHING` entries to `STORED`.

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
* Combat rating = `sqrt(effectiveHealth × DPS)` (`CombatMath`), so gear matters, not just level. The rating used is `max(snapshot taken on leaving the hub, current)` so swapping gear outside the hub can't dodge the 1.5× ratio rule; armor can only be changed in a safe zone and not while in combat.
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

* Single place, single tier implemented. Tiers 2–4 exist in configs (`Implemented = false`) and as locked gates.
* NPC AI is a simple server loop (fine for ~10–20 NPCs). For many more NPCs, move to a spatial query + staggered updates.
* `StreamingEnabled = false`. If the map grows a lot, enable streaming and make the client tolerate missing parts (LabController/EffectsController already use `FindFirstChild`).
