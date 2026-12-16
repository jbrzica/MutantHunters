--!strict
--[[
	EnemyService
	============
	NPC enemies and bosses.

	  - Enemies spawn at the tier's enemy spawn points and respawn after RespawnSeconds.
	  - ONE loop updates every enemy every 0.3 s (cheap: no thread per enemy).
	  - Enemies chase players inside their tier zone, but never leave their leash range and never
	    enter safe zones.
	  - Kill credit goes to the player who dealt the most damage (damage is recorded by CombatService).
	  - Rewards: XP, coins, loot items, and a chance to drop a capsule (which anyone can pick up).
	  - Boss: telegraphed area "slam" (red circle, then damage). Every player who dealt at least
	    ParticipationFraction of its health gets rewards and the "boss defeated" progression flag.
	    Damaging the boss keeps you in combat a little longer (CombatStateService boss tag).
	  - NPC physics is owned by the server (SetNetworkOwner(nil)), so clients can't move them.

	WORLD v0.3
	  - Every enemy comes from a MARKER (enemy spawn / guardian / boss arena, see MapBuilder), in the
	    generated greybox and in an authored map alike.
	  - Regular enemies are scaled ONCE at spawn for their difficulty region (WorldLogic.scaleEnemy).
	    Guardians and bosses are tuned by hand (RegionScaling = false).
	  - AI only runs for enemies with a player within WorldConfig.EnemyActivationRange (idle caves
	    cost almost nothing).
	  - Bosses and guardians RESET (full health, damage forgotten) after BossResetSeconds without a
	    valid target, so nobody can chip them down over many visits.
	  - Bosses with Phase2At enrage below that health share: faster slams, more damage.
	  - Only bosses with Progression = true count for tier unlocks (the Rot King). Mini-bosses and
	    the cave boss are optional content.
	  - A guardian drops ONE guarded capsule, reserved for its fighters (CapsuleService).
	  - EnemyKilled(enemyId, players, position) tells QuestService who gets kill credit.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatConfig = require(Shared.Config.CombatConfig)
local BiomeConfig = require(Shared.Config.BiomeConfig)
local WorldConfig = require(Shared.Config.WorldConfig)
local LootTables = require(Shared.Config.LootTables)
local LootRoller = require(Shared.Logic.LootRoller)
local MutantGrowth = require(Shared.Logic.MutantGrowth)
local MaterialConfig = require(Shared.Config.MaterialConfig)
local MutantConfig = require(Shared.Config.MutantConfig)
local WorldLogic = require(Shared.Logic.WorldLogic)
local Signal = require(Shared.Util.Signal)

local PlayerDataService = require(script.Parent.PlayerDataService)
local RemoteService = require(script.Parent.RemoteService)
local MapService = require(script.Parent.MapService)
local ZoneService = require(script.Parent.ZoneService)
local EconomyService = require(script.Parent.EconomyService)
local ProgressionService = require(script.Parent.ProgressionService)
local CombatStateService = require(script.Parent.CombatStateService)
local EquipmentService = require(script.Parent.EquipmentService)
local CapsuleService = require(script.Parent.CapsuleService)
local CombatService = require(script.Parent.CombatService)
local InventoryService = require(script.Parent.InventoryService)
local ModelFactory = require(script.Parent.Parent.World.ModelFactory)
local Build = require(script.Parent.Parent.World.Build)

local EnemyService = {}

-- (enemyId: string, players: { Player }, position: Vector3): fired when an enemy dies, with every
-- player who earned credit (bosses: all participants; guardians: eligible fighters; others: top damage).
EnemyService.EnemyKilled = Signal.new()

type EnemyState = {
	EnemyId: string,
	Info: any,
	IsBoss: boolean,
	Tier: number,
	Region: string,
	Phase: number,
	LostTargetAt: number?, -- when a boss/guardian last had no target (for the reset)
	Model: Model,
	Humanoid: Humanoid,
	Root: BasePart,
	Home: Vector3,
	Damage: { [Player]: number },
	Target: Player?,
	NextAttack: number,
	NextSlam: number,
	Dead: boolean,
	HealthLabel: TextLabel,
}

local AI_INTERVAL = 0.3
local enemies: { [Model]: EnemyState } = {}
local enemyFolder: Folder
local rng = Random.new()

local function random01(): number
	return rng:NextNumber()
end

local function aliveRoot(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return root
	end
	return nil
end

-- A player is a valid target if alive, not in a safe zone, and inside this enemy's tier.
local function isValidTarget(state: EnemyState, player: Player): boolean
	if player.Parent ~= Players or not aliveRoot(player) then
		return false
	end
	local zone = ZoneService:GetZone(player)
	return zone ~= nil and not zone.Safe and zone.Tier == state.Tier
end

local function updateHealthLabel(state: EnemyState)
	state.HealthLabel.Text =
		string.format("%s\n%d / %d", state.Info.DisplayName, math.ceil(state.Humanoid.Health), state.Info.MaxHealth)
end

local spawnEnemy: (enemyId: string, info: any, home: Vector3, tier: number, isBoss: boolean, region: string) -> ()

-- Phase 2 multiplies boss damage (bosses without Phase2DamageMultiplier stay at 1).
local function damageMultiplier(state: EnemyState): number
	return if state.Phase >= 2 then state.Info.Phase2DamageMultiplier or 1 else 1
end

local function giveRewards(player: Player, state: EnemyState)
	local info = state.Info
	ProgressionService:AddXp(player, info.Xp, if state.IsBoss then "Boss" else "Enemy")
	EconomyService:AddCoins(player, info.Coins, "EnemyKill")
	for itemId, count in LootRoller.roll(info.Loot, random01) do
		InventoryService:AddLoot(player, itemId, count)
	end
	-- Enchantment drop (EnchantmentConfig.Drops, keyed by enemy id or boss key). Rolled per rewarded
	-- player, so every boss participant gets their own chance.
	EquipmentService:RollEnchantDrop(player, if state.IsBoss and info.BossKey then info.BossKey else state.EnemyId)
	local data = PlayerDataService:GetData(player)
	if data then
		local stat = if state.IsBoss then "BossesKilled" else "EnemiesKilled"
		data.Stats[stat] = (data.Stats[stat] or 0) + 1
		-- Evolution catalysts (earned only by playing).
		local kind = if state.IsBoss then "Boss" elseif info.Elite or info.Guardian then "Elite" else "Normal"
		local found = {}
		local drops = table.clone(MaterialConfig.Drops[kind])
		local tierMaterial = CombatConfig.UpgradeMaterial[state.Tier]
		local tierDrop = MaterialConfig.TierDrops[kind]
		if tierMaterial and tierDrop then
			table.insert(
				drops,
				{ ItemId = tierMaterial, Chance = tierDrop.Chance, Min = tierDrop.Min, Max = tierDrop.Max }
			)
		end
		for materialId, count in LootRoller.roll(drops, random01) do
			local material = MaterialConfig.Materials[materialId]
			if material then
				data.Materials[materialId] = math.min(material.MaxStack, (data.Materials[materialId] or 0) + count)
				table.insert(found, string.format("%d %s", count, material.DisplayName))
			end
		end
		if #found > 0 then
			RemoteService:Notify(player, "Found " .. table.concat(found, ", ") .. ".", "Success")
		end
		-- Team mutants grow by fighting with you ("active PvE use").
		local growth = MutantConfig.Growth
		local xp = if state.IsBoss then growth.BossKillXp else growth.KillXp
		for _, mutantId in data.Team do
			local mutant = data.Mutants[mutantId]
			if mutant then
				MutantGrowth.addXp(mutant, xp, growth)
			end
		end
		PlayerDataService:MarkDirty(player)
	end
end

local function onDied(state: EnemyState)
	if state.Dead then
		return
	end
	state.Dead = true
	enemies[state.Model] = nil
	local info = state.Info
	local position = state.Root.Position
	local credited: { Player } = {}

	if state.IsBoss then
		local threshold = info.MaxHealth * info.ParticipationFraction
		for player, damage in state.Damage do
			if damage >= threshold and player.Parent == Players then
				table.insert(credited, player)
				giveRewards(player, state)
				if info.Progression then
					ProgressionService:MarkBossDefeated(player, info.BossKey)
				end
				RemoteService:Notify(player, info.DisplayName .. " has been defeated! Grab the capsules!", "Success")
			end
		end
		local weights = if info.Progression then LootTables.Boss else LootTables.MiniBoss
		for i = 1, info.CapsuleDrops do
			local angle = (i / info.CapsuleDrops) * math.pi * 2
			CapsuleService:SpawnDrop(
				position + Vector3.new(math.cos(angle) * 6, 0, math.sin(angle) * 6),
				state.Tier,
				info.CapsuleLuck,
				{ Weights = weights }
			)
		end
		print(string.format("[EnemyService] %s defeated (%d participants)", info.DisplayName, #credited))
	else
		local best: Player?, bestDamage = nil, 0
		for player, damage in state.Damage do
			if damage > bestDamage and player.Parent == Players then
				best, bestDamage = player, damage
			end
		end
		if best then
			giveRewards(best, state)
		end
		if info.Guardian then
			-- The guarded capsule: reserved for everyone who did a real share of the fight.
			local byUserId: { [number]: number } = {}
			for player, damage in state.Damage do
				if player.Parent == Players then
					byUserId[player.UserId] = damage
				end
			end
			local eligible = WorldLogic.guardEligible(byUserId, info.MaxHealth, WorldConfig.GuardianEligibleFraction)
			for player in state.Damage do
				if eligible[player.UserId] and player.Parent == Players then
					table.insert(credited, player)
					RemoteService:Notify(
						player,
						"Guardian down! Its capsule is reserved for you for a short time.",
						"Success"
					)
				end
			end
			CapsuleService:SpawnDrop(position, state.Tier, info.CapsuleLuck, {
				Weights = LootTables.Guardian[state.Region] or LootTables.Guardian.A,
				Reservation = {
					Until = workspace:GetServerTimeNow() + WorldConfig.GuardedReserveSeconds,
					Eligible = eligible,
				},
			})
		else
			if best then
				table.insert(credited, best)
			end
			if random01() < info.CapsuleDropChance then
				CapsuleService:SpawnDrop(position, state.Tier, info.CapsuleLuck, {
					Weights = LootTables.EnemyDrop[state.Region] or LootTables.EnemyDrop.A,
				})
			end
		end
	end
	EnemyService.EnemyKilled:Fire(state.EnemyId, credited, position)

	task.delay(2, function()
		state.Model:Destroy()
	end)
	task.delay(info.RespawnSeconds, function()
		spawnEnemy(state.EnemyId, info, state.Home, state.Tier, state.IsBoss, state.Region)
	end)
end

spawnEnemy = function(enemyId: string, info: any, home: Vector3, tier: number, isBoss: boolean, region: string)
	local model, humanoid, root = ModelFactory.createEnemy(enemyId, info, isBoss)
	local height = info.Size[2] / 2 + humanoid.HipHeight + 1
	model:PivotTo(CFrame.new(home + Vector3.new(0, height, 0)))
	model.Parent = enemyFolder
	pcall(function()
		root:SetNetworkOwner(nil) -- server simulates NPC physics
	end)
	local label = Build.billboard(
		root,
		"",
		info.Size[2] / 2 + 2.5,
		if isBoss then 260 else 160,
		if isBoss then 60 else 40,
		if isBoss then 150 else 70
	)
	label.TextColor3 = if isBoss then Color3.fromRGB(255, 90, 90) else Color3.fromRGB(255, 220, 160)
	local state: EnemyState = {
		EnemyId = enemyId,
		Info = info,
		IsBoss = isBoss,
		Tier = tier,
		Region = region,
		Phase = 1,
		LostTargetAt = nil,
		Model = model,
		Humanoid = humanoid,
		Root = root,
		Home = home,
		Damage = {},
		Target = nil,
		NextAttack = 0,
		NextSlam = os.clock() + (if isBoss then info.SlamInterval else 0),
		Dead = false,
		HealthLabel = label,
	}
	enemies[model] = state
	updateHealthLabel(state)
	humanoid.HealthChanged:Connect(function()
		updateHealthLabel(state)
	end)
	humanoid.Died:Connect(function()
		onDied(state)
	end)
end

local function bossSlam(state: EnemyState)
	local info = state.Info
	local center = state.Root.Position
	local ground = Vector3.new(center.X, state.Home.Y + 0.2, center.Z)
	local warning = Build.disc(
		"SlamWarning",
		ground,
		info.SlamRadius * 2,
		0.2,
		Color3.fromRGB(255, 40, 40),
		Enum.Material.Neon,
		workspace
	)
	warning.Transparency = 0.5
	warning.CanCollide = false
	warning.CanQuery = false
	task.delay(info.SlamWarningSeconds, function()
		warning:Destroy()
		if state.Dead then
			return
		end
		for _, player in Players:GetPlayers() do
			local root = aliveRoot(player)
			if root and isValidTarget(state, player) then
				local offset = root.Position - ground
				if Vector3.new(offset.X, 0, offset.Z).Magnitude <= info.SlamRadius then
					CombatService:DamagePlayer(player, info.SlamDamage * damageMultiplier(state))
				end
			end
		end
	end)
end

local function updateEnemy(state: EnemyState, now: number)
	local info = state.Info
	local position = state.Root.Position
	local fromHome = Vector3.new(position.X - state.Home.X, 0, position.Z - state.Home.Z).Magnitude

	-- Drop the target if it became invalid or the enemy is too far from home
	local target = state.Target
	if target and (not isValidTarget(state, target) or fromHome > info.LeashRange) then
		target = nil
	end
	if target then
		local root = aliveRoot(target)
		if not root or (root.Position - position).Magnitude > info.AggroRange * 1.5 then
			target = nil
		end
	end
	-- Find the closest valid player
	if not target and fromHome <= info.LeashRange then
		local bestDistance = info.AggroRange
		for _, player in Players:GetPlayers() do
			local root = aliveRoot(player)
			if root and isValidTarget(state, player) then
				local distance = (root.Position - position).Magnitude
				if distance < bestDistance then
					target, bestDistance = player, distance
				end
			end
		end
	end
	state.Target = target

	-- Boss phase 2 (enrage) below Phase2At of max health.
	if
		state.IsBoss
		and state.Phase == 1
		and info.Phase2At
		and state.Humanoid.Health <= info.MaxHealth * info.Phase2At
	then
		state.Phase = 2
		for player in state.Damage do
			if player.Parent == Players then
				RemoteService:Notify(player, info.DisplayName .. " is enraged! Slams come faster.", "Warning")
			end
		end
	end
	-- Reset: bosses and guardians heal fully when nobody has fought them for a while.
	if state.IsBoss or info.Guardian then
		if target then
			state.LostTargetAt = nil
		elseif not state.LostTargetAt then
			state.LostTargetAt = now
		elseif now - state.LostTargetAt >= WorldConfig.BossResetSeconds and state.Humanoid.Health < info.MaxHealth then
			state.Humanoid.Health = info.MaxHealth
			state.Damage = {}
			state.Phase = 1
			state.LostTargetAt = nil
		end
	end

	local targetRoot = if target then aliveRoot(target) else nil
	if target and targetRoot then
		local offset = targetRoot.Position - position
		local reach = info.AttackRange + math.max(state.Root.Size.X, state.Root.Size.Z) / 2
		if Vector3.new(offset.X, 0, offset.Z).Magnitude <= reach then
			state.Humanoid:MoveTo(position) -- stop and attack
			if now >= state.NextAttack then
				state.NextAttack = now + info.AttackCooldown
				CombatService:DamagePlayer(target, info.Damage * damageMultiplier(state))
			end
		else
			state.Humanoid:MoveTo(targetRoot.Position)
		end
		if state.IsBoss and now >= state.NextSlam then
			local interval = if state.Phase >= 2
				then info.Phase2SlamInterval or info.SlamInterval
				else info.SlamInterval
			state.NextSlam = now + interval
			bossSlam(state)
		end
	elseif fromHome > 4 then
		state.Humanoid:MoveTo(state.Home)
	end
end

function EnemyService:Init() end

local function tierOpen(tier: number): boolean
	local info = BiomeConfig.Tiers[tier]
	return info ~= nil and info.Implemented == true
end

-- Positions of every living player character (for the activation range check).
local function playerPositions(): { Vector3 }
	local list = {}
	for _, player in Players:GetPlayers() do
		local root = aliveRoot(player)
		if root then
			table.insert(list, root.Position)
		end
	end
	return list
end

local function isActive(state: EnemyState, positions: { Vector3 }): boolean
	local range = WorldConfig.EnemyActivationRange
	local here = state.Root.Position
	for _, p in positions do
		if (p - here).Magnitude <= range or (p - state.Home).Magnitude <= range then
			return true
		end
	end
	return false
end

function EnemyService:Start()
	CombatService.EnemyDamaged:Connect(function(model: Model, attacker: Player, amount: number)
		local state = enemies[model]
		if not state or state.Dead then
			return
		end
		state.Damage[attacker] = (state.Damage[attacker] or 0) + amount
		if state.IsBoss then
			CombatStateService:TagBossCombat(attacker)
		end
		if not state.Target and isValidTarget(state, attacker) then
			state.Target = attacker
		end
	end)

	local refs = MapService:GetRefs()
	enemyFolder = refs.RuntimeFolders.Enemies
	for _, marker in refs.EnemySpawns do
		local info = CombatConfig.Enemies[marker.EnemyId]
		if not info then
			warn("[EnemyService] enemy spawn marker uses unknown EnemyId " .. marker.EnemyId)
		elseif tierOpen(marker.Tier) then
			local scaled = WorldLogic.scaleEnemy(info, marker.Region, WorldConfig)
			spawnEnemy(marker.EnemyId, scaled, marker.Position, marker.Tier, false, marker.Region)
		end
	end
	for _, guard in refs.Guardians do
		local info = CombatConfig.Enemies[guard.EnemyId]
		if not info or not info.Guardian then
			warn("[EnemyService] guardian marker " .. guard.GuardId .. " needs a Guardian enemy id")
		elseif tierOpen(guard.Tier) then
			spawnEnemy(guard.EnemyId, info, guard.Position, guard.Tier, false, guard.Region)
		end
	end
	for bossId, arena in refs.BossArenas do
		local info = CombatConfig.Bosses[bossId]
		if not info then
			warn("[EnemyService] boss arena marker uses unknown BossId " .. bossId)
		elseif tierOpen(arena.Tier) then
			spawnEnemy(bossId, info, arena.Center, arena.Tier, true, arena.Region)
		end
	end

	task.spawn(function()
		while true do
			task.wait(AI_INTERVAL)
			local now = os.clock()
			local positions = playerPositions()
			for _, state in enemies do
				if not state.Dead and state.Humanoid.Health > 0 then
					-- Hurt bosses/guardians keep updating while nobody is near, so their reset still runs.
					local needsReset = (state.IsBoss or state.Info.Guardian == true)
						and state.Humanoid.Health < state.Info.MaxHealth
					if needsReset or isActive(state, positions) then
						updateEnemy(state, now)
					elseif state.Target then
						-- nobody near any more: forget the target and walk home (once)
						state.Target = nil
						state.Humanoid:MoveTo(state.Home)
					end
				end
			end
		end
	end)
end

return EnemyService
