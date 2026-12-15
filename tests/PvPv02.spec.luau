-- v0.2 PvP and anti-bully rules: level 3, 60 s general protection, 120 s killer protection,
-- 60 s combat tag, immune players cannot attack, safe zones, carriers are targets.
local PvPRules = require("../src/shared/Logic/PvPRules")
local PvPConfig = require("../src/shared/Config/PvPConfig")

local function state(overrides: any?): any
	local s = {
		UserId = 1,
		Alive = true,
		InSafeZone = false,
		Level = 3,
		Rating = 100,
		ExitProtectedUntil = 0,
		PostDeathProtectedUntil = 0,
		Carrying = false,
		LastCarryTime = 0,
		CombatTagUntil = 0,
		BossTagUntil = 0,
		KillCooldowns = {},
	}
	for k, v in overrides or {} do
		s[k] = v
	end
	return s
end

local DEATH = 50000

-- Simulates: killer (id 1) kills victim (id 2) at DEATH. Returns killer + victim states at time `at`.
local function afterDeath(at: number, victimOverrides: any?): (any, any, any)
	local postDeathUntil, killerUntil = PvPRules.deathTimers({ DEATH }, DEATH, PvPConfig)
	local killer = state({ UserId = 1, KillCooldowns = { [2] = killerUntil } })
	local victimProps = { UserId = 2, Carrying = true, PostDeathProtectedUntil = postDeathUntil }
	for k, v in victimOverrides or {} do
		victimProps[k] = v
	end
	local victim = state(victimProps)
	local bystander = state({ UserId = 3 })
	return killer, victim, bystander
end

return function(t)
	t.describe("PvP v0.2 settings", function()
		t.it("uses the confirmed values", function()
			t.expect(PvPConfig.MinLevel).toBe(3)
			t.expect(PvPConfig.PostDeathProtectionSeconds).toBe(60)
			t.expect(PvPConfig.KillerProtectionSeconds).toBe(120)
			t.expect(PvPConfig.CombatTagSeconds).toBe(60)
			t.expect(PvPConfig.MaxRatingRatio).toBe(1.5)
		end)
		t.it("level 3 is the first PvP level for attacker and target", function()
			local target = state({ UserId = 2, Carrying = true })
			t.expect((PvPRules.canAttack(state({ Level = 3 }), target, 0, PvPConfig))).toBeTruthy()
			t.expect(select(2, PvPRules.canAttack(state({ Level = 2 }), target, 0, PvPConfig))).toBe("AttackerLowLevel")
			t.expect(
				select(2, PvPRules.canAttack(state(), state({ UserId = 2, Carrying = true, Level = 2 }), 0, PvPConfig))
			)
				.toBe("TargetLowLevel")
		end)
	end)

	t.describe("Post-death protection (timers start at death and run concurrently)", function()
		t.it("nobody can attack the victim for 60 s", function()
			local _, victim, bystander = afterDeath(DEATH + 59)
			t.expect(select(2, PvPRules.canAttack(bystander, victim, DEATH + 59, PvPConfig)))
				.toBe("TargetDeathProtected")
			t.expect((PvPRules.canAttack(bystander, victim, DEATH + 60, PvPConfig))).toBeTruthy()
		end)
		t.it("the killer cannot attack the victim for 120 s", function()
			local killer, victim = afterDeath(DEATH + 61)
			t.expect(select(2, PvPRules.canAttack(killer, victim, DEATH + 61, PvPConfig))).toBe("KillerProtection")
			t.expect(select(2, PvPRules.canAttack(killer, victim, DEATH + 119, PvPConfig))).toBe("KillerProtection")
			t.expect((PvPRules.canAttack(killer, victim, DEATH + 120, PvPConfig))).toBeTruthy()
		end)
		t.it("the 120 s timer is measured from death, not from when the 60 s one ends", function()
			local _, killerUntil = PvPRules.deathTimers({ DEATH }, DEATH, PvPConfig)
			t.expect(killerUntil).toBe(DEATH + 120)
			local killer = afterDeath(DEATH + 120)
			t.expect(PvPRules.killerProtectionLeft(killer, 2, DEATH + 100)).toBe(20)
			t.expect(PvPRules.killerProtectionLeft(killer, 2, DEATH + 200)).toBe(0)
			t.expect(PvPRules.killerProtectionLeft(killer, 99, DEATH + 100)).toBe(0)
		end)
		t.it("protected players cannot attack anyone while immune", function()
			local _, victim = afterDeath(DEATH + 30)
			local target = state({ UserId = 3, Carrying = true })
			t.expect(select(2, PvPRules.canAttack(victim, target, DEATH + 30, PvPConfig)))
				.toBe("AttackerDeathProtected")
			t.expect((PvPRules.canAttack(victim, target, DEATH + 60, PvPConfig))).toBeTruthy()
		end)
		t.it("spawn camping (3 deaths in 10 min) adds 120 s to the general protection", function()
			local untilTime = PvPRules.deathTimers({ DEATH - 200, DEATH - 100, DEATH }, DEATH, PvPConfig)
			t.expect(untilTime).toBe(DEATH + 180)
		end)
	end)

	t.describe("Vulnerability and safe zones", function()
		t.it("carrying at least one capsule makes you a target outside safe zones", function()
			t.expect((PvPRules.canAttack(state(), state({ UserId = 2, Carrying = true }), 0, PvPConfig))).toBeTruthy()
			t.expect(select(2, PvPRules.canAttack(state(), state({ UserId = 2 }), 0, PvPConfig)))
				.toBe("TargetNotVulnerable")
		end)
		t.it("hub and laboratories are always safe, even for carriers and tagged players", function()
			local carrierInLab = state({ UserId = 2, Carrying = true, CombatTagUntil = 1e9, InSafeZone = true })
			t.expect(select(2, PvPRules.canAttack(state(), carrierInLab, 0, PvPConfig))).toBe("TargetInSafeZone")
			t.expect(
				select(
					2,
					PvPRules.canAttack(
						state({ InSafeZone = true }),
						state({ UserId = 2, Carrying = true }),
						0,
						PvPConfig
					)
				)
			).toBe("AttackerInSafeZone")
		end)
		t.it("combat tag and recent carrying keep you vulnerable for 60 s", function()
			local now = 1000
			t.expect((PvPRules.isVulnerable(state({ CombatTagUntil = now + 60 }), now + 59, PvPConfig))).toBeTruthy()
			t.expect((PvPRules.isVulnerable(state({ CombatTagUntil = now + 60 }), now + 60, PvPConfig))).toBeFalsy()
			t.expect((PvPRules.isVulnerable(state({ LastCarryTime = now }), now + 59, PvPConfig))).toBeTruthy()
			t.expect((PvPRules.isVulnerable(state({ LastCarryTime = now }), now + 61, PvPConfig))).toBeFalsy()
		end)
		t.it("boss combat tagging still makes you vulnerable", function()
			t.expect((PvPRules.isVulnerable(state({ BossTagUntil = 10 }), 5, PvPConfig))).toBeTruthy()
		end)
		t.it("rating ratio 1.5 still applies to carriers", function()
			local strong = state({ Rating = 200 })
			t.expect(
				select(
					2,
					PvPRules.canAttack(strong, state({ UserId = 2, Rating = 100, Carrying = true }), 0, PvPConfig)
				)
			)
				.toBe("RatingGap")
		end)
	end)
end
