--!strict
-- Keep the physical enemy on the server. A small set of client-only, non-queryable
-- visual rigs follows the nearest NPCs. Never change root parts, shields or telegraphs.
local Tags = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Wildlife = require(Shared.Config.WildlifeConfig)
local Art = require(Shared.Art.WildlifeArt)
local Animator = require(Shared.Art.CreatureAnimator)
local Controller = {}
local proxyNames: { [string]: boolean } = { Body = true, Head = true, Eye = true, Deco = true, Crown = true }
local player = Players.LocalPlayer

type Skin = {
	visual: Model,
	anim: Animator.Animator,
	root: BasePart,
	humanoid: Humanoid,
	mask: { [BasePart]: number },
	added: RBXScriptConnection?,
	yaw: number,
	previous: Vector3,
	health: number,
	move: number,
	drop: number,
	lastDetail: boolean?,
}
type Pick = { model: Model, root: BasePart, human: Humanoid, id: string, boss: boolean, score: number }
local live: { [Model]: Skin } = {}
local choices: { Pick } = {}
local folder = Instance.new("Folder")
folder.Name = "LocalWildlife"

local function retire(model: Model)
	local item = live[model]
	if not item then
		return
	end
	live[model] = nil
	if item.added then
		item.added:Disconnect()
	end
	for part, value in item.mask do
		if part.Parent then
			part.LocalTransparencyModifier = value
		end
	end
	item.anim:destroy()
	item.visual:Destroy()
end

local function heading(root: BasePart): number
	local dir = root.CFrame.LookVector
	return math.atan2(-dir.X, -dir.Z)
end
local function pose(item: Skin): CFrame
	local p = item.root.Position
	return CFrame.new(p.X, p.Y - item.drop, p.Z) * CFrame.Angles(0, item.yaw, 0)
end

local function acquire(candidate: Pick)
	local model, root, human = candidate.model, candidate.root, candidate.human
	local visual, plan = Art.build(candidate.id, candidate.boss, root.Size, root.Color)
	local box, sz = visual:GetBoundingBox()
	local bottom = box.Position.Y - sz.Y / 2
	local item: Skin = {
		visual = visual,
		anim = Animator.new(visual, plan),
		root = root,
		humanoid = human,
		mask = {},
		added = nil,
		yaw = heading(root),
		previous = root.Position,
		health = human.Health,
		move = 0,
		drop = root.Size.Y * 0.5 + human.HipHeight + bottom,
	}
	visual:PivotTo(pose(item))
	visual.Parent = folder
	local function mask(child: Instance)
		if child:IsA("BasePart") and proxyNames[child.Name] and item.mask[child] == nil then
			item.mask[child] = child.LocalTransparencyModifier
			child.LocalTransparencyModifier = 1
		end
	end
	item.added = model.ChildAdded:Connect(mask)
	for _, child in model:GetChildren() do
		mask(child)
	end
	live[model] = item
end

local function scan(eye: Vector3)
	table.clear(choices)
	for _, model in Tags:GetTagged("Enemy") do
		if not model:IsA("Model") or not model:IsDescendantOf(workspace) then
			continue
		end
		local id = model:GetAttribute("EnemyId")
		if type(id) ~= "string" or not (Wildlife.Rig[id] or Wildlife.Original[id]) then
			continue
		end
		local root = model:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") then
			continue
		end
		local d = (root.Position - eye).Magnitude
		local boss = model:HasTag("Boss")
		local radius = if boss then Wildlife.BossRange else Wildlife.Range
		local retained = live[model] ~= nil
		if d > radius + (if retained then 14 else 0) then
			continue
		end
		local human = model:FindFirstChildOfClass("Humanoid")
		if not human or human.Health <= 0 then
			continue
		end
		local score = d * (if retained then 0.85 else 1) * (if boss then 0.54 else 1)
		table.insert(choices, { model = model, id = id, root = root, human = human, boss = boss, score = score })
	end
	table.sort(choices, function(a: Pick, b: Pick)
		return a.score < b.score
	end)
	local active: { [Model]: boolean } = {}
	local limit = math.min(Wildlife.Limit, #choices)
	for i = 1, limit do
		active[choices[i].model] = true
	end
	for model in live do
		if not active[model] then
			retire(model)
		end
	end
	for i = 1, limit do
		local entry = choices[i]
		if not live[entry.model] then
			acquire(entry)
		end
	end
end

local function animate(camera: Camera, dt: number)
	local eye = camera.CFrame.Position
	local reduced = player:GetAttribute("ReducedMotion") == true
	for model, item in live do
		local root = item.root
		local human = item.humanoid
		if
			root.Parent ~= model
			or human.Parent ~= model
			or not model:IsDescendantOf(workspace)
			or human.Health <= 0
		then
			retire(model)
			continue
		end
		local p = root.Position
		local delta = p - item.previous
		item.previous = p
		local turn = (heading(root) - item.yaw + math.pi) % (2 * math.pi) - math.pi
		local a = if delta.Magnitude > 10 then 1 else 1 - math.exp(-16 * dt)
		item.yaw += turn * a
		local stride = Vector3.new(delta.X, 0, delta.Z).Magnitude
		local moving = math.clamp(stride / (math.max(1, human.WalkSpeed) * dt), 0, 1)
		item.move += (moving - item.move) * a
		local rel = p - eye
		local near = rel.Magnitude < Wildlife.DetailRange and rel:Dot(camera.CFrame.LookVector) > -6
		if human.Health < item.health and near and not reduced then
			item.anim:play("Hit")
		end
		item.health = human.Health
		local detail = near and not reduced
		-- Skip stationary distant models. Reset the detailed pose on the first frame after a transition.
		if detail or item.lastDetail ~= detail or delta.Magnitude > 0.001 or math.abs(turn) > 0.001 then
			if not detail and item.lastDetail then
				item.anim:update(pose(item), 0, 0, true)
			end
			item.anim:update(pose(item), os.clock(), item.move, detail)
			item.lastDetail = detail
		end
	end
end

function Controller.Start()
	folder.Parent = workspace
	local removed = Tags:GetInstanceRemovedSignal("Enemy"):Connect(function(model)
		if model:IsA("Model") then
			retire(model)
		end
	end)
	local scanAge, age = 1, 0
	local heartbeat = RunService.Heartbeat:Connect(function(dt)
		age += dt
		scanAge += dt
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		if scanAge >= 1 / 3 then
			scanAge = 0
			scan(camera.CFrame.Position)
		end
		if age >= 0.05 then
			animate(camera, age)
			age = 0
		end
	end)
	script.Destroying:Connect(function()
		removed:Disconnect()
		heartbeat:Disconnect()
		for model in live do
			retire(model)
		end
		folder:Destroy()
	end)
end
return Controller
