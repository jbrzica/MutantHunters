--!strict
--[[
	CapsuleService
	==============
	Everything about capsules in the WORLD and being CARRIED. The authoritative state lives in a
	CapsuleLedger (Shared/Logic/CapsuleLedger.luau); this service adds the Roblox side: parts,
	prompts, the carried bundle above the head, distance checks and anti-cheat.

	  WORLD ──pickup──▶ CARRIED ──deposit (own lab pad)──▶ STORED (now in saved data)
	    ▲                  │
	    └──────drop────────┘  voluntary drop (not in safe zones), death, disconnect, teleport cheat

	BACKPACKS (v0.2)
	  A player can carry as many capsules as their EQUIPPED backpack has slots (1 to 10, see
	  EquipmentConfig). Carried capsules have no world part: they are shown as ONE glowing bundle
	  above the carrier's head (colour of the rarest capsule, "x3" label). When dropped, each capsule
	  gets its own world part again (spread out so they can be picked up one by one).

	WHAT DROPS WHEN
	  - Voluntary DROP button: the most recently picked-up capsule (one per press).
	  - Death: decided by PvPConfig.DeathCapsuleLoss (PROVISIONAL, default "OneRandom"). Capsules that
	    are not dropped stay in the backpack (backpacks are permanent). A death with no recent damage
	    (reset button / self-kill) drops everything, so resetting is never a cheap trip home.
	  - Disconnect, character removed without dying, teleport cheat: ALL carried capsules.
	  Carried capsules are never saved, so logging out is never a risk-free extraction.

	WORLD v0.3
	  - Rarity comes from Shared/Config/LootTables: a table per SOURCE (world capsule, enemy drop,
	    guardian, mini-boss, boss...) and per difficulty REGION (A outer, B inner, C deep).
	  - Natural capsules spawn per region pool (WorldConfig.CapsuleRegions + the cave pool), each
	    with its own maximum and interval, only on spawn markers of that region.
	  - GUARDED capsules: the capsule a guardian drops is reserved for the players who fought it
	    (WorldLogic.canPickupGuarded) for WorldConfig.GuardedReserveSeconds, then anyone may take it.

	SECURITY CHECKS ON EVERY ACTION
	  - Player data loaded, character alive.
	  - Distance from the server's view of the character (pickup / deposit pad).
	  - Exit protection blocks pickup (PvPService).
	  - Backpack capacity is read on the server from saved data (never from the client).
	  - Deposit only on YOUR OWN lab's pad, while standing inside your lab.
	  - Ledger state checks + no yielding between "check" and "assign" = no duplication. Two players
	    triggering the same capsule: the first ledger:tryPickup wins, the second gets "NotInWorld".
	  - Carriers that move faster than possible (teleport exploits) drop everything where they were.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local RarityConfig = require(Shared.Config.RarityConfig)
local BiomeConfig = require(Shared.Config.BiomeConfig)
local WorldConfig = require(Shared.Config.WorldConfig)
local CaveConfig = require(Shared.Config.CaveConfig)
local LootTables = require(Shared.Config.LootTables)
local WorldLogic = require(Shared.Logic.WorldLogic)
local PvPConfig = require(Shared.Config.PvPConfig)
local LabConfig = require(Shared.Config.LabConfig)
local CapsuleLedger = require(Shared.Logic.CapsuleLedger)
local CapsuleLossPolicy = require(Shared.Logic.CapsuleLossPolicy)
local LabLogic = require(Shared.Logic.LabLogic)
local WeightedRandom = require(Shared.Logic.WeightedRandom)
local ZoneMath = require(Shared.Logic.ZoneMath)
local Cleaner = require(Shared.Util.Cleaner)

local PlayerDataService = require(script.Parent.PlayerDataService)
local RemoteService = require(script.Parent.RemoteService)
local MapService = require(script.Parent.MapService)
local ZoneService = require(script.Parent.ZoneService)
local BaseService = require(script.Parent.BaseService)
local PvPService = require(script.Parent.PvPService)
local EquipmentService = require(script.Parent.EquipmentService)
local ModelFactory = require(script.Parent.Parent.World.ModelFactory)

local CapsuleService = {}

local MAX_WORLD_CAPSULES = WorldConfig.MaxWorldCapsules -- hard cap including drops (protects performance)
-- After a (re)spawn the game itself moves the character (hub spawn -> own lab). Skip the
-- anti-teleport check for this long so that move is not mistaken for a cheat.
local SPAWN_GRACE_SECONDS = 3

local ledger = CapsuleLedger.new(GameConfig.FallbackCarryCapacity)
local parts: { [string]: BasePart } = {} -- world parts of WORLD capsules only
local bundles: { [Player]: BasePart } = {} -- the carried bundle above each carrier's head
local playerCleaners: { [Player]: Cleaner.Cleaner } = {} -- live as long as the player
local characterCleaners: { [Player]: Cleaner.Cleaner } = {} -- reset on every respawn
local diedCharacters: { [Player]: Model } = {} -- character that died (its removal must not drop again)
local lastCarrierPosition: { [Player]: Vector3 } = {}
local checkGraceUntil: { [Player]: number } = {}
local rng = Random.new()
local capsuleFolder: Folder
-- Guarded capsules: id -> { Until = server time, Eligible = { [userId] = true } }
local reservations: { [string]: { Until: number, Eligible: { [number]: boolean } } } = {}
local raycastParams = RaycastParams.new()

local function now(): number
	return workspace:GetServerTimeNow()
end

local function getAliveCharacter(player: Player): (Model?, Humanoid?, BasePart?)
	local character = player.Character
	if not character then
		return nil, nil, nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then
		return nil, nil, nil
	end
	return character, humanoid, root
end

local function rarityName(rarity: string): string
	local info = RarityConfig.Rarities[rarity]
	return if info then info.DisplayName else rarity
end

local function rarityIndex(rarity: string): number
	local info = RarityConfig.Rarities[rarity]
	return if info then info.Index else 0
end

local function capsuleHeight(rarity: string): number
	local info = RarityConfig.Rarities[rarity] or RarityConfig.Rarities.Common
	return info.CapsuleSize / 2 + 1
end

-- Finds the ground below a position (ignores characters and capsules).
local function groundBelow(position: Vector3): Vector3
	local filter: { Instance } = { capsuleFolder }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(filter, player.Character)
		end
	end
	raycastParams.FilterDescendantsInstances = filter
	local result = workspace:Raycast(position + Vector3.new(0, 4, 0), Vector3.new(0, -80, 0), raycastParams)
	return if result then result.Position else position
end

local function destroyCapsuleVisual(id: string)
	local part = parts[id]
	if part then
		part:Destroy()
		parts[id] = nil
	end
end

---------------------------------------------------------------------------------------------------
-- Spawning
---------------------------------------------------------------------------------------------------

local tryPickup: (Player, string) -> ()

local function createVisual(id: string, rarity: string, tier: number, position: Vector3)
	local part, prompt = ModelFactory.createCapsule(id, rarity, tier)
	part.CFrame = CFrame.new(position)
	part.Parent = capsuleFolder
	parts[id] = part
	prompt.Triggered:Connect(function(player: Player)
		tryPickup(player, id)
	end)
end

-- Rolls a rarity from a LootTables weights table. Luck > 1 shifts weight toward rarer capsules.
local function rollRarity(weights: { [string]: number }, luck: number): string
	local lucky = WeightedRandom.applyLuck(RarityConfig.Order, weights, luck, RarityConfig.LuckExponentPerStep)
	return WeightedRandom.pick(RarityConfig.Order, lucky, rng:NextNumber()) or "Common"
end

-- The world-capsule table of a region ("A" if unknown).
local function worldWeights(region: string?): { [string]: number }
	return LootTables.WorldCapsule[region or "A"] or LootTables.WorldCapsule.A
end

-- A natural spawn POOL: the spawn markers of one tier + region (or the cave), with its own budget.
type Pool = { Tier: number, Region: string?, Cave: boolean, MaxAlive: number, Interval: number }

local function inPool(sp: any, pool: Pool): boolean
	if sp.Tier ~= pool.Tier or sp.Cave ~= pool.Cave then
		return false
	end
	return pool.Region == nil or sp.Region == pool.Region
end

local function freeSpawnPoints(pool: Pool): { any }
	local list = {}
	for _, sp in MapService:GetRefs().CapsuleSpawns do
		if inPool(sp, pool) and not ledger:isSpawnPointOccupied(sp.Index) then
			table.insert(list, sp)
		end
	end
	return list
end

local function aliveInPool(pool: Pool): number
	local alive = 0
	for _, sp in MapService:GetRefs().CapsuleSpawns do
		if inPool(sp, pool) and ledger:isSpawnPointOccupied(sp.Index) then
			alive += 1
		end
	end
	return alive
end

local function spawnNatural(pool: Pool)
	local sp = WeightedRandom.pickFromArray(freeSpawnPoints(pool), rng:NextNumber())
	if not sp then
		return
	end
	local rarity = rollRarity(worldWeights(sp.Region), sp.Luck)
	local id = HttpService:GenerateGUID(false)
	local record = ledger:create(id, rarity, sp.Tier, now(), sp.Index)
	if record then
		createVisual(id, rarity, sp.Tier, sp.Position + Vector3.new(0, capsuleHeight(rarity), 0))
	end
end

export type DropOptions = {
	Weights: { [string]: number }?, -- LootTables table (default: the world table of the drop's region)
	Reservation: { Until: number, Eligible: { [number]: boolean } }?, -- guarded capsule
}

--[[
	Spawns a capsule at a position (enemy / guardian / boss drops). Dropped capsules despawn after a
	while. Without options.Weights, the region of the zone at `position` picks the world table.
]]
function CapsuleService:SpawnDrop(position: Vector3, tier: number, luck: number, options: DropOptions?): string?
	if ledger:countWorld() >= MAX_WORLD_CAPSULES then
		return nil
	end
	local weights = options and options.Weights or worldWeights(ZoneService:GetZoneAt(position).Region)
	local rarity = rollRarity(weights, luck)
	local id = HttpService:GenerateGUID(false)
	local record = ledger:create(id, rarity, tier, now(), nil)
	if not record then
		return nil
	end
	record.Dropped = true
	record.DroppedAt = now()
	if options and options.Reservation then
		reservations[id] = options.Reservation
	end
	local ground = groundBelow(position)
	createVisual(id, rarity, tier, ground + Vector3.new(0, capsuleHeight(rarity), 0))
	return id
end

-- Moves a WORLD capsule back to a free natural spawn point (used when it lands in a safe zone).
local function relocate(record: CapsuleLedger.CapsuleRecord)
	local part = parts[record.Id]
	-- any free surface spawn point of the same tier (never a cave point: it would move the capsule far)
	local sp = WeightedRandom.pickFromArray(
		freeSpawnPoints({ Tier = record.Tier, Region = nil, Cave = false, MaxAlive = 0, Interval = 0 }),
		rng:NextNumber()
	)
	if not part or not sp then
		ledger:remove(record.Id)
		destroyCapsuleVisual(record.Id)
		return
	end
	record.SpawnPointIndex = sp.Index
	record.Dropped = false
	record.DroppedAt = nil
	part.CFrame = CFrame.new(sp.Position + Vector3.new(0, capsuleHeight(record.Rarity), 0))
end

---------------------------------------------------------------------------------------------------
-- Carried bundle + HUD attributes
---------------------------------------------------------------------------------------------------

local function destroyBundle(player: Player)
	local bundle = bundles[player]
	if bundle then
		bundle:Destroy()
		bundles[player] = nil
	end
end

-- Rebuilds the bundle above the head to match what the ledger says the player carries.
local function updateBundle(player: Player)
	destroyBundle(player)
	local carried = ledger:getCarried(player.UserId)
	local character, _humanoid, root = getAliveCharacter(player)
	if #carried == 0 or not character or not root then
		return
	end
	local best = carried[1].Rarity
	for _, record in carried do
		if rarityIndex(record.Rarity) > rarityIndex(best) then
			best = record.Rarity
		end
	end
	local part = ModelFactory.createCarriedBundle(best, #carried)
	part.CFrame = root.CFrame * CFrame.new(0, 4, 0)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = part
	weld.Parent = part
	part.Parent = character -- removed automatically with the character
	bundles[player] = part
end

--[[
	Call after EVERY change to what a player carries. Updates PvP vulnerability, walk speed, the
	bundle and the HUD attributes. reason is passed to PvPService:SetCarriedCount.
]]
local function refreshCarry(player: Player, reason: string)
	local carried = ledger:getCarried(player.UserId)
	PvPService:SetCarriedCount(player, #carried, reason)
	EquipmentService:ApplyMovement(player)
	updateBundle(player)
	-- Rarest first, e.g. "Epic,Rare,Common" (the client turns this into coloured dots).
	local rarities = {}
	for _, record in carried do
		table.insert(rarities, record.Rarity)
	end
	table.sort(rarities, function(a: string, b: string): boolean
		return rarityIndex(a) > rarityIndex(b)
	end)
	player:SetAttribute("CarriedCount", #carried)
	player:SetAttribute("CarriedRarities", table.concat(rarities, ","))
	player:SetAttribute("CarryingRarity", rarities[1]) -- rarest carried capsule, nil when empty
	player:SetAttribute("CarryCapacity", EquipmentService:GetCapacity(player))
	if #carried == 0 then
		lastCarrierPosition[player] = nil
	end
end

---------------------------------------------------------------------------------------------------
-- Pickup / drop / deposit
---------------------------------------------------------------------------------------------------

local PICKUP_MESSAGES = {
	NoSuchCapsule = "That capsule is gone.",
	NotInWorld = "Someone else grabbed it first!",
	PickupCooldown = "You just dropped this capsule.",
}

tryPickup = function(player: Player, id: string)
	if not PlayerDataService:GetData(player) then
		return
	end
	local character, _humanoid, root = getAliveCharacter(player)
	local part = parts[id]
	local record = ledger:get(id)
	if not character or not root or not part or not record then
		return
	end
	if (root.Position - part.Position).Magnitude > GameConfig.PickupDistance + GameConfig.DistanceTolerance then
		RemoteService:Reject(player, "Pickup", "too far")
		return
	end
	local canCollect, protectedFor = PvPService:CanCollectCapsule(player)
	if not canCollect then
		RemoteService:Notify(
			player,
			string.format("Exit protection: you can collect capsules in %d s.", math.ceil(protectedFor)),
			"Warning"
		)
		return
	end
	local reservation = reservations[id]
	if reservation and not WorldLogic.canPickupGuarded(reservation, player.UserId, now()) then
		local left = math.ceil(reservation.Until - now())
		RemoteService:Notify(player, string.format("Reserved for the guardian's fighters (%d s).", left), "Warning")
		return
	end
	local capacity = EquipmentService:GetCapacity(player)
	-- Authoritative state change (no yields between the checks above and this line)
	local ok, reason = ledger:tryPickup(id, player.UserId, now(), capacity)
	if not ok then
		if reason == "BackpackFull" then
			RemoteService:Notify(
				player,
				string.format("Backpack full (%d/%d). Deposit capsules in your lab first.", capacity, capacity),
				"Warning"
			)
		else
			RemoteService:Notify(player, PICKUP_MESSAGES[reason] or reason, "Warning")
		end
		return
	end
	destroyCapsuleVisual(id) -- carried capsules are shown as the bundle instead
	reservations[id] = nil -- once picked up it is an ordinary capsule (if dropped, anyone may take it)
	-- Picking something up means the spawn move is over: end the anti-teleport grace now, so the
	-- grace can never be used to teleport a freshly picked-up capsule home.
	checkGraceUntil[player] = nil
	if not lastCarrierPosition[player] then
		lastCarrierPosition[player] = root.Position
	end
	refreshCarry(player, "pickup")
	RemoteService:Notify(
		player,
		string.format(
			"Picked up a %s capsule (%d/%d). Bring it to your lab. Carriers can be attacked.",
			rarityName(record.Rarity),
			ledger:countCarried(player.UserId),
			capacity
		),
		"Info"
	)
end

-- Gives dropped capsules world parts again, spread in a circle around `from`.
local function placeDropped(records: { CapsuleLedger.CapsuleRecord }, from: Vector3?)
	for i, record in records do
		if not from then
			ledger:remove(record.Id)
		else
			local offset = Vector3.zero
			if #records > 1 then
				local angle = (i - 1) / #records * math.pi * 2
				offset = Vector3.new(math.cos(angle), 0, math.sin(angle)) * GameConfig.DropSpreadStuds
			end
			local landing = groundBelow(from + offset)
			createVisual(
				record.Id,
				record.Rarity,
				record.Tier,
				landing + Vector3.new(0, capsuleHeight(record.Rarity), 0)
			)
			if ZoneService:GetZoneAt(landing).Safe then
				relocate(record) -- never leave capsules lying in safe zones
			end
		end
	end
end

--[[
	Drops carried capsules. reason: "voluntary" | "death" | "disconnect" | "respawn" | "cheat"
	  voluntary -> the latest capsule only (with a short re-pickup cooldown)
	  death     -> chosen by PvPConfig.DeathCapsuleLoss (the rest stay carried)
	  others    -> everything
	`atPosition` overrides where they land (used by the anti-teleport check).
]]
local function dropCarried(player: Player, reason: string, atPosition: Vector3?)
	local userId = player.UserId
	if not ledger:isCarrying(userId) then
		return
	end
	-- Work out where to drop BEFORE the state change: prefer the server's view of the character.
	local from: Vector3? = atPosition
	if not from then
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			from = root.Position
		end
	end
	from = from or ZoneService:GetLastPosition(player)

	local t = now()
	local dropped: { CapsuleLedger.CapsuleRecord }
	if reason == "voluntary" then
		local one = ledger:drop(userId, t, GameConfig.VoluntaryDropPickupCooldown)
		dropped = if one then { one } else {}
	elseif reason == "death" then
		local ids = {}
		for _, record in ledger:getCarried(userId) do
			table.insert(ids, record.Id)
		end
		-- Normal policy, or the stricter one if nothing damaged the player recently (reset exploit).
		local policy =
			CapsuleLossPolicy.forDeath(PvPConfig.DeathCapsuleLoss :: any, PvPService:SecondsSinceDamage(player))
		local chosen = CapsuleLossPolicy.select(ids, policy, function(): number
			return rng:NextNumber()
		end)
		dropped = ledger:dropMany(userId, chosen, t, nil)
	else
		dropped = ledger:dropAll(userId, t, nil)
	end

	placeDropped(dropped, from)
	-- PvP: "drop" and "cheat" tag the player for 60 s when the LAST capsule is gone (PvPService).
	local pvpReason = if reason == "voluntary" then "drop" else reason
	if reason == "disconnect" then
		PvPService:SetCarriedCount(player, 0, pvpReason)
		destroyBundle(player)
		lastCarrierPosition[player] = nil
	else
		refreshCarry(player, pvpReason)
	end

	if reason == "death" and #dropped > 0 then
		local data = PlayerDataService:GetData(player)
		if data then
			data.Stats.CapsulesLost = (data.Stats.CapsulesLost or 0) + #dropped
		end
		local kept = ledger:countCarried(userId)
		RemoteService:Notify(
			player,
			if kept > 0
				then string.format("You dropped %d capsule(s) when you died. %d kept in your backpack.", #dropped, kept)
				else string.format("You dropped %d capsule(s) when you died!", #dropped),
			"Error"
		)
	elseif reason == "cheat" then
		RemoteService:Notify(player, "Capsules dropped: you moved too fast.", "Error")
	end
end

-- Deposits as many carried capsules as the lab storage allows (rarest first), in one step.
local function tryDeposit(player: Player, labIndex: number)
	local data = PlayerDataService:GetData(player)
	if not data then
		return
	end
	if BaseService:GetLabIndex(player) ~= labIndex then
		RemoteService:Notify(player, "This isn't your laboratory.", "Warning")
		return
	end
	local carried = ledger:getCarried(player.UserId)
	if #carried == 0 then
		RemoteService:Notify(player, "You aren't carrying any capsules.", "Info")
		return
	end
	local character, _humanoid, root = getAliveCharacter(player)
	local refs = MapService:GetLab(labIndex)
	if not character or not root or not refs then
		return
	end
	if
		(root.Position - refs.DepositPad.Position).Magnitude
		> GameConfig.DepositDistance + GameConfig.DistanceTolerance
	then
		RemoteService:Reject(player, "Deposit", "too far from pad")
		return
	end
	local zone = ZoneService:GetZone(player)
	if not zone or zone.LabIndex ~= labIndex then
		RemoteService:Reject(player, "Deposit", "not inside own lab")
		return
	end
	local storedCount = 0
	for _ in data.StoredCapsules do
		storedCount += 1
	end
	local storageLimit = LabLogic.getLimits(data, LabConfig).CapsuleStorage
	if storedCount >= storageLimit then
		RemoteService:Notify(player, "Capsule storage is full. Wait for your scientists to finish.", "Warning")
		return
	end

	-- Rarest first, so a nearly full storage keeps the most valuable capsules.
	table.sort(carried, function(a, b): boolean
		return rarityIndex(a.Rarity) > rarityIndex(b.Rarity)
	end)
	-- Atomic: ledger transition + saved-data insert per capsule, no yielding anywhere in this loop.
	local depositedNames = {}
	for _, carriedRecord in carried do
		if storedCount >= storageLimit then
			break
		end
		local ok, reason, record = ledger:tryDeposit(carriedRecord.Id, player.UserId)
		if not ok or not record then
			RemoteService:Reject(player, "Deposit", reason)
			break
		end
		data.StoredCapsules[record.Id] = {
			Id = record.Id,
			Rarity = record.Rarity,
			Tier = record.Tier,
			State = "STORED",
			StoredAt = os.time(),
		}
		storedCount += 1
		data.Stats.CapsulesDeposited = (data.Stats.CapsulesDeposited or 0) + 1
		table.insert(depositedNames, rarityName(record.Rarity))
	end
	if #depositedNames == 0 then
		return
	end

	refreshCarry(player, "deposit")
	PlayerDataService:MarkDirty(player)
	local left = ledger:countCarried(player.UserId)
	RemoteService:Notify(
		player,
		string.format("Stored %d capsule(s): %s.", #depositedNames, table.concat(depositedNames, ", ")),
		"Success"
	)
	if left > 0 then
		RemoteService:Notify(
			player,
			string.format("Storage full: %d capsule(s) still in your backpack.", left),
			"Warning"
		)
	end
end

---------------------------------------------------------------------------------------------------
-- Loops & lifecycle
---------------------------------------------------------------------------------------------------

-- Anti-teleport: a carrier may not move (horizontally) faster than their walk speed allows.
local CARRIER_CHECK_INTERVAL = 0.25
local function checkCarriers()
	local t = now()
	for userId, _ in ledger.carriedBy do
		local player = Players:GetPlayerByUserId(userId)
		if player then
			local _, humanoid, root = getAliveCharacter(player)
			local last = lastCarrierPosition[player]
			if humanoid and root then
				if not last or t < (checkGraceUntil[player] or 0) then
					lastCarrierPosition[player] = root.Position
				else
					local moved = ZoneMath.horizontalDistance(root.Position.X, root.Position.Z, last.X, last.Z)
					local allowed = humanoid.WalkSpeed * CARRIER_CHECK_INTERVAL * GameConfig.CarrierMaxSpeedTolerance
						+ GameConfig.CarrierSpeedSlackStuds
					if moved > allowed then
						warn(
							string.format(
								"[CapsuleService] %s moved %.1f studs in %.2f s while carrying (allowed %.1f)",
								player.Name,
								moved,
								CARRIER_CHECK_INTERVAL,
								allowed
							)
						)
						dropCarried(player, "cheat", last)
					else
						lastCarrierPosition[player] = root.Position
					end
				end
			end
		end
	end
end

local function despawnOldDrops()
	local t = now()
	local expired = {}
	for id, record in ledger.records do
		if
			record.State == "WORLD"
			and record.Dropped
			and record.DroppedAt
			and t - record.DroppedAt > GameConfig.DroppedCapsuleDespawnSeconds
		then
			table.insert(expired, id)
		end
	end
	for _, id in expired do
		if ledger:remove(id) then
			destroyCapsuleVisual(id)
		end
	end
	for id, reservation in reservations do
		if t >= reservation.Until or not ledger:get(id) then
			reservations[id] = nil -- expired: the capsule is an ordinary dropped capsule now
		end
	end
end

local function hookCharacter(player: Player, character: Model)
	local old = characterCleaners[player]
	if old then
		old:Clean()
	end
	local cleaner = Cleaner.new()
	characterCleaners[player] = cleaner
	diedCharacters[player] = nil
	-- The respawn moves the character (hub -> own lab): restart the anti-teleport baseline.
	lastCarrierPosition[player] = nil
	checkGraceUntil[player] = now() + SPAWN_GRACE_SECONDS
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid and humanoid:IsA("Humanoid") then
		cleaner:Add(humanoid.Died:Connect(function()
			diedCharacters[player] = character
			dropCarried(player, "death")
		end))
	end
	-- Capsules kept through a death are still carried: show the bundle on the new character.
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if root and player.Character == character and ledger:isCarrying(player.UserId) then
		refreshCarry(player, "respawn")
	end
end

function CapsuleService:Init()
	raycastParams.FilterType = Enum.RaycastFilterType.Exclude
end

function CapsuleService:Start()
	capsuleFolder = MapService:GetRefs().RuntimeFolders.Capsules
	-- Character hooks (death drops)
	PlayerDataService.PlayerReady:Connect(function(player: Player)
		local cleaner = Cleaner.new()
		cleaner:Add(player.CharacterAdded:Connect(function(character)
			hookCharacter(player, character)
		end))
		cleaner:Add(player.CharacterRemoving:Connect(function(character)
			destroyBundle(player)
			if diedCharacters[player] == character then
				-- Normal respawn after a death: the death policy already ran, kept capsules stay.
				diedCharacters[player] = nil
				return
			end
			dropCarried(player, "respawn")
		end))
		playerCleaners[player] = cleaner
	end)
	local function onLeaving(player: Player)
		dropCarried(player, "disconnect")
		for _, map in { playerCleaners, characterCleaners } do
			local cleaner = map[player]
			if cleaner then
				cleaner:Clean()
				map[player] = nil
			end
		end
		destroyBundle(player)
		lastCarrierPosition[player] = nil
		checkGraceUntil[player] = nil
		diedCharacters[player] = nil
	end
	PlayerDataService.PlayerLeaving:Connect(onLeaving)
	Players.PlayerRemoving:Connect(onLeaving) -- safety net (no-op if already dropped)

	-- A new backpack changes capacity: keep the HUD attribute current.
	EquipmentService.LoadoutChanged:Connect(function(player: Player)
		player:SetAttribute("CarryCapacity", EquipmentService:GetCapacity(player))
	end)

	-- Deposit pads
	for _, lab in MapService:GetRefs().Labs do
		lab.DepositPrompt.Triggered:Connect(function(player: Player)
			tryDeposit(player, lab.Index)
		end)
	end

	RemoteService:OnEvent("DropCapsule", function(player: Player)
		if not ledger:isCarrying(player.UserId) then
			return
		end
		if not getAliveCharacter(player) then
			return
		end
		if ZoneService:IsInSafeZone(player) then
			RemoteService:Notify(player, "You can't drop capsules in safe zones. Deposit them in your lab.", "Warning")
			return
		end
		dropCarried(player, "voluntary")
	end)

	-- Natural spawning: one loop per region pool (+ the cave), only in implemented tiers.
	local pools: { Pool } = {}
	for _, setup in WorldConfig.CapsuleRegions do
		table.insert(pools, {
			Tier = setup.Tier,
			Region = setup.Region,
			Cave = false,
			MaxAlive = setup.MaxAlive,
			Interval = setup.Interval,
		})
	end
	table.insert(pools, {
		Tier = 1,
		Region = nil,
		Cave = true,
		MaxAlive = CaveConfig.CapsuleMaxAlive,
		Interval = CaveConfig.CapsuleInterval,
	})
	for _, pool in pools do
		local tierInfo = BiomeConfig.Tiers[pool.Tier]
		if tierInfo and tierInfo.Implemented then
			task.spawn(function()
				-- Fill the pool quickly at server start, then spawn at the normal rate
				for _ = 1, pool.MaxAlive do
					spawnNatural(pool)
				end
				while true do
					task.wait(pool.Interval)
					if aliveInPool(pool) < pool.MaxAlive and ledger:countWorld() < MAX_WORLD_CAPSULES then
						spawnNatural(pool)
					end
				end
			end)
		end
	end

	task.spawn(function()
		while true do
			task.wait(CARRIER_CHECK_INTERVAL)
			checkCarriers()
		end
	end)
	task.spawn(function()
		while true do
			task.wait(5)
			despawnOldDrops()
		end
	end)
end

function CapsuleService:IsCarrying(player: Player): boolean
	return ledger:isCarrying(player.UserId)
end

function CapsuleService:GetCarriedCount(player: Player): number
	return ledger:countCarried(player.UserId)
end

return CapsuleService
