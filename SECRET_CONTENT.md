# SECRET CONTENT (developer-only)

**Nothing in this file may appear in the game UI, the journal, map markers, loading tips, store pages, social media or anywhere outside this private repository.** Players should find these by exploring. If a secret leaks, consider moving it to a new spot rather than leaving a solved puzzle in place.

What the code guarantees:
* Secret courses have no quest, no journal entry and no map marker.
* `SnapshotBuilder.buildJournal` skips hidden claim keys, so the client is never told what exists or what was found.
* After a secret is claimed, triggering it again does nothing and shows no message ("secrets stay quiet the second time").
* World.spec allows **at most two** independent secret courses in the whole world.

## 1. Secret courses (exactly two)

| ClaimKey | Course | Where | Hint in the world | Reward |
|---|---|---|---|---|
| Hidden_EchoPocket | Secret_EchoPocket (6 pads, 5×5) | cave layer 1, dead end **L1_EchoPocket**, off L1_RootHollow (near the hidden Sinkhole entrance) | landmark "DrippingStone": a dripping, tall narrow room. The pads climb the walls toward a glowing crack | **Echo Egg** (EGG_SECRET_ECHO: Echo Wisp, mutation luck 2) + 200 XP |
| Hidden_Waterfall | Secret_Waterfall (6 pads, 5×5) | surface, Tier 1 west edge, behind the waterfall (around -410, 4..29, -92) | the waterfall pool (also a Q3 landmark, so players visit it anyway) | **Falls Egg** (EGG_SECRET_FALLS: Falls Drifter, mutation luck 2) + 200 XP |

Both are one-time per player and saved in `Quests.Claimed[ClaimKey]`. The run must be valid (ordered pads, speed check), and finishing pays only once.

## 2. Hidden object

| ClaimKey | Object | Where | Condition | Reward |
|---|---|---|---|---|
| Hidden_SanctumCradle | Sanctum_Cradle ("Open: Exiled Cradle") | L4_RewardChamber, behind the Exiled Warden's hall | `WardenDefeated` flag. The chamber itself is also story-gated, so a player without the flag is sent back | **Sanctum Exiled Egg** + 1500 coins |

The cradle is semi-secret. Rook says "The reward chamber opens after" but never mentions what's inside.

## 3. Hidden entrance

**Entrance_Sinkhole** (surface -240, 0, -160 in Tier 1 Outer, west side) → L1_RootHollow. It has `Hidden = true`: the generator gives it no pillars and no warning sign (the main entrance has both). It is a faster way to the Echo Pocket and layer 2. It gives no other advantage, and all zones and gates still apply.

## 4. Exclusive collectibles

* Echo Wisp and Falls Drifter species exist **only** in the two secret eggs.
* The Exiled family (Lumenwing, Gravemaw, Shardback, Hollow Seer) comes only from the Nest egg (the caretaker branch) and the two Sanctum eggs (Q8 plus the cradle).
* A player who takes the science branch can still get Exiled creatures through Q8 and the cradle, but not the Nest egg.

## 5. Rules for adding secrets

1. Don't exceed two independent secret **courses**; the test enforces this. Hidden objects and rooms are fine.
2. Give a world hint (a landmark, a sound, a light), never a UI hint.
3. One-time rewards only, recorded with a new `ClaimKey`. Never reuse a key.
4. Rewards are optional (eggs, cosmetics, titles). Never put tier unlocks, boss keys, backpacks or required items behind a secret.
5. Update this file. Other developer docs may name the room or course id (layouts need it), but only this file explains the reward and how to find it. Never put it in player-facing text.
