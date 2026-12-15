--!strict
--[[
	RateLimiter (pure logic)
	========================
	"Token bucket" limiter used to stop remote spam. Each key (e.g. player + remote name) has a
	bucket holding up to `capacity` tokens. Each request costs 1 token. Tokens refill at
	`perSecond`. If the bucket is empty, the request is rejected.

	The current time is passed in, so tests can control the clock.
]]

export type Bucket = { tokens: number, updated: number }

export type Limiter = {
	capacity: number,
	perSecond: number,
	buckets: { [any]: Bucket },
	allow: (self: Limiter, key: any, now: number) -> boolean,
	reset: (self: Limiter, key: any) -> (),
}

local RateLimiter = {}

local Limiter = {}
Limiter.__index = Limiter

function RateLimiter.new(capacity: number, perSecond: number): Limiter
	local self = setmetatable({ capacity = capacity, perSecond = perSecond, buckets = {} }, Limiter)
	return (self :: any) :: Limiter
end

function Limiter.allow(self: Limiter, key: any, now: number): boolean
	local bucket = self.buckets[key]
	if not bucket then
		bucket = { tokens = self.capacity, updated = now }
		self.buckets[key] = bucket
	end
	local elapsed = math.max(0, now - bucket.updated)
	bucket.tokens = math.min(self.capacity, bucket.tokens + elapsed * self.perSecond)
	bucket.updated = now
	if bucket.tokens >= 1 then
		bucket.tokens -= 1
		return true
	end
	return false
end

-- Forget a key (call when a player leaves so memory doesn't grow).
function Limiter.reset(self: Limiter, key: any)
	self.buckets[key] = nil
end

return RateLimiter
