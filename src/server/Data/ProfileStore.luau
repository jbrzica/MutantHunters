--!strict
--[[
	ProfileStore (pure logic)
	=========================
	Loads and saves player data safely. This file contains NO Roblox APIs: the storage "adapter",
	the clock and the wait function are passed in. On a live server the adapter is the real Roblox
	DataStore (DataStoreAdapter.luau); in Studio and in tests it is MockStore.luau.

	SAVED RECORD SHAPE (one per player, key "Player_<UserId>"):
	  {
	    Data = <PlayerData>,                       -- see DataSchema.luau
	    Lock = { JobId = "<server id>", Time = <os.time()> } or nil,
	    Meta = { SchemaVersion, SavedAt, SaveCount },
	  }

	SESSION LOCKING (stops item duplication between servers)
	  - Loading writes this server's JobId into Lock. Autosaves refresh Lock.Time.
	  - If another server holds a fresh lock, we wait and retry (it is probably saving right now).
	  - A lock not refreshed for SessionLockTimeoutSeconds is "stale" (crashed server) and is taken.
	  - On the LAST load attempt we take the lock anyway ("steal"). The old server's next save will
	    then fail with "LockLost" and that server kicks the player instead of overwriting newer data.
	  - Saving is only allowed while we own the lock. Leaving the game releases it (Lock = nil).

	NEVER OVERWRITE ON ERROR
	  If loading fails (DataStore outage), load() returns false and the player is kicked. We never
	  give them default data, because saving default data would wipe their real progress.
]]

export type LockInfo = { JobId: string, Time: number }

export type Adapter = {
	-- Must behave like DataStore:UpdateAsync: call transform(current) and store its result,
	-- or store nothing if it returns nil. Returns (success, resultOrError).
	update: (self: Adapter, key: string, transform: (any) -> any) -> (boolean, any),
}

export type Options = {
	adapter: Adapter,
	jobId: string,
	now: () -> number,
	wait: (seconds: number) -> (),
	config: any, -- GameConfig.Data
	createDefault: () -> any,
	prepare: (any) -> any, -- migrate + reconcile + sanitize + repair
	log: ((string) -> ())?, -- where to print problems (defaults to print)
}

export type Store = {
	options: Options,
	load: (self: Store, key: string) -> (boolean, any),
	save: (self: Store, key: string, data: any, release: boolean) -> (boolean, string),
}

local ProfileStore = {}

-- Returns "Free" | "Ours" | "Stale" | "LockedByOther"
function ProfileStore.evaluateLock(lock: any, jobId: string, now: number, timeout: number): string
	if type(lock) ~= "table" or lock.JobId == nil then
		return "Free"
	end
	if lock.JobId == jobId then
		return "Ours"
	end
	local age = now - (tonumber(lock.Time) or 0)
	if age >= timeout then
		return "Stale"
	end
	return "LockedByOther"
end

function ProfileStore.canAcquire(lock: any, jobId: string, now: number, timeout: number, force: boolean?): boolean
	return ProfileStore.evaluateLock(lock, jobId, now, timeout) ~= "LockedByOther" or force == true
end

-- We may only save while we still own the lock. Missing or foreign lock = someone else has (or had)
-- this data, and saving would overwrite newer progress.
function ProfileStore.canSave(lock: any, jobId: string): boolean
	return type(lock) == "table" and lock.JobId == jobId
end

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
ProfileStore.deepCopy = deepCopy

local StoreMethods = {}
StoreMethods.__index = StoreMethods

function ProfileStore.new(options: Options): Store
	local self = setmetatable({ options = options }, StoreMethods)
	return (self :: any) :: Store
end

--[[
	Loads (or creates) a player's data and takes the session lock.
	Returns (true, data) or (false, reason) where reason is "Locked" or "Error".
]]
function StoreMethods.load(self: Store, key: string): (boolean, any)
	local o = self.options
	local cfg = o.config
	local lastReason = "Error"
	for attempt = 1, cfg.LoadAttempts do
		local loaded: any = nil
		local lockedOut = false
		local force = attempt == cfg.LoadAttempts
		local ok, err = o.adapter:update(key, function(current: any): any
			-- UpdateAsync may call this more than once; reset results every time.
			loaded = nil
			lockedOut = false
			local record = if type(current) == "table" then current else nil
			local now = o.now()
			if
				record and not ProfileStore.canAcquire(record.Lock, o.jobId, now, cfg.SessionLockTimeoutSeconds, force)
			then
				lockedOut = true
				return nil -- cancel the write, keep the other server's lock
			end
			local data = if record and type(record.Data) == "table" then deepCopy(record.Data) else o.createDefault()
			data = o.prepare(data)
			loaded = data
			local meta = if record and type(record.Meta) == "table" then record.Meta else {}
			return {
				Data = deepCopy(data),
				Lock = { JobId = o.jobId, Time = now },
				Meta = {
					SchemaVersion = data.SchemaVersion,
					SavedAt = meta.SavedAt,
					SaveCount = meta.SaveCount or 0,
					LoadedAt = now,
				},
			}
		end)
		if ok and loaded ~= nil then
			return true, loaded
		end
		if not ok then
			lastReason = "Error"
			(o.log or print)(string.format("[ProfileStore] load %s attempt %d failed: %s", key, attempt, tostring(err)))
		elseif lockedOut then
			lastReason = "Locked"
		end
		if attempt < cfg.LoadAttempts then
			o.wait(cfg.LoadRetryDelaySeconds)
		end
	end
	return false, lastReason
end

--[[
	Saves data. `release` = true when the player is leaving (clears the lock).
	Returns (true, "Ok") or (false, reason) where reason is "LockLost" or "Error".
	"LockLost" means another server took this player's data: stop using it and kick the player.
]]
function StoreMethods.save(self: Store, key: string, data: any, release: boolean): (boolean, string)
	local o = self.options
	local cfg = o.config
	for attempt = 1, cfg.SaveAttempts do
		local lockLost = false
		local ok, err = o.adapter:update(key, function(current: any): any
			lockLost = false
			if type(current) ~= "table" or not ProfileStore.canSave(current.Lock, o.jobId) then
				lockLost = true
				return nil
			end
			local now = o.now()
			local meta = if type(current.Meta) == "table" then current.Meta else {}
			return {
				Data = deepCopy(data),
				Lock = if release then nil else { JobId = o.jobId, Time = now },
				Meta = {
					SchemaVersion = data.SchemaVersion,
					SavedAt = now,
					SaveCount = (meta.SaveCount or 0) + 1,
					LoadedAt = meta.LoadedAt,
				},
			}
		end)
		if ok and lockLost then
			return false, "LockLost"
		end
		if ok then
			return true, "Ok"
		end
		(o.log or print)(string.format("[ProfileStore] save %s attempt %d failed: %s", key, attempt, tostring(err)))
		if attempt < cfg.SaveAttempts then
			o.wait(attempt * 2) -- 2 s, 4 s, 6 s back-off
		end
	end
	return false, "Error"
end

return ProfileStore
