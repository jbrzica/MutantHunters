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

	WHY THIS PREVENTS DUPLICATION
	-----------------------------
	  - Every method checks and changes state in one go, with no waiting in between. Luau runs one
	    piece of code at a time, so two players can never both pick up the same capsule.
	  - A player can carry at most `maxCarried` capsules.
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
	maxCarried: number,
	records: { [string]: CapsuleRecord },
	carriedBy: { [number]: string }, -- UserId -> capsule id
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
	getCarriedBy: (self: Ledger, userId: number) -> CapsuleRecord?,
	tryPickup: (self: Ledger, id: string, userId: number, now: number) -> (boolean, string),
	drop: (self: Ledger, userId: number, now: number, pickupCooldown: number?) -> CapsuleRecord?,
	tryDeposit: (self: Ledger, id: string, userId: number) -> (boolean, string, CapsuleRecord?),
	remove: (self: Ledger, id: string) -> boolean,
	countWorld: (self: Ledger, tier: number?) -> number,
	isSpawnPointOccupied: (self: Ledger, spawnPointIndex: number) -> boolean,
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

function CapsuleLedger.new(maxCarried: number?): Ledger
	local self = setmetatable({
		maxCarried = maxCarried or 1,
		records = {},
		carriedBy = {},
		consumedIds = {},
	}, Ledger)
	return (self :: any) :: Ledger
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

function Ledger.getCarriedBy(self: Ledger, userId: number): CapsuleRecord?
	local id = self.carriedBy[userId]
	return if id then self.records[id] else nil
end

-- WORLD -> CARRIED. Returns (true, "Ok") or (false, reason). Never yields.
function Ledger.tryPickup(self: Ledger, id: string, userId: number, now: number): (boolean, string)
	local record = self.records[id]
	if not record then
		return false, "NoSuchCapsule"
	end
	if not CapsuleLedger.canTransition(record.State, "CARRIED") then
		return false, "NotInWorld"
	end
	if self.carriedBy[userId] ~= nil then
		-- maxCarried is 1 in the prototype; the index only supports one capsule per player.
		return false, "AlreadyCarrying"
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
	self.carriedBy[userId] = id
	return true, "Ok"
end

-- CARRIED -> WORLD for whatever this player is carrying. Returns the dropped record or nil.
function Ledger.drop(self: Ledger, userId: number, now: number, pickupCooldown: number?): CapsuleRecord?
	local id = self.carriedBy[userId]
	if not id then
		return nil
	end
	local record = self.records[id]
	self.carriedBy[userId] = nil
	if not record or record.State ~= "CARRIED" then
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
	CARRIED -> STORED. On success the capsule leaves the ledger (it now belongs to the player's
	saved data) and its id is remembered forever in consumedIds. The caller MUST add the returned
	record to the player's data in the same synchronous block (no yields in between).
]]
function Ledger.tryDeposit(self: Ledger, id: string, userId: number): (boolean, string, CapsuleRecord?)
	local record = self.records[id]
	if not record then
		return false, "NoSuchCapsule", nil
	end
	if not CapsuleLedger.canTransition(record.State, "STORED") then
		return false, "NotCarried", nil
	end
	if record.CarrierId ~= userId or self.carriedBy[userId] ~= id then
		return false, "NotYourCapsule", nil
	end
	record.State = "STORED"
	record.CarrierId = nil
	self.carriedBy[userId] = nil
	self.records[id] = nil
	self.consumedIds[id] = true
	return true, "Ok", record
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
