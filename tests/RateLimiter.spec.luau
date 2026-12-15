local RateLimiter = require("../src/shared/Logic/RateLimiter")

return function(t)
	t.describe("RateLimiter", function()
		t.it("allows a burst then blocks, then refills over time", function()
			local limiter = RateLimiter.new(3, 1)
			t.expect(limiter:allow("p1", 0)).toBeTruthy()
			t.expect(limiter:allow("p1", 0)).toBeTruthy()
			t.expect(limiter:allow("p1", 0)).toBeTruthy()
			t.expect(limiter:allow("p1", 0)).toBeFalsy()
			t.expect(limiter:allow("p1", 0.5)).toBeFalsy()
			t.expect(limiter:allow("p1", 1.01)).toBeTruthy()
			t.expect(limiter:allow("p2", 0)).toBeTruthy() -- separate keys
		end)
		t.it("1000 spam requests in one second are mostly rejected", function()
			local limiter = RateLimiter.new(6, 3)
			local allowed = 0
			for i = 1, 1000 do
				if limiter:allow("spammer", i / 1000) then
					allowed += 1
				end
			end
			t.expect(allowed <= 9).toBeTruthy()
		end)
		t.it("reset forgets a key", function()
			local limiter = RateLimiter.new(1, 0)
			limiter:allow("k", 0)
			t.expect(limiter:allow("k", 0)).toBeFalsy()
			limiter:reset("k")
			t.expect(limiter:allow("k", 0)).toBeTruthy()
		end)
	end)
end
