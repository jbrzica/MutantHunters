--!strict
--[[
	DataStoreAdapter
	================
	Connects ProfileStore to the real Roblox DataStoreService. Only used on live servers (or in
	Studio when GameConfig.Data.UseMockInStudio = false and API access is enabled).
]]

local DataStoreService = game:GetService("DataStoreService")

local DataStoreAdapter = {}
DataStoreAdapter.__index = DataStoreAdapter

export type DataStoreAdapter = {
	store: DataStore,
	update: (self: DataStoreAdapter, key: string, transform: (any) -> any) -> (boolean, any),
}

-- Returns the adapter, or nil + error if DataStores are not available (e.g. Studio without API access).
function DataStoreAdapter.new(name: string): (DataStoreAdapter?, string?)
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(name)
	end)
	if not ok then
		return nil, tostring(result)
	end
	local self = setmetatable({ store = result }, DataStoreAdapter)
	return (self :: any) :: DataStoreAdapter, nil
end

function DataStoreAdapter.update(self: DataStoreAdapter, key: string, transform: (any) -> any): (boolean, any)
	return pcall(function()
		return self.store:UpdateAsync(key, function(current)
			return transform(current)
		end)
	end)
end

return DataStoreAdapter
