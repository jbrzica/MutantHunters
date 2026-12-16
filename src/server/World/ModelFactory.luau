--!strict
--[[
	ModelFactory
	============
	Builds placeholder models from plain Parts (no asset IDs):
	  - capsules (glowing ball colored by rarity)
	  - mutants (simple creature colored/textured by mutation, with effects)
	  - enemies and bosses (Humanoid NPCs)
	  - weapon Tools

	Replace these with real models later by changing ONLY this file.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local RarityConfig = require(Shared.Config.RarityConfig)
local BiomeConfig = require(Shared.Config.BiomeConfig)
local MutantConfig = require(Shared.Config.MutantConfig)
local CombatConfig = require(Shared.Config.CombatConfig)
local GameConfig = require(Shared.Config.GameConfig)
local Format = require(Shared.Util.Format)
local MutantLogic = require(Shared.Logic.MutantLogic)
local EggConfig = require(Shared.Config.EggConfig)
local EggLogic = require(Shared.Logic.EggLogic)
local SpeciesConfig = require(Shared.Config.SpeciesConfig)
local CreatureFactory = require(Shared.Art.CreatureFactory)
local Build = require(script.Parent.Build)

local ModelFactory = {}

-- Tags used by client scripts (EffectsController) and server queries.
ModelFactory.Tags = {
	Capsule = "Capsule",
	Mutant = "MutantDisplay",
	Enemy = "Enemy",
	Boss = "Boss",
}

---------------------------------------------------------------------------------------------------
-- Capsules
---------------------------------------------------------------------------------------------------

function ModelFactory.createCapsule(id: string, rarity: string, tier: number): (BasePart, ProximityPrompt)
	local info = RarityConfig.Rarities[rarity] or RarityConfig.Rarities.Common
	local size = info.CapsuleSize
	local part = Build.part({
		Name = "Capsule",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(size, size, size),
		Color = Build.rgb(info.Color),
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanTouch = false,
	})
	part:SetAttribute("CapsuleId", id)
	part:SetAttribute("Rarity", rarity)
	part:SetAttribute("Tier", tier)
	local light = Instance.new("PointLight")
	light.Color = part.Color
	light.Range = 6 + info.Index * 2
	light.Brightness = 1.5
	light.Parent = part
	local tierName = if BiomeConfig.Tiers[tier] then "T" .. tier else "?"
	local label = Build.billboard(part, string.format("%s Capsule (%s)", info.DisplayName, tierName), 2.2, 180, 30, 70)
	label.TextColor3 = part.Color
	local prompt = Build.prompt(
		part,
		"Pick Up",
		info.DisplayName .. " Capsule",
		GameConfig.CapsulePromptHoldSeconds,
		GameConfig.PickupDistance - 2
	)
	CollectionService:AddTag(part, ModelFactory.Tags.Capsule)
	return part, prompt
end

--[[
	The capsule bundle shown above a carrier's head: ONE glowing ball in the colour of the rarest
	carried capsule, with a "x3" label. (Carried capsules have no world part of their own; they are
	re-created as world capsules when dropped.) Not tagged as a Capsule and has no prompt.
]]
function ModelFactory.createCarriedBundle(rarity: string, count: number): BasePart
	local info = RarityConfig.Rarities[rarity] or RarityConfig.Rarities.Common
	local size = info.CapsuleSize
	local part = Build.part({
		Name = "CarriedCapsules",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(size, size, size),
		Color = Build.rgb(info.Color),
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanTouch = false,
		CanQuery = false,
		Anchored = false,
	})
	-- Massless so the bundle never slows or tips the character it is welded to.
	part.Massless = true
	local light = Instance.new("PointLight")
	light.Color = part.Color
	light.Range = 6 + info.Index * 2
	light.Brightness = 1.5
	light.Parent = part
	local label = Build.billboard(part, if count > 1 then "x" .. count else info.DisplayName, 2, 120, 30, 90)
	label.TextColor3 = part.Color
	return part
end

---------------------------------------------------------------------------------------------------
-- Mutants
---------------------------------------------------------------------------------------------------

local function addMutationEffect(target: BasePart, effect: string, color: Color3)
	if effect == "Sparkles" then
		local sparkles = Instance.new("Sparkles")
		sparkles.SparkleColor = color
		sparkles.Parent = target
	elseif effect == "Smoke" then
		local smoke = Instance.new("Smoke")
		smoke.Color = color
		smoke.Size = 1
		smoke.RiseVelocity = 2
		smoke.Opacity = 0.15
		smoke.Parent = target
	elseif effect == "Fire" then
		local fire = Instance.new("Fire")
		fire.Color = Color3.fromRGB(120, 0, 200)
		fire.SecondaryColor = Color3.fromRGB(10, 0, 20)
		fire.Size = 3
		fire.Heat = 2
		fire.Parent = target
	elseif effect == "Light" or effect == "Flicker" then
		local light = Instance.new("PointLight")
		light.Color = color
		light.Range = 10
		light.Brightness = 2
		light.Parent = target
	end
end

function ModelFactory.createMutant(mutant: any): Model
	-- v4: every catalog species has a real procedural creature model (shared/Art/CreatureFactory).
	if type(mutant.SpeciesId) == "string" and SpeciesConfig.Species[mutant.SpeciesId] then
		local creature = CreatureFactory.build(mutant.SpeciesId, {
			Stage = mutant.Stage or 1,
			Rarity = mutant.Rarity,
			Mutation = mutant.Mutation,
		})
		creature.Name = "Mutant"
		local rarityInfo = RarityConfig.Rarities[mutant.Rarity] or RarityConfig.Rarities.Common
		local root = creature.PrimaryPart :: BasePart
		local height = tonumber(creature:GetAttribute("Height")) or 4
		local label = Build.billboard(
			root,
			string.format(
				"%s  Lv %d\n%s  +%s/s",
				CreatureFactory.stageName(mutant.SpeciesId, mutant.Stage or 1),
				mutant.Level or 1,
				rarityInfo.DisplayName,
				Format.abbreviate(MutantLogic.getIncome(mutant, MutantConfig))
			),
			height + 1.5,
			200,
			50,
			50
		)
		label.TextColor3 = Build.rgb(rarityInfo.Color)
		creature:SetAttribute("MutantId", mutant.Id)
		CollectionService:AddTag(creature, ModelFactory.Tags.Mutant)
		return creature
	end
	-- Fallback for anything without a catalog species (should not happen after the v4 repair).
	local mutation = MutantConfig.Mutations[mutant.Mutation] or MutantConfig.Mutations.Normal
	local speciesInfo: any = nil
	for _, species in MutantLogic.getSpeciesList(mutant.Tier, mutant.Rarity, MutantConfig) do
		if species.Name == mutant.Species then
			speciesInfo = species
		end
	end
	if not speciesInfo then
		-- Mutants hatched from eggs can be egg-only species (EggConfig.Species)
		speciesInfo = EggLogic.findSpecies(EggConfig, mutant.Species)
	end
	local scale = if speciesInfo then speciesInfo.Scale else 1
	local rarityInfo = RarityConfig.Rarities[mutant.Rarity] or RarityConfig.Rarities.Common
	scale *= 1 + (rarityInfo.Index - 1) * 0.06
	local baseColor = if mutation.Color
		then Build.rgb(mutation.Color)
		elseif speciesInfo then Build.rgb(speciesInfo.Color)
		else Color3.fromRGB(150, 150, 150)
	local material = (Enum.Material :: any)[mutation.Material] or Enum.Material.SmoothPlastic

	local model = Instance.new("Model")
	model.Name = "Mutant"
	local body = Build.part({
		Name = "Body",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(3, 2.6, 3.4) * scale,
		Color = baseColor,
		Material = material,
		CanCollide = false,
		Parent = model,
	})
	local head = Build.part({
		Name = "Head",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(1.9, 1.9, 1.9) * scale,
		Color = baseColor,
		Material = material,
		CanCollide = false,
		Parent = model,
	})
	head.CFrame = CFrame.new(0, 1.3 * scale, -1.4 * scale)
	for _, side in { -1, 1 } do
		local eye = Build.part({
			Name = "Eye",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(0.45, 0.45, 0.45) * scale,
			Color = Build.rgb(rarityInfo.Color),
			Material = Enum.Material.Neon,
			CanCollide = false,
			Parent = model,
		})
		eye.CFrame = CFrame.new(side * 0.45 * scale, 1.55 * scale, -2.2 * scale)
	end
	for _, pos in { { -0.9, -0.9 }, { 0.9, -0.9 }, { -0.9, 0.9 }, { 0.9, 0.9 } } do
		Build.part({
			Name = "Leg",
			Size = Vector3.new(0.5, 1.2, 0.5) * scale,
			Position = Vector3.new(pos[1], -1.3, pos[2]) * scale,
			Color = baseColor:Lerp(Color3.new(0, 0, 0), 0.3),
			Material = material,
			CanCollide = false,
			Parent = model,
		})
	end
	model.PrimaryPart = body
	addMutationEffect(body, mutation.Effect, baseColor)

	local income = MutantLogic.getIncome(mutant, MutantConfig)
	local mutationText = if mutant.Mutation == "Normal" then "" else (mutation.DisplayName .. " ")
	local label = Build.billboard(
		body,
		string.format(
			"%s%s\n%s  +%s/s",
			mutationText,
			mutant.Species,
			rarityInfo.DisplayName,
			Format.abbreviate(income)
		),
		3 * scale,
		200,
		50,
		50
	)
	label.TextColor3 = Build.rgb(rarityInfo.Color)

	model:SetAttribute("MutantId", mutant.Id)
	model:SetAttribute("Effect", mutation.Effect)
	CollectionService:AddTag(model, ModelFactory.Tags.Mutant)
	return model
end

---------------------------------------------------------------------------------------------------
-- Enemies
---------------------------------------------------------------------------------------------------

--[[
	Builds a simple Humanoid NPC: an invisible HumanoidRootPart plus a visible body welded to it.
	The Humanoid floats the root part HipHeight studs above the ground (no legs needed).
]]
function ModelFactory.createEnemy(enemyId: string, info: any, isBoss: boolean): (Model, Humanoid, BasePart)
	local size = Build.vec(info.Size)
	local model = Instance.new("Model")
	model.Name = info.DisplayName

	local root = Build.part({
		Name = "HumanoidRootPart",
		Size = Vector3.new(size.X, size.Y, size.Z),
		Color = Build.rgb(info.Color),
		Transparency = 1,
		Anchored = false,
		CanCollide = false,
		Parent = model,
	})
	local body = Build.part({
		Name = "Body",
		Shape = Enum.PartType.Ball,
		Size = size,
		Color = Build.rgb(info.Color),
		Material = if isBoss then Enum.Material.Slate else Enum.Material.Grass,
		Anchored = false,
		CanCollide = true,
		Parent = model,
	})
	body.CFrame = root.CFrame
	local head = Build.part({
		Name = "Head",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(size.X * 0.45, size.X * 0.45, size.X * 0.45),
		Color = Build.rgb(info.Color):Lerp(Color3.new(0, 0, 0), 0.25),
		Anchored = false,
		CanCollide = false,
		Parent = model,
	})
	head.CFrame = root.CFrame * CFrame.new(0, size.Y * 0.35, -size.Z * 0.45)
	for _, side in { -1, 1 } do
		local eye = Build.part({
			Name = "Eye",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * (size.X * 0.12),
			Color = Color3.fromRGB(255, 60, 30),
			Material = Enum.Material.Neon,
			Anchored = false,
			CanCollide = false,
			Parent = model,
		})
		eye.CFrame = head.CFrame * CFrame.new(side * size.X * 0.1, size.X * 0.05, -size.X * 0.2)
		local w = Instance.new("WeldConstraint")
		w.Part0 = head
		w.Part1 = eye
		w.Parent = eye
	end
	for _, part in { body, head } do
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = part
		weld.Parent = part
	end
	if isBoss then
		local crown = Build.part({
			Name = "Crown",
			Size = Vector3.new(size.X * 0.5, 1.2, size.X * 0.5),
			Color = Color3.fromRGB(150, 255, 60),
			Material = Enum.Material.Neon,
			Anchored = false,
			CanCollide = false,
			Parent = model,
		})
		crown.CFrame = head.CFrame * CFrame.new(0, size.X * 0.25, 0)
		local w = Instance.new("WeldConstraint")
		w.Part0 = head
		w.Part1 = crown
		w.Parent = crown
	end

	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R15 -- R15 uses HipHeight for legless rigs
	humanoid.HipHeight = 0.6
	humanoid.MaxHealth = info.MaxHealth
	humanoid.Health = info.MaxHealth
	humanoid.WalkSpeed = info.WalkSpeed
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.RequiresNeck = false
	humanoid.BreakJointsOnDeath = false
	humanoid.Parent = model
	model.PrimaryPart = root

	model:SetAttribute("EnemyId", enemyId)
	CollectionService:AddTag(model, if isBoss then ModelFactory.Tags.Boss else ModelFactory.Tags.Enemy)
	if isBoss then
		CollectionService:AddTag(model, ModelFactory.Tags.Enemy) -- bosses are also enemies
	end
	return model, humanoid, root
end

---------------------------------------------------------------------------------------------------
-- Weapons
---------------------------------------------------------------------------------------------------

--[[
	A simple standing NPC (story characters in the cave). Anchored and non-colliding parts only:
	NPCs have no Humanoid, so they cannot be damaged, pushed or killed by anyone.
	Returns the model and the part the Talk prompt goes on.
]]
function ModelFactory.createNpc(npcId: string, displayName: string, standAt: CFrame, color: Color3): (Model, BasePart)
	local model = Instance.new("Model")
	model.Name = "NPC_" .. npcId
	local base = standAt * CFrame.new(0, 0.5, 0)
	local function piece(
		name: string,
		size: Vector3,
		offset: CFrame,
		partColor: Color3,
		shape: Enum.PartType?
	): BasePart
		return Build.part({
			Name = name,
			Size = size,
			CFrame = base * offset,
			Color = partColor,
			Shape = shape,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			Parent = model,
		})
	end
	piece("Legs", Vector3.new(1.8, 2.4, 1), CFrame.new(0, 1.2, 0), Color3.fromRGB(60, 60, 70))
	local torso = piece("Torso", Vector3.new(2.2, 2.4, 1.2), CFrame.new(0, 3.6, 0), color)
	piece("Head", Vector3.new(1.5, 1.5, 1.5), CFrame.new(0, 5.6, 0), Color3.fromRGB(230, 200, 170), Enum.PartType.Ball)
	model.PrimaryPart = torso
	local label = Build.billboard(torso, displayName, 4, 200, 40, 40)
	label.TextColor3 = Color3.fromRGB(255, 235, 170)
	return model, torso
end

function ModelFactory.createWeaponTool(weaponId: string): Tool
	local info = CombatConfig.Weapons[weaponId]
	assert(info, "Unknown weapon " .. weaponId)
	local tool = Instance.new("Tool")
	tool.Name = info.DisplayName
	tool.ToolTip = info.DisplayName
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool:SetAttribute("WeaponId", weaponId)
	local handle: Part
	if info.Kind == "Melee" then
		handle = Build.part({
			Name = "Handle",
			Size = Vector3.new(0.4, 0.4, 4),
			Color = Build.rgb(info.Color),
			Material = Enum.Material.Neon,
			Anchored = false,
			CanCollide = false,
		})
		tool.Grip = CFrame.new(0, 0, -1.4) * CFrame.Angles(math.rad(-90), 0, 0)
	else
		handle = Build.part({
			Name = "Handle",
			Size = Vector3.new(0.6, 0.9, 2.4),
			Color = Build.rgb(info.Color),
			Material = Enum.Material.Metal,
			Anchored = false,
			CanCollide = false,
		})
		tool.Grip = CFrame.new(0, -0.2, 0.4)
	end
	handle.Massless = true
	handle.Parent = tool
	return tool
end

return ModelFactory
