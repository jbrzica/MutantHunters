--!strict
--[[
	CombatService
	=============
	Health, weapons, damage, death and respawning. Everything is SERVER-AUTHORITATIVE:

	  Client sends:  Attack(weaponId, aimDirection)     <- only "which weapon" and "where I'm aiming"
	  Server checks: data loaded, alive, weapon owned AND equipped, cooldown, not in a safe zone
	  Server finds the target itself (melee: area in front + line of sight; ranged: raycast from the
	  server's copy of the character), calculates damage from config and applies it to ENEMIES ONLY.

	The open world is PvE only: a hit that finds another player's character does nothing (no
	friendly fire, no player damage). Player-vs-player only exists in the ranked arena, which is a
	turn-based mutant battle and does not use this service.

	Damage never comes from the client. Players never lose equipment, mutants or progression on
	death (only carried capsules, handled by CapsuleService).

	ENCHANTMENTS (v0.2, from the EQUIPPED backpack only, see Util/Loadout):
	  Vitality = +max health, Plating = extra damage reduction, Hunter = +damage vs enemies (never
	  vs players), Regeneration = health per second anywhere,
	  Swiftness = walk speed (applied by EquipmentService:ApplyMovement).

	Signals: EnemyDamaged(enemyModel, attacker: Player, amount)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatConfig = require(Shared.Config.CombatConfig)
local CombatMath = require(Shared.Logic.CombatMath)
local Signal = require(Shared.Util.Signal)
local Validate = require(Shared.Util.Validate)
local Cleaner = require(Shared.Util.Cleaner)

local Loadout = require(script.Parent.Parent.Util.Loadout)
local Boosts = require(script.Parent.Parent.Util.Boosts)
local PlayerDataService = require(script.Parent.PlayerDataService)
local RemoteService = require(script.Parent.RemoteService)
local ZoneService = require(script.Parent.ZoneService)
local ProgressionService = require(script.Parent.ProgressionService)
local CombatStateService = require(script.Parent.CombatStateService)
local EquipmentService = require(script.Parent.EquipmentService)
local ModelFactory = require(script.Parent.Parent.World.ModelFactory)

local CombatService = {}

CombatService.EnemyDamaged = Signal.new()

local lastAttack: { [Player]: { [string]: number } } = {}
-- Shared gate across ALL weapons: after any attack, no weapon may fire until the cooldown of the
-- weapon just used has passed. Stops alternating weapons to beat per-weapon cooldowns.
local lastAnyAttack: { [Player]: { Time: number, Cooldown: number } } = {}
local characterCleaners: { [Player]: Cleaner.Cleaner } = {}

local function getAlive(player: Player): (Model?, Humanoid?, BasePart?)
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

-- Recalculates max health from level + armor + Vitality enchantment. fullHeal = true sets health to max.
--[[
	Puts the two equipped weapons (melee + ranged slot) in the player's Backpack, replacing any weapon
	tools already there or held. Called on spawn and after an equip change (InventoryService, only in
	safe zones and never in combat).
]]
function CombatService:GiveWeaponTools(player: Player)
	local data = PlayerDataService:GetData(player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not data or not backpack then
		return
	end
	local containers: { Instance } = { backpack }
	if player.Character then
		table.insert(containers, player.Character)
	end
	for _, container in containers do
		for _, child in container:GetChildren() do
			if child:IsA("Tool") and child:GetAttribute("WeaponId") then
				child:Destroy()
			end
		end
	end
	for _, weaponId in { data.Equipment.EquippedMelee, data.Equipment.EquippedRanged } do
		if CombatConfig.Weapons[weaponId] and data.Equipment.WeaponLevels[weaponId] then
			ModelFactory.createWeaponTool(weaponId).Parent = backpack
		end
	end
end

function CombatService:RefreshMaxHealth(player: Player, fullHeal: boolean)
	local data = PlayerDataService:GetData(player)
	local _, humanoid = getAlive(player)
	if not data or not humanoid then
		return
	end
	local newMax = Loadout.maxHealth(data)
	local ratio = if humanoid.MaxHealth > 0 then humanoid.Health / humanoid.MaxHealth else 1
	humanoid.MaxHealth = newMax
	humanoid.Health = if fullHeal then newMax else math.clamp(ratio * newMax, 1, newMax)
end

--[[
	Damages a player (armor applied) from an ENEMY or the environment. There is no player attacker:
	players never damage each other in the open world. Players in safe zones (hub + all labs) take
	no damage at all. Returns the damage actually dealt.
]]
function CombatService:DamagePlayer(victim: Player, amount: number): number
	local data = PlayerDataService:GetData(victim)
	local _, humanoid = getAlive(victim)
	if not data or not humanoid or not Validate.finiteNumber(amount) or amount <= 0 then
		return 0
	end
	if ZoneService:IsInSafeZone(victim) then
		return 0
	end
	-- Plating enchantment + Shell Tonic boost (both capped inside CombatMath.totalReduction)
	local bonusReduction = Loadout.bonuses(data).Armor + Boosts.get(victim, "Defense")
	-- Deployed tank mutants absorb part of the hit (CompanionService sets this server-side attribute).
	local guard = victim:GetAttribute("CompanionGuard")
	if type(guard) == "number" and guard > 0 then
		amount *= 1 - math.clamp(guard, 0, 0.5)
	end
	local dealt = CombatMath.damageAfterArmor(amount, data.Equipment.EquippedArmor, CombatConfig, bonusReduction)
	humanoid.Health = math.max(0, humanoid.Health - dealt)
	CombatStateService:NoteDamageTaken(victim)
	CombatStateService:TagCombat(victim)
	return dealt
end

--[[
	Damages an ENEMY (never a player) on behalf of `attacker` and credits them (EnemyDamaged).
	Used by weapon hits and by the mutant team (CompanionService). Returns the damage dealt.
]]
function CombatService:DamageEnemy(model: Model, attacker: Player, amount: number): number
	if not Validate.finiteNumber(amount) or amount <= 0 then
		return 0
	end
	if not CollectionService:HasTag(model, ModelFactory.Tags.Enemy) or Players:GetPlayerFromCharacter(model) then
		return 0
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return 0
	end
	-- Boss shields / recovery windows: EnemyService sets this server-only attribute (0..2).
	local taken = model:GetAttribute("DamageTaken")
	if type(taken) == "number" then
		amount *= math.clamp(taken, 0, 2)
		if amount <= 0 then
			return 0
		end
	end
	local dealt = math.min(humanoid.Health, amount)
	humanoid.Health = math.max(0, humanoid.Health - amount)
	CombatStateService:TagCombat(attacker)
	CombatService.EnemyDamaged:Fire(model, attacker, dealt)
	return dealt
end

---------------------------------------------------------------------------------------------------
-- Target finding (all on the server)
---------------------------------------------------------------------------------------------------

local function humanoidModelOf(part: BasePart): (Model?, Humanoid?)
	local model = part:FindFirstAncestorOfClass("Model")
	while model do
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if humanoid then
			return model, humanoid
		end
		model = model:FindFirstAncestorOfClass("Model")
	end
	return nil, nil
end

local function rootOf(model: Model): BasePart?
	local root = model:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return model.PrimaryPart
end

local function excludeList(attackerCharacter: Model): { Instance }
	local list: { Instance } = { attackerCharacter }
	local capsules = workspace:FindFirstChild("Capsules")
	if capsules then
		table.insert(list, capsules)
	end
	return list
end

local function hasLineOfSight(from: Vector3, to: Vector3, targetModel: Model, attackerCharacter: Model): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = excludeList(attackerCharacter)
	local result = workspace:Raycast(from, to - from, params)
	return result == nil or result.Instance:IsDescendantOf(targetModel)
end

local function findMeleeTarget(character: Model, root: BasePart, aim: Vector3, range: number): (Model?, Humanoid?)
	local flat = Vector3.new(aim.X, 0, aim.Z)
	local look = if flat.Magnitude > 0.1 then flat.Unit else root.CFrame.LookVector
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = excludeList(character)
	local center = root.Position + look * (range / 2)
	local nearby = workspace:GetPartBoundsInRadius(center, range / 2 + 4, params)
	local best: Model?, bestHumanoid: Humanoid?, bestDistance = nil, nil, math.huge
	local seen: { [Model]: boolean } = {}
	for _, part in nearby do
		local model, humanoid = humanoidModelOf(part)
		if model and humanoid and not seen[model] and humanoid.Health > 0 then
			seen[model] = true
			local targetRoot = rootOf(model)
			if targetRoot then
				local offset = targetRoot.Position - root.Position
				local flatOffset = Vector3.new(offset.X, 0, offset.Z)
				local radius = math.max(targetRoot.Size.X, targetRoot.Size.Z) / 2
				local distance = flatOffset.Magnitude - radius
				local facing = if flatOffset.Magnitude > 0.01 then look:Dot(flatOffset.Unit) else 1
				if distance <= range and facing >= CombatConfig.MeleeAngleDot and distance < bestDistance then
					if hasLineOfSight(root.Position, targetRoot.Position, model, character) then
						best, bestHumanoid, bestDistance = model, humanoid, distance
					end
				end
			end
		end
	end
	return best, bestHumanoid
end

local function findRangedTarget(
	character: Model,
	root: BasePart,
	aim: Vector3,
	range: number
): (Model?, Humanoid?, Vector3)
	local head = character:FindFirstChild("Head")
	local origin = if head and head:IsA("BasePart") then head.Position else root.Position + Vector3.new(0, 1.5, 0)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = excludeList(character)
	local result = workspace:Raycast(origin, aim * range, params)
	if not result then
		return nil, nil, origin + aim * range
	end
	local model, humanoid = humanoidModelOf(result.Instance)
	return model, humanoid, result.Position
end

---------------------------------------------------------------------------------------------------
-- Attack request
---------------------------------------------------------------------------------------------------

local function onAttack(player: Player, weaponId: any, aimInput: any)
	local data = PlayerDataService:GetData(player)
	if not data then
		return
	end
	if not Validate.key(weaponId, CombatConfig.Weapons) then
		RemoteService:Reject(player, "Attack", "bad weapon id")
		return
	end
	local aim = Validate.direction(aimInput)
	if not aim then
		RemoteService:Reject(player, "Attack", "bad aim")
		return
	end
	local weaponLevel = data.Equipment.WeaponLevels[weaponId]
	if not weaponLevel then
		RemoteService:Reject(player, "Attack", "weapon not owned")
		return
	end
	if weaponId ~= data.Equipment.EquippedMelee and weaponId ~= data.Equipment.EquippedRanged then
		RemoteService:Reject(player, "Attack", "weapon not in a slot")
		return
	end
	local character, _humanoid, root = getAlive(player)
	if not character or not root then
		return
	end
	local tool = character:FindFirstChildOfClass("Tool")
	if not tool or tool:GetAttribute("WeaponId") ~= weaponId then
		RemoteService:Reject(player, "Attack", "weapon not equipped")
		return
	end
	local weapon = CombatConfig.Weapons[weaponId]
	local cooldowns = lastAttack[player]
	if not cooldowns then
		cooldowns = {}
		lastAttack[player] = cooldowns
	end
	local t = os.clock()
	if t - (cooldowns[weaponId] or 0) < weapon.Cooldown * CombatConfig.AttackTolerance then
		return -- too fast (spam or auto-clicker)
	end
	local previous = lastAnyAttack[player]
	if previous and t - previous.Time < previous.Cooldown * CombatConfig.AttackTolerance then
		return -- switching weapons does not skip the previous weapon's cooldown
	end
	cooldowns[weaponId] = t
	lastAnyAttack[player] = { Time = t, Cooldown = weapon.Cooldown }
	if ZoneService:IsInSafeZone(player) then
		return -- nothing to hit in safe zones
	end

	local damage = CombatMath.weaponDamage(weaponId, weaponLevel, CombatConfig)
	local model: Model?, targetHumanoid: Humanoid?, hitPosition: Vector3
	if weapon.Kind == "Melee" then
		model, targetHumanoid = findMeleeTarget(character, root, aim, weapon.Range)
		hitPosition = if model and rootOf(model)
			then (rootOf(model) :: BasePart).Position
			else root.Position + aim * weapon.Range
	else
		model, targetHumanoid, hitPosition = findRangedTarget(character, root, aim, weapon.Range)
	end
	RemoteService:FireAll("HitEffect", root.Position, hitPosition, weapon.Kind, model ~= nil)

	if not model or not targetHumanoid or targetHumanoid.Health <= 0 then
		return
	end
	if Players:GetPlayerFromCharacter(model) then
		return -- PvE only: other hunters are never damaged
	end
	if CollectionService:HasTag(model, ModelFactory.Tags.Enemy) then
		-- Hunter enchantment + Adrenal Shot boost
		local pveDamage = damage * (1 + Loadout.bonuses(data).PvEDamage + Boosts.get(player, "Damage"))
		local boost = player:GetAttribute("CompanionBoost") -- deployed support mutants (server attribute)
		if type(boost) == "number" and boost > 0 then
			pveDamage *= 1 + math.clamp(boost, 0, 0.5)
		end
		CombatService:DamageEnemy(model, player, pveDamage)
	end
end

---------------------------------------------------------------------------------------------------
-- Characters, death and respawn
---------------------------------------------------------------------------------------------------

local function onDied(player: Player)
	local data = PlayerDataService:GetData(player)
	if data then
		data.Stats.Deaths = (data.Stats.Deaths or 0) + 1
	end
	RemoteService:Notify(player, "You were defeated. Your gear, mutants and coins are safe.", "Error")
	task.delay(CombatConfig.RespawnSeconds, function()
		if player.Parent == Players and PlayerDataService:GetData(player) then
			player:LoadCharacterAsync()
		end
	end)
end

local function setupCharacter(player: Player, character: Model)
	local old = characterCleaners[player]
	if old then
		old:Clean()
	end
	local cleaner = Cleaner.new()
	characterCleaners[player] = cleaner
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid or not humanoid:IsA("Humanoid") then
		return
	end
	EquipmentService:ApplyMovement(player) -- base speed + Swiftness + carry slowdown
	CombatService:RefreshMaxHealth(player, true)
	-- Give owned weapons (the Backpack is emptied on every respawn)
	local data = PlayerDataService:GetData(player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if data and backpack then
		CombatService:GiveWeaponTools(player)
	end
	cleaner:Add(humanoid.Died:Connect(function()
		onDied(player)
	end))
end

function CombatService:Start()
	local playerCleaners: { [Player]: RBXScriptConnection } = {}
	PlayerDataService.PlayerReady:Connect(function(player: Player)
		playerCleaners[player] = player.CharacterAdded:Connect(function(character)
			setupCharacter(player, character)
		end)
	end)
	local function cleanup(player: Player)
		local connection = playerCleaners[player]
		if connection then
			connection:Disconnect()
			playerCleaners[player] = nil
		end
		local cleaner = characterCleaners[player]
		if cleaner then
			cleaner:Clean()
			characterCleaners[player] = nil
		end
		lastAttack[player] = nil
		lastAnyAttack[player] = nil
	end
	PlayerDataService.PlayerLeaving:Connect(cleanup)
	Players.PlayerRemoving:Connect(cleanup)

	ProgressionService.LevelChanged:Connect(function(player: Player)
		CombatService:RefreshMaxHealth(player, false)
	end)
	-- New backpack or enchantment: Vitality may have changed max health.
	EquipmentService.LoadoutChanged:Connect(function(player: Player)
		CombatService:RefreshMaxHealth(player, false)
	end)

	RemoteService:OnEvent("Attack", onAttack)

	-- Regeneration, once per second:
	--   safe-zone regen: only in safe zones and only when out of combat (unchanged from v0.1)
	--   Regeneration enchantment: anywhere
	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in PlayerDataService:GetReadyPlayers() do
				local _, humanoid = getAlive(player)
				local data = PlayerDataService:GetData(player)
				if humanoid and data and humanoid.Health < humanoid.MaxHealth then
					local heal = 0
					if ZoneService:IsInSafeZone(player) and not CombatStateService:IsInCombat(player) then
						heal += CombatConfig.SafeZoneRegenPerSecond
					end
					local enchantRegen = Loadout.bonuses(data).HealthRegen
					if enchantRegen > 0 then
						heal += enchantRegen
					end
					if heal > 0 then
						humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + heal)
					end
				end
			end
		end
	end)
end

return CombatService
