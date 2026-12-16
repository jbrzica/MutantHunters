-- Player levels (1-40), tier bands, time targets, tier unlock requirements and lab levels.
local ProgressionMath = require("../src/shared/Logic/ProgressionMath")
local LabLogic = require("../src/shared/Logic/LabLogic")
local ProgressionConfig = require("../src/shared/Config/ProgressionConfig")
local BiomeConfig = require("../src/shared/Config/BiomeConfig")
local LabConfig = require("../src/shared/Config/LabConfig")
local EconomyConfig = require("../src/shared/Config/EconomyConfig")
local ScientistConfig = require("../src/shared/Config/ScientistConfig")

return function(t)
	t.describe("Tier progression", function()
		t.it("40 levels in four bands of ten", function()
			t.expect(ProgressionConfig.MaxLevel).toBe(40)
			t.expect(#ProgressionConfig.Bands).toBe(4)
			for i, band in ProgressionConfig.Bands do
				t.expect(band.Tier).toBe(i)
				t.expect(band.FromLevel).toBe((i - 1) * 10 + 1)
				t.expect(band.ToLevel).toBe(i * 10)
			end
			t.expect(ProgressionMath.tierForLevel(1, ProgressionConfig)).toBe(1)
			t.expect(ProgressionMath.tierForLevel(10, ProgressionConfig)).toBe(1)
			t.expect(ProgressionMath.tierForLevel(11, ProgressionConfig)).toBe(2)
			t.expect(ProgressionMath.tierForLevel(30, ProgressionConfig)).toBe(3)
			t.expect(ProgressionMath.tierForLevel(40, ProgressionConfig)).toBe(4)
		end)
		t.it("each band's XP matches its time target (hours x estimated XP per hour)", function()
			local function sum(from: number, to: number): number
				local total = 0
				for l = from, to do
					total += ProgressionMath.xpToNext(l, ProgressionConfig)
				end
				return total
			end
			local targets = { [1] = 4, [2] = 6, [3] = 11 }
			for tier, hours in targets do
				local band = ProgressionConfig.Bands[tier]
				t.expect(band.TargetHours).toBe(hours)
				local budget = band.TargetHours * band.EstimatedXpPerHour
				t.expect(sum(band.FromLevel, band.ToLevel)).toBeNear(budget, 10) -- rounding down per level
			end
			-- Tier 3 target is 10-12 hours
			t.expect(ProgressionConfig.Bands[3].TargetHours >= 10 and ProgressionConfig.Bands[3].TargetHours <= 12)
				.toBeTruthy()
			-- Last band has 9 level-ups (40 is the max)
			local last = ProgressionConfig.Bands[4]
			t.expect(sum(31, 39)).toBeNear(last.TargetHours * last.EstimatedXpPerHour, 10)
			t.expect(ProgressionMath.totalXpToReach(11, ProgressionConfig)).toBe(sum(1, 10))
		end)
		t.it("tier minimum levels are the first level of each band; previous boss required", function()
			t.expect(BiomeConfig.Tiers[1].MinLevel).toBe(1)
			t.expect(BiomeConfig.Tiers[2].MinLevel).toBe(11)
			t.expect(BiomeConfig.Tiers[3].MinLevel).toBe(21)
			t.expect(BiomeConfig.Tiers[4].MinLevel).toBe(31)
			local bosses = { Tier1Boss = true }
			t.expect(select(2, ProgressionMath.meetsTierRequirements(2, 10, bosses, BiomeConfig))).toBe("Level")
			t.expect(select(2, ProgressionMath.meetsTierRequirements(2, 11, {}, BiomeConfig))).toBe("Boss")
			t.expect((ProgressionMath.meetsTierRequirements(2, 11, bosses, BiomeConfig))).toBeTruthy()
			t.expect(select(2, ProgressionMath.meetsTierRequirements(3, 25, bosses, BiomeConfig))).toBe("Boss")
			t.expect(ProgressionMath.highestUnlockedTier(40, bosses, BiomeConfig)).toBe(2)
			t.expect(
				ProgressionMath.highestUnlockedTier(
					40,
					{ Tier1Boss = true, Tier2Boss = true, Tier3Boss = true },
					BiomeConfig
				)
			).toBe(4)
			-- All tiers are built now: requirements alone decide entry
			t.expect((ProgressionMath.canEnterTier(2, 40, bosses, BiomeConfig))).toBe(true)
			t.expect(select(2, ProgressionMath.canEnterTier(3, 40, bosses, BiomeConfig))).toBe("Boss")
			local closed = { Tiers = table.clone(BiomeConfig.Tiers) }
			closed.Tiers[2] = table.clone(BiomeConfig.Tiers[2])
			closed.Tiers[2].Implemented = false
			t.expect(select(2, ProgressionMath.canEnterTier(2, 40, bosses, closed))).toBe("NotImplemented")
		end)
		t.it("all four tiers are built and their content ids exist", function()
			local CombatConfig = require("../src/shared/Config/CombatConfig")
			for tier = 1, 4 do
				t.expect(BiomeConfig.Tiers[tier].Implemented).toBe(true)
				t.expect(BiomeConfig.Content[tier].Built).toBe(true)
				local c = BiomeConfig.Content[tier]
				for _, list in { c.RegularEnemies, c.StrongEnemies, c.CapsuleGuardians } do
					for _, id in list do
						t.expect(CombatConfig.Enemies[id] ~= nil).toBeTruthy()
					end
				end
				for _, id in c.MiniBosses do
					t.expect(CombatConfig.Bosses[id] ~= nil).toBeTruthy()
				end
				t.expect(#c.RegularEnemies >= 3).toBeTruthy()
			end
			for tier = 1, 4 do
				local c = BiomeConfig.Content[tier]
				t.expect(#c.RegularEnemies >= 1).toBeTruthy()
				t.expect(#c.StrongEnemies >= 1).toBeTruthy()
				t.expect(#c.CapsuleGuardians >= 1).toBeTruthy()
				t.expect(c.RareCapsuleSpawns >= 1).toBeTruthy()
				t.expect(c.ParkourChallenges >= 1).toBeTruthy()
				t.expect(#c.MiniBosses >= 1).toBeTruthy()
				t.expect(c.FinalBoss).toBe(BiomeConfig.Tiers[tier].BossKey)
			end
		end)
		t.it("clampProgress keeps old saves valid without resetting progress", function()
			local level, xp = ProgressionMath.clampProgress(7, 999999, ProgressionConfig)
			t.expect(level).toBe(7)
			t.expect(xp).toBe(ProgressionMath.xpToNext(7, ProgressionConfig) - 1)
			level, xp = ProgressionMath.clampProgress(55, 10, ProgressionConfig)
			t.expect(level).toBe(40)
			t.expect(xp).toBe(0)
			level, xp = ProgressionMath.clampProgress(3, 12, ProgressionConfig)
			t.expect(level).toBe(3)
			t.expect(xp).toBe(12)
		end)
	end)

	t.describe("Laboratory levels", function()
		t.it("four levels; level 1 equals the v0.1 values", function()
			t.expect(LabConfig.MaxLevel).toBe(4)
			local one = LabConfig.Levels[1]
			t.expect(one.MutantDisplaySlots).toBe(EconomyConfig.LabMutantSlots)
			t.expect(one.CapsuleStorage).toBe(EconomyConfig.MaxStoredCapsules)
			t.expect(one.ScientistSlots).toBe(ScientistConfig.MaxScientists)
			for level = 2, 4 do
				local prev, cur = LabConfig.Levels[level - 1], LabConfig.Levels[level]
				t.expect(cur.MutantDisplaySlots > prev.MutantDisplaySlots).toBeTruthy()
				t.expect(cur.ScientistSlots > prev.ScientistSlots).toBeTruthy()
				t.expect(cur.CapsuleStorage > prev.CapsuleStorage).toBeTruthy()
				t.expect(cur.Space > prev.Space).toBeTruthy()
			end
		end)
		t.it("level is read safely and upgrades stay disabled", function()
			t.expect(LabLogic.getLevel({}, LabConfig)).toBe(1)
			t.expect(LabLogic.getLevel({ Lab = { UpgradeLevel = 9 } }, LabConfig)).toBe(4)
			t.expect(LabLogic.getLevel({ Lab = { UpgradeLevel = 0 / 0 } }, LabConfig)).toBe(1)
			t.expect(LabLogic.getLimits({ Lab = { UpgradeLevel = 2 } }, LabConfig).CapsuleStorage).toBe(10)
			t.expect(select(2, LabLogic.canUpgrade({ Level = 40, Coins = 1e15 }, LabConfig))).toBe("Disabled")
			local enabled = table.clone(LabConfig)
			enabled.UpgradesEnabled = true
			t.expect(select(2, LabLogic.canUpgrade({ Level = 40, Coins = 1e15, DefeatedBosses = {} }, enabled)))
				.toBe("Boss")
			t.expect(
				(LabLogic.canUpgrade({ Level = 40, Coins = 1e15, DefeatedBosses = { Tier1Boss = true } }, enabled))
			)
				.toBeTruthy()
		end)
	end)
end
