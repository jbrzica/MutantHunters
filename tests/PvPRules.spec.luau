local PvPRules = require("../src/shared/Logic/PvPRules")
local PvPConfig = require("../src/shared/Config/PvPConfig")

local function state(overrides)
	local s = {
		UserId = 1,
		Alive = true,
		InSafeZone = false,
		Level = 10,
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

local NOW = 10000

return function(t)
	t.describe("PvPRules", function()
		t.it("allows attacking a capsule carrier when everything is fair", function()
			local ok, reason =
				PvPRules.canAttack(state({ UserId = 1 }), state({ UserId = 2, Carrying = true }), NOW, PvPConfig)
			t.expect(ok).toBeTruthy()
			t.expect(reason).toBe("Ok")
		end)
		t.it("blocks attacking yourself and dead players", function()
			local a = state({ UserId = 1 })
			t.expect(select(2, PvPRules.canAttack(a, a, NOW, PvPConfig))).toBe("Self")
			t.expect(
				select(
					2,
					PvPRules.canAttack(state({ Alive = false }), state({ UserId = 2, Carrying = true }), NOW, PvPConfig)
				)
			).toBe("AttackerDead")
			t.expect(
				select(2, PvPRules.canAttack(a, state({ UserId = 2, Alive = false, Carrying = true }), NOW, PvPConfig))
			)
				.toBe("TargetDead")
		end)
		t.it("PvP is disabled in safe zones", function()
			t.expect(
				select(
					2,
					PvPRules.canAttack(
						state({ InSafeZone = true }),
						state({ UserId = 2, Carrying = true }),
						NOW,
						PvPConfig
					)
				)
			).toBe("AttackerInSafeZone")
			t.expect(
				select(
					2,
					PvPRules.canAttack(
						state(),
						state({ UserId = 2, Carrying = true, InSafeZone = true }),
						NOW,
						PvPConfig
					)
				)
			).toBe("TargetInSafeZone")
		end)
		t.it("requires minimum level 3 for both players", function()
			t.expect(PvPConfig.MinLevel).toBe(3)
			t.expect(
				select(
					2,
					PvPRules.canAttack(state({ Level = 2 }), state({ UserId = 2, Carrying = true }), NOW, PvPConfig)
				)
			).toBe("AttackerLowLevel")
			t.expect(
				select(
					2,
					PvPRules.canAttack(state(), state({ UserId = 2, Carrying = true, Level = 2 }), NOW, PvPConfig)
				)
			)
				.toBe("TargetLowLevel")
			t.expect(
				(
					PvPRules.canAttack(
						state({ Level = 3 }),
						state({ UserId = 2, Carrying = true, Level = 3 }),
						NOW,
						PvPConfig
					)
				)
			).toBeTruthy()
			t.expect(PvPRules.isEligibleLevel(2, PvPConfig)).toBeFalsy()
			t.expect(PvPRules.isEligibleLevel(3, PvPConfig)).toBeTruthy()
		end)
		t.it("exit protection stops attacking and being attacked for 10 s", function()
			local protectedUntil = NOW + 5
			t.expect(
				select(
					2,
					PvPRules.canAttack(
						state({ ExitProtectedUntil = protectedUntil }),
						state({ UserId = 2, Carrying = true }),
						NOW,
						PvPConfig
					)
				)
			).toBe("AttackerProtected")
			t.expect(
				select(
					2,
					PvPRules.canAttack(
						state(),
						state({ UserId = 2, Carrying = true, ExitProtectedUntil = protectedUntil }),
						NOW,
						PvPConfig
					)
				)
			).toBe("TargetExitProtected")
			t.expect(
				(
					PvPRules.canAttack(
						state({ ExitProtectedUntil = NOW }),
						state({ UserId = 2, Carrying = true }),
						NOW,
						PvPConfig
					)
				)
			).toBeTruthy()
		end)
		t.it("post-death protection protects the victim", function()
			local v = state({ UserId = 2, Carrying = true, PostDeathProtectedUntil = NOW + 100 })
			t.expect(select(2, PvPRules.canAttack(state(), v, NOW, PvPConfig))).toBe("TargetDeathProtected")
		end)
		t.it("non-vulnerable players cannot be attacked", function()
			t.expect(select(2, PvPRules.canAttack(state(), state({ UserId = 2 }), NOW, PvPConfig)))
				.toBe("TargetNotVulnerable")
		end)
		t.it("vulnerability: carrying, 60 s after carrying, boss tag, combat tag", function()
			t.expect((PvPRules.isVulnerable(state({ Carrying = true }), NOW, PvPConfig))).toBeTruthy()
			t.expect((PvPRules.isVulnerable(state({ LastCarryTime = NOW - 59 }), NOW, PvPConfig))).toBeTruthy()
			t.expect((PvPRules.isVulnerable(state({ LastCarryTime = NOW - 61 }), NOW, PvPConfig))).toBeFalsy()
			t.expect((PvPRules.isVulnerable(state({ BossTagUntil = NOW + 1 }), NOW, PvPConfig))).toBeTruthy()
			t.expect((PvPRules.isVulnerable(state({ CombatTagUntil = NOW + 1 }), NOW, PvPConfig))).toBeTruthy()
			t.expect((PvPRules.isVulnerable(state(), NOW, PvPConfig))).toBeFalsy()
		end)
		t.it("rating ratio above 1.5 blocks the fight in both directions", function()
			local strong = state({ UserId = 1, Rating = 151, Carrying = true })
			local weak = state({ UserId = 2, Rating = 100, Carrying = true })
			t.expect(select(2, PvPRules.canAttack(strong, weak, NOW, PvPConfig))).toBe("RatingGap")
			t.expect(select(2, PvPRules.canAttack(weak, strong, NOW, PvPConfig))).toBe("RatingGap")
			local fair = state({ UserId = 1, Rating = 150 })
			t.expect((PvPRules.canAttack(fair, weak, NOW, PvPConfig))).toBeTruthy()
			t.expect(PvPRules.ratingRatio(0, 10)).toBe(math.huge)
		end)
		t.it("killer protection: the last killer cannot attack the victim", function()
			local a = state({ UserId = 1, KillCooldowns = { [2] = NOW + 119 } })
			t.expect(select(2, PvPRules.canAttack(a, state({ UserId = 2, Carrying = true }), NOW, PvPConfig)))
				.toBe("KillerProtection")
			t.expect((PvPRules.canAttack(a, state({ UserId = 3, Carrying = true }), NOW, PvPConfig))).toBeTruthy()
		end)
		t.it("exit protection blocks capsule collection", function()
			t.expect((PvPRules.canCollectCapsule(state({ ExitProtectedUntil = NOW + 3 }), NOW))).toBeFalsy()
			t.expect((PvPRules.canCollectCapsule(state(), NOW))).toBeTruthy()
		end)
		t.it("spawn camping extends post-death protection", function()
			t.expect(PvPRules.postDeathProtectionSeconds({ NOW }, NOW, PvPConfig)).toBe(60)
			t.expect(PvPRules.postDeathProtectionSeconds({ NOW - 100, NOW - 50, NOW }, NOW, PvPConfig)).toBe(180)
			t.expect(PvPRules.postDeathProtectionSeconds({ NOW - 5000, NOW - 4000, NOW }, NOW, PvPConfig)).toBe(60)
		end)
		t.it("every rejection reason has a player-facing message", function()
			local reasons = {
				"Self",
				"AttackerDead",
				"TargetDead",
				"AttackerInSafeZone",
				"TargetInSafeZone",
				"AttackerLowLevel",
				"TargetLowLevel",
				"AttackerProtected",
				"AttackerDeathProtected",
				"TargetExitProtected",
				"TargetDeathProtected",
				"TargetNotVulnerable",
				"RatingGap",
				"KillerProtection",
			}
			for _, r in reasons do
				t.expect(type(PvPRules.Messages[r])).toBe("string")
			end
		end)
	end)
end
