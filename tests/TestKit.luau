--!strict
--[[
	TestKit - a tiny test framework for running pure Luau logic outside Roblox Studio.

	Usage inside a *.spec.luau file:
	  return function(t)
	      t.describe("Thing", function()
	          t.it("does something", function()
	              t.expect(1 + 1).toBe(2)
	          end)
	      end)
	  end
]]

local TestKit = {}

local results = { passed = 0, failed = 0, failures = {} :: { string } }
local prefixStack: { string } = {}

local function fullName(name: string): string
	local parts = table.clone(prefixStack)
	table.insert(parts, name)
	return table.concat(parts, " > ")
end

function TestKit.describe(name: string, fn: () -> ())
	table.insert(prefixStack, name)
	fn()
	table.remove(prefixStack)
end

function TestKit.it(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		results.passed += 1
	else
		results.failed += 1
		table.insert(results.failures, fullName(name) .. "\n      " .. tostring(err))
	end
end

local function fmt(v: any): string
	if type(v) == "string" then
		return string.format("%q", v)
	end
	return tostring(v)
end

function TestKit.expect(actual: any)
	local api = {}
	function api.toBe(expected: any)
		if actual ~= expected then
			error(string.format("expected %s, got %s", fmt(expected), fmt(actual)), 2)
		end
	end
	function api.toNotBe(expected: any)
		if actual == expected then
			error(string.format("expected value to not be %s", fmt(expected)), 2)
		end
	end
	function api.toBeNear(expected: number, tolerance: number)
		if type(actual) ~= "number" or math.abs(actual - expected) > tolerance then
			error(string.format("expected %s to be within %s of %s", fmt(actual), fmt(tolerance), fmt(expected)), 2)
		end
	end
	function api.toBeTruthy()
		if not actual then
			error(string.format("expected truthy value, got %s", fmt(actual)), 2)
		end
	end
	function api.toBeFalsy()
		if actual then
			error(string.format("expected falsy value, got %s", fmt(actual)), 2)
		end
	end
	function api.toBeGreaterThan(n: number)
		if not (actual > n) then
			error(string.format("expected %s > %s", fmt(actual), fmt(n)), 2)
		end
	end
	function api.toBeLessThan(n: number)
		if not (actual < n) then
			error(string.format("expected %s < %s", fmt(actual), fmt(n)), 2)
		end
	end
	function api.toBeNil()
		if actual ~= nil then
			error(string.format("expected nil, got %s", fmt(actual)), 2)
		end
	end
	return api
end

--[[
	Deterministic random number generator (same seed = same numbers every run), so statistical tests
	never randomly fail. Returns a function giving numbers in [0, 1).
]]
function TestKit.rng(seed: number): () -> number
	local state = bit32.band(seed, 0xFFFFFFFF)
	return function(): number
		-- xorshift32
		state = bit32.bxor(state, bit32.lshift(state, 13))
		state = bit32.bxor(state, bit32.rshift(state, 17))
		state = bit32.bxor(state, bit32.lshift(state, 5))
		return state / 4294967296
	end
end

-- Sequential fake ids: "id1", "id2", ...
function TestKit.idMaker(prefix: string?): () -> string
	local n = 0
	return function(): string
		n += 1
		return (prefix or "id") .. tostring(n)
	end
end

function TestKit.results()
	return results
end

return TestKit
