-- Tutorial, settings and monetization rules (TutorialLogic, SettingsLogic, MonetizationLogic).
local TutorialLogic = require("../src/shared/Logic/TutorialLogic")
local TutorialConfig = require("../src/shared/Config/TutorialConfig")
local SettingsLogic = require("../src/shared/Logic/SettingsLogic")
local MonetizationLogic = require("../src/shared/Logic/MonetizationLogic")
local MonetizationConfig = require("../src/shared/Config/MonetizationConfig")
local DataSchema = require("../src/server/Data/DataSchema")

local KNOWN_FACTS = {
	InField = true,
	EnemiesKilled = true,
	CapsulesDeposited = true,
	TeamSize = true,
	NpcsMet = true,
	Level = true,
}

local function newPurchases()
	return { Receipts = {}, Passes = {}, Boosts = { Xp = 0, Coins = 0 } }
end

return function(t)
	t.describe("Tutorial", function()
		local steps = TutorialConfig.Steps
		t.it("every step uses a known fact and a positive target, ids are unique", function()
			local seen = {}
			for _, step in steps do
				t.expect(KNOWN_FACTS[step.Fact]).toBe(true)
				t.expect(step.Target).toBeGreaterThan(0)
				t.expect(seen[step.Id]).toBeNil()
				seen[step.Id] = true
				t.expect(#step.Text <= 70).toBe(true)
			end
		end)
		t.it("advances in order and stops at the first unmet step", function()
			local state = { Step = 1, Done = false, Skipped = false }
			local done = TutorialLogic.advance(state, steps, { InField = 1 })
			t.expect(#done).toBe(1)
			t.expect(state.Step).toBe(2)
			-- a later fact alone does not skip the earlier step
			TutorialLogic.advance(state, steps, { InField = 0, CapsulesDeposited = 5 })
			t.expect(state.Step).toBe(2)
			t.expect(TutorialLogic.current(state, steps).Id).toBe("FirstKill")
		end)
		t.it("a returning player who already did everything finishes at once", function()
			local state = { Step = 1, Done = false, Skipped = false }
			local facts =
				{ InField = 1, EnemiesKilled = 9, CapsulesDeposited = 3, TeamSize = 2, NpcsMet = 4, Level = 12 }
			local done = TutorialLogic.advance(state, steps, facts)
			t.expect(#done).toBe(#steps)
			t.expect(state.Done).toBe(true)
			t.expect(state.Skipped).toBe(false)
			t.expect(TutorialLogic.current(state, steps)).toBeNil()
			t.expect(#TutorialLogic.advance(state, steps, facts)).toBe(0)
		end)
		t.it("skip hides it, restart starts over", function()
			local state = { Step = 3, Done = false, Skipped = false }
			TutorialLogic.skip(state)
			t.expect(state.Done).toBe(true)
			t.expect(state.Skipped).toBe(true)
			t.expect(#TutorialLogic.advance(state, steps, { InField = 1 })).toBe(0)
			TutorialLogic.restart(state)
			t.expect(state.Step).toBe(1)
			t.expect(state.Done).toBe(false)
		end)
	end)

	t.describe("Settings", function()
		t.it("accepts known keys with the right type and clamps numbers", function()
			local settings = { ReducedMotion = false, MusicVolume = 0.5, SfxVolume = 0.8 }
			t.expect(SettingsLogic.apply(settings, { ReducedMotion = true, MusicVolume = 7, SfxVolume = 0.333 }))
				.toBe(true)
			t.expect(settings.ReducedMotion).toBe(true)
			t.expect(settings.MusicVolume).toBe(1)
			t.expect(settings.SfxVolume).toBe(0.33)
		end)
		t.it("ignores unknown keys, wrong types, NaN and non-tables", function()
			local settings = { ReducedMotion = false, MusicVolume = 0.5 }
			t.expect(SettingsLogic.apply(settings, { Coins = 1e9, ReducedMotion = "yes", MusicVolume = 0 / 0 }))
				.toBe(false)
			t.expect(settings.Coins).toBeNil()
			t.expect(settings.ReducedMotion).toBe(false)
			t.expect(settings.MusicVolume).toBe(0.5)
			t.expect(SettingsLogic.apply(settings, "nope")).toBe(false)
			t.expect(SettingsLogic.apply(settings, { MusicVolume = math.huge })).toBe(false)
		end)
		t.it("every schema key has a default for new players", function()
			local default = DataSchema.createDefault({
				StartingCoins = 0,
				StarterScientistRarity = "Common",
				StarterWeapons = {},
				StarterConsumables = {},
				StarterBackpack = "x",
				StarterCarrier = "y",
			}, function()
				return "id"
			end, 0)
			for key, rule in SettingsLogic.Schema do
				t.expect(type(default.Settings[key])).toBe(rule.Kind)
			end
		end)
	end)

	t.describe("Monetization", function()
		t.it("nothing is configured: every product and pass is disabled (no made-up ids)", function()
			for _, product in MonetizationConfig.Products do
				t.expect(product.Id).toBeNil()
				t.expect(MonetizationLogic.isConfigured(product)).toBe(false)
			end
			for _, pass in MonetizationConfig.Passes do
				t.expect(pass.Id).toBeNil()
				t.expect(MonetizationLogic.isConfigured(pass)).toBe(false)
			end
			t.expect(MonetizationLogic.productByRobloxId(MonetizationConfig.Products, 12345)).toBeNil()
		end)
		t.it("products are only boosts, with bounded multipliers and durations", function()
			for _, product in MonetizationConfig.Products do
				t.expect(product.Kind).toBe("Boost")
				t.expect(product.Multiplier > 1 and product.Multiplier <= 2).toBe(true)
				t.expect(product.Seconds > 0 and product.Seconds <= MonetizationConfig.MaxBoostSeconds).toBe(true)
			end
			-- selling and lab income are never boosted
			t.expect(MonetizationConfig.BoostedCoinReasons.SellMutant).toBeNil()
			t.expect(MonetizationConfig.BoostedCoinReasons.PassiveIncome).toBeNil()
			t.expect(MonetizationConfig.BoostedCoinReasons.OfflineIncome).toBeNil()
		end)
		t.it("a receipt is granted exactly once", function()
			local p = newPurchases()
			local product = MonetizationConfig.Products.XpBoost30
			t.expect(MonetizationLogic.grant(p, product, "R1", 1000, 21600)).toBe(true)
			t.expect(MonetizationLogic.grant(p, product, "R1", 1001, 21600)).toBe(false)
			t.expect(p.Boosts.Xp).toBe(1000 + product.Seconds)
			t.expect(MonetizationLogic.alreadyGranted(p, "R1")).toBe(true)
		end)
		t.it("buying again extends the boost, capped; the multiplier never stacks", function()
			local p = newPurchases()
			local product = MonetizationConfig.Products.CoinBoost30
			MonetizationLogic.grant(p, product, "A", 0, 3600)
			MonetizationLogic.grant(p, product, "B", 0, 3600)
			t.expect(p.Boosts.Coins).toBe(3600)
			MonetizationLogic.grant(p, product, "C", 0, 3600)
			t.expect(p.Boosts.Coins).toBe(3600) -- capped
			t.expect(MonetizationLogic.multiplier(p, MonetizationConfig.Products, "Coins", 10)).toBe(product.Multiplier)
			t.expect(MonetizationLogic.multiplier(p, MonetizationConfig.Products, "Coins", 3600)).toBe(1) -- expired
			t.expect(MonetizationLogic.multiplier(p, MonetizationConfig.Products, "Xp", 10)).toBe(1)
			t.expect(MonetizationLogic.canExtend(p, "Coins", 1800, 0, 3600)).toBe(false)
			t.expect(MonetizationLogic.canExtend(p, "Coins", 1800, 1800, 3600)).toBe(true)
		end)
		t.it("old receipts are pruned, recent ones kept", function()
			local p = newPurchases()
			p.Receipts.Old = 0
			p.Receipts.New = 900
			p.Receipts.Broken = "x"
			t.expect(MonetizationLogic.prune(p, 1000, 500)).toBe(2)
			t.expect(p.Receipts.New).toBe(900)
			t.expect(p.Receipts.Old).toBeNil()
		end)
	end)
end
