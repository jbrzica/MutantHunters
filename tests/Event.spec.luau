-- Server event rules (EventLogic) and the event catalog (EventConfig).
local EventLogic = require("../src/shared/Logic/EventLogic")
local EventConfig = require("../src/shared/Config/EventConfig")
local BiomeConfig = require("../src/shared/Config/BiomeConfig")

local function fixed(value: number): () -> number
	return function()
		return value
	end
end

return function(t)
	t.describe("Event catalog", function()
		t.it("has the five required events, each in the display order", function()
			local required = { "MutationOutbreak", "ContainmentBreach", "CapsuleStorm", "ExiledSignal", "ToxicNight" }
			t.expect(#EventConfig.Order).toBe(5)
			for i, id in required do
				t.expect(EventConfig.Order[i]).toBe(id)
				t.expect(EventConfig.Events[id]).toBeTruthy()
			end
		end)
		t.it("every event is bounded, rewarded and needs participation", function()
			for id, def in EventConfig.Events do
				t.expect(def.Duration >= 60 and def.Duration <= 600).toBe(true)
				t.expect(def.Weight).toBeGreaterThan(0)
				t.expect(def.MinTier >= 1 and def.MinTier <= #BiomeConfig.Tiers).toBe(true)
				t.expect(def.Reward.Coins).toBeGreaterThan(0)
				t.expect(def.Reward.Xp).toBeGreaterThan(0)
				t.expect(next(def.Participation) ~= nil).toBe(true)
				t.expect(#def.Description <= 90).toBe(true) -- one banner line
				t.expect(def.DisplayName ~= id).toBe(true)
			end
		end)
		t.it("events are spaced out (no spam)", function()
			local s = EventConfig.Schedule
			t.expect(s.MinGap >= 600).toBe(true)
			t.expect(s.MaxGap >= s.MinGap).toBe(true)
			t.expect(s.AnnounceSeconds >= 15).toBe(true)
			t.expect(s.StudioScale < 1).toBe(true)
		end)
	end)

	t.describe("Event scheduling", function()
		t.it("gap stays between MinGap and MaxGap and Studio scale shortens it", function()
			local s = EventConfig.Schedule
			t.expect(EventLogic.nextGap(s, fixed(0))).toBe(s.MinGap)
			t.expect(EventLogic.nextGap(s, fixed(0.999999))).toBeNear(s.MaxGap, 0.01)
			t.expect(EventLogic.nextGap(s, fixed(0), 0.1)).toBeNear(s.MinGap * 0.1, 0.001)
		end)
		t.it("picks by weight and never repeats the last event", function()
			local events = { A = { Weight = 1 }, B = { Weight = 3 } }
			t.expect(EventLogic.pickEvent(events, { "A", "B" }, nil, fixed(0))).toBe("A")
			t.expect(EventLogic.pickEvent(events, { "A", "B" }, nil, fixed(0.5))).toBe("B")
			for i = 0, 9 do
				t.expect(EventLogic.pickEvent(events, { "A", "B" }, "B", fixed(i / 10))).toBe("A")
			end
			-- a single candidate may repeat
			t.expect(EventLogic.pickEvent(events, { "B" }, "B", fixed(0.2))).toBe("B")
			t.expect(EventLogic.pickEvent(events, {}, nil, fixed(0.2))).toBeNil()
		end)
		t.it("chooses only tiers someone can enter, at or above MinTier", function()
			t.expect(EventLogic.chooseTier({ [1] = 0, [2] = 0 }, 1, fixed(0.5))).toBeNil()
			t.expect(EventLogic.chooseTier({ [1] = 5 }, 2, fixed(0.5))).toBeNil()
			t.expect(EventLogic.chooseTier({ [1] = 5, [2] = 1 }, 2, fixed(0.9))).toBe(2)
			t.expect(EventLogic.chooseTier({ [1] = 3, [2] = 1 }, 1, fixed(0.1))).toBe(1)
			t.expect(EventLogic.chooseTier({ [1] = 3, [2] = 1 }, 1, fixed(0.99))).toBe(2)
		end)
		t.it("Exiled Signal is gated until tier 2 is reachable", function()
			local t1 = EventLogic.candidates(EventConfig.Events, EventConfig.Order, 1)
			t.expect(table.find(t1, "ExiledSignal")).toBeNil()
			t.expect(#t1).toBe(4)
			local t2 = EventLogic.candidates(EventConfig.Events, EventConfig.Order, 2)
			t.expect(table.find(t2, "ExiledSignal")).toBeTruthy()
		end)
	end)

	t.describe("Event lifecycle and rewards", function()
		local def = EventConfig.Events.MutationOutbreak
		t.it("runs every wave within the scheduled duration in Studio and live", function()
			local storm = EventConfig.Events.CapsuleStorm
			for _, scale in { 0.1, 1 } do
				local inst = EventLogic.newInstance(2, "CapsuleStorm", storm, 1, 100, 4.5, scale)
				local spacing = if scale == 1 then 60 else 18
				for wave = 1, 4 do
					local at = EventLogic.waveAt(inst, wave, 4)
					t.expect(at).toBeNear(104.5 + (wave - 1) * spacing, 0.001)
					t.expect(EventLogic.phaseOf(inst, at)).toBe("Active")
				end
				t.expect(EventLogic.phaseOf(inst, inst.EndsAt)).toBe("Over")
			end
		end)
		t.it("keeps timed participation achievable without changing live rewards", function()
			local night = EventConfig.Events.ToxicNight
			local studio = EventLogic.newInstance(3, "ToxicNight", night, 1, 0, 0, 0.1)
			local live = EventLogic.newInstance(4, "ToxicNight", night, 1, 0, 0, 1)
			t.expect(studio.Duration).toBeNear(108, 0.001)
			for _, inst in { studio, live } do
				EventLogic.addProgress(inst, 4, "StaySeconds", 34, 34)
				t.expect(EventLogic.claim(night, inst, 4)).toBe(false)
				EventLogic.addProgress(inst, 4, "StaySeconds", 2, 36)
			end
			t.expect(EventLogic.claim(night, studio, 4)).toBe(true)
			t.expect(EventLogic.claim(night, studio, 4)).toBe(false)
			t.expect(EventLogic.claim(night, live, 4)).toBe(false)
			t.expect(night.Participation.StaySeconds).toBe(120)
			t.expect(live.Duration).toBe(360)
		end)
		t.it("fixes the timed goal when the event begins, even if it ends early", function()
			local storm = EventConfig.Events.CapsuleStorm
			local preview = EventLogic.newInstance(4, "CapsuleStorm", storm, 1, 0, 0, EventConfig.Schedule.StudioScale)
			local live = EventLogic.newInstance(5, "CapsuleStorm", storm, 1, 0, 0)
			t.expect(preview.StayGoal).toBe(18)
			t.expect(live.StayGoal).toBe(60)
			preview.EndsAt = 17
			EventLogic.addProgress(preview, 5, "StaySeconds", 16, 16)
			t.expect(EventLogic.addProgress(preview, 5, "StaySeconds", 2, 17)).toBe(false)
			t.expect(EventLogic.claim(storm, preview, 5)).toBe(false)
		end)
		t.it("short test runs keep the 30 second floor and the kill requirement", function()
			local inst = EventLogic.newInstance(4, "MutationOutbreak", def, 1, 0, 0, 0.001)
			t.expect(inst.Duration).toBe(30)
			EventLogic.addProgress(inst, 5, "Kills", 0.5, 3)
			t.expect(EventLogic.claim(def, inst, 5)).toBe(false)
			EventLogic.addProgress(inst, 5, "Kills", 0.5, 4)
			t.expect(EventLogic.claim(def, inst, 5)).toBe(true)
		end)
		t.it("excludes caves, safe zones and unrelated tiers from surface events", function()
			t.expect(EventLogic.onSurface(nil, 1)).toBe(false)
			t.expect(EventLogic.onSurface({ Tier = 1, Safe = true }, 1)).toBe(false)
			t.expect(EventLogic.onSurface({ Tier = 1, CaveLayer = 1 }, 1)).toBe(false)
			t.expect(EventLogic.onSurface({ Tier = 2 }, 1)).toBe(false)
			t.expect(EventLogic.onSurface({ Tier = 1 }, 1)).toBe(true)
			t.expect(EventLogic.onSurface({ Tier = 1, CaveLayer = 0 }, 1)).toBe(true)
		end)
		t.it("phases run announce -> active -> over", function()
			local inst = EventLogic.newInstance(1, "MutationOutbreak", def, 1, 100, 30)
			t.expect(EventLogic.phaseOf(inst, 100)).toBe("Announce")
			t.expect(EventLogic.remaining(inst, 110)).toBe(20)
			t.expect(EventLogic.phaseOf(inst, 130)).toBe("Active")
			t.expect(EventLogic.phaseOf(inst, 130 + def.Duration)).toBe("Over")
			t.expect(EventLogic.remaining(inst, 999999)).toBe(0)
		end)
		t.it("progress only counts while active", function()
			local inst = EventLogic.newInstance(1, "MutationOutbreak", def, 1, 0, 30)
			t.expect(EventLogic.addProgress(inst, 7, "Kills", 1, 10)).toBe(false) -- still announcing
			t.expect(EventLogic.qualifies(def, inst, 7)).toBe(false)
			t.expect(EventLogic.addProgress(inst, 7, "Kills", 1, 40)).toBe(true)
			t.expect(EventLogic.addProgress(inst, 7, "Kills", 1, 30 + def.Duration + 1)).toBe(false) -- over
			t.expect(EventLogic.addProgress(inst, 7, "Kills", 0, 40)).toBe(false)
			t.expect(EventLogic.qualifies(def, inst, 7)).toBe(true)
		end)
		t.it("each player is rewarded at most once per event", function()
			local inst = EventLogic.newInstance(1, "MutationOutbreak", def, 1, 0, 0)
			t.expect(EventLogic.claim(def, inst, 7)).toBe(false) -- did not take part
			EventLogic.addProgress(inst, 7, "Kills", 2, 1)
			t.expect(EventLogic.claim(def, inst, 7)).toBe(true)
			t.expect(EventLogic.claim(def, inst, 7)).toBe(false)
			-- a new instance of the same event is a new claim
			local again = EventLogic.newInstance(2, "MutationOutbreak", def, 1, 0, 0)
			EventLogic.addProgress(again, 7, "Kills", 1, 1)
			t.expect(EventLogic.claim(def, again, 7)).toBe(true)
		end)
		t.it("every requirement must be met (StaySeconds)", function()
			local night = EventConfig.Events.ToxicNight
			local inst = EventLogic.newInstance(3, "ToxicNight", night, 1, 0, 0)
			EventLogic.addProgress(inst, 9, "StaySeconds", night.Participation.StaySeconds - 2, 5)
			t.expect(EventLogic.claim(night, inst, 9)).toBe(false)
			EventLogic.addProgress(inst, 9, "StaySeconds", 2, 6)
			t.expect(EventLogic.claim(night, inst, 9)).toBe(true)
		end)
		t.it("rewards scale with the tier value multiplier", function()
			local r1 = EventLogic.reward(def, BiomeConfig.Tiers[1].ValueMultiplier)
			local r4 = EventLogic.reward(def, BiomeConfig.Tiers[4].ValueMultiplier)
			t.expect(r1.Coins).toBe(def.Reward.Coins)
			t.expect(r4.Coins).toBe(math.floor(def.Reward.Coins * BiomeConfig.Tiers[4].ValueMultiplier + 0.5))
			t.expect(r4.Xp).toBeGreaterThan(r1.Xp)
			t.expect(r4.Material).toBe(def.Reward.Material)
		end)
	end)
end
