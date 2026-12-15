--!strict
--[[
	Signal
	======
	A tiny event object that services use to talk to each other WITHOUT requiring each other
	(this is how we avoid circular dependencies).

	  local Signal = require(Shared.Util.Signal)
	  local onThing = Signal.new()
	  local connection = onThing:Connect(function(a, b) print(a, b) end)
	  onThing:Fire(1, 2)        -- prints 1 2
	  connection:Disconnect()

	Handlers run immediately and in the order they were connected. An error in one handler is
	printed as a warning and does not stop the other handlers.
]]

export type Connection = { Connected: boolean, Disconnect: (self: Connection) -> () }
export type Signal = {
	Connect: (self: Signal, handler: (...any) -> ()) -> Connection,
	Fire: (self: Signal, ...any) -> (),
	DisconnectAll: (self: Signal) -> (),
}

local Signal = {}
Signal.__index = Signal

function Signal.new(): Signal
	local self = setmetatable({ _handlers = {} :: { any } }, Signal)
	return (self :: any) :: Signal
end

function Signal:Connect(handler: (...any) -> ()): Connection
	local entry = { handler = handler, connected = true }
	table.insert(self._handlers, entry)
	local signalSelf = self
	local connection = {
		Connected = true,
	}
	function connection.Disconnect(conn: any)
		if not entry.connected then
			return
		end
		entry.connected = false
		conn.Connected = false
		local index = table.find(signalSelf._handlers, entry)
		if index then
			table.remove(signalSelf._handlers, index)
		end
	end
	return (connection :: any) :: Connection
end

function Signal:Fire(...: any)
	-- Copy first so handlers that disconnect during Fire don't break the loop
	local handlers = table.clone(self._handlers)
	for _, entry in handlers do
		if entry.connected then
			local ok, err = xpcall(entry.handler, debug.traceback, ...)
			if not ok then
				warn("[Signal] handler error: " .. tostring(err))
			end
		end
	end
end

function Signal:DisconnectAll()
	for _, entry in self._handlers do
		entry.connected = false
	end
	table.clear(self._handlers)
end

return Signal
