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
local WeaponArt = require(Shared.Art.WeaponArt)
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
				"%s  Lv %d\n%s  +%s/min",
				CreatureFactory.stageName(mutant.SpeciesId, mutant.Stage or 1),
				mutant.Level or 1,
				rarityInfo.DisplayName,
				Format.abbreviate(MutantLogic.getIncome(mutant, MutantConfig) * 60)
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
			"%s%s\n%s  +%s/min",
			mutationText,
			mutant.Species,
			rarityInfo.DisplayName,
			Format.abbreviate(income * 60)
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

-- One decorative enemy part, welded to the root. Decorations never collide, never block raycasts
-- and are massless, so they don't change how the Humanoid moves or how hits are detected (the Body
-- ball stays the hitbox). `at` is relative to the root (forward is -Z).
local function deco(
	model: Model,
	root: BasePart,
	shape: Enum.PartType,
	size: Vector3,
	at: CFrame,
	color: Color3,
	material: Enum.Material?,
	transparency: number?
): Part
	local p = Build.part({
		Name = "Deco",
		Shape = shape,
		Size = size,
		Color = color,
		Material = material or Enum.Material.SmoothPlastic,
		Transparency = transparency or 0,
		Anchored = false,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Parent = model,
	})
	p.Massless = true
	p.CFrame = root.CFrame * at
	local w = Instance.new("WeldConstraint")
	w.Part0 = root
	w.Part1 = p
	w.Parent = p
	return p
end

local BLOCK = Enum.PartType.Block
local BALL = Enum.PartType.Ball
local CYL = Enum.PartType.Cylinder
local GLOW = Color3.fromRGB(255, 190, 60) -- amber accent shared by all "lab-made" looks

local function ang(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

--[[
	Silhouette per CombatConfig `Look`. Each look is a few primitive parts so enemies of different
	behaviours read differently at a distance (a Charger looks like a four-legged runner, a Ranged
	enemy has a glowing sac and a nozzle, etc.). "Blob" and unknown looks add nothing.
	All shapes are original primitives built here; no meshes or asset ids.
]]
local function decorate(model: Model, root: BasePart, look: string, size: Vector3, color: Color3)
	local dark = color:Lerp(Color3.new(0, 0, 0), 0.4)
	local light = color:Lerp(Color3.new(1, 1, 1), 0.35)
	local x, y, z = size.X, size.Y, size.Z
	if look == "Crawler" then
		-- six splayed legs and two mandibles
		for i = -1, 1 do
			for _, side in { -1, 1 } do
				deco(
					model,
					root,
					BLOCK,
					Vector3.new(x * 0.7, y * 0.1, y * 0.1),
					CFrame.new(side * x * 0.55, -y * 0.3, i * z * 0.3) * ang(0, i * 20 * side, side * -30),
					dark
				)
			end
		end
		for _, side in { -1, 1 } do
			deco(
				model,
				root,
				BLOCK,
				Vector3.new(x * 0.08, y * 0.08, z * 0.35),
				CFrame.new(side * x * 0.15, -y * 0.05, -z * 0.65) * ang(0, side * -25, 0),
				light
			)
		end
	elseif look == "Quadruped" then
		-- four legs, a snout, ears and a tail: reads as a runner (used by Chargers)
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				deco(
					model,
					root,
					CYL,
					Vector3.new(y * 0.6, x * 0.18, x * 0.18),
					CFrame.new(sx * x * 0.3, -y * 0.45, sz * z * 0.28) * ang(0, 0, 90),
					dark
				)
			end
			deco(
				model,
				root,
				BLOCK,
				Vector3.new(x * 0.1, y * 0.3, x * 0.14),
				CFrame.new(sx * x * 0.15, y * 0.6, -z * 0.4) * ang(-15, 0, sx * -15),
				dark
			)
		end
		deco(model, root, BLOCK, Vector3.new(x * 0.3, y * 0.22, z * 0.3), CFrame.new(0, y * 0.2, -z * 0.7), dark)
		deco(
			model,
			root,
			BLOCK,
			Vector3.new(x * 0.1, x * 0.1, z * 0.55),
			CFrame.new(0, y * 0.15, z * 0.65) * ang(25, 0, 0),
			dark
		)
	elseif look == "Spitter" then
		-- a glowing venom sac on the back and a nozzle in front: reads as "shoots from range"
		deco(
			model,
			root,
			BALL,
			Vector3.one * (x * 0.55),
			CFrame.new(0, y * 0.45, z * 0.15),
			Color3.fromRGB(160, 255, 70),
			Enum.Material.Neon,
			0.15
		)
		deco(
			model,
			root,
			CYL,
			Vector3.new(z * 0.45, x * 0.18, x * 0.18),
			CFrame.new(0, y * 0.1, -z * 0.65) * ang(0, 90, 0),
			dark,
			Enum.Material.Metal
		)
	elseif look == "Brute" then
		-- huge shoulders and hanging fists
		for _, side in { -1, 1 } do
			deco(
				model,
				root,
				BALL,
				Vector3.one * (x * 0.5),
				CFrame.new(side * x * 0.5, y * 0.3, 0),
				dark,
				Enum.Material.Slate
			)
			deco(
				model,
				root,
				BLOCK,
				Vector3.new(x * 0.22, y * 0.7, x * 0.22),
				CFrame.new(side * x * 0.62, -y * 0.15, -z * 0.1),
				dark
			)
			deco(model, root, BALL, Vector3.one * (x * 0.32), CFrame.new(side * x * 0.62, -y * 0.5, -z * 0.12), light)
		end
		deco(
			model,
			root,
			BLOCK,
			Vector3.new(x * 0.5, y * 0.08, z * 0.08),
			CFrame.new(0, y * 0.25, -z * 0.5),
			GLOW,
			Enum.Material.Neon
		)
	elseif look == "Floater" then
		-- a halo ring and hanging tendrils; the body is glassy
		for i = 1, 8 do
			local a = i / 8 * math.pi * 2
			deco(
				model,
				root,
				BLOCK,
				Vector3.new(x * 0.12, x * 0.06, x * 0.42),
				CFrame.new(math.cos(a) * x * 0.65, -y * 0.1, math.sin(a) * x * 0.65) * CFrame.Angles(0, -a, 0),
				GLOW,
				Enum.Material.Neon
			)
		end
		for i = 1, 4 do
			local a = i / 4 * math.pi * 2 + 0.4
			deco(
				model,
				root,
				BLOCK,
				Vector3.new(x * 0.07, y * 0.8, x * 0.07),
				CFrame.new(math.cos(a) * x * 0.25, -y * 0.7, math.sin(a) * x * 0.25)
					* ang(math.cos(a) * 12, 0, math.sin(a) * 12),
				light,
				Enum.Material.Glass,
				0.2
			)
		end
	elseif look == "Sentinel" then
		-- armored machine: visor band, side plates and an antenna
		deco(
			model,
			root,
			BLOCK,
			Vector3.new(x * 0.7, y * 0.12, z * 0.1),
			CFrame.new(0, y * 0.2, -z * 0.48),
			GLOW,
			Enum.Material.Neon
		)
		for _, side in { -1, 1 } do
			deco(
				model,
				root,
				BLOCK,
				Vector3.new(x * 0.12, y * 0.7, z * 0.7),
				CFrame.new(side * x * 0.5, 0, 0),
				dark,
				Enum.Material.Metal
			)
		end
		deco(
			model,
			root,
			CYL,
			Vector3.new(y * 0.6, x * 0.05, x * 0.05),
			CFrame.new(x * 0.2, y * 0.75, z * 0.1) * ang(0, 0, 90),
			dark,
			Enum.Material.Metal
		)
		deco(
			model,
			root,
			BALL,
			Vector3.one * (x * 0.1),
			CFrame.new(x * 0.2, y * 1.05, z * 0.1),
			GLOW,
			Enum.Material.Neon
		)
	elseif look == "Crystal" then
		-- glass crystals growing out of the back
		for i = 1, 5 do
			local a = i / 5 * math.pi * 2
			local h = y * (0.5 + (i % 3) * 0.2)
			deco(
				model,
				root,
				BLOCK,
				Vector3.new(x * 0.16, h, x * 0.16),
				CFrame.new(math.cos(a) * x * 0.22, y * 0.4 + h * 0.3, math.sin(a) * z * 0.22)
					* ang(math.sin(a) * 25, a * 57, math.cos(a) * 25),
				light,
				Enum.Material.Glass,
				0.15
			)
		end
	elseif look == "Warden" then
		-- bark plates, forked horns and a glowing heartwood chest (the T1 boss)
		for i = 1, 4 do
			deco(
				model,
				root,
				BALL,
				Vector3.new(x * 0.9, y * 0.25, z * 0.35),
				CFrame.new(0, y * 0.35, (i - 2.5) * z * 0.22) * ang(-8, 0, 0),
				dark,
				Enum.Material.Wood
			)
		end
		for _, side in { -1, 1 } do
			deco(
				model,
				root,
				BLOCK,
				Vector3.new(x * 0.08, y * 0.6, x * 0.08),
				CFrame.new(side * x * 0.22, y * 0.75, -z * 0.35) * ang(-20, 0, side * -25),
				Color3.fromRGB(90, 70, 50),
				Enum.Material.Wood
			)
			deco(
				model,
				root,
				BLOCK,
				Vector3.new(x * 0.06, y * 0.3, x * 0.06),
				CFrame.new(side * x * 0.36, y * 0.95, -z * 0.38) * ang(-20, 0, side * -60),
				Color3.fromRGB(90, 70, 50),
				Enum.Material.Wood
			)
		end
		deco(
			model,
			root,
			BALL,
			Vector3.one * (x * 0.3),
			CFrame.new(0, -y * 0.05, -z * 0.45),
			Color3.fromRGB(150, 255, 60),
			Enum.Material.Neon
		)
	elseif look == "Reptile" then
		-- spines along the back and a long tail (the T2 boss)
		for i = 1, 5 do
			deco(
				model,
				root,
				BLOCK,
				Vector3.new(x * 0.06, y * (0.45 - math.abs(i - 3) * 0.08), z * 0.12),
				CFrame.new(0, y * 0.5, (i - 3) * z * 0.18),
				GLOW,
				Enum.Material.Neon
			)
		end
		for i = 1, 3 do
			local s = 1 - i * 0.22
			deco(
				model,
				root,
				BALL,
				Vector3.new(x * 0.4 * s, y * 0.35 * s, z * 0.4),
				CFrame.new(0, -y * 0.05 - i * y * 0.05, z * 0.45 + i * z * 0.3),
				dark,
				Enum.Material.Slate
			)
		end
		deco(
			model,
			root,
			BLOCK,
			Vector3.new(x * 0.5, y * 0.15, z * 0.3),
			CFrame.new(0, -y * 0.15, -z * 0.6),
			Color3.fromRGB(255, 110, 40),
			Enum.Material.Neon
		)
	elseif look == "Revenant" then
		-- a prism core and floating shards around it (the T3 boss)
		deco(
			model,
			root,
			BLOCK,
			Vector3.one * (x * 0.35),
			CFrame.new(0, 0, -z * 0.2) * ang(45, 45, 0),
			GLOW,
			Enum.Material.Neon
		)
		for i = 1, 6 do
			local a = i / 6 * math.pi * 2
			deco(
				model,
				root,
				BLOCK,
				Vector3.new(x * 0.14, y * 0.55, x * 0.14),
				CFrame.new(math.cos(a) * x * 0.75, math.sin(a * 2) * y * 0.2, math.sin(a) * z * 0.75)
					* ang(0, a * 57, 20),
				light,
				Enum.Material.Glass,
				0.1
			)
		end
	elseif look == "Apex" then
		-- the final designate: metal shell, blade fins and neon seams (the T4 boss)
		for _, side in { -1, 1 } do
			deco(
				model,
				root,
				BLOCK,
				Vector3.new(x * 0.1, y * 0.9, z * 0.5),
				CFrame.new(side * x * 0.55, y * 0.3, z * 0.1) * ang(0, 0, side * -20),
				dark,
				Enum.Material.Metal
			)
			deco(
				model,
				root,
				BLOCK,
				Vector3.new(x * 0.04, y * 0.8, z * 0.04),
				CFrame.new(side * x * 0.6, y * 0.3, -z * 0.15) * ang(0, 0, side * -20),
				Color3.fromRGB(80, 220, 255),
				Enum.Material.Neon
			)
		end
		deco(
			model,
			root,
			BLOCK,
			Vector3.new(x * 0.9, y * 0.06, z * 0.06),
			CFrame.new(0, 0, -z * 0.5),
			Color3.fromRGB(80, 220, 255),
			Enum.Material.Neon
		)
		deco(
			model,
			root,
			BALL,
			Vector3.one * (x * 0.25),
			CFrame.new(0, y * 0.55, -z * 0.1),
			Color3.fromRGB(80, 220, 255),
			Enum.Material.Neon
		)
	end
end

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
	local look = info.Look or "Blob"
	decorate(model, root, look, size, Build.rgb(info.Color))
	if look == "Crystal" or look == "Revenant" or look == "Floater" then
		body.Material = Enum.Material.Glass
		body.Transparency = 0.15
	elseif look == "Sentinel" or look == "Apex" then
		body.Material = Enum.Material.Metal
	end
	if isBoss and (look == "Blob") then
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

-- Weapon tools come from Shared/Art/WeaponArt (one silhouette per archetype).
function ModelFactory.createWeaponTool(weaponId: string): Tool
	local info = CombatConfig.Weapons[weaponId]
	assert(info, "Unknown weapon " .. weaponId)
	local tool = WeaponArt.build(info)
	tool:SetAttribute("WeaponId", weaponId)
	return tool
end

return ModelFactory
