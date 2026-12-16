--!strict
--[[
	CompanionService
	================
	The mutant team (backpack loadout) fighting beside the hunter in PvE.

	  DEPLOY  when the hunter enters combat (CombatStateService.CombatStarted)
	  RECALL  when combat ends (timeout / safe zone / death / leave) or during quest parkour

	PERFORMANCE (16 players x 10 slots = 160 creatures)
	  The team is ONE combat actor per player on the server: no Humanoids, no pathfinding, no
	  physics. One scheduler loop runs every CompanionConfig.TickSeconds for all players:
	    1. pick / keep a target: the nearest live enemy within range of the hunter,
	    2. deal the team's damage for the tick (CompanionLogic.summarize -> Dps) through
	       CombatService:DamageEnemy (same credit path as weapon hits),
	    3. heal in pulses (healers), and keep the guard/boost attributes that CombatService reads.
	  Clients draw the creatures from player attributes (CompanionController); damage never
	  depends on client animation.

	Attributes on the player (server-set; clients only read them):
	  CompanionDeployed (bool), CompanionTeam ("SPECIES:stage:rarity|..."), CompanionTargetPos
	  (Vector3?), CompanionAttackAt / CompanionHealAt (server time of the last pulse),
	  CompanionGuard / CompanionBoost (numbers read by CombatService).
	Companions never target players (CombatService:DamageEnemy refuses player characters).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local CompanionConfig = require(Shared.Config.CompanionConfig)
local SpeciesConfig = require(Shared.Config.SpeciesConfig)
local MutantConfig = require(Shared.Config.MutantConfig)
local RarityConfig = require(Shared.Config.RarityConfig)
local BiomeConfig = require(Shared.Config.BiomeConfig)
local CompanionLogic = require(Shared.Logic.CompanionLogic)

local PlayerDataService = require(script.Parent.PlayerDataService)
local CombatStateService = require(script.Parent.CombatStateService)
local EquipmentService = require(script.Parent.EquipmentService)
local CombatService = require(script.Parent.CombatService)
local ModelFactory = require(script.Parent.Parent.World.ModelFactory)

local CompanionService = {}

local CONFIGS = {
	Companion = CompanionConfig,
	Species = SpeciesConfig,
	Growth = MutantConfig.Growth,
	Rarity = RarityConfig,
	Biome = BiomeConfig,
}

type State = {
	Summary: CompanionLogic.Summary,
	Target: Model?,
	HealCredit: number, -- accumulated heal fraction until the next pulse
	NextHealAt: number,
}
local deployed: { [Player]: State } = {}

local function now(): number
	return workspace:GetServerTimeNow()
end

local function teamMutants(data: any): { any }
	local list = {}
	for _, id in data.Team do
		local mutant = data.Mutants[id]
		if mutant then
			table.insert(list, mutant)
		end
	end
	return list
end

local function teamString(data: any): string
	local parts = {}
	for _, mutant in teamMutants(data) do
		table.insert(parts, string.format("%s:%d:%s", mutant.SpeciesId, mutant.Stage or 1, mutant.Rarity))
	end
	return table.concat(parts, "|")
end

local function clearAttributes(player: Player)
	player:SetAttribute("CompanionDeployed", false)
	player:SetAttribute("CompanionTeam", "")
	player:SetAttribute("CompanionTargetPos", nil)
	player:SetAttribute("CompanionGuard", 0)
	player:SetAttribute("CompanionBoost", 0)
end

function CompanionService:Recall(player: Player)
	if deployed[player] then
		deployed[player] = nil
		clearAttributes(player)
	end
end

function CompanionService:Deploy(player: Player)
	local data = PlayerDataService:GetData(player)
	if not data or #data.Team == 0 or player:GetAttribute("ParkourProgress") ~= nil then
		return
	end
	local summary = CompanionLogic.summarize(teamMutants(data), CONFIGS)
	if summary.Count == 0 then
		return
	end
	deployed[player] = { Summary = summary, Target = nil, HealCredit = 0, NextHealAt = now() }
	player:SetAttribute("CompanionTeam", teamString(data))
	player:SetAttribute("CompanionGuard", summary.Guard)
	player:SetAttribute("CompanionBoost", summary.Boost)
	player:SetAttribute("CompanionDeployed", true)
end

function CompanionService:IsDeployed(player: Player): boolean
	return deployed[player] ~= nil
end

local function aliveRoot(player: Player): (Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return humanoid, root
	end
	return nil, nil
end

type EnemyInfo = { Model: Model, Position: Vector3 }

-- All live enemies once per tick (shared by every player: O(players x enemies), both small).
local function liveEnemies(): { EnemyInfo }
	local list: { EnemyInfo } = {}
	for _, instance in CollectionService:GetTagged(ModelFactory.Tags.Enemy) do
		if instance:IsA("Model") and instance:IsDescendantOf(workspace) then
			local humanoid = instance:FindFirstChildOfClass("Humanoid")
			local root = instance.PrimaryPart or instance:FindFirstChild("HumanoidRootPart")
			if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
				table.insert(list, { Model = instance, Position = root.Position })
			end
		end
	end
	return list
end

local function isValidTarget(model: Model?, from: Vector3, range: number): boolean
	if not model or not model:IsDescendantOf(workspace) then
		return false
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model.PrimaryPart or model:FindFirstChild("HumanoidRootPart")
	return humanoid ~= nil
		and humanoid.Health > 0
		and root ~= nil
		and root:IsA("BasePart")
		and (root.Position - from).Magnitude <= range
end

local function step(dt: number)
	local enemies = liveEnemies()
	local t = now()
	local processed = 0
	for player, state in deployed do
		processed += 1
		if processed > CompanionConfig.MaxPlayersPerTick then
			break
		end
		local humanoid, root = aliveRoot(player)
		if not humanoid or not root or player:GetAttribute("ParkourProgress") ~= nil then
			CompanionService:Recall(player)
			continue
		end
		local summary = state.Summary
		local position = root.Position

		-- Keep the current target while it is valid (no flicker), otherwise take the nearest.
		if not isValidTarget(state.Target, position, summary.Range) then
			state.Target = nil
			local best = summary.Range
			for _, enemy in enemies do
				local distance = (enemy.Position - position).Magnitude
				if distance <= best then
					best = distance
					state.Target = enemy.Model
				end
			end
		end

		local target = state.Target
		if target and summary.Dps > 0 then
			local dealt = CombatService:DamageEnemy(target, player, summary.Dps * dt)
			if dealt > 0 then
				local targetRoot = target.PrimaryPart or target:FindFirstChild("HumanoidRootPart")
				if targetRoot and targetRoot:IsA("BasePart") then
					player:SetAttribute("CompanionTargetPos", targetRoot.Position)
				end
				player:SetAttribute("CompanionAttackAt", t)
			end
		else
			player:SetAttribute("CompanionTargetPos", nil)
		end

		-- Healing in pulses (bounded by HealCap per second).
		if summary.HealPerSecond > 0 then
			state.HealCredit += summary.HealPerSecond * dt
			if t >= state.NextHealAt then
				state.NextHealAt = t + CompanionConfig.HealPulseSeconds
				if humanoid.Health < humanoid.MaxHealth and state.HealCredit > 0 then
					humanoid.Health =
						math.min(humanoid.MaxHealth, humanoid.Health + humanoid.MaxHealth * state.HealCredit)
					player:SetAttribute("CompanionHealAt", t)
				end
				state.HealCredit = 0
			end
		end
	end
end

function CompanionService:Start()
	CombatStateService.CombatStarted:Connect(function(player: Player)
		CompanionService:Deploy(player)
	end)
	CombatStateService.CombatEnded:Connect(function(player: Player, _reason: string)
		CompanionService:Recall(player) -- timeout, safe zone, death or leave
	end)
	-- The team can't change in combat (TeamLogic), but a reduced backpack can shrink it.
	EquipmentService.LoadoutChanged:Connect(function(player: Player)
		if deployed[player] then
			CompanionService:Recall(player)
			if CombatStateService:IsInCombat(player) then
				CompanionService:Deploy(player)
			end
		end
	end)
	PlayerDataService.PlayerReady:Connect(function(player: Player)
		clearAttributes(player)
	end)
	PlayerDataService.PlayerLeaving:Connect(function(player: Player)
		deployed[player] = nil
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		deployed[player] = nil
	end)

	task.spawn(function()
		local last = os.clock()
		while true do
			task.wait(CompanionConfig.TickSeconds)
			local clock = os.clock()
			local dt = math.min(clock - last, CompanionConfig.TickSeconds * 3)
			last = clock
			local ok, err = pcall(step, dt)
			if not ok then
				warn("[CompanionService] tick failed: " .. tostring(err))
			end
		end
	end)
end

return CompanionService
