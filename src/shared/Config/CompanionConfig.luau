--!strict
--[[
	CompanionConfig
	===============
	Tuning for team mutants fighting beside the hunter in PvE (CompanionService + CompanionLogic).

	The team is ONE server-side combat actor per player (not one AI per mutant): every
	TickSeconds the server sums the team's contribution (CompanionLogic.summarize) and applies it
	to the current target. Clients only draw the creatures (CompanionController). This keeps 16
	players x 10 mutants = 160 creatures cheap: no Humanoids, no pathfinding, no physics.

	Role outputs (bounded, so 10 attackers are NOT 10x damage):
	  Attacker - damage per second
	  Scout    - half damage, + target range (cap ScoutRangeCap)
	  Tank     - "guard": fraction of incoming damage the team absorbs (cap GuardCap)
	  Healer   - heals a fraction of max health per second, in pulses (cap HealCap)
	  Support  - + damage for the hunter AND the team (cap BoostCap)
	Every member after the strongest counts a bit less (Diminish^k), and each different role in the
	team adds DiversityBonus (cap DiversityCap): a mixed team beats stacking one role.
]]

local CompanionConfig = {}

CompanionConfig.TickSeconds = 0.5 -- server scheduler interval (all players in one loop)
CompanionConfig.MaxPlayersPerTick = 16 -- work cap per tick (round-robin beyond this)

-- Targeting
CompanionConfig.BaseRange = 32 -- studs from the hunter
CompanionConfig.ScoutRange = 4 -- per scout (weighted)
CompanionConfig.ScoutRangeCap = 12

-- Power: BasePower x rarity x tier x growth (level + stage)
CompanionConfig.BasePower = 6 -- damage/s of a Tier 1 Common Lv1 Attacker (hunter T1 weapon ~30 dps)
CompanionConfig.RarityStep = 0.12 -- +12% per rarity step above Common
CompanionConfig.TierPower = { 1, 1.8, 3.2, 5.5 }
CompanionConfig.Diminish = 0.82 -- k-th strongest member counts Diminish^(k-1)

CompanionConfig.RoleDamage = { Attacker = 1, Scout = 0.5, Tank = 0.25, Healer = 0.15, Support = 0.25 }
CompanionConfig.TankGuard = 0.08 -- per tank (weighted)
CompanionConfig.GuardCap = 0.3
CompanionConfig.HealerHeal = 0.006 -- fraction of max health per second, per healer (weighted)
CompanionConfig.HealCap = 0.02
CompanionConfig.HealPulseSeconds = 3 -- heals arrive in visible pulses
CompanionConfig.SupportBoost = 0.06 -- per support (weighted)
CompanionConfig.BoostCap = 0.25
CompanionConfig.DiversityBonus = 0.05 -- per extra distinct role
CompanionConfig.DiversityCap = 0.2

-- Presentation (clients)
CompanionConfig.WorldMaxHeight = 4.5 -- big species are scaled down in the world (full size in lab/arena)
CompanionConfig.FollowDistance = 6 -- formation radius behind the hunter
CompanionConfig.MaxVisible = 64 -- per client; nearest hunters first, the rest are hidden (LOD)
CompanionConfig.FullDetailDistance = 45 -- segment animation (tails, wings, legs) within this range
CompanionConfig.DrawDistance = 140 -- hidden beyond this

return CompanionConfig
