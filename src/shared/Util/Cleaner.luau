--!strict
--[[
	Cleaner
	=======
	Collects things that must be cleaned up later (connections, instances, functions) and cleans
	them all at once. Prevents memory leaks when a player leaves or a character dies.

	  local cleaner = Cleaner.new()
	  cleaner:Add(part.Touched:Connect(onTouched))   -- RBXScriptConnection -> Disconnect()
	  cleaner:Add(someInstance)                       -- Instance -> Destroy()
	  cleaner:Add(function() print("bye") end)        -- function -> called
	  cleaner:Clean()                                  -- does all of the above
]]

export type Cleaner = {
	Add: <T>(self: Cleaner, item: T) -> T,
	Clean: (self: Cleaner) -> (),
	Destroy: (self: Cleaner) -> (),
}

local Cleaner = {}
Cleaner.__index = Cleaner

function Cleaner.new(): Cleaner
	local self = setmetatable({ _items = {} :: { any } }, Cleaner)
	return (self :: any) :: Cleaner
end

function Cleaner:Add<T>(item: T): T
	table.insert(self._items, item)
	return item
end

local function cleanItem(item: any)
	local kind = typeof(item)
	if kind == "function" then
		local fn: () -> () = item
		fn()
	elseif kind == "RBXScriptConnection" then
		local connection: RBXScriptConnection = item
		connection:Disconnect()
	elseif kind == "Instance" then
		local instance: Instance = item
		instance:Destroy()
	elseif kind == "thread" then
		local thread: thread = item
		pcall(task.cancel, thread)
	elseif kind == "table" then
		local destroy: ((any) -> ())? = item.Destroy
		local disconnect: ((any) -> ())? = item.Disconnect
		if destroy then
			destroy(item)
		elseif disconnect then
			disconnect(item)
		end
	end
end

function Cleaner:Clean()
	local items = self._items
	self._items = {}
	-- Clean in reverse order (last added, first cleaned)
	for index = #items, 1, -1 do
		local ok, err = pcall(cleanItem, items[index])
		if not ok then
			warn("[Cleaner] cleanup error: " .. tostring(err))
		end
	end
end

Cleaner.Destroy = Cleaner.Clean

return Cleaner
