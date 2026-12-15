--!strict
--[[
	MockStore (pure logic)
	======================
	An in-memory fake DataStore with the same interface as DataStoreAdapter. Used:
	  - in Roblox Studio (GameConfig.Data.UseMockInStudio = true), so testing never touches real saves
	  - by the automated tests

	Data is lost when the server stops. Set `failNext` to make the next N calls fail (tests).
]]

export type MockStore = {
	records: { [string]: any },
	failNext: number,
	calls: number,
	update: (self: MockStore, key: string, transform: (any) -> any) -> (boolean, any),
}

local MockStore = {}

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for k, v in value do
		copy[k] = deepCopy(v)
	end
	return copy
end

local Methods = {}
Methods.__index = Methods

function MockStore.new(): MockStore
	local self = setmetatable({ records = {}, failNext = 0, calls = 0 }, Methods)
	return (self :: any) :: MockStore
end

function Methods.update(self: MockStore, key: string, transform: (any) -> any): (boolean, any)
	self.calls += 1
	if self.failNext > 0 then
		self.failNext -= 1
		return false, "MockStore: simulated failure"
	end
	local ok, result = pcall(transform, deepCopy(self.records[key]))
	if not ok then
		return false, result
	end
	if result ~= nil then
		self.records[key] = deepCopy(result)
	end
	return true, deepCopy(self.records[key])
end

return MockStore
