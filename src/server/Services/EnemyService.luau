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
	    Damaging the boss makes you PvP-vulnerable for a short time (boss fights are contested).
	  - NPC physics is owned by the server (SetNetworkOwner(nil)), so clients can't move them.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatConfig = require(Shared.Config.CombatConfig)
local BiomeConfig = require(Shared.Config.BiomeConfig)
local LootRoller = require(Shared.Logic.LootRoller)

local PlayerDataService = require(script.Parent.PlayerDataService)
local RemoteService = require(script.Parent.RemoteService)
local MapService = require(script.Parent.MapService)
local ZoneService = require(script.Parent.ZoneService)
local EconomyService = require(script.Parent.EconomyService)
local ProgressionService = require(script.Parent.ProgressionService)
local PvPService = require(script.Parent.PvPService)
local EquipmentService = require(script.Parent.EquipmentService)
local CapsuleService = require(script.Parent.CapsuleService)
local CombatService = require(script.Parent.CombatService)
local InventoryService = require(script.Parent.InventoryService)
local ModelFactory = require(script.Parent.Parent.World.ModelFactory)
local Build = require(script.Parent.Parent.World.Build)

local EnemyService = {}

type EnemyState = {
	EnemyId: string,
	Info: any,
	IsBoss: boolean,
	Tier: number,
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

local spawnEnemy: (enemyId: string, info: any, home: Vector3, tier: number, isBoss: boolean) -> ()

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

	if state.IsBoss then
		local threshold = info.MaxHealth * info.ParticipationFraction
		local participants = 0
		for player, damage in state.Damage do
			if damage >= threshold and player.Parent == Players then
				participants += 1
				giveRewards(player, state)
				ProgressionService:MarkBossDefeated(player, info.BossKey)
				RemoteService:Notify(player, info.DisplayName .. " has been defeated! Grab the capsules!", "Success")
			end
		end
		for i = 1, info.CapsuleDrops do
			local angle = (i / info.CapsuleDrops) * math.pi * 2
			CapsuleService:SpawnDrop(
				position + Vector3.new(math.cos(angle) * 6, 0, math.sin(angle) * 6),
				state.Tier,
				info.CapsuleLuck
			)
		end
		print(string.format("[EnemyService] %s defeated (%d participants)", info.DisplayName, participants))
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
		if random01() < info.CapsuleDropChance then
			CapsuleService:SpawnDrop(position, state.Tier, info.CapsuleLuck)
		end
	end

	task.delay(2, function()
		state.Model:Destroy()
	end)
	task.delay(info.RespawnSeconds, function()
		spawnEnemy(state.EnemyId, info, state.Home, state.Tier, state.IsBoss)
	end)
end

spawnEnemy = function(enemyId: string, info: any, home: Vector3, tier: number, isBoss: boolean)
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
					CombatService:DamagePlayer(player, info.SlamDamage, nil)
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

	local targetRoot = if target then aliveRoot(target) else nil
	if target and targetRoot then
		local offset = targetRoot.Position - position
		local reach = info.AttackRange + math.max(state.Root.Size.X, state.Root.Size.Z) / 2
		if Vector3.new(offset.X, 0, offset.Z).Magnitude <= reach then
			state.Humanoid:MoveTo(position) -- stop and attack
			if now >= state.NextAttack then
				state.NextAttack = now + info.AttackCooldown
				CombatService:DamagePlayer(target, info.Damage, nil)
			end
		else
			state.Humanoid:MoveTo(targetRoot.Position)
		end
		if state.IsBoss and now >= state.NextSlam then
			state.NextSlam = now + info.SlamInterval
			bossSlam(state)
		end
	elseif fromHome > 4 then
		state.Humanoid:MoveTo(state.Home)
	end
end

function EnemyService:Init()
	enemyFolder = Instance.new("Folder")
	enemyFolder.Name = "Enemies"
	enemyFolder.Parent = workspace
end

function EnemyService:Start()
	CombatService.EnemyDamaged:Connect(function(model: Model, attacker: Player, amount: number)
		local state = enemies[model]
		if not state or state.Dead then
			return
		end
		state.Damage[attacker] = (state.Damage[attacker] or 0) + amount
		if state.IsBoss then
			PvPService:TagBossCombat(attacker)
		end
		if not state.Target and isValidTarget(state, attacker) then
			state.Target = attacker
		end
	end)

	local refs = MapService:GetRefs()
	for tier, setup in CombatConfig.TierEnemies do
		local points = refs.EnemySpawns[tier]
		local info = CombatConfig.Enemies[setup.EnemyId]
		if points and #points > 0 and info and BiomeConfig.Tiers[tier] and BiomeConfig.Tiers[tier].Implemented then
			for i = 1, setup.Count do
				spawnEnemy(setup.EnemyId, info, points[(i - 1) % #points + 1], tier, false)
			end
		end
	end
	for bossKey, info in CombatConfig.Bosses do
		local center = refs.BossArenaCenters[info.Tier]
		if center then
			spawnEnemy(bossKey, info, center, info.Tier, true)
		end
	end

	task.spawn(function()
		while true do
			task.wait(AI_INTERVAL)
			local now = os.clock()
			for _, state in enemies do
				if not state.Dead and state.Humanoid.Health > 0 then
					updateEnemy(state, now)
				end
			end
		end
	end)
end

return EnemyService
