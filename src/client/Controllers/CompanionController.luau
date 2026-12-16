--!strict
--[[
	CompanionController
	===================
	Draws every hunter's deployed mutant team (display only; the server decides all damage).

	Reads the player attributes set by CompanionService:
	  CompanionDeployed, CompanionTeam ("SPECIES:stage:rarity|..."), CompanionTargetPos,
	  CompanionAttackAt, CompanionHealAt.
	Models come from CreatureFactory (same models as the lab/arena) and are animated by
	CreatureAnimator. They live in a client-only folder, never collide and are never queried.

	Performance / LOD (CompanionConfig):
	  * up to MaxVisible creatures per client, nearest hunters first; the rest are hidden,
	  * full segment animation within FullDetailDistance, whole-model movement further away
	    (updated at ~10 Hz), hidden beyond DrawDistance,
	  * big species are scaled down to WorldMaxHeight in the world (full size in the lab/arena).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CompanionConfig = require(Shared.Config.CompanionConfig)
local SpeciesConfig = require(Shared.Config.SpeciesConfig)
local CompanionLogic = require(Shared.Logic.CompanionLogic)
local CreatureFactory = require(Shared.Art.CreatureFactory)
local CreatureAnimator = require(Shared.Art.CreatureAnimator)

local CompanionController = {}

type Creature = {
	SpeciesId: string,
	Model: Model,
	Animator: CreatureAnimator.Animator,
	Position: Vector3, -- smoothed ground position
	Facing: Vector3,
	GroundY: number,
	NextGroundCheck: number,
	Visible: boolean,
	LastFarUpdate: number,
	Role: string,
}
type Group = {
	Team: string,
	Creatures: { Creature },
	LastAttackAt: number,
	LastHealAt: number,
	NextAttacker: number,
}

local folder: Folder
local groups: { [Player]: Group } = {}
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function parseTeam(text: string): { { SpeciesId: string, Stage: number, Rarity: string } }
	local list = {}
	for entry in string.gmatch(text, "[^|]+") do
		local id, stage, rarity = string.match(entry, "^([%w_]+):(%d):(%w+)$")
		if id and SpeciesConfig.Species[id] then
			table.insert(list, { SpeciesId = id, Stage = tonumber(stage) or 1, Rarity = rarity or "Common" })
		end
	end
	return list
end

local function flash(position: Vector3, color: Color3, size: number)
	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Material = Enum.Material.Neon
	ring.Color = color
	ring.Transparency = 0.3
	ring.Size = Vector3.new(0.2, size * 0.4, size * 0.4)
	ring.CFrame = CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = folder
	local tween = TweenService:Create(
		ring,
		TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(0.2, size, size), Transparency = 1 }
	)
	tween:Play()
	tween.Completed:Once(function()
		ring:Destroy()
	end)
end

local function buildCreature(entry: any, at: Vector3): Creature
	local model = CreatureFactory.build(entry.SpeciesId, { Stage = entry.Stage, Rarity = entry.Rarity })
	local height = tonumber(model:GetAttribute("Height")) or 3
	if height > CompanionConfig.WorldMaxHeight then
		model:ScaleTo(CompanionConfig.WorldMaxHeight / height)
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CastShadow = false
		end
	end
	local species = SpeciesConfig.Species[entry.SpeciesId]
	local animator = CreatureAnimator.new(model, species.Plan)
	model:PivotTo(CFrame.new(at))
	model.Parent = folder
	animator:play("Reveal")
	flash(at + Vector3.new(0, 0.2, 0), Color3.fromRGB(60, 220, 200), 5)
	return {
		SpeciesId = entry.SpeciesId,
		Model = model,
		Animator = animator,
		Position = at,
		Facing = Vector3.new(0, 0, -1),
		GroundY = at.Y,
		NextGroundCheck = 0,
		Visible = true,
		LastFarUpdate = 0,
		Role = species.Role,
	}
end

local function destroyGroup(player: Player, animated: boolean)
	local group = groups[player]
	if not group then
		return
	end
	groups[player] = nil
	for _, creature in group.Creatures do
		local model = creature.Model
		if animated and creature.Visible then
			creature.Animator:play("Recall")
			flash(creature.Position + Vector3.new(0, 0.2, 0), Color3.fromRGB(60, 220, 200), 4)
			task.delay(0.35, function()
				creature.Animator:destroy()
				model:Destroy()
			end)
		else
			creature.Animator:destroy()
			model:Destroy()
		end
	end
end

local function hunterRoot(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function syncPlayer(player: Player)
	local deployed = player:GetAttribute("CompanionDeployed") == true
	local team = player:GetAttribute("CompanionTeam")
	if not deployed or type(team) ~= "string" or team == "" then
		destroyGroup(player, true)
		return
	end
	local group = groups[player]
	if group and group.Team == team then
		return
	end
	destroyGroup(player, false)
	local root = hunterRoot(player)
	if not root then
		return
	end
	local creatures = {}
	for _, entry in parseTeam(team) do
		table.insert(creatures, buildCreature(entry, root.Position))
	end
	groups[player] = { Team = team, Creatures = creatures, LastAttackAt = 0, LastHealAt = 0, NextAttacker = 1 }
end

local function groundAt(position: Vector3): number?
	local result = workspace:Raycast(position + Vector3.new(0, 6, 0), Vector3.new(0, -30, 0), rayParams)
	return if result then result.Position.Y else nil
end

local function updateAll(dt: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local cameraPos = camera.CFrame.Position
	local clock = os.clock()
	local serverNow = workspace:GetServerTimeNow()

	-- LOD: nearest hunters first, at most MaxVisible creatures drawn.
	type Entry = { Player: Player, Distance: number }
	local order: { Entry } = {}
	for player in groups do
		local root = hunterRoot(player)
		if root then
			table.insert(order, { Player = player, Distance = (root.Position - cameraPos).Magnitude })
		end
	end
	table.sort(order, function(a: Entry, b: Entry): boolean
		return a.Distance < b.Distance
	end)
	local budget = CompanionConfig.MaxVisible

	local excluded = { folder :: Instance }
	for player in groups do
		if player.Character then
			table.insert(excluded, player.Character)
		end
	end
	rayParams.FilterDescendantsInstances = excluded

	for _, item in order do
		local player = item.Player
		local group = groups[player]
		local root = hunterRoot(player)
		if not group or not root then
			continue
		end
		-- Attack / heal pulses from the server
		local attackAt = player:GetAttribute("CompanionAttackAt")
		if type(attackAt) == "number" and attackAt > group.LastAttackAt then
			group.LastAttackAt = attackAt
			local count = #group.Creatures
			if count > 0 then
				local creature = group.Creatures[(group.NextAttacker - 1) % count + 1]
				group.NextAttacker += 1
				creature.Animator:play("Attack")
			end
		end
		local healAt = player:GetAttribute("CompanionHealAt")
		if type(healAt) == "number" and healAt > group.LastHealAt then
			group.LastHealAt = healAt
			if item.Distance < CompanionConfig.DrawDistance then
				flash(root.Position - Vector3.new(0, 2.5, 0), Color3.fromRGB(80, 230, 120), 7)
			end
		end
		local targetPos = player:GetAttribute("CompanionTargetPos")
		local engaging = typeof(targetPos) == "Vector3" and serverNow - group.LastAttackAt < 1.5

		local look = root.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		local yaw = if flat.Magnitude > 0.01 then CFrame.lookAt(Vector3.zero, flat.Unit) else CFrame.identity
		local base = CFrame.new(root.Position) * yaw
		local count = #group.Creatures

		for index, creature in group.Creatures do
			local visible = item.Distance <= CompanionConfig.DrawDistance and budget > 0
			if visible then
				budget -= 1
			end
			if visible ~= creature.Visible then
				creature.Visible = visible
				creature.Model.Parent = if visible then folder else nil
			end
			if not visible then
				continue
			end
			local x, z = CompanionLogic.formationOffset(index, count, CompanionConfig.FollowDistance)
			local goal = (base * CFrame.new(x, 0, z)).Position
			if engaging and (creature.Role == "Attacker" or creature.Role == "Scout") then
				-- Attackers step toward the target (not into it).
				local toTarget = (targetPos :: Vector3) - goal
				local flatDir = Vector3.new(toTarget.X, 0, toTarget.Z)
				if flatDir.Magnitude > 6 then
					goal += flatDir.Unit * math.min(flatDir.Magnitude - 6, 10)
				end
			end
			if clock >= creature.NextGroundCheck then
				creature.NextGroundCheck = clock + 0.25
				creature.GroundY = groundAt(goal) or (root.Position.Y - 3)
			end
			goal = Vector3.new(goal.X, creature.GroundY, goal.Z)
			local alpha = 1 - math.exp(-dt * 6)
			local delta = goal - creature.Position
			if delta.Magnitude > 40 then
				creature.Position = goal -- teleported / respawned: snap
			else
				creature.Position += delta * alpha
			end
			local faceDir = if engaging then (targetPos :: Vector3) - creature.Position else flat
			faceDir = Vector3.new(faceDir.X, 0, faceDir.Z)
			if faceDir.Magnitude > 0.1 then
				creature.Facing = creature.Facing:Lerp(faceDir.Unit, alpha)
			end
			local cf = CFrame.lookAt(creature.Position, creature.Position + creature.Facing)
			local detail = item.Distance <= CompanionConfig.FullDetailDistance
			if detail then
				creature.Animator:update(cf, clock, math.clamp(delta.Magnitude / 4, 0, 1), true)
			elseif clock - creature.LastFarUpdate > 0.1 then
				creature.LastFarUpdate = clock
				creature.Animator:update(cf, clock, 0, false)
			end
		end
	end
end

local function watch(player: Player)
	for _, name in { "CompanionDeployed", "CompanionTeam" } do
		player:GetAttributeChangedSignal(name):Connect(function()
			syncPlayer(player)
		end)
	end
	player.CharacterAdded:Connect(function()
		destroyGroup(player, false)
		task.defer(syncPlayer, player)
	end)
	syncPlayer(player)
end

function CompanionController.Start()
	folder = Instance.new("Folder")
	folder.Name = "LocalCompanions" -- client-only: never replicated, never saved
	folder.Parent = workspace
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function(player: Player)
		destroyGroup(player, false)
	end)
	RunService.Heartbeat:Connect(function(dt: number)
		local ok, err = pcall(updateAll, dt)
		if not ok then
			warn("[CompanionController] " .. tostring(err))
		end
	end)
end

return CompanionController
