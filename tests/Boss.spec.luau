-- Boss and enemy attack rules (BossLogic), and that every tier has the required encounters.
local BossLogic = require("../src/shared/Logic/BossLogic")
local CombatConfig = require("../src/shared/Config/CombatConfig")
local WorldConfig = require("../src/shared/Config/WorldConfig")
local BiomeConfig = require("../src/shared/Config/BiomeConfig")
local WorldLogic = require("../src/shared/Logic/WorldLogic")

local KNOWN_ATTACKS =
	{ Slam = true, Rush = true, Cone = true, Lanes = true, Adds = true, Beam = true, Burst = true, Sweep = true }

return function(t)
	t.describe("Boss attack shapes", function()
		t.it("circle and ring (burst has a safe centre)", function()
			t.expect(BossLogic.inCircle(3, 4, 5)).toBe(true)
			t.expect(BossLogic.inCircle(3, 4.1, 5)).toBe(false)
			t.expect(BossLogic.inRing(2, 0, 5, 20)).toBe(false) -- safe next to the boss
			t.expect(BossLogic.inRing(10, 0, 5, 20)).toBe(true)
			t.expect(BossLogic.inRing(25, 0, 5, 20)).toBe(false) -- safe far away
		end)
		t.it("rectangle runs forward only and has a width", function()
			-- rush north (-z) from the origin, 40 long, 10 wide
			t.expect(BossLogic.inRect(0, -20, 0, 0, 0, -1, 40, 10)).toBe(true)
			t.expect(BossLogic.inRect(4.9, -20, 0, 0, 0, -1, 40, 10)).toBe(true)
			t.expect(BossLogic.inRect(5.1, -20, 0, 0, 0, -1, 40, 10)).toBe(false)
			t.expect(BossLogic.inRect(0, 5, 0, 0, 0, -1, 40, 10)).toBe(false) -- behind the boss
			t.expect(BossLogic.inRect(0, -41, 0, 0, 0, -1, 40, 10)).toBe(false)
			-- a zero direction does not crash (falls back to north)
			t.expect(BossLogic.inRect(0, -1, 0, 0, 0, 0, 5, 2)).toBe(true)
		end)
		t.it("cone respects range and opening angle", function()
			t.expect(BossLogic.inCone(10, 0, 0, 0, 1, 0, 20, 60)).toBe(true)
			t.expect(BossLogic.inCone(10, 5, 0, 0, 1, 0, 20, 60)).toBe(true) -- ~26.6 deg off axis
			t.expect(BossLogic.inCone(10, 7, 0, 0, 1, 0, 20, 60)).toBe(false) -- ~35 deg off axis
			t.expect(BossLogic.inCone(-10, 0, 0, 0, 1, 0, 20, 60)).toBe(false) -- behind
			t.expect(BossLogic.inCone(21, 0, 0, 0, 1, 0, 20, 60)).toBe(false) -- out of range
		end)
		t.it("sweep always leaves the safe gaps open", function()
			local gaps = BossLogic.sweepGaps(2, 0) -- gaps at 0 and pi
			t.expect(#gaps).toBe(2)
			t.expect(BossLogic.inSweep(10, 0, 0, 0, 30, gaps, 40)).toBe(false) -- in gap at angle 0
			t.expect(BossLogic.inSweep(-10, 0, 0, 0, 30, gaps, 40)).toBe(false) -- in gap at angle pi
			t.expect(BossLogic.inSweep(0, 10, 0, 0, 30, gaps, 40)).toBe(true)
			t.expect(BossLogic.inSweep(0, 31, 0, 0, 30, gaps, 40)).toBe(false) -- outside the radius
			t.expect(BossLogic.angleDiff(0.1, 2 * math.pi - 0.1)).toBeNear(0.2, 1e-9)
		end)
		t.it("vent lanes always keep safe lanes, never adjacent, never all safe", function()
			local rng = t.rng(7)
			for _ = 1, 200 do
				local lanes = BossLogic.laneLayout(5, 10, 2, function(n)
					return math.floor(rng() * n) + 1
				end)
				t.expect(#lanes).toBe(5)
				local safe = 0
				for i, lane in lanes do
					if lane.Safe then
						safe += 1
						t.expect(lanes[i + 1] == nil or not lanes[i + 1].Safe).toBeTruthy()
					end
				end
				t.expect(safe >= 1 and safe <= 4).toBeTruthy()
			end
			-- a broken RNG still yields one safe lane
			local lanes = BossLogic.laneLayout(3, 10, 1, function()
				return 99
			end)
			local any = false
			for _, lane in lanes do
				any = any or lane.Safe
			end
			t.expect(any).toBe(true)
		end)
		t.it("hot lanes burn, safe lanes don't", function()
			local lanes = { { Offset = -10, Safe = false }, { Offset = 0, Safe = true }, { Offset = 10, Safe = false } }
			-- lanes run along x (dir 1,0); across = z
			t.expect(BossLogic.inHotLane(5, 0, 0, 0, 1, 0, 60, 10, lanes)).toBe(false) -- safe lane
			t.expect(BossLogic.inHotLane(5, 10, 0, 0, 1, 0, 60, 10, lanes)).toBe(true)
			t.expect(BossLogic.inHotLane(31, 10, 0, 0, 1, 0, 60, 10, lanes)).toBe(false) -- past the end
		end)
	end)

	t.describe("Hazards", function()
		t.it("pulse hazards warn before they hurt; pools are always on", function()
			local vent = { Kind = "Pulse", Period = 8, Active = 2, Warning = 1.5, Offset = 0 }
			t.expect(WorldLogic.hazardPhase(vent, 1)).toBe("Off")
			t.expect(WorldLogic.hazardPhase(vent, 5)).toBe("Warn")
			t.expect(WorldLogic.hazardPhase(vent, 6.5)).toBe("On")
			t.expect(WorldLogic.hazardPhase(vent, 9)).toBe("Off") -- next cycle
			t.expect(WorldLogic.hazardPhase({ Kind = "Pool" }, 123)).toBe("On")
			-- every config hazard has a warning of at least 1 s if it pulses
			for _, h in WorldConfig.Hazards do
				if h.Kind == "Pulse" then
					t.expect(h.Warning >= 1 and h.Active < h.Period).toBeTruthy()
				end
			end
		end)
		t.it("hazard boxes reach a little above the ground only", function()
			local h = { Min = { 0, 16, 0 }, Max = { 10, 16, 10 } }
			t.expect(WorldLogic.inHazard(h, { 5, 19, 5 })).toBe(true)
			t.expect(WorldLogic.inHazard(h, { 5, 40, 5 })).toBe(false) -- jumping over a bridge above it
			t.expect(WorldLogic.inHazard(h, { 11, 19, 5 })).toBe(false)
		end)
		t.it("charge and shot damage scale with the region like melee damage", function()
			local wolf = WorldLogic.scaleEnemy(CombatConfig.Enemies.MutatedWolf, "C", WorldConfig)
			t.expect(wolf.ChargeDamage > CombatConfig.Enemies.MutatedWolf.ChargeDamage).toBeTruthy()
			local spitter = WorldLogic.scaleEnemy(CombatConfig.Enemies.AcidSpitter, "B", WorldConfig)
			t.expect(spitter.ShotDamage > CombatConfig.Enemies.AcidSpitter.ShotDamage).toBeTruthy()
		end)
	end)

	t.describe("Boss phases and rotation", function()
		t.it("phases from thresholds", function()
			t.expect(BossLogic.phaseFor(1, { 0.66, 0.33 })).toBe(1)
			t.expect(BossLogic.phaseFor(0.6, { 0.66, 0.33 })).toBe(2)
			t.expect(BossLogic.phaseFor(0.2, { 0.66, 0.33 })).toBe(3)
			t.expect(BossLogic.phaseFor(0.2, nil)).toBe(1)
			t.expect(#BossLogic.thresholdsOf({ Phase2At = 0.5 })).toBe(1)
		end)
		t.it("rotation skips attacks of later phases", function()
			local attacks = { { Kind = "Slam" }, { Kind = "Sweep", MinPhase = 2 }, { Kind = "Beam" } }
			t.expect(BossLogic.nextAttackIndex(attacks, 0, 1)).toBe(1)
			t.expect(BossLogic.nextAttackIndex(attacks, 1, 1)).toBe(3)
			t.expect(BossLogic.nextAttackIndex(attacks, 3, 1)).toBe(1)
			t.expect(BossLogic.nextAttackIndex(attacks, 1, 2)).toBe(2)
			t.expect(BossLogic.nextAttackIndex({ { Kind = "X", MinPhase = 3 } }, 0, 1)).toBeNil()
		end)
		t.it("older bosses keep working with a single slam", function()
			local legacy = BossLogic.attacksOf(CombatConfig.Bosses.ContainmentSentinel)
			t.expect(#legacy >= 1).toBeTruthy()
			t.expect(BossLogic.specialInterval({ SlamInterval = 8, Phase2SlamInterval = 5 }, 2)).toBe(5)
			t.expect(BossLogic.phaseDamage({ Phase2DamageMultiplier = 1.3 }, 2)).toBe(1.3)
			t.expect(BossLogic.phaseDamage({ PhaseDamage = { [3] = 1.5 } }, 3)).toBe(1.5)
		end)
		t.it("shield thresholds trigger once each, in order", function()
			t.expect(BossLogic.shieldDue(0.7, { 0.6, 0.3 }, 0)).toBe(false)
			t.expect(BossLogic.shieldDue(0.55, { 0.6, 0.3 }, 0)).toBe(true)
			t.expect(BossLogic.shieldDue(0.55, { 0.6, 0.3 }, 1)).toBe(false)
			t.expect(BossLogic.shieldDue(0.2, { 0.6, 0.3 }, 2)).toBe(false)
		end)
	end)

	t.describe("Co-op scaling", function()
		local cfg = CombatConfig.CoopScaling
		t.it("solo is never punished and the multiplier is capped", function()
			t.expect(BossLogic.healthScale(0, cfg)).toBe(1)
			t.expect(BossLogic.healthScale(1, cfg)).toBe(1)
			t.expect(BossLogic.healthScale(2, cfg) > 1).toBeTruthy()
			t.expect(BossLogic.healthScale(100, cfg)).toBe(BossLogic.healthScale(cfg.MaxPlayersCounted, cfg))
			t.expect(BossLogic.healthScale(100, cfg) <= 4).toBeTruthy()
		end)
		t.it("only recent contributors with real damage count", function()
			local damage = { a = 500, b = 3, c = 400 }
			local lastHit = { a = 100, b = 100, c = 60 }
			t.expect(BossLogic.countActive(damage, lastHit, 105, 20, 50)).toBe(1) -- b too little, c too old
		end)
		t.it("rescaling keeps the health fraction", function()
			local max, hp = BossLogic.rescale(1000, 2, 500, 1000)
			t.expect(max).toBe(2000)
			t.expect(hp).toBe(1000)
			local max2, hp2 = BossLogic.rescale(1000, 1, 1, 2000) -- nearly dead stays alive
			t.expect(max2).toBe(1000)
			t.expect(hp2 >= 1).toBeTruthy()
		end)
		t.it("participation bar uses unscaled health", function()
			t.expect(BossLogic.participationThreshold(10000, 0.05)).toBe(500)
		end)
	end)

	t.describe("Tier encounters", function()
		t.it("every tier has 3+ ordinary archetypes, an elite, a guardian, 2 minibosses and a main boss", function()
			for tier = 1, 4 do
				local behaviors, ordinary, elite, guardian = {}, 0, 0, 0
				for _, e in CombatConfig.Enemies do
					if (e.Tier or 1) == tier and not e.Add then
						if e.Guardian then
							guardian += 1
						elseif e.Elite then
							elite += 1
						else
							ordinary += 1
							behaviors[e.Behavior or "Melee"] = true
						end
					end
				end
				t.expect(ordinary >= 3).toBeTruthy()
				t.expect(elite >= 1).toBeTruthy()
				t.expect(guardian >= 1).toBeTruthy()
				local minis, main = 0, 0
				for _, b in CombatConfig.Bosses do
					if b.Tier == tier then
						if b.Progression then
							main += 1
						else
							minis += 1
						end
					end
				end
				t.expect(main).toBe(1)
				t.expect(minis >= 2).toBeTruthy()
				if tier >= 2 then
					-- differentiated threats: at least two different behaviours per tier
					local kinds = 0
					for _ in behaviors do
						kinds += 1
					end
					t.expect(kinds >= 2).toBeTruthy()
				end
			end
		end)
		t.it("main bosses use the tier boss keys and have real mechanics", function()
			for tier = 1, 4 do
				local key = BiomeConfig.Tiers[tier].BossKey
				local boss = CombatConfig.Bosses[key]
				t.expect(boss ~= nil).toBeTruthy()
				t.expect(boss.BossKey).toBe(key)
				t.expect(boss.Progression).toBe(true)
				local kinds = {}
				for _, attack in boss.Attacks do
					t.expect(KNOWN_ATTACKS[attack.Kind]).toBe(true)
					kinds[attack.Kind] = true
					if attack.Kind ~= "Adds" then
						t.expect((attack.Warning or 0) >= 1).toBeTruthy() -- readable telegraph
					end
				end
				local count = 0
				for _ in kinds do
					count += 1
				end
				t.expect(count >= 3).toBeTruthy()
			end
			t.expect(CombatConfig.Bosses.Tier1Boss.DisplayName).toBe("Brambleback Warden")
			t.expect(CombatConfig.Bosses.Tier2Boss.DisplayName).toBe("Furnace Maw")
			t.expect(CombatConfig.Bosses.Tier3Boss.DisplayName).toBe("Prism Revenant")
			t.expect(CombatConfig.Bosses.Tier4Boss.DisplayName).toBe("ZERO Designate")
		end)
		t.it("adds and shield nodes exist, give no rewards and are bounded", function()
			for id, boss in CombatConfig.Bosses do
				for _, attack in boss.Attacks or {} do
					if attack.Kind == "Adds" then
						local add = CombatConfig.Enemies[attack.EnemyId]
						t.expect(add ~= nil and add.Add == true).toBeTruthy()
						t.expect(attack.MaxAlive ~= nil and attack.MaxAlive <= 6).toBeTruthy()
					end
				end
				if boss.Shield then
					local node = CombatConfig.Enemies[boss.Shield.EnemyId]
					t.expect(node ~= nil and node.Add == true).toBeTruthy()
					t.expect(boss.Shield.DamageTaken > 0 and boss.Shield.DamageTaken < 1).toBeTruthy()
					t.expect(boss.Shield.MaxSeconds <= 30).toBeTruthy()
				end
				t.expect(id ~= nil).toBeTruthy()
			end
			for _, e in CombatConfig.Enemies do
				if e.Add then
					t.expect(e.Xp).toBe(0)
					t.expect(e.Coins).toBe(0)
					t.expect(e.CapsuleDropChance).toBe(0)
				end
			end
		end)
		t.it("chargers and ranged enemies have their attack fields", function()
			for id, e in CombatConfig.Enemies do
				if e.Behavior == "Charger" then
					t.expect(e.ChargeDamage ~= nil and (e.ChargeWarning or 0) >= 0.5).toBeTruthy()
				elseif e.Behavior == "Ranged" then
					t.expect(e.ShotDamage ~= nil and (e.ShotWarning or 0) >= 0.5 and e.ShotRange > e.AttackRange)
						.toBeTruthy()
				end
				t.expect(id ~= nil).toBeTruthy()
			end
		end)
		t.it("every boss arena points at a real boss of the same tier", function()
			for _, arena in WorldConfig.BossArenas do
				local boss = CombatConfig.Bosses[arena.BossId]
				t.expect(boss ~= nil).toBeTruthy()
				t.expect(boss.Tier).toBe(arena.Tier)
			end
		end)
	end)
end
