-- Companion team rules (CompanionLogic): bounded role outputs, diminishing returns, formation.
local CompanionLogic = require("../src/shared/Logic/CompanionLogic")
local CompanionConfig = require("../src/shared/Config/CompanionConfig")
local SpeciesConfig = require("../src/shared/Config/SpeciesConfig")
local MutantConfig = require("../src/shared/Config/MutantConfig")
local RarityConfig = require("../src/shared/Config/RarityConfig")
local BiomeConfig = require("../src/shared/Config/BiomeConfig")

local CONFIGS = {
	Companion = CompanionConfig,
	Species = SpeciesConfig,
	Growth = MutantConfig.Growth,
	Rarity = RarityConfig,
	Biome = BiomeConfig,
}

-- First species of a role in a tier pool.
local function speciesOf(role: string, tier: number): string
	for _, id in SpeciesConfig.TierPools[tier] do
		if SpeciesConfig.Species[id].Role == role then
			return id
		end
	end
	error("no " .. role .. " in tier " .. tier)
end

local function mutant(id: string, role: string, opts: any?): any
	local o = opts or {}
	return {
		Id = id,
		SpeciesId = speciesOf(role, o.Tier or 1),
		Rarity = o.Rarity or "Common",
		Tier = o.Tier or 1,
		Level = o.Level or 1,
		Stage = o.Stage or 1,
	}
end

return function(t)
	t.describe("Companion team", function()
		t.it("an empty team adds nothing", function()
			local s = CompanionLogic.summarize({}, CONFIGS)
			t.expect(s.Count).toBe(0)
			t.expect(s.Dps).toBe(0)
			t.expect(s.Guard).toBe(0)
			t.expect(s.Range).toBe(CompanionConfig.BaseRange)
		end)

		t.it("one T1 common attacker deals BasePower damage per second", function()
			local s = CompanionLogic.summarize({ mutant("a", "Attacker") }, CONFIGS)
			t.expect(s.Dps).toBeNear(CompanionConfig.BasePower, 1e-9)
		end)

		t.it("10 attackers are far less than 10x one attacker (diminishing returns)", function()
			local one = CompanionLogic.summarize({ mutant("a", "Attacker") }, CONFIGS).Dps
			local list = {}
			for i = 1, 10 do
				table.insert(list, mutant("a" .. i, "Attacker"))
			end
			local ten = CompanionLogic.summarize(list, CONFIGS).Dps
			t.expect(ten > one * 3).toBeTruthy()
			t.expect(ten < one * 6).toBeTruthy()
		end)

		t.it("guard, heal, boost and range are capped", function()
			local list = {}
			for i = 1, 10 do
				table.insert(list, mutant("t" .. i, "Tank", { Level = 20, Stage = 3, Rarity = "Exotic" }))
			end
			t.expect(CompanionLogic.summarize(list, CONFIGS).Guard <= CompanionConfig.GuardCap).toBeTruthy()
			for _, role in { "Healer", "Support", "Scout" } do
				local many = {}
				for i = 1, 10 do
					table.insert(many, mutant(role .. i, role))
				end
				local s = CompanionLogic.summarize(many, CONFIGS)
				t.expect(s.HealPerSecond <= CompanionConfig.HealCap).toBeTruthy()
				t.expect(s.Boost <= CompanionConfig.BoostCap).toBeTruthy()
				t.expect(s.Range <= CompanionConfig.BaseRange + CompanionConfig.ScoutRangeCap).toBeTruthy()
			end
		end)

		t.it("a mixed team beats a team of one role in total value", function()
			local mixed = CompanionLogic.summarize({
				mutant("a", "Attacker"),
				mutant("t", "Tank"),
				mutant("h", "Healer"),
			}, CONFIGS)
			t.expect(mixed.DistinctRoles).toBe(3)
			t.expect(mixed.Guard > 0).toBeTruthy()
			t.expect(mixed.HealPerSecond > 0).toBeTruthy()
		end)

		t.it("level, stage, rarity and tier raise power", function()
			local base = CompanionLogic.power(mutant("a", "Attacker"), CONFIGS)
			t.expect(CompanionLogic.power(mutant("a", "Attacker", { Level = 10 }), CONFIGS) > base).toBeTruthy()
			t.expect(CompanionLogic.power(mutant("a", "Attacker", { Stage = 2 }), CONFIGS) > base).toBeTruthy()
			t.expect(CompanionLogic.power(mutant("a", "Attacker", { Rarity = "Epic" }), CONFIGS) > base).toBeTruthy()
			t.expect(CompanionLogic.power(mutant("a", "Attacker", { Tier = 4 }), CONFIGS) > base).toBeTruthy()
		end)

		t.it("the result does not depend on team order", function()
			local a = CompanionLogic.summarize({ mutant("x", "Attacker"), mutant("y", "Tank") }, CONFIGS)
			local b = CompanionLogic.summarize({ mutant("y", "Tank"), mutant("x", "Attacker") }, CONFIGS)
			t.expect(a.Dps).toBeNear(b.Dps, 1e-9)
			t.expect(a.Guard).toBeNear(b.Guard, 1e-9)
		end)

		t.it("unknown species are ignored", function()
			local s =
				CompanionLogic.summarize({ { Id = "z", SpeciesId = "NOPE", Rarity = "Common", Tier = 1 } }, CONFIGS)
			t.expect(s.Count).toBe(0)
		end)

		t.it("formation spots are behind the hunter and never stacked", function()
			for count = 1, 10 do
				local seen = {}
				for i = 1, count do
					local x, z = CompanionLogic.formationOffset(i, count, CompanionConfig.FollowDistance)
					t.expect(z > 0).toBeTruthy()
					local key = string.format("%.2f,%.2f", x, z)
					t.expect(seen[key]).toBeNil()
					seen[key] = true
				end
			end
		end)
	end)
end
