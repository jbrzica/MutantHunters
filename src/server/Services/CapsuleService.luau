--!strict
--[[
	CapsuleService
	==============
	Everything about capsules in the WORLD and being CARRIED. The authoritative state lives in a
	CapsuleLedger (Shared/Logic/CapsuleLedger.luau); this service adds the Roblox side: parts,
	prompts, welding to the carrier, distance checks and anti-cheat.

	  WORLD ──pickup──▶ CARRIED ──deposit (own lab pad)──▶ STORED (now in saved data)
	    ▲                  │
	    └──────drop────────┘  voluntary drop (not in safe zones), death, disconnect, teleport cheat

	SECURITY CHECKS ON EVERY ACTION
	  - Player data loaded, character alive.
	  - Distance from the server's view of the character (pickup / deposit pad).
	  - Exit protection blocks pickup (PvPService).
	  - Deposit only on YOUR OWN lab's pad, while standing inside your lab.
	  - Ledger state checks + no yielding between "check" and "assign" = no duplication.
	  - Carriers that move faster than possible (teleport exploits) drop the capsule where they were.

	DISCONNECTS: a carried capsule drops where the player was (or returns to a spawn point if that
	spot is a safe zone). It is never saved, so logging out is never a risk-free extraction.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local RarityConfig = require(Shared.Config.RarityConfig)
local BiomeConfig = require(Shared.Config.BiomeConfig)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local CombatConfig = require(Shared.Config.CombatConfig)
local CapsuleLedger = require(Shared.Logic.CapsuleLedger)
local WeightedRandom = require(Shared.Logic.WeightedRandom)
local ZoneMath = require(Shared.Logic.ZoneMath)
local Cleaner = require(Shared.Util.Cleaner)

local PlayerDataService = require(script.Parent.PlayerDataService)
local RemoteService = require(script.Parent.RemoteService)
local MapService = require(script.Parent.MapService)
local ZoneService = require(script.Parent.ZoneService)
local BaseService = require(script.Parent.BaseService)
local PvPService = require(script.Parent.PvPService)
local ModelFactory = require(script.Parent.Parent.World.ModelFactory)

local CapsuleService = {}

local MAX_WORLD_CAPSULES = 80 -- hard cap including drops (protects performance)

local ledger = CapsuleLedger.new(GameConfig.MaxCarriedCapsules)
local parts: { [string]: BasePart } = {}
local welds: { [string]: WeldConstraint } = {}
local playerCleaners: { [Player]: Cleaner.Cleaner } = {} -- live as long as the player
local characterCleaners: { [Player]: Cleaner.Cleaner } = {} -- reset on every respawn
local lastCarrierPosition: { [Player]: Vector3 } = {}
local rng = Random.new()
local capsuleFolder: Folder
local rarityWeights: { [string]: number } = {}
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

local function setCarrySpeed(player: Player, carrying: boolean)
	local _, humanoid = getAliveCharacter(player)
	if humanoid then
		humanoid.WalkSpeed = CombatConfig.BaseWalkSpeed * (if carrying then GameConfig.CarryWalkSpeedMultiplier else 1)
	end
end

local function destroyCapsuleVisual(id: string)
	local weld = welds[id]
	if weld then
		weld:Destroy()
		welds[id] = nil
	end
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

local function rollRarity(luck: number): string
	local weights = WeightedRandom.applyLuck(RarityConfig.Order, rarityWeights, luck, RarityConfig.LuckExponentPerStep)
	return WeightedRandom.pick(RarityConfig.Order, weights, rng:NextNumber()) or "Common"
end

local function freeSpawnPoints(tier: number): { any }
	local list = {}
	for _, sp in MapService:GetRefs().CapsuleSpawns do
		if sp.Tier == tier and not ledger:isSpawnPointOccupied(sp.Index) then
			table.insert(list, sp)
		end
	end
	return list
end

local function spawnNatural(tier: number)
	local free = freeSpawnPoints(tier)
	local sp = WeightedRandom.pickFromArray(free, rng:NextNumber())
	if not sp then
		return
	end
	local rarity = rollRarity(sp.Luck)
	local id = HttpService:GenerateGUID(false)
	local record = ledger:create(id, rarity, tier, now(), sp.Index)
	if record then
		createVisual(id, rarity, tier, sp.Position + Vector3.new(0, capsuleHeight(rarity), 0))
	end
end

-- Spawns a capsule at a position (enemy / boss drops). Dropped capsules despawn after a while.
function CapsuleService:SpawnDrop(position: Vector3, tier: number, luck: number): string?
	if ledger:countWorld() >= MAX_WORLD_CAPSULES then
		return nil
	end
	local rarity = rollRarity(luck)
	local id = HttpService:GenerateGUID(false)
	local record = ledger:create(id, rarity, tier, now(), nil)
	if not record then
		return nil
	end
	record.Dropped = true
	record.DroppedAt = now()
	local ground = groundBelow(position)
	createVisual(id, rarity, tier, ground + Vector3.new(0, capsuleHeight(rarity), 0))
	return id
end

-- Moves a WORLD capsule back to a free natural spawn point (used when it lands in a safe zone).
local function relocate(record: CapsuleLedger.CapsuleRecord)
	local part = parts[record.Id]
	local sp = WeightedRandom.pickFromArray(freeSpawnPoints(record.Tier), rng:NextNumber())
		or WeightedRandom.pickFromArray(MapService:GetRefs().CapsuleSpawns, rng:NextNumber())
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
-- Pickup / drop / deposit
---------------------------------------------------------------------------------------------------

local PICKUP_MESSAGES = {
	NoSuchCapsule = "That capsule is gone.",
	NotInWorld = "Someone else grabbed it first!",
	AlreadyCarrying = "You can only carry one capsule. Deposit it in your lab first.",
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
	-- Authoritative state change (no yields between the checks above and this line)
	local ok, reason = ledger:tryPickup(id, player.UserId, now())
	if not ok then
		RemoteService:Notify(player, PICKUP_MESSAGES[reason] or reason, "Warning")
		return
	end
	-- Attach the capsule above the carrier's head
	local prompt = part:FindFirstChildOfClass("ProximityPrompt")
	if prompt then
		prompt.Enabled = false
	end
	part.Anchored = false
	part.CanCollide = false
	part.Massless = true
	part.CFrame = root.CFrame * CFrame.new(0, 4, 0)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = part
	weld.Parent = part
	welds[id] = weld

	lastCarrierPosition[player] = root.Position
	PvPService:SetCarrying(player, true)
	setCarrySpeed(player, true)
	player:SetAttribute("CarryingRarity", record.Rarity)
	RemoteService:Notify(
		player,
		string.format(
			"Carrying a %s capsule! Bring it to your lab. Carriers can be attacked.",
			rarityName(record.Rarity)
		),
		"Info"
	)
end

--[[
	Drops whatever the player carries. reason: "voluntary" | "death" | "disconnect" | "respawn" | "cheat"
	`atPosition` overrides where it lands (used by the anti-teleport check).
]]
local function dropCarried(player: Player, reason: string, atPosition: Vector3?)
	local cooldown = if reason == "voluntary" then GameConfig.VoluntaryDropPickupCooldown else nil
	local record = ledger:drop(player.UserId, now(), cooldown)
	if not record then
		return
	end
	local id = record.Id
	local part = parts[id]
	local weld = welds[id]

	-- Work out where to drop BEFORE removing the weld: if the carrier's root still exists, use it.
	local from: Vector3? = atPosition
	if not from and weld and weld.Part0 and weld.Part0.Parent then
		from = weld.Part0.Position
	end
	from = from or ZoneService:GetLastPosition(player) or (if part then part.Position else nil)

	if weld then
		weld:Destroy()
		welds[id] = nil
	end
	PvPService:SetCarrying(player, false)
	lastCarrierPosition[player] = nil
	player:SetAttribute("CarryingRarity", nil)
	if reason ~= "death" and reason ~= "disconnect" then
		setCarrySpeed(player, false)
	end
	if not from then
		ledger:remove(id)
		destroyCapsuleVisual(id)
		return
	end

	local landing = groundBelow(from)
	local position = landing + Vector3.new(0, capsuleHeight(record.Rarity), 0)
	if not part or part.Parent == nil then
		-- The part was destroyed (e.g. fell out of the world with a removed character): rebuild it.
		parts[id] = nil
		createVisual(id, record.Rarity, record.Tier, position)
	else
		part.Anchored = true
		part.Massless = false
		part.CFrame = CFrame.new(position)
		local prompt = part:FindFirstChildOfClass("ProximityPrompt")
		if prompt then
			prompt.Enabled = true
		end
	end
	if ZoneService:GetZoneAt(landing).Safe then
		relocate(record) -- never leave capsules lying in safe zones
	end

	if reason == "death" then
		local data = PlayerDataService:GetData(player)
		if data then
			data.Stats.CapsulesLost = (data.Stats.CapsulesLost or 0) + 1
		end
		RemoteService:Notify(player, "You dropped your capsule when you died!", "Error")
	elseif reason == "cheat" then
		RemoteService:Notify(player, "Capsule dropped: you moved too fast.", "Error")
	end
end

local function tryDeposit(player: Player, labIndex: number)
	local data = PlayerDataService:GetData(player)
	if not data then
		return
	end
	if BaseService:GetLabIndex(player) ~= labIndex then
		RemoteService:Notify(player, "This isn't your laboratory.", "Warning")
		return
	end
	local carried = ledger:getCarriedBy(player.UserId)
	if not carried then
		RemoteService:Notify(player, "You aren't carrying a capsule.", "Info")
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
	if storedCount >= EconomyConfig.MaxStoredCapsules then
		RemoteService:Notify(player, "Capsule storage is full. Wait for your scientists to finish.", "Warning")
		return
	end

	-- Atomic: ledger transition + saved-data insert, no yielding in between.
	local ok, reason, record = ledger:tryDeposit(carried.Id, player.UserId)
	if not ok or not record then
		RemoteService:Reject(player, "Deposit", reason)
		return
	end
	data.StoredCapsules[record.Id] = {
		Id = record.Id,
		Rarity = record.Rarity,
		Tier = record.Tier,
		State = "STORED",
		StoredAt = os.time(),
	}
	data.Stats.CapsulesDeposited = (data.Stats.CapsulesDeposited or 0) + 1

	destroyCapsuleVisual(record.Id)
	PvPService:SetCarrying(player, false)
	lastCarrierPosition[player] = nil
	setCarrySpeed(player, false)
	player:SetAttribute("CarryingRarity", nil)
	PlayerDataService:MarkDirty(player)
	RemoteService:Notify(
		player,
		string.format("%s capsule stored! Your scientists will research it.", rarityName(record.Rarity)),
		"Success"
	)
end

---------------------------------------------------------------------------------------------------
-- Loops & lifecycle
---------------------------------------------------------------------------------------------------

-- Anti-teleport: a carrier may not move (horizontally) faster than their walk speed allows.
local CARRIER_CHECK_INTERVAL = 0.25
local function checkCarriers()
	for userId, _ in ledger.carriedBy do
		local player = Players:GetPlayerByUserId(userId)
		if player then
			local _, humanoid, root = getAliveCharacter(player)
			local last = lastCarrierPosition[player]
			if humanoid and root and last then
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
end

local function hookCharacter(player: Player, character: Model)
	local old = characterCleaners[player]
	if old then
		old:Clean()
	end
	local cleaner = Cleaner.new()
	characterCleaners[player] = cleaner
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid and humanoid:IsA("Humanoid") then
		cleaner:Add(humanoid.Died:Connect(function()
			dropCarried(player, "death")
		end))
	end
end

function CapsuleService:Init()
	capsuleFolder = Instance.new("Folder")
	capsuleFolder.Name = "Capsules"
	capsuleFolder.Parent = workspace
	raycastParams.FilterType = Enum.RaycastFilterType.Exclude
	for id, info in RarityConfig.Rarities do
		rarityWeights[id] = info.Weight
	end
end

function CapsuleService:Start()
	-- Character hooks (death drops)
	PlayerDataService.PlayerReady:Connect(function(player: Player)
		local cleaner = Cleaner.new()
		cleaner:Add(player.CharacterAdded:Connect(function(character)
			hookCharacter(player, character)
		end))
		cleaner:Add(player.CharacterRemoving:Connect(function()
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
		lastCarrierPosition[player] = nil
	end
	PlayerDataService.PlayerLeaving:Connect(onLeaving)
	Players.PlayerRemoving:Connect(onLeaving) -- safety net (no-op if already dropped)

	-- Deposit pads
	for _, lab in MapService:GetRefs().Labs do
		lab.DepositPrompt.Triggered:Connect(function(player: Player)
			tryDeposit(player, lab.Index)
		end)
	end

	RemoteService:OnEvent("DropCapsule", function(player: Player)
		if not ledger:getCarriedBy(player.UserId) then
			return
		end
		if ZoneService:IsInSafeZone(player) then
			RemoteService:Notify(player, "You can't drop capsules in safe zones. Deposit it in your lab.", "Warning")
			return
		end
		dropCarried(player, "voluntary")
	end)

	-- Natural spawning per implemented tier
	for tier, info in BiomeConfig.Tiers do
		if info.Implemented then
			task.spawn(function()
				-- Fill the forest quickly at server start, then spawn at the normal rate
				for _ = 1, info.MaxWorldCapsules do
					spawnNatural(tier)
				end
				while true do
					task.wait(info.CapsuleSpawnInterval)
					if ledger:countWorld(tier) < info.MaxWorldCapsules and ledger:countWorld() < MAX_WORLD_CAPSULES then
						spawnNatural(tier)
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
	return ledger:getCarriedBy(player.UserId) ~= nil
end

return CapsuleService
