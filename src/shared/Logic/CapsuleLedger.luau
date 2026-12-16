--!strict
--[[
	CapsuleLedger (pure logic)
	==========================
	The single source of truth for every capsule that is in the WORLD or being CARRIED.
	CapsuleService (server) owns one ledger and asks it before changing anything.

	THE STATE MACHINE
	-----------------
	  WORLD ──pickup──▶ CARRIED ──deposit──▶ STORED ──scientist starts──▶ RESEARCHING ──done──▶ CONSUMED
	    ▲                  │
	    └──────drop────────┘   (death, voluntary drop, disconnect)

	  - WORLD / CARRIED capsules live here (server memory only, never saved).
	  - STORED / RESEARCHING capsules live in the owner's saved data (see ResearchLogic).
	  - CONSUMED capsules are deleted and replaced by a mutant in the same step.

	BACKPACKS (v0.2)
	----------------
	A player can carry several capsules at once. How many is decided by their equipped backpack,
	which the CALLER passes to tryPickup as `capacity` (the ledger does not know about backpacks).
	Every capsule takes exactly one slot. `carriedBy[userId]` is a list of capsule ids in pickup order.

	WHY THIS PREVENTS DUPLICATION
	-----------------------------
	  - Every method checks and changes state in one go, with no waiting in between. Luau runs one
	    piece of code at a time, so two players can never both pick up the same capsule.
	  - A capsule has at most one carrier, and is listed in exactly one carrier's list.
	  - A deposited capsule's id is remembered in `consumedIds`, so the same id can never be created,
	    picked up or deposited again.
]]

export type CapsuleState = "WORLD" | "CARRIED" | "STORED" | "RESEARCHING" | "CONSUMED"

export type CapsuleRecord = {
	Id: string,
	Rarity: string,
	Tier: number,
	State: CapsuleState,
	CarrierId: number?, -- UserId of the carrier while CARRIED
	LastCarrierId: number?,
	SpawnPointIndex: number?, -- natural spawn point it occupies (nil once it has been picked up)
	Dropped: boolean, -- true after it has been dropped at least once (dropped capsules despawn)
	DroppedAt: number?,
	PickupBlockedUntil: { [number]: number }, -- UserId -> time; stops instant re-pickup after a voluntary drop
	CreatedAt: number,
}

export type Ledger = {
	defaultCapacity: number,
	records: { [string]: CapsuleRecord },
	carriedBy: { [number]: { string } }, -- UserId -> capsule ids in pickup order (never empty lists)
	consumedIds: { [string]: boolean },

	create: (
		self: Ledger,
		id: string,
		rarity: string,
		tier: number,
		now: number,
		spawnPointIndex: number?
	) -> (CapsuleRecord?, string?),
	get: (self: Ledger, id: string) -> CapsuleRecord?,
	getCarried: (self: Ledger, userId: number) -> { CapsuleRecord },
	countCarried: (self: Ledger, userId: number) -> number,
	isCarrying: (self: Ledger, userId: number) -> boolean,
	tryPickup: (self: Ledger, id: string, userId: number, now: number, capacity: number?) -> (boolean, string),
	drop: (self: Ledger, userId: number, now: number, pickupCooldown: number?, id: string?) -> CapsuleRecord?,
	dropMany: (
		self: Ledger,
		userId: number,
		ids: { string },
		now: number,
		pickupCooldown: number?
	) -> { CapsuleRecord },
	dropAll: (self: Ledger, userId: number, now: number, pickupCooldown: number?) -> { CapsuleRecord },
	tryDeposit: (self: Ledger, id: string, userId: number) -> (boolean, string, CapsuleRecord?),
	remove: (self: Ledger, id: string) -> boolean,
	countWorld: (self: Ledger, tier: number?) -> number,
	isSpawnPointOccupied: (self: Ledger, spawnPointIndex: number) -> boolean,
	releaseCarried: (self: Ledger, userId: number) -> { CapsuleRecord },
	restoreCarried: (self: Ledger, userId: number, entries: { any }, now: number) -> number,
}

local CapsuleLedger = {}

CapsuleLedger.States = {
	WORLD = "WORLD" :: CapsuleState,
	CARRIED = "CARRIED" :: CapsuleState,
	STORED = "STORED" :: CapsuleState,
	RESEARCHING = "RESEARCHING" :: CapsuleState,
	CONSUMED = "CONSUMED" :: CapsuleState,
}

-- Allowed transitions. Anything not listed is rejected.
local ALLOWED: { [string]: { [string]: boolean } } = {
	WORLD = { CARRIED = true },
	CARRIED = { WORLD = true, STORED = true },
	STORED = { RESEARCHING = true },
	RESEARCHING = { CONSUMED = true },
	CONSUMED = {},
}

function CapsuleLedger.canTransition(from: string, to: string): boolean
	local targets = ALLOWED[from]
	return targets ~= nil and targets[to] == true
end

local Ledger = {}
Ledger.__index = Ledger

-- `defaultCapacity` is used when tryPickup is called without a capacity (1 = v0.1 behaviour).
function CapsuleLedger.new(defaultCapacity: number?): Ledger
	local self = setmetatable({
		defaultCapacity = defaultCapacity or 1,
		records = {},
		carriedBy = {},
		consumedIds = {},
	}, Ledger)
	return (self :: any) :: Ledger
end

-- Removes one id from a player's carried list (and the list itself when it becomes empty).
local function unlistCarried(self: Ledger, userId: number, id: string)
	local list = self.carriedBy[userId]
	if not list then
		return
	end
	local index = table.find(list, id)
	if index then
		table.remove(list, index)
	end
	if #list == 0 then
		self.carriedBy[userId] = nil
	end
end

-- Registers a new capsule in the WORLD state.
function Ledger.create(
	self: Ledger,
	id: string,
	rarity: string,
	tier: number,
	now: number,
	spawnPointIndex: number?
): (CapsuleRecord?, string?)
	if type(id) ~= "string" or id == "" then
		return nil, "InvalidId"
	end
	if self.records[id] or self.consumedIds[id] then
		return nil, "DuplicateId"
	end
	local record: CapsuleRecord = {
		Id = id,
		Rarity = rarity,
		Tier = tier,
		State = "WORLD",
		CarrierId = nil,
		LastCarrierId = nil,
		SpawnPointIndex = spawnPointIndex,
		Dropped = false,
		DroppedAt = nil,
		PickupBlockedUntil = {},
		CreatedAt = now,
	}
	self.records[id] = record
	return record, nil
end

function Ledger.get(self: Ledger, id: string): CapsuleRecord?
	return self.records[id]
end

-- Records this player carries, in pickup order (oldest first). Returns a new list (safe to modify).
function Ledger.getCarried(self: Ledger, userId: number): { CapsuleRecord }
	local result: { CapsuleRecord } = {}
	local list = self.carriedBy[userId]
	if list then
		for _, id in list do
			local record = self.records[id]
			if record then
				table.insert(result, record)
			end
		end
	end
	return result
end

function Ledger.countCarried(self: Ledger, userId: number): number
	local list = self.carriedBy[userId]
	return if list then #list else 0
end

function Ledger.isCarrying(self: Ledger, userId: number): boolean
	return self.carriedBy[userId] ~= nil
end

--[[
	WORLD -> CARRIED. `capacity` = the player's backpack capacity (how many they may carry in total).
	Returns (true, "Ok") or (false, reason). Never yields.
	Reasons: "NoSuchCapsule" | "NotInWorld" | "BackpackFull" | "PickupCooldown"
]]
function Ledger.tryPickup(self: Ledger, id: string, userId: number, now: number, capacity: number?): (boolean, string)
	local record = self.records[id]
	if not record then
		return false, "NoSuchCapsule"
	end
	if not CapsuleLedger.canTransition(record.State, "CARRIED") then
		return false, "NotInWorld"
	end
	local limit = math.floor(capacity or self.defaultCapacity)
	if self:countCarried(userId) >= limit then
		return false, "BackpackFull"
	end
	local blockedUntil = record.PickupBlockedUntil[userId]
	if blockedUntil and now < blockedUntil then
		return false, "PickupCooldown"
	end
	-- All checks passed: change state immediately (no yielding between check and assignment).
	record.State = "CARRIED"
	record.CarrierId = userId
	record.LastCarrierId = userId
	record.SpawnPointIndex = nil -- it no longer occupies its spawn point
	local list = self.carriedBy[userId]
	if not list then
		list = {}
		self.carriedBy[userId] = list
	end
	table.insert(list, id)
	return true, "Ok"
end

-- CARRIED -> WORLD for one capsule of this record. Internal: caller already checked the owner.
local function dropRecord(
	self: Ledger,
	userId: number,
	id: string,
	now: number,
	pickupCooldown: number?
): CapsuleRecord?
	local record = self.records[id]
	unlistCarried(self, userId, id)
	if not record or record.State ~= "CARRIED" or record.CarrierId ~= userId then
		return nil
	end
	record.State = "WORLD"
	record.CarrierId = nil
	record.Dropped = true
	record.DroppedAt = now
	if pickupCooldown and pickupCooldown > 0 then
		record.PickupBlockedUntil[userId] = now + pickupCooldown
	end
	return record
end

--[[
	CARRIED -> WORLD for ONE capsule this player carries. With `id` = that capsule (must be carried by
	this player), otherwise the most recently picked up one. Returns the dropped record or nil.
]]
function Ledger.drop(self: Ledger, userId: number, now: number, pickupCooldown: number?, id: string?): CapsuleRecord?
	local list = self.carriedBy[userId]
	if not list then
		return nil
	end
	local target = id or list[#list]
	if not table.find(list, target) then
		return nil
	end
	return dropRecord(self, userId, target, now, pickupCooldown)
end

-- Drops the given capsules (only those this player really carries). Returns the dropped records.
function Ledger.dropMany(
	self: Ledger,
	userId: number,
	ids: { string },
	now: number,
	pickupCooldown: number?
): { CapsuleRecord }
	local dropped: { CapsuleRecord } = {}
	for _, id in table.clone(ids) do
		local list = self.carriedBy[userId]
		if list and table.find(list, id) then
			local record = dropRecord(self, userId, id, now, pickupCooldown)
			if record then
				table.insert(dropped, record)
			end
		end
	end
	return dropped
end

function Ledger.dropAll(self: Ledger, userId: number, now: number, pickupCooldown: number?): { CapsuleRecord }
	local list = self.carriedBy[userId]
	if not list then
		return {}
	end
	return self:dropMany(userId, table.clone(list), now, pickupCooldown)
end

--[[
	CARRIED -> STORED for ONE capsule. On success the capsule leaves the ledger (it now belongs to the
	player's saved data) and its id is remembered forever in consumedIds. The caller MUST add the
	returned record to the player's data in the same synchronous block (no yields in between).
]]
function Ledger.tryDeposit(self: Ledger, id: string, userId: number): (boolean, string, CapsuleRecord?)
	local record = self.records[id]
	if not record then
		return false, "NoSuchCapsule", nil
	end
	if not CapsuleLedger.canTransition(record.State, "STORED") then
		return false, "NotCarried", nil
	end
	local list = self.carriedBy[userId]
	if record.CarrierId ~= userId or not list or not table.find(list, id) then
		return false, "NotYourCapsule", nil
	end
	record.State = "STORED"
	record.CarrierId = nil
	unlistCarried(self, userId, id)
	self.records[id] = nil
	self.consumedIds[id] = true
	return true, "Ok", record
end

--[[
	Disconnect (v4): the player's carried capsules leave THIS server's ledger without being dropped.
	They stay in the player's saved Carrier.InFlight and restoreCarried puts them back on the next
	join, so a crash or disconnect never deletes or duplicates a capsule.
]]
function Ledger.releaseCarried(self: Ledger, userId: number): { CapsuleRecord }
	local list = self.carriedBy[userId]
	if not list then
		return {}
	end
	local released: { CapsuleRecord } = {}
	for _, id in list do
		local record = self.records[id]
		if record then
			self.records[id] = nil
			table.insert(released, record)
		end
	end
	self.carriedBy[userId] = nil
	return released
end

--[[
	Join (v4): saved in-flight capsules go straight to CARRIED for this player. entries =
	{ { Id, Rarity, Tier } }. Ids this ledger already knows (or consumed) are skipped, so nothing can
	exist twice. Capacity is not checked: the player had the slots when they picked them up.
	Returns how many were restored.
]]
function Ledger.restoreCarried(self: Ledger, userId: number, entries: { any }, now: number): number
	local restored = 0
	for _, entry in entries do
		local id = entry.Id
		if type(id) == "string" and id ~= "" and not self.records[id] and not self.consumedIds[id] then
			local record = self:create(id, entry.Rarity, entry.Tier, now, nil)
			if record then
				record.State = "CARRIED"
				record.CarrierId = userId
				record.LastCarrierId = userId
				local list = self.carriedBy[userId]
				if not list then
					list = {}
					self.carriedBy[userId] = list
				end
				table.insert(list, id)
				restored += 1
			end
		end
	end
	return restored
end

-- Removes a WORLD capsule (despawn / relocate). Carried capsules cannot be removed this way.
function Ledger.remove(self: Ledger, id: string): boolean
	local record = self.records[id]
	if not record or record.State ~= "WORLD" then
		return false
	end
	self.records[id] = nil
	return true
end

-- Number of capsules in the WORLD state (optionally only natural ones in one tier).
function Ledger.countWorld(self: Ledger, tier: number?): number
	local count = 0
	for _, record in self.records do
		if record.State == "WORLD" and (tier == nil or (record.Tier == tier and not record.Dropped)) then
			count += 1
		end
	end
	return count
end

function Ledger.isSpawnPointOccupied(self: Ledger, spawnPointIndex: number): boolean
	for _, record in self.records do
		if record.SpawnPointIndex == spawnPointIndex then
			return true
		end
	end
	return false
end

return CapsuleLedger
