--!strict
--[[
	EnemyService
	============
	NPC enemies, bosses, boss adds and environmental hazards.

	  - Enemies spawn at the tier's enemy spawn points and respawn after RespawnSeconds.
	  - ONE loop updates every enemy every 0.3 s (cheap: no thread per enemy).
	  - Enemies chase players inside their tier zone, but never leave their leash range and never
	    enter safe zones.
	  - Kill credit goes to the player who dealt the most damage (damage is recorded by CombatService).
	  - Rewards: XP, coins, loot items, and a chance to drop a capsule (which anyone can pick up).
	  - NPC physics is owned by the server (SetNetworkOwner(nil)), so clients can't move them.

	BEHAVIOURS (CombatConfig EnemyInfo.Behavior, Stage E)
	  Melee    walk up and hit.
	  Charger  stops, draws a red strip toward the target (ChargeWarning), then dashes along it.
	           Players still inside the strip when it lands are hit. Step sideways to dodge.
	  Ranged   keeps KeepDistance away, draws an aim line (ShotWarning), then fires along it.
	           Terrain or walls between the enemy and the player block the shot (line of sight).
	  Node     a boss weak point: does not move or attack.
	Every attack is announced first; damage is only checked after the warning ends.

	BOSSES (BossLogic + CombatConfig BossInfo.Attacks)
	  - Attacks rotate, one every SpecialInterval (shorter in later phases): Slam, Rush, Cone, Lanes,
	    Beam, Burst, Sweep, Adds. Each draws its telegraph (World/Telegraph), waits, then BossLogic
	    decides who is inside. Attacks with Recover make the boss stand still afterwards and take
	    RecoverDamageTaken x damage: a visible safe window to hit back.
	  - Phases from PhaseAt (or Phase2At): faster attacks, more damage, later attacks unlocked.
	  - Shield phases (Shield.At): the boss takes Shield.DamageTaken x damage until its nodes are
	    destroyed. If nobody breaks them in MaxSeconds, it heals RecoverFraction and drops the shield.
	  - Adds are bounded (MaxAlive), give no rewards and are removed with the boss.
	  - Co-op scaling: health grows with ACTIVE contributors (BossLogic.healthScale, capped), keeping
	    the health fraction. Players who stop fighting stop counting after WindowSeconds.
	  - Rewards: every player who dealt ParticipationFraction of the UNSCALED health gets the full
	    reward and the "boss defeated" flag. Never only the last hit. Once per kill (Dead guard).
	  - Bosses and guardians RESET (full health, scale x1, damage forgotten, adds removed) after
	    BossResetSeconds without a valid target, so nobody can chip them down over many visits.
	  - Damaging a boss keeps you in combat a little longer (CombatStateService boss tag).

	HAZARDS (WorldConfig.Hazards)
	  Pools hurt while you stand in them; pulses (vents, crystals, storm) glow before they fire.
	  Visuals are created here at runtime (Workspace.Runtime), so they also work in an authored map.

	WORLD v0.3
	  - Every enemy comes from a MARKER (enemy spawn / guardian / boss arena, see MapBuilder).
	  - Regular enemies are scaled ONCE at spawn for their difficulty region (WorldLogic.scaleEnemy).
	  - AI only runs for enemies with a player within WorldConfig.EnemyActivationRange.
	  - A guardian drops ONE guarded capsule, reserved for its fighters (CapsuleService).
	  - EnemyKilled(enemyId, players, position, eventTag?) tells QuestService and EventService who gets kill credit.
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
local BossLogic = require(Shared.Logic.BossLogic)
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
local Telegraph = require(script.Parent.Parent.World.Telegraph)

local EnemyService = {}

-- (enemyId: string, players: { Player }, position: Vector3): fired when an enemy dies, with every
-- player who earned credit (bosses: all participants; guardians: eligible fighters; others: top damage).
EnemyService.EnemyKilled = Signal.new()

type EnemyState = {
	EnemyId: string,
	Info: any,
	IsBoss: boolean,
	IsAdd: boolean,
	Owner: EnemyState?, -- the boss that summoned this add / node
	Tier: number,
	Region: string,
	Phase: number,
	LostTargetAt: number?, -- when a boss/guardian last had no target (for the reset)
	Model: Model,
	Humanoid: Humanoid,
	Root: BasePart,
	Home: Vector3,
	Damage: { [Player]: number },
	LastHit: { [Player]: number },
	Target: Player?,
	NextAttack: number,
	NextSpecial: number, -- boss special attack / charge / shot
	AttackIndex: number,
	BusyUntil: number, -- winding up or recovering: no walking, no melee
	RecoverUntil: number,
	BaseMax: number, -- unscaled max health
	Scale: number, -- co-op health multiplier
	NextRescan: number,
	ShieldUsed: number,
	Shielded: boolean,
	ShieldUntil: number,
	ShieldBubble: BasePart?,
	Nodes: { EnemyState },
	Adds: { EnemyState },
	Dead: boolean,
	HealthLabel: TextLabel,
	EventTag: string?, -- spawned by a server event (EventService): never respawns, removed when it ends
}

local AI_INTERVAL = 0.3
local enemies: { [Model]: EnemyState } = {}
local enemyFolder: Folder
local fxFolder: Folder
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

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function updateHealthLabel(state: EnemyState)
	local extra = if state.Shielded
		then "  [SHIELDED]"
		elseif state.Phase > 1 then "  [PHASE " .. state.Phase .. "]"
		else ""
	state.HealthLabel.Text = string.format(
		"%s%s\n%d / %d",
		state.Info.DisplayName,
		extra,
		math.ceil(state.Humanoid.Health),
		math.ceil(state.Humanoid.MaxHealth)
	)
end

-- Players who took part in this fight (for notices).
local function notifyFighters(state: EnemyState, text: string, kind: string)
	for player in state.Damage do
		if player.Parent == Players then
			RemoteService:Notify(player, text, kind)
		end
	end
end

type SpawnFn = (
	enemyId: string,
	info: any,
	home: Vector3,
	tier: number,
	isBoss: boolean,
	region: string,
	owner: EnemyState?
) -> EnemyState
local spawnEnemy: SpawnFn

-- Damage multiplier for the boss's current phase (1 for everything else).
local function damageMultiplier(state: EnemyState): number
	if not state.IsBoss then
		return 1
	end
	return BossLogic.phaseDamage(state.Info, state.Phase)
end

-- What the boss currently takes from hits: shield, recovery window, or normal (attribute removed).
local function refreshDamageTaken(state: EnemyState, now: number)
	local value: number? = nil
	if state.Shielded and state.Info.Shield then
		value = state.Info.Shield.DamageTaken :: number
	elseif now < state.RecoverUntil and state.Info.RecoverDamageTaken then
		value = state.Info.RecoverDamageTaken :: number
	end
	if state.Model:GetAttribute("DamageTaken") ~= value then
		state.Model:SetAttribute("DamageTaken", value)
	end
end

---------------------------------------------------------------------------------------------------
-- Rewards and death
---------------------------------------------------------------------------------------------------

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
		-- Evolution catalysts and tier upgrade materials (earned only by playing).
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

-- Removes an add / node without rewards (boss died or reset, or the shield timed out).
local function despawn(state: EnemyState)
	if state.Dead then
		return
	end
	state.Dead = true
	enemies[state.Model] = nil
	state.Model:Destroy()
end

local function clearSummons(boss: EnemyState)
	for _, add in boss.Adds do
		despawn(add)
	end
	for _, node in boss.Nodes do
		despawn(node)
	end
	boss.Adds = {}
	boss.Nodes = {}
end

local function dropShield(boss: EnemyState, broken: boolean)
	if not boss.Shielded then
		return
	end
	boss.Shielded = false
	if boss.ShieldBubble then
		boss.ShieldBubble:Destroy()
		boss.ShieldBubble = nil
	end
	for _, node in boss.Nodes do
		despawn(node)
	end
	boss.Nodes = {}
	local now = os.clock()
	if broken then
		-- breaking the shield opens a recovery window: the boss staggers and takes extra damage
		boss.BusyUntil = now + 2.5
		boss.RecoverUntil = now + 2.5
		boss.Humanoid:MoveTo(boss.Root.Position)
		notifyFighters(boss, boss.Info.DisplayName .. "'s shield is broken! Hit it now!", "Success")
	else
		local heal = boss.Humanoid.MaxHealth * (boss.Info.Shield.RecoverFraction or 0)
		boss.Humanoid.Health = math.min(boss.Humanoid.MaxHealth, boss.Humanoid.Health + heal)
		notifyFighters(boss, boss.Info.DisplayName .. " recovered behind its shield.", "Warning")
	end
	boss.Model:SetAttribute("Shielded", false)
	refreshDamageTaken(boss, now)
	updateHealthLabel(boss)
end

local function onAddDied(state: EnemyState)
	local owner = state.Owner
	if not owner then
		return
	end
	local index = table.find(owner.Adds, state)
	if index then
		table.remove(owner.Adds, index)
	end
	index = table.find(owner.Nodes, state)
	if index then
		table.remove(owner.Nodes, index)
		if owner.Shielded and #owner.Nodes == 0 and not owner.Dead then
			dropShield(owner, true)
		end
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

	if state.IsAdd then
		-- Adds and nodes never reward anything (no farming) and never respawn.
		onAddDied(state)
		task.delay(1, function()
			state.Model:Destroy()
		end)
		return
	end

	local credited: { Player } = {}
	if state.IsBoss then
		clearSummons(state)
		if state.ShieldBubble then
			state.ShieldBubble:Destroy()
		end
		local threshold = BossLogic.participationThreshold(state.BaseMax, info.ParticipationFraction)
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
	EnemyService.EnemyKilled:Fire(state.EnemyId, credited, position, state.EventTag)

	task.delay(2, function()
		state.Model:Destroy()
	end)
	if state.EventTag then
		return -- event enemies are one-off
	end
	task.delay(info.RespawnSeconds, function()
		spawnEnemy(state.EnemyId, info, state.Home, state.Tier, state.IsBoss, state.Region)
	end)
end

local function spawnEnemyImpl(
	enemyId: string,
	info: any,
	home: Vector3,
	tier: number,
	isBoss: boolean,
	region: string,
	owner: EnemyState?
): EnemyState
	local model, humanoid, root = ModelFactory.createEnemy(enemyId, info, isBoss)
	if info.Hover then
		humanoid.HipHeight += info.Hover -- floating bosses (visual; hit tests use the ground position)
	end
	local forest = tier == 1 and home.Y == 0 and MapService:GetRefs().Mode == "Generated"
	local height = info.Size[2] / 2 + humanoid.HipHeight + (if forest then WorldConfig.ForestSpawnClearance else 1)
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
	local now = os.clock()
	local state: EnemyState = {
		EnemyId = enemyId,
		Info = info,
		IsBoss = isBoss,
		IsAdd = info.Add == true,
		Owner = owner,
		Tier = tier,
		Region = region,
		Phase = 1,
		LostTargetAt = nil,
		Model = model,
		Humanoid = humanoid,
		Root = root,
		Home = home,
		Damage = {},
		LastHit = {},
		Target = nil,
		NextAttack = 0,
		NextSpecial = now + (if isBoss then BossLogic.specialInterval(info, 1) else 2),
		AttackIndex = 0,
		BusyUntil = 0,
		RecoverUntil = 0,
		BaseMax = info.MaxHealth,
		Scale = 1,
		NextRescan = 0,
		ShieldUsed = 0,
		Shielded = false,
		ShieldUntil = 0,
		ShieldBubble = nil,
		Nodes = {},
		Adds = {},
		Dead = false,
		HealthLabel = label,
	}
	if isBoss then
		model:SetAttribute("BossPhase", 1)
		model:SetAttribute("Shielded", false)
		model:SetAttribute("BossTier", tier)
		-- total phases, for the client boss bar ("Phase 2/3")
		model:SetAttribute("BossPhases", #BossLogic.thresholdsOf(info) + 1)
	end
	enemies[model] = state
	updateHealthLabel(state)
	humanoid.HealthChanged:Connect(function()
		updateHealthLabel(state)
	end)
	humanoid.Died:Connect(function()
		onDied(state)
	end)
	return state
end
spawnEnemy = spawnEnemyImpl

---------------------------------------------------------------------------------------------------
-- Attacks: draw first, check later
---------------------------------------------------------------------------------------------------

local function groundOf(state: EnemyState, p: Vector3): Vector3
	return Vector3.new(p.X, state.Home.Y, p.Z)
end

-- After `delay` seconds, hurts every valid player for whom test(position) is true (unless dead).
local function resolveLater(state: EnemyState, delay: number, damage: number, test: (Vector3) -> boolean)
	task.delay(delay, function()
		if state.Dead then
			return
		end
		local amount = damage * damageMultiplier(state)
		for _, player in Players:GetPlayers() do
			local root = aliveRoot(player)
			if root and isValidTarget(state, player) and test(root.Position) then
				CombatService:DamagePlayer(player, amount)
			end
		end
	end)
end

-- Blocked by terrain or world geometry? (enemies, characters, capsules and FX are ignored)
local function lineOfSight(from: Vector3, to: Vector3): boolean
	local ignore: { Instance } = { enemyFolder, fxFolder }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	return workspace:Raycast(from, to - from, params) == nil
end

local function directionTo(state: EnemyState, target: Player?): Vector3
	local root = if target then aliveRoot(target) else nil
	local d = if root then flat(root.Position - state.Root.Position) else flat(state.Root.CFrame.LookVector)
	return if d.Magnitude > 0.1 then d.Unit else Vector3.new(0, 0, -1)
end

-- Dash along a strip: telegraph, then move fast and hit whoever is still on the strip.
local function dash(state: EnemyState, dir: Vector3, length: number, width: number, warning: number, damage: number)
	local origin = groundOf(state, state.Root.Position)
	Telegraph.rect(fxFolder, origin, dir, length, width, warning)
	state.Humanoid:MoveTo(state.Root.Position)
	task.delay(warning, function()
		if state.Dead then
			return
		end
		local normal = state.Humanoid.WalkSpeed
		state.Humanoid.WalkSpeed = math.max(normal * 3, 40)
		state.Humanoid:MoveTo(origin + dir * length + Vector3.new(0, 3, 0))
		task.delay(0.8, function()
			if not state.Dead then
				state.Humanoid.WalkSpeed = normal
			end
		end)
	end)
	resolveLater(state, warning + 0.2, damage, function(p)
		return BossLogic.inRect(p.X, p.Z, origin.X, origin.Z, dir.X, dir.Z, length, width)
	end)
end

local function shoot(state: EnemyState, dir: Vector3, length: number, width: number, warning: number, damage: number)
	local info = state.Info
	local eye = state.Root.Position + Vector3.new(0, info.Size[2] * 0.3, 0)
	local origin = groundOf(state, state.Root.Position)
	Telegraph.rect(fxFolder, origin, dir, length, width, warning)
	task.delay(warning, function()
		if not state.Dead then
			Telegraph.projectile(fxFolder, eye, eye + dir * length, 0.25, Color3.fromRGB(150, 255, 80))
		end
	end)
	task.delay(warning + 0.15, function()
		if state.Dead then
			return
		end
		local amount = damage * damageMultiplier(state)
		local from = state.Root.Position + Vector3.new(0, info.Size[2] * 0.3, 0)
		for _, player in Players:GetPlayers() do
			local root = aliveRoot(player)
			if
				root
				and isValidTarget(state, player)
				and BossLogic.inRect(root.Position.X, root.Position.Z, origin.X, origin.Z, dir.X, dir.Z, length, width)
				and lineOfSight(from, root.Position)
			then
				CombatService:DamagePlayer(player, amount)
			end
		end
	end)
end

local function summonAdds(boss: EnemyState, attack: any)
	local addInfo = CombatConfig.Enemies[attack.EnemyId]
	if not addInfo then
		return
	end
	local room = math.max(0, (attack.MaxAlive or 3) - #boss.Adds)
	local count = math.min(attack.Count or 1, room)
	for i = 1, count do
		local angle = rng:NextNumber(0, math.pi * 2) + i
		local p = boss.Home + Vector3.new(math.cos(angle) * 10, 0, math.sin(angle) * 10)
		local add = spawnEnemyImpl(attack.EnemyId, addInfo, p, boss.Tier, false, boss.Region, boss)
		add.Target = boss.Target
		table.insert(boss.Adds, add)
	end
	if count > 0 then
		notifyFighters(boss, boss.Info.DisplayName .. " calls for help!", "Warning")
	end
end

-- Runs one boss attack. Returns how long the boss is busy (warning + recovery).
local function bossAttack(state: EnemyState, attack: any): number
	local center = groundOf(state, state.Root.Position)
	local warning = attack.Warning or 1.5
	local dir = directionTo(state, state.Target)
	local kind = attack.Kind
	if kind == "Slam" then
		Telegraph.circle(fxFolder, center, attack.Radius, warning)
		resolveLater(state, warning, attack.Damage, function(p)
			return BossLogic.inCircle(p.X - center.X, p.Z - center.Z, attack.Radius)
		end)
		state.Humanoid:MoveTo(state.Root.Position)
	elseif kind == "Rush" then
		dash(state, dir, attack.Length, attack.Width, warning, attack.Damage)
	elseif kind == "Beam" then
		shoot(state, dir, attack.Length, attack.Width, warning, attack.Damage)
	elseif kind == "Cone" then
		Telegraph.cone(fxFolder, center, dir, attack.Range, attack.Angle, warning)
		resolveLater(state, warning, attack.Damage, function(p)
			return BossLogic.inCone(p.X, p.Z, center.X, center.Z, dir.X, dir.Z, attack.Range, attack.Angle)
		end)
		state.Humanoid:MoveTo(state.Root.Position)
	elseif kind == "Burst" then
		Telegraph.ring(fxFolder, center, attack.SafeRadius, attack.Radius, warning)
		resolveLater(state, warning, attack.Damage, function(p)
			return BossLogic.inRing(p.X - center.X, p.Z - center.Z, attack.SafeRadius, attack.Radius)
		end)
		state.Humanoid:MoveTo(state.Root.Position)
	elseif kind == "Sweep" then
		local gaps = BossLogic.sweepGaps(attack.Gaps, rng:NextNumber(0, math.pi * 2))
		Telegraph.sweep(fxFolder, center, attack.Radius, gaps, attack.GapAngle, warning)
		resolveLater(state, warning, attack.Damage, function(p)
			return BossLogic.inSweep(p.X, p.Z, center.X, center.Z, attack.Radius, gaps, attack.GapAngle)
		end)
		state.Humanoid:MoveTo(state.Root.Position)
	elseif kind == "Lanes" then
		-- lanes run across the ARENA (home), along x or z
		local home = state.Home
		local along = if rng:NextNumber() < 0.5 then Vector3.new(1, 0, 0) else Vector3.new(0, 0, 1)
		local perp = Vector3.new(-along.Z, 0, along.X)
		local lanes = BossLogic.laneLayout(attack.Count, attack.Width, attack.SafeLanes, function(n: number): number
			return rng:NextInteger(1, n)
		end)
		for _, lane in lanes do
			local start = home - along * (attack.Length / 2) + perp * lane.Offset
			Telegraph.rect(fxFolder, start, along, attack.Length, attack.Width, warning, lane.Safe)
		end
		resolveLater(state, warning, attack.Damage, function(p)
			return BossLogic.inHotLane(p.X, p.Z, home.X, home.Z, along.X, along.Z, attack.Length, attack.Width, lanes)
		end)
	elseif kind == "Adds" then
		summonAdds(state, attack)
		return 0.5
	end
	local recover = attack.Recover or 0
	if recover > 0 then
		state.RecoverUntil = os.clock() + warning + recover
	end
	return warning + recover
end

local function raiseShield(state: EnemyState, now: number)
	local shield = state.Info.Shield
	local nodeInfo = CombatConfig.Enemies[shield.EnemyId]
	if not nodeInfo then
		return
	end
	state.ShieldUsed += 1
	state.Shielded = true
	state.ShieldUntil = now + shield.MaxSeconds
	state.Model:SetAttribute("Shielded", true)
	local bubble = Build.part({
		Name = "ShieldBubble",
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * (math.max(state.Info.Size[1], state.Info.Size[2]) + 5),
		CFrame = state.Root.CFrame,
		Color = Color3.fromRGB(120, 200, 255),
		Material = Enum.Material.ForceField,
		Anchored = false,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Parent = state.Model,
	})
	bubble.Massless = true
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = state.Root
	weld.Part1 = bubble
	weld.Parent = bubble
	state.ShieldBubble = bubble
	local radius = 16
	for i = 1, shield.Count do
		local angle = (i / shield.Count) * math.pi * 2 + rng:NextNumber(0, 0.5)
		local p = state.Home + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
		table.insert(state.Nodes, spawnEnemyImpl(shield.EnemyId, nodeInfo, p, state.Tier, false, state.Region, state))
	end
	notifyFighters(
		state,
		string.format(
			"%s raised a shield! Destroy the %d glowing %s.",
			state.Info.DisplayName,
			shield.Count,
			nodeInfo.DisplayName
		),
		"Warning"
	)
	refreshDamageTaken(state, now)
	updateHealthLabel(state)
end

-- Co-op scaling: count active contributors near the arena and rescale (keeps the health fraction).
local function rescanCoop(state: EnemyState, now: number)
	local cfg = CombatConfig.CoopScaling
	state.NextRescan = now + cfg.RescanSeconds
	local nearDamage: { [Player]: number } = {}
	local reach = state.Info.LeashRange + state.Info.AggroRange
	for player, damage in state.Damage do
		local root = aliveRoot(player)
		if root and isValidTarget(state, player) and (root.Position - state.Home).Magnitude <= reach then
			nearDamage[player] = damage
		end
	end
	local active =
		BossLogic.countActive(nearDamage, state.LastHit, now, cfg.WindowSeconds, cfg.MinDamageShare * state.BaseMax)
	local scale = BossLogic.healthScale(active, cfg)
	if scale ~= state.Scale then
		local newMax, newHealth =
			BossLogic.rescale(state.BaseMax, scale, state.Humanoid.Health, state.Humanoid.MaxHealth)
		state.Scale = scale
		state.Humanoid.MaxHealth = newMax
		state.Humanoid.Health = newHealth
		state.Model:SetAttribute("CoopScale", scale)
		updateHealthLabel(state)
	end
end

local function resetBoss(state: EnemyState)
	clearSummons(state)
	if state.ShieldBubble then
		state.ShieldBubble:Destroy()
		state.ShieldBubble = nil
	end
	state.Shielded = false
	state.ShieldUsed = 0
	state.Scale = 1
	state.Humanoid.MaxHealth = state.BaseMax
	state.Humanoid.Health = state.BaseMax
	state.Damage = {}
	state.LastHit = {}
	state.Phase = 1
	state.AttackIndex = 0
	state.LostTargetAt = nil
	state.RecoverUntil = 0
	state.Model:SetAttribute("BossPhase", 1)
	state.Model:SetAttribute("Shielded", false)
	state.Model:SetAttribute("CoopScale", 1)
	state.Model:SetAttribute("DamageTaken", nil)
end

---------------------------------------------------------------------------------------------------
-- AI tick
---------------------------------------------------------------------------------------------------

local function bossTick(state: EnemyState, now: number)
	local info = state.Info
	if now >= state.NextRescan then
		rescanCoop(state, now)
	end
	local fraction = state.Humanoid.Health / math.max(1, state.Humanoid.MaxHealth)
	local phase = BossLogic.phaseFor(fraction, BossLogic.thresholdsOf(info))
	if phase > state.Phase then
		state.Phase = phase
		state.Model:SetAttribute("BossPhase", phase)
		notifyFighters(state, string.format("%s enters phase %d!", info.DisplayName, phase), "Warning")
		updateHealthLabel(state)
	end
	if info.Shield then
		if state.Shielded and now >= state.ShieldUntil then
			dropShield(state, false)
		elseif not state.Shielded and BossLogic.shieldDue(fraction, info.Shield.At, state.ShieldUsed) then
			raiseShield(state, now)
		end
	end
	refreshDamageTaken(state, now)
	if state.Target and now >= state.NextSpecial and now >= state.BusyUntil then
		local attacks = BossLogic.attacksOf(info)
		local index = BossLogic.nextAttackIndex(attacks, state.AttackIndex, state.Phase)
		state.NextSpecial = now + BossLogic.specialInterval(info, state.Phase)
		if index then
			state.AttackIndex = index
			state.BusyUntil = now + bossAttack(state, attacks[index])
		end
	end
end

-- Chargers and ranged enemies: a telegraphed special when the target is in the right range.
local function specialTick(state: EnemyState, now: number, targetRoot: BasePart, distance: number): boolean
	local info = state.Info
	if now < state.NextSpecial or now < state.BusyUntil then
		return false
	end
	local dir = flat(targetRoot.Position - state.Root.Position)
	if dir.Magnitude < 0.1 then
		return false
	end
	dir = dir.Unit
	if info.Behavior == "Charger" and distance > info.AttackRange + 3 and distance <= info.ChargeDistance then
		state.NextSpecial = now + info.ChargeCooldown
		state.BusyUntil = now + info.ChargeWarning + 0.9
		dash(state, dir, info.ChargeDistance, info.ChargeWidth, info.ChargeWarning, info.ChargeDamage)
		return true
	elseif info.Behavior == "Ranged" and distance <= info.ShotRange then
		state.NextSpecial = now + info.ShotCooldown
		state.BusyUntil = now + info.ShotWarning + 0.3
		state.Humanoid:MoveTo(state.Root.Position)
		shoot(state, dir, info.ShotRange, info.ShotWidth, info.ShotWarning, info.ShotDamage)
		return true
	end
	return false
end

local function updateEnemy(state: EnemyState, now: number)
	local info = state.Info
	if info.Behavior == "Node" then
		return -- weak points just stand there
	end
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

	-- Reset: bosses and guardians heal fully when nobody has fought them for a while.
	if state.IsBoss or info.Guardian then
		if target then
			state.LostTargetAt = nil
		elseif not state.LostTargetAt then
			state.LostTargetAt = now
		elseif
			now - state.LostTargetAt >= WorldConfig.BossResetSeconds
			and state.Humanoid.Health < state.Humanoid.MaxHealth
		then
			if state.IsBoss then
				resetBoss(state)
			else
				state.Humanoid.Health = state.Humanoid.MaxHealth
				state.Damage = {}
				state.LastHit = {}
				state.LostTargetAt = nil
			end
		end
	end
	if state.IsBoss then
		bossTick(state, now)
	end

	if now < state.BusyUntil then
		return -- winding up or recovering: stand still (dash movement is driven by the attack itself)
	end
	local targetRoot = if target then aliveRoot(target) else nil
	if target and targetRoot then
		local offset = targetRoot.Position - position
		local distance = Vector3.new(offset.X, 0, offset.Z).Magnitude
		if not state.IsBoss and specialTick(state, now, targetRoot, distance) then
			return
		end
		local reach = info.AttackRange + math.max(state.Root.Size.X, state.Root.Size.Z) / 2
		if distance <= reach then
			state.Humanoid:MoveTo(position) -- stop and attack
			if now >= state.NextAttack then
				state.NextAttack = now + info.AttackCooldown
				CombatService:DamagePlayer(target, info.Damage * damageMultiplier(state))
			end
		elseif info.Behavior == "Ranged" and info.KeepDistance and distance < info.KeepDistance then
			-- too close for comfort: back away (still inside the leash)
			local away = flat(position - targetRoot.Position)
			if away.Magnitude > 0.1 and fromHome < info.LeashRange - 8 then
				state.Humanoid:MoveTo(position + away.Unit * 10)
			end
		elseif info.Behavior == "Ranged" and info.KeepDistance and distance <= info.ShotRange * 0.8 then
			state.Humanoid:MoveTo(position) -- in range: hold position and wait for the next shot
		else
			state.Humanoid:MoveTo(targetRoot.Position)
		end
	elseif fromHome > 4 then
		state.Humanoid:MoveTo(state.Home)
	end
end

---------------------------------------------------------------------------------------------------
-- Hazards
---------------------------------------------------------------------------------------------------

type HazardState = { Def: any, Part: BasePart, Phase: string }

local HAZARD_COLORS = {
	Acid = {
		Off = Color3.fromRGB(120, 255, 60),
		Warn = Color3.fromRGB(120, 255, 60),
		On = Color3.fromRGB(150, 255, 80),
	},
	Vent = { Off = Color3.fromRGB(70, 62, 55), Warn = Color3.fromRGB(255, 160, 40), On = Color3.fromRGB(255, 235, 190) },
	Crystal = {
		Off = Color3.fromRGB(80, 60, 130),
		Warn = Color3.fromRGB(200, 140, 255),
		On = Color3.fromRGB(245, 215, 255),
	},
	Frost = {
		Off = Color3.fromRGB(120, 140, 160),
		Warn = Color3.fromRGB(160, 215, 255),
		On = Color3.fromRGB(235, 250, 255),
	},
} :: { [string]: { [string]: Color3 } }

local function buildHazards(parent: Instance): { HazardState }
	local list: { HazardState } = {}
	for _, def in WorldConfig.Hazards do
		local info = BiomeConfig.Tiers[def.Tier]
		if info and info.Implemented then
			local min, max = Build.vec(def.Min), Build.vec(def.Max)
			local part = Build.part({
				Name = def.Id,
				Size = Vector3.new(max.X - min.X, 0.4, max.Z - min.Z),
				Position = Vector3.new((min.X + max.X) / 2, min.Y + 0.25, (min.Z + max.Z) / 2),
				Color = HAZARD_COLORS[def.Style].Off,
				Material = if def.Kind == "Pool" then Enum.Material.Neon else Enum.Material.DiamondPlate,
				Transparency = if def.Kind == "Pool" then 0.25 else 0,
				CanCollide = false,
				CanQuery = false,
				CanTouch = false,
				Parent = parent,
			})
			table.insert(list, { Def = def, Part = part, Phase = "Off" })
		end
	end
	return list
end

local function setHazardLook(h: HazardState, phase: string)
	if h.Phase == phase then
		return
	end
	h.Phase = phase
	local colors = HAZARD_COLORS[h.Def.Style]
	h.Part.Color = colors[phase]
	if h.Def.Kind == "Pulse" then
		h.Part.Material = if phase == "Off" then Enum.Material.DiamondPlate else Enum.Material.Neon
		-- the active vent becomes a tall translucent column so it reads from far away
		local size = h.Part.Size
		local ground = h.Def.Min[2]
		local tall = if phase == "On" then 7 else 0.4
		h.Part.Size = Vector3.new(size.X, tall, size.Z)
		h.Part.Position = Vector3.new(h.Part.Position.X, ground + tall / 2 + 0.05, h.Part.Position.Z)
		h.Part.Transparency = if phase == "On" then 0.45 else 0
	end
end

local hazardScale: { [number]: number } = {} -- tier -> damage multiplier (server events)

local function hazardTick(hazards: { HazardState })
	local now = workspace:GetServerTimeNow()
	local roots: { [Player]: BasePart } = {}
	for _, player in Players:GetPlayers() do
		local root = aliveRoot(player)
		if root then
			roots[player] = root
		end
	end
	for _, h in hazards do
		local phase = WorldLogic.hazardPhase(h.Def, now)
		setHazardLook(h, phase)
		if phase == "On" then
			for player, root in roots do
				local p = root.Position
				if WorldLogic.inHazard(h.Def, { p.X, p.Y - 3, p.Z }) then
					-- Toxic Night (EventService) raises hazard damage in one tier
					local damage = math.floor(h.Def.Damage * (hazardScale[h.Def.Tier] or 1) + 0.5)
					CombatService:DamagePlayer(player, damage) -- safe zones take 0 inside DamagePlayer
				end
			end
		end
	end
end

---------------------------------------------------------------------------------------------------

function EnemyService:Init() end

---------------------------------------------------------------------------------------------------
-- Server events (EventService)
---------------------------------------------------------------------------------------------------

--[[
	Spawns a one-off enemy (or boss when isBoss) for a server event. It fights and rewards like a
	normal enemy, never respawns and is removed by ClearEvent. EnemyKilled carries the tag as its
	4th argument so EventService can count participation. Returns nil for unknown ids.
]]
function EnemyService:SpawnEventEnemy(
	enemyId: string,
	position: Vector3,
	tier: number,
	region: string,
	tag: string,
	isBoss: boolean
): Model?
	local base = if isBoss then CombatConfig.Bosses[enemyId] else CombatConfig.Enemies[enemyId]
	if not base or (not isBoss and base.Add) then
		warn("[EnemyService] event enemy id not usable: " .. enemyId)
		return nil
	end
	local info = if isBoss then base else WorldLogic.scaleEnemy(base, region, WorldConfig)
	local state = spawnEnemy(enemyId, info, position, tier, isBoss, region)
	state.EventTag = tag
	state.Model:SetAttribute("EventTag", tag)
	return state.Model
end

-- Removes every living enemy spawned with this tag (no rewards). Safe to call more than once.
function EnemyService:ClearEvent(tag: string)
	for _, state in enemies do
		if state.EventTag == tag and not state.Dead then
			if state.IsBoss then
				clearSummons(state)
				if state.ShieldBubble then
					state.ShieldBubble:Destroy()
					state.ShieldBubble = nil
				end
			end
			despawn(state)
		end
	end
end

-- Hazard damage multiplier for one tier (1 = normal). Used by Toxic Night.
function EnemyService:SetHazardScale(tier: number, scale: number)
	hazardScale[tier] = if scale == 1 then nil else math.clamp(scale, 0, 3)
end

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
		state.LastHit[attacker] = os.clock()
		-- Hitting an add or a node counts as fighting its boss (contribution + combat tag).
		local boss = if state.IsAdd then state.Owner else state
		if boss and boss.IsBoss and not boss.Dead then
			CombatStateService:TagBossCombat(attacker)
			if boss ~= state then
				boss.LastHit[attacker] = os.clock()
				boss.Damage[attacker] = boss.Damage[attacker] or 0
			end
		end
		if not state.Target and isValidTarget(state, attacker) then
			state.Target = attacker
		end
	end)

	local refs = MapService:GetRefs()
	enemyFolder = refs.RuntimeFolders.Enemies
	fxFolder = Instance.new("Folder")
	fxFolder.Name = "EnemyFX"
	fxFolder.Parent = enemyFolder.Parent
	local hazardFolder = Instance.new("Folder")
	hazardFolder.Name = "Hazards"
	hazardFolder.Parent = enemyFolder.Parent

	for _, marker in refs.EnemySpawns do
		local info = CombatConfig.Enemies[marker.EnemyId]
		if not info then
			warn("[EnemyService] enemy spawn marker uses unknown EnemyId " .. marker.EnemyId)
		elseif info.Add then
			warn("[EnemyService] enemy spawn marker uses a boss add (" .. marker.EnemyId .. "); skipped")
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

	local hazards = buildHazards(hazardFolder)
	task.spawn(function()
		while true do
			task.wait(WorldConfig.HazardTick)
			hazardTick(hazards)
		end
	end)

	task.spawn(function()
		while true do
			task.wait(AI_INTERVAL)
			local now = os.clock()
			local positions = playerPositions()
			for _, state in enemies do
				if not state.Dead and state.Humanoid.Health > 0 then
					-- Hurt bosses/guardians keep updating while nobody is near, so their reset still runs.
					local needsReset = (state.IsBoss or state.Info.Guardian == true)
						and state.Humanoid.Health < state.Humanoid.MaxHealth
					if needsReset or state.IsAdd or isActive(state, positions) then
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
