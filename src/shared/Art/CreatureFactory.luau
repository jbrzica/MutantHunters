--!strict
--[[
	CreatureFactory
	===============
	Builds the ORIGINAL procedural 3D model of every species in SpeciesConfig, at evolution stage 1..3.
	Runs on the server (lab pedestals, arena, gallery) and on the client (companions, previews).

	CreatureFactory.build(speciesId, { Stage, Rarity, Mutation }) -> Model
	  * Model faces -Z, pivot (PrimaryPart "Root") on the ground under the body.
	  * Attributes: SpeciesId, Stage, Rarity, Height (studs), PartCount.
	  * Evolution is visible: stage 2 adds adaptations (plates, longer fins, crest growth), stage 3 the
	    apex form (crowns, extra blades/fins, glowing seams) and the model is 18% / 36% larger.
	  * Rarity is subtle: Epic+ gets a small rarity gem; Legendary+ brighter accent glow.
	  * Mutation recolours the secondary (and material) exactly like v0.1 mutations.

	Each species has its own builder below. Shared anatomy is in CreatureKit. See docs/ASSET_CATALOG.md.
]]

local Shared = script.Parent.Parent
local SpeciesConfig = require(Shared.Config.SpeciesConfig)
local RarityConfig = require(Shared.Config.RarityConfig)
local MutantConfig = require(Shared.Config.MutantConfig)
local Kit = require(script.Parent.CreatureKit)
local Gallery = require(script.Parent.GalleryDetails)

local add, seg = Kit.add, Kit.seg
local V = Vector3.new

local CreatureFactory = {}

CreatureFactory.StageScale = { 1, 1.18, 1.36 }

type Ctx = Kit.Ctx

---------------------------------------------------------------------------------------------------
-- Shared body plans
---------------------------------------------------------------------------------------------------

-- Torso ellipsoid with a lighter belly. Returns nothing; segment "Body" pivots at the centre.
local function torso(ctx: Ctx, c: Vector3, size: Vector3, pitch: number?)
	seg(ctx, "Body", CFrame.new(c))
	local rot = CFrame.Angles(math.rad(pitch or 0), 0, 0)
	add(ctx, "Body", "E", CFrame.new(c) * rot, size, "P")
	add(
		ctx,
		"Body",
		"E",
		CFrame.new(c + V(0, -size.Y * 0.18, -size.Z * 0.04)) * rot,
		V(size.X * 0.82, size.Y * 0.72, size.Z * 0.86),
		"S"
	)
end

-- Four legs for a quadruped. front/back z, hip height, half width.
local function fourLegs(
	ctx: Ctx,
	zF: number,
	zB: number,
	hipY: number,
	halfW: number,
	len: number,
	thick: number,
	style: string,
	key: any
)
	Kit.leg(ctx, "LegFL", V(-halfW, hipY, zF), -1, len, thick, style, key)
	Kit.leg(ctx, "LegFR", V(halfW, hipY, zF), 1, len, thick, style, key)
	Kit.leg(ctx, "LegBL", V(-halfW, hipY, zB), -1, len, thick * 1.1, style, key)
	Kit.leg(ctx, "LegBR", V(halfW, hipY, zB), 1, len, thick * 1.1, style, key)
end

local function sixLegs(
	ctx: Ctx,
	zs: { number },
	hipY: number,
	halfW: number,
	len: number,
	thick: number,
	style: string,
	key: any
)
	local names = { { "LegFL", "LegFR" }, { "LegML", "LegMR" }, { "LegBL", "LegBR" } }
	for i, z in zs do
		Kit.leg(ctx, names[i][1], V(-halfW, hipY, z), -1, len, thick, style, key)
		Kit.leg(ctx, names[i][2], V(halfW, hipY, z), 1, len, thick, style, key)
	end
end

local function rarityGem(ctx: Ctx, at: Vector3, rarity: string?)
	local info = rarity and RarityConfig.Rarities[rarity]
	if not info or info.Index < 4 then
		return
	end
	add(
		ctx,
		"Body",
		"B",
		CFrame.new(at) * CFrame.Angles(math.rad(45), 0, math.rad(45)),
		V(0.22, 0.22, 0.22),
		Color3.fromRGB(info.Color[1], info.Color[2], info.Color[3]),
		{ Glow = true }
	)
end

---------------------------------------------------------------------------------------------------
-- Species builders. st = stage (1..3). Return a point for the rarity gem (chest or back).
---------------------------------------------------------------------------------------------------

local B: { [string]: (Ctx, number) -> Vector3 } = {}

-- T1 Voltkit: low electric raptor-cat, forked tail, swept cheeks, teal back fins.
B.VOLTKIT = function(ctx, st)
	torso(ctx, V(0, 0.95, 0), V(1.05, 0.85, 2.0), -4)
	fourLegs(ctx, -0.6, 0.65, 0.85, 0.38, 1.1, 0.26, "digi", "P")
	seg(ctx, "Head", CFrame.new(0, 1.3, -1.05))
	local h = V(0, 1.42, -1.35)
	add(ctx, "Head", "E", CFrame.new(h), V(0.95, 0.78, 0.95), "P")
	add(ctx, "Head", "E", CFrame.new(h + V(0, -0.16, -0.42)), V(0.6, 0.42, 0.55), "S")
	add(ctx, "Head", "S", CFrame.new(h + V(0, -0.05, -0.68)), V(0.16, 0.16, 0.16), "D")
	for _, s in { -1, 1 } do -- swept cheeks
		add(
			ctx,
			"Head",
			"W",
			CFrame.new(h + V(s * 0.48, -0.05, 0.12)) * CFrame.Angles(0, math.rad(s * 25), math.rad(s * 90)),
			V(0.5, 0.14, 0.55),
			"S"
		)
		add(
			ctx,
			"Head",
			"W",
			CFrame.new(h + V(s * 0.3, 0.45, 0.15)) * CFrame.Angles(math.rad(-30), math.rad(180), math.rad(s * -15)),
			V(0.18, 0.5, 0.42),
			"P"
		)
	end
	Kit.eyes(ctx, "Head", h, 0.38, 0.22, 0.08, 0.13, "round")
	local fins = 3 + st
	Kit.dorsal(ctx, "Body", V(0, 1.3, -0.6), V(0, 1.22, 0.75), fins, 0.32 + st * 0.08, 0.1, "A", { Glow = st >= 2 })
	Kit.tail(ctx, V(0, 1.05, 0.95), 4, 1.4 + st * 0.15, 0.16, 0.07, 14, "P", "fork")
	for i = 1, 2 do
		Kit.stripe(
			ctx,
			"Body",
			CFrame.new(0, 1.0 + i * 0.05, -0.2 + i * 0.45) * CFrame.Angles(0, 0, 0),
			V(1.08, 0.08, 0.14)
		)
	end
	if st >= 2 then
		for _, s in { -1, 1 } do
			add(
				ctx,
				"Body",
				"W",
				CFrame.new(s * 0.5, 1.15, -0.45) * CFrame.Angles(0, math.rad(180), math.rad(s * 70)),
				V(0.12, 0.55, 0.5),
				"A",
				{ Glow = true }
			)
		end
	end
	if st >= 3 then
		Kit.horns(ctx, "Head", h + V(0, 0.3, 0.05), 0.55, "crown", "A")
		Kit.core(ctx, "Body", V(0, 1.0, -0.95), 0.14)
	end
	return V(0, 1.05, -1.0)
end

-- T1 Pebblehorn: armadillo-like hexapod with a stone-chitin shell and split horn ridge.
B.PEBBLEHORN = function(ctx, st)
	ctx.Materials.P = Enum.Material.Slate
	torso(ctx, V(0, 0.85, 0), V(1.5, 1.0, 2.0))
	Kit.plates(ctx, "Body", V(0, 1.0, 0.05), V(1.75, 1.35, 2.2), 4 + st, "P", { Mat = Enum.Material.Slate })
	sixLegs(ctx, { -0.65, 0, 0.65 }, 0.55, 0.62, 0.7, 0.28, "pillar", "S")
	seg(ctx, "Head", CFrame.new(0, 0.85, -1.0))
	local h = V(0, 0.82, -1.2)
	add(ctx, "Head", "E", CFrame.new(h), V(0.9, 0.7, 0.75), "S")
	add(ctx, "Head", "E", CFrame.new(h + V(0, 0.12, 0.05)), V(1.0, 0.45, 0.7), "P", { Mat = Enum.Material.Slate })
	if not ctx.Gallery then
		Kit.eyes(ctx, "Head", h, 0.32, 0.25, 0.05, 0.1, "round")
		Kit.horns(ctx, "Head", h + V(0, 0.2, -0.15), 0.5 + st * 0.12, "split", "S")
	end
	if st >= 2 then
		Kit.dorsal(
			ctx,
			"Body",
			V(0, 1.62, -0.7),
			V(0, 1.6, 0.8),
			3 + st,
			0.28,
			0.24,
			"S",
			{ Mat = Enum.Material.Slate }
		)
	end
	-- moss seams that glow faintly
	for i = 1, 2 + st do
		Kit.stripe(ctx, "Body", CFrame.new(0, 1.0, -0.7 + i * 1.4 / (2 + st)), V(1.78, 0.05, 0.06))
	end
	if st >= 3 then
		Kit.crystals(ctx, "Body", V(0, 1.6, 0.1), 3, 0.7, "A", 2)
	end
	Kit.tail(ctx, V(0, 0.75, 1.0), 3, 0.7, 0.18, 0.12, 6, "P", nil)
	return V(0, 1.75, -0.2)
end

-- T1 Lumifin: floating amphibian ray, translucent paired fins, pearl body, mint core.
B.LUMIFIN = function(ctx, st)
	local y = 1.6
	torso(ctx, V(0, y, 0), V(1.0, 0.75, 1.6))
	Kit.core(ctx, "Body", V(0, y - 0.05, 0.05), 0.2 + st * 0.03)
	for _, s in { -1, 1 } do
		local name = if s < 0 then "FinL" else "FinR"
		seg(ctx, name, CFrame.new(s * 0.4, y, 0))
		add(
			ctx,
			name,
			"E",
			CFrame.new(s * 1.05, y, 0.1) * CFrame.Angles(0, math.rad(s * 10), math.rad(s * -8)),
			V(1.5 + st * 0.25, 0.08, 1.2),
			"S",
			{ Tr = 0.35, Mat = Enum.Material.Glass }
		)
		add(ctx, name, "E", CFrame.new(s * 1.15, y, 0.12), V(1.2, 0.04, 0.12), "A", { Glow = true })
		if st >= 2 then
			add(
				ctx,
				name,
				"E",
				CFrame.new(s * 0.85, y - 0.25, 0.5) * CFrame.Angles(0, math.rad(s * 30), 0),
				V(0.9, 0.06, 0.6),
				"S",
				{ Tr = 0.4, Mat = Enum.Material.Glass }
			)
		end
	end
	seg(ctx, "Head", CFrame.new(0, y, -0.7))
	local h = V(0, y + 0.08, -0.85)
	add(ctx, "Head", "E", CFrame.new(h), V(0.85, 0.62, 0.65), "P")
	Kit.eyes(ctx, "Head", h, 0.28, 0.22, 0.05, 0.12, "round")
	add(ctx, "Head", "E", CFrame.new(h + V(0, -0.2, -0.28)), V(0.35, 0.08, 0.12), "D")
	for _, s in { -1, 1 } do -- little feeler whiskers
		add(
			ctx,
			"Head",
			"E",
			CFrame.new(h + V(s * 0.32, -0.25, -0.15)) * CFrame.Angles(math.rad(70), 0, math.rad(s * 15)),
			V(0.06, 0.06, 0.55),
			"A",
			{ Glow = true }
		)
	end
	Kit.tail(ctx, V(0, y, 0.75), 3 + st, 1.0 + st * 0.3, 0.12, 0.04, -4, "P", "fan")
	if st >= 3 then
		Kit.horns(ctx, "Head", h + V(0, 0.28, 0.1), 0.4, "crown", "A")
	end
	return V(0, y + 0.42, -0.1)
end

-- T1 Needlewisp: four-limbed insectoid, long angled forelimbs, dorsal dart crest, cobalt wing cases.
B.NEEDLEWISP = function(ctx, st)
	ctx.Materials.P = Enum.Material.Metal
	seg(ctx, "Body", CFrame.new(0, 1.1, 0))
	add(ctx, "Body", "E", CFrame.new(0, 1.15, 0.45) * CFrame.Angles(math.rad(-12), 0, 0), V(0.8, 0.7, 1.4), "P")
	add(ctx, "Body", "E", CFrame.new(0, 1.15, -0.4), V(0.55, 0.55, 0.7), "S")
	for _, s in { -1, 1 } do -- wing cases
		add(
			ctx,
			"Body",
			"E",
			CFrame.new(s * 0.23, 1.42, 0.5) * CFrame.Angles(math.rad(-14), 0, math.rad(s * 12)),
			V(0.45, 0.22, 1.45),
			"P",
			{ Refl = 0.1 }
		)
	end
	Kit.leg(ctx, "LegBL", V(-0.3, 1.0, 0.45), -1, 1.0, 0.13, "spider", "S")
	Kit.leg(ctx, "LegBR", V(0.3, 1.0, 0.45), 1, 1.0, 0.13, "spider", "S")
	Kit.leg(ctx, "LegML", V(-0.25, 1.0, -0.2), -1, 0.9, 0.12, "spider", "S")
	Kit.leg(ctx, "LegMR", V(0.25, 1.0, -0.2), 1, 0.9, 0.12, "spider", "S")
	for _, s in { -1, 1 } do -- long angled forelimbs (blades)
		local name = if s < 0 then "ArmL" else "ArmR"
		seg(ctx, name, CFrame.new(s * 0.22, 1.25, -0.6))
		add(
			ctx,
			name,
			"E",
			CFrame.new(s * 0.32, 1.55, -0.85) * CFrame.Angles(math.rad(-50), 0, math.rad(s * 10)),
			V(0.12, 0.12, 0.8),
			"P"
		)
		add(
			ctx,
			name,
			"W",
			CFrame.new(s * 0.36, 1.45, -1.35) * CFrame.Angles(math.rad(120), 0, 0),
			V(0.08, 0.75, 0.18),
			"W"
		)
	end
	seg(ctx, "Head", CFrame.new(0, 1.3, -0.7))
	local h = V(0, 1.35, -0.85)
	add(ctx, "Head", "E", CFrame.new(h), V(0.5, 0.45, 0.55), "S")
	Kit.eyes(ctx, "Head", h, 0.2, 0.16, 0.06, 0.11, "slit")
	for i = 1, 2 + st do -- dart crest
		add(
			ctx,
			"Body",
			"W",
			CFrame.new(0, 1.6 + i * 0.08, -0.1 + i * 0.28) * CFrame.Angles(math.rad(-20), math.rad(180), 0),
			V(0.07, 0.5 + st * 0.1, 0.3),
			"A",
			{ Glow = i == 2 + st }
		)
	end
	if st >= 2 then
		for _, s in { -1, 1 } do
			add(
				ctx,
				"Body",
				"E",
				CFrame.new(s * 0.6, 1.62, 0.65) * CFrame.Angles(math.rad(-10), math.rad(s * 25), math.rad(s * 25)),
				V(0.9, 0.04, 0.4),
				"A",
				{ Tr = 0.4, Mat = Enum.Material.Glass }
			)
		end
	end
	if st >= 3 then
		Kit.horns(ctx, "Head", h + V(0, 0.2, 0.05), 0.4, "swept", "A")
	end
	Kit.stripe(ctx, "Body", CFrame.new(0, 1.42, 0.95) * CFrame.Angles(math.rad(-12), 0, 0), V(0.5, 0.06, 0.3), "W")
	return V(0, 1.25, -0.72)
end

-- T1 Ridgecrawler: long low lizard, fan sensor ears, striped amber plates, springy tail.
B.RIDGECRAWLER = function(ctx, st)
	torso(ctx, V(0, 0.6, 0.1), V(0.8, 0.5, 2.4))
	for i = 1, 4 + st do
		local z = -0.95 + (i - 1) * (2.0 / (3 + st))
		add(
			ctx,
			"Body",
			"E",
			CFrame.new(0, 0.82, z),
			V(0.68, 0.12, 0.32),
			if i % 2 == 0 then "S" else "A",
			{ Glow = i % 2 ~= 0 and st >= 2 }
		)
	end
	local function sprawl(name: string, x: number, z: number, side: number)
		seg(ctx, name, CFrame.new(x, 0.55, z))
		add(
			ctx,
			name,
			"E",
			CFrame.new(x + side * 0.35, 0.45, z) * CFrame.Angles(0, 0, math.rad(side * -35)),
			V(0.6, 0.16, 0.18),
			"P"
		)
		add(ctx, name, "E", CFrame.new(x + side * 0.6, 0.18, z - 0.05), V(0.16, 0.38, 0.16), "P")
		for k = -1, 1 do
			add(ctx, name, "W", CFrame.new(x + side * 0.6 + k * 0.08, 0.04, z - 0.2), V(0.06, 0.08, 0.22), "D")
		end
	end
	sprawl("LegFL", -0.3, -0.75, -1)
	sprawl("LegFR", 0.3, -0.75, 1)
	sprawl("LegBL", -0.3, 0.8, -1)
	sprawl("LegBR", 0.3, 0.8, 1)
	seg(ctx, "Head", CFrame.new(0, 0.65, -1.2))
	local h = V(0, 0.68, -1.55)
	add(ctx, "Head", "E", CFrame.new(h), V(0.6, 0.42, 0.85), "P")
	add(ctx, "Head", "W", CFrame.new(h + V(0, -0.05, -0.5)) * CFrame.Angles(0, 0, math.rad(0)), V(0.4, 0.22, 0.35), "S")
	Kit.eyes(ctx, "Head", h, 0.2, 0.24, 0.12, 0.09, "slit")
	for _, s in { -1, 1 } do -- fan ears
		add(
			ctx,
			"Head",
			"E",
			CFrame.new(h + V(s * 0.42, 0.22, 0.15)) * CFrame.Angles(math.rad(10), math.rad(s * 30), math.rad(s * 40)),
			V(0.08, 0.6 + st * 0.12, 0.55 + st * 0.1),
			"A",
			{ Tr = 0.15 }
		)
		add(
			ctx,
			"Head",
			"E",
			CFrame.new(h + V(s * 0.44, 0.22, 0.15)) * CFrame.Angles(math.rad(10), math.rad(s * 30), math.rad(s * 40)),
			V(0.1, 0.3, 0.05),
			"S"
		)
	end
	Kit.tail(ctx, V(0, 0.6, 1.25), 5, 1.6 + st * 0.25, 0.18, 0.05, 10, "P", if st >= 3 then "fan" else nil)
	return V(0, 0.9, -0.6)
end

-- T1 Vineshell: sturdy crab-like crawler, geometric leaf back crest, vine tendons, gold-green joints.
B.VINESHELL = function(ctx, st)
	seg(ctx, "Body", CFrame.new(0, 0.85, 0))
	add(ctx, "Body", "E", CFrame.new(0, 0.85, 0), V(1.8, 0.8, 1.4), "P")
	add(ctx, "Body", "E", CFrame.new(0, 0.7, 0), V(1.6, 0.5, 1.25), "S")
	for i = 1, 3 + st do -- leaf crest: wedges in a geometric fan
		local a = -50 + (i - 1) * (100 / (2 + st))
		add(
			ctx,
			"Body",
			"W",
			CFrame.new(0, 1.25, 0.1)
				* CFrame.Angles(0, 0, math.rad(a))
				* CFrame.new(0, 0.38, 0)
				* CFrame.Angles(0, math.rad(90), 0),
			V(0.6, 0.75 + st * 0.08, 0.1),
			"P",
			{ Mat = Enum.Material.Grass }
		)
		add(
			ctx,
			"Body",
			"B",
			CFrame.new(0, 1.25, 0.12) * CFrame.Angles(0, 0, math.rad(a)) * CFrame.new(0, 0.4, 0),
			V(0.04, 0.7, 0.04),
			"A",
			{ Glow = true }
		)
	end
	for _, s in { -1, 1 } do
		for i, z in { -0.45, 0, 0.45 } do
			local name = (if s < 0 then "Leg" .. i .. "L" else "Leg" .. i .. "R")
			Kit.leg(ctx, name, V(s * 0.75, 0.7, z), s, 0.85, 0.13, "spider", "S")
		end
		-- claws
		local arm = if s < 0 then "ArmL" else "ArmR"
		seg(ctx, arm, CFrame.new(s * 0.7, 0.85, -0.6))
		add(
			ctx,
			arm,
			"E",
			CFrame.new(s * 0.95, 0.85, -0.95) * CFrame.Angles(0, math.rad(s * 30), 0),
			V(0.18, 0.18, 0.6),
			"S"
		)
		add(ctx, arm, "E", CFrame.new(s * 1.12, 0.92, -1.3), V(0.42 + st * 0.06, 0.36, 0.5), "P")
		add(ctx, arm, "W", CFrame.new(s * 1.12, 1.0, -1.6) * CFrame.Angles(0, 0, 0), V(0.16, 0.2, 0.3), "A")
	end
	seg(ctx, "Head", CFrame.new(0, 0.95, -0.7))
	Kit.eyes(ctx, "Head", V(0, 1.1, -0.65), 0.05, 0.25, 0.08, 0.1, "round")
	for _, s in { -1, 1 } do -- eye stalks
		add(
			ctx,
			"Head",
			"C",
			CFrame.new(s * 0.25, 1.0, -0.62) * CFrame.Angles(0, 0, math.rad(90)),
			V(0.25, 0.08, 0.08),
			"S"
		)
	end
	if st >= 3 then
		Kit.core(ctx, "Body", V(0, 1.2, 0.6), 0.14)
		Kit.horns(ctx, "Body", V(0, 1.5, 0.1), 0.5, "crown", "A")
	end
	return V(0, 1.2, -0.62)
end

-- T2 Cinderjaw: two-legged furnace reptile, jaw guard, ceramic plates, orange fractures, heavy tail.
B.CINDERJAW = function(ctx, st)
	ctx.Materials.P = Enum.Material.Basalt
	seg(ctx, "Body", CFrame.new(0, 1.6, 0))
	add(ctx, "Body", "E", CFrame.new(0, 1.65, 0.1) * CFrame.Angles(math.rad(25), 0, 0), V(1.25, 1.6, 1.15), "P")
	add(ctx, "Body", "E", CFrame.new(0, 1.5, -0.25) * CFrame.Angles(math.rad(25), 0, 0), V(0.9, 1.2, 0.6), "S")
	for i = 1, 3 + st do -- fracture lines
		Kit.stripe(
			ctx,
			"Body",
			CFrame.new(0, 1.15 + i * 0.22, 0.1 - i * 0.05) * CFrame.Angles(math.rad(25), 0, math.rad(i * 9 - 18)),
			V(1.27, 0.05, 1.0)
		)
	end
	Kit.leg(ctx, "LegBL", V(-0.42, 1.05, 0.25), -1, 1.0, 0.36, "digi", "P", "S")
	Kit.leg(ctx, "LegBR", V(0.42, 1.05, 0.25), 1, 1.0, 0.36, "digi", "P", "S")
	for _, s in { -1, 1 } do
		local arm = if s < 0 then "ArmL" else "ArmR"
		seg(ctx, arm, CFrame.new(s * 0.55, 1.95, -0.3))
		add(ctx, arm, "E", CFrame.new(s * 0.65, 1.7, -0.5) * CFrame.Angles(math.rad(40), 0, 0), V(0.22, 0.22, 0.6), "P")
		add(ctx, arm, "W", CFrame.new(s * 0.65, 1.5, -0.78), V(0.16, 0.12, 0.24), "S")
	end
	seg(ctx, "Head", CFrame.new(0, 2.35, -0.3))
	local h = V(0, 2.5, -0.65)
	add(ctx, "Head", "E", CFrame.new(h), V(0.85, 0.65, 1.0), "P")
	add(ctx, "Head", "B", CFrame.new(h + V(0, -0.25, -0.25)), V(0.75, 0.22, 0.7), "S", { Mat = Enum.Material.Metal }) -- jaw guard
	for i = -1, 1 do
		add(ctx, "Head", "B", CFrame.new(h + V(i * 0.22, -0.25, -0.62)), V(0.16, 0.2, 0.06), "A", { Glow = true })
	end
	Kit.eyes(ctx, "Head", h, 0.38, 0.26, 0.12, 0.09, "slit")
	Kit.dorsal(
		ctx,
		"Body",
		V(0, 2.4, -0.1),
		V(0, 1.5, 0.9),
		3 + st,
		0.4 + st * 0.08,
		0.14,
		"S",
		{ Mat = Enum.Material.Basalt }
	)
	Kit.tail(ctx, V(0, 1.2, 0.65), 4, 1.9, 0.34, 0.12, 4, "P", if st >= 3 then "blade" else nil)
	if st >= 2 then
		for _, s in { -1, 1 } do
			add(
				ctx,
				"Body",
				"C",
				CFrame.new(s * 0.62, 2.3, 0.35) * CFrame.Angles(0, 0, math.rad(70)),
				V(0.4, 0.22, 0.22),
				"S",
				{ Mat = Enum.Material.Metal }
			)
			add(ctx, "Body", "S", CFrame.new(s * 0.7, 2.48, 0.35), V(0.18, 0.18, 0.18), "A", { Glow = true })
		end
	end
	if st >= 3 then
		Kit.horns(ctx, "Head", h + V(0, 0.25, 0.3), 0.7, "swept", "S")
		Kit.core(ctx, "Body", V(0, 1.75, -0.55), 0.18)
	end
	return V(0, 1.9, -0.6)
end

-- T2 Slagback: thick industrial rhino, forged carapace, broad copper head shield, soot-red vents.
B.SLAGBACK = function(ctx, st)
	ctx.Materials.S = Enum.Material.Metal
	torso(ctx, V(0, 1.15, 0), V(1.6, 1.25, 2.4))
	Kit.plates(ctx, "Body", V(0, 1.3, 0.1), V(1.7, 1.25, 2.3), 3 + st, "P", { Mat = Enum.Material.CorrodedMetal })
	fourLegs(ctx, -0.75, 0.8, 0.85, 0.55, 0.9, 0.42, "pillar", "P")
	seg(ctx, "Head", CFrame.new(0, 1.2, -1.2))
	local h = V(0, 1.05, -1.55)
	add(ctx, "Head", "E", CFrame.new(h), V(0.95, 0.8, 1.0), "P")
	add(
		ctx,
		"Head",
		"B",
		CFrame.new(h + V(0, 0.32, -0.12)) * CFrame.Angles(math.rad(-25), 0, 0),
		V(1.55 + st * 0.15, 0.95, 0.14),
		"S"
	) -- head shield
	add(
		ctx,
		"Head",
		"W",
		CFrame.new(h + V(0, 0.1, -0.7)) * CFrame.Angles(math.rad(-60), 0, 0),
		V(0.22, 0.55 + st * 0.15, 0.35),
		"S"
	)
	Kit.eyes(ctx, "Head", h, 0.45, 0.3, -0.05, 0.08, "slit")
	for i = 1, 2 + st do -- back vents
		local z = -0.4 + (i - 1) * 0.45
		add(ctx, "Body", "C", CFrame.new(0.35, 1.95, z) * CFrame.Angles(0, 0, math.rad(90)), V(0.35, 0.22, 0.22), "S")
		add(
			ctx,
			"Body",
			"C",
			CFrame.new(0.35, 2.13, z) * CFrame.Angles(0, 0, math.rad(90)),
			V(0.04, 0.16, 0.16),
			"A",
			{ Glow = true }
		)
	end
	Kit.dorsal(ctx, "Body", V(-0.2, 1.9, -0.6), V(-0.2, 1.8, 0.9), 2 + st, 0.3, 0.2, "A", { Glow = st >= 3 })
	Kit.tail(ctx, V(0, 1.1, 1.2), 2, 0.6, 0.22, 0.12, 0, "P", nil)
	if st >= 3 then
		Kit.horns(ctx, "Head", h + V(0, 0.75, 0.1), 0.6, "split", "A")
	end
	return V(0, 1.45, -1.25)
end

-- T2 Vaporveil: hovering manta filter, curved translucent-blue fins with jade veins, hanging feelers.
B.VAPORVEIL = function(ctx, st)
	local y = 2.0
	torso(ctx, V(0, y, 0), V(1.1, 0.55, 1.8))
	Kit.core(ctx, "Body", V(0, y - 0.25, 0), 0.18)
	for _, s in { -1, 1 } do
		local name = if s < 0 then "FinL" else "FinR"
		seg(ctx, name, CFrame.new(s * 0.45, y, 0))
		for i = 1, 2 + (if st >= 2 then 1 else 0) do
			add(
				ctx,
				name,
				"E",
				CFrame.new(s * (0.9 + i * 0.35), y + 0.05 * i, -0.1 + i * 0.25)
					* CFrame.Angles(0, math.rad(s * (10 + i * 12)), math.rad(s * (-8 - i * 4))),
				V(1.4, 0.07, 1.0),
				"P",
				{ Tr = 0.3, Mat = Enum.Material.Glass }
			)
			add(
				ctx,
				name,
				"E",
				CFrame.new(s * (0.95 + i * 0.35), y + 0.06 * i, -0.1 + i * 0.25)
					* CFrame.Angles(0, math.rad(s * (10 + i * 12)), 0),
				V(1.0, 0.03, 0.06),
				"S",
				{ Glow = true }
			)
		end
	end
	seg(ctx, "Head", CFrame.new(0, y, -0.85))
	local h = V(0, y + 0.02, -1.0)
	add(ctx, "Head", "E", CFrame.new(h), V(0.75, 0.4, 0.45), "P")
	Kit.eyes(ctx, "Head", h, 0.18, 0.25, 0.04, 0.09, "round")
	for i = 1, 4 + st do -- hanging feelers
		local x = (i - (5 + st) / 2) * 0.22
		add(ctx, "Body", "E", CFrame.new(x, y - 0.65 - (i % 2) * 0.1, 0.2), V(0.06, 0.8, 0.06), "S", { Tr = 0.1 })
		add(ctx, "Body", "S", CFrame.new(x, y - 1.05 - (i % 2) * 0.1, 0.2), V(0.1, 0.1, 0.1), "A", { Glow = true })
	end
	Kit.tail(ctx, V(0, y, 0.9), 3, 1.2, 0.1, 0.04, -2, "P", "fan")
	if st >= 3 then
		Kit.horns(ctx, "Head", h + V(0, 0.18, 0.15), 0.42, "crown", "A")
	end
	return V(0, y + 0.3, 0)
end

-- T2 Rustspike: tall mantis, folded scarlet wing cases, narrow claws, shoulder spine crest.
B.RUSTSPIKE = function(ctx, st)
	ctx.Materials.S = Enum.Material.Metal
	seg(ctx, "Body", CFrame.new(0, 1.4, 0))
	add(ctx, "Body", "E", CFrame.new(0, 1.2, 0.55) * CFrame.Angles(math.rad(-20), 0, 0), V(0.6, 0.6, 1.3), "S")
	add(ctx, "Body", "E", CFrame.new(0, 1.75, -0.05) * CFrame.Angles(math.rad(-55), 0, 0), V(0.45, 0.45, 1.1), "P")
	for _, s in { -1, 1 } do
		add(
			ctx,
			"Body",
			"E",
			CFrame.new(s * 0.2, 1.38, 0.6) * CFrame.Angles(math.rad(-22), 0, math.rad(s * 10)),
			V(0.4, 0.15, 1.35),
			"P",
			{ Refl = 0.05 }
		)
	end
	Kit.leg(ctx, "LegBL", V(-0.2, 1.1, 0.4), -1, 0.95, 0.1, "spider", "S")
	Kit.leg(ctx, "LegBR", V(0.2, 1.1, 0.4), 1, 0.95, 0.1, "spider", "S")
	Kit.leg(ctx, "LegML", V(-0.2, 1.15, 0.0), -1, 0.9, 0.1, "spider", "S")
	Kit.leg(ctx, "LegMR", V(0.2, 1.15, 0.0), 1, 0.9, 0.1, "spider", "S")
	for _, s in { -1, 1 } do
		local arm = if s < 0 then "ArmL" else "ArmR"
		seg(ctx, arm, CFrame.new(s * 0.2, 2.0, -0.4))
		add(ctx, arm, "E", CFrame.new(s * 0.25, 1.9, -0.75) * CFrame.Angles(math.rad(30), 0, 0), V(0.1, 0.1, 0.7), "S")
		add(
			ctx,
			arm,
			"W",
			CFrame.new(s * 0.25, 2.05, -1.1) * CFrame.Angles(math.rad(-150), 0, 0),
			V(0.07, 0.6, 0.18),
			"W"
		)
	end
	seg(ctx, "Head", CFrame.new(0, 2.25, -0.4))
	local h = V(0, 2.4, -0.5)
	add(ctx, "Head", "W", CFrame.new(h) * CFrame.Angles(math.rad(-90), 0, 0), V(0.5, 0.5, 0.35), "P")
	Kit.eyes(ctx, "Head", h + V(0, 0.05, 0), 0.15, 0.22, 0.05, 0.1, "slit")
	for i = 1, 2 + st do -- shoulder spines
		for _, s in { -1, 1 } do
			add(
				ctx,
				"Body",
				"W",
				CFrame.new(s * (0.2 + i * 0.05), 2.05 + i * 0.12, 0.05 + i * 0.1)
					* CFrame.Angles(math.rad(-30), math.rad(180), math.rad(s * -25)),
				V(0.06, 0.4, 0.15),
				"A",
				{ Glow = i == 2 + st }
			)
		end
	end
	if st >= 2 then
		for _, s in { -1, 1 } do
			add(
				ctx,
				"Body",
				"E",
				CFrame.new(s * 0.55, 1.6, 0.6) * CFrame.Angles(math.rad(-20), math.rad(s * 30), math.rad(s * 30)),
				V(1.0, 0.04, 0.5),
				"P",
				{ Tr = 0.35, Mat = Enum.Material.Glass }
			)
		end
	end
	if st >= 3 then
		Kit.horns(ctx, "Head", h + V(0, 0.2, 0.1), 0.5, "split", "A")
	end
	return V(0, 1.7, -0.45)
end

-- T2 Coilfang: segmented serpent with small fins, brass/rust pattern, turquoise whiskers.
B.COILFANG = function(ctx, st)
	ctx.Materials.P = Enum.Material.Metal
	local n = 7 + st
	local prev = V(0, 0.5, -1.1)
	seg(ctx, "Body", CFrame.new(0, 0.5, 0))
	for i = 1, n do
		local t = i / n
		local x = math.sin(t * math.pi * 1.6) * 0.55
		local p = V(x, 0.35 + math.sin(t * math.pi) * 0.25, -1.1 + t * 3.0)
		local r = 0.4 * (1 - t * 0.6)
		local name = if i <= 2 then "Body" else "Tail" .. (i - 2)
		if i > 2 then
			seg(ctx, name, CFrame.new(prev))
		end
		add(
			ctx,
			name,
			"E",
			CFrame.lookAt((prev + p) / 2, p),
			V(r * 2, r * 1.8, (p - prev).Magnitude * 1.4),
			if i % 2 == 0 then "S" else "P"
		)
		if i % 2 == 1 then
			Kit.stripe(ctx, name, CFrame.new((prev + p) / 2 + V(0, r * 0.75, 0)), V(r * 1.1, 0.05, 0.12))
		end
		if i % 3 == 0 then
			for _, s in { -1, 1 } do
				add(
					ctx,
					name,
					"W",
					CFrame.new(p + V(s * r, 0, 0)) * CFrame.Angles(0, math.rad(180), math.rad(s * 80)),
					V(0.05, 0.35, 0.3),
					"A",
					{ Tr = 0.2 }
				)
			end
		end
		prev = p
	end
	seg(ctx, "Head", CFrame.new(0, 0.7, -1.2))
	local h = V(0, 0.8, -1.4)
	add(ctx, "Head", "E", CFrame.new(h), V(0.75, 0.55, 0.95), "P")
	add(ctx, "Head", "E", CFrame.new(h + V(0, -0.1, -0.35)), V(0.55, 0.3, 0.5), "S")
	Kit.eyes(ctx, "Head", h, 0.3, 0.24, 0.12, 0.09, "slit")
	for _, s in { -1, 1 } do
		add(
			ctx,
			"Head",
			"E",
			CFrame.new(h + V(s * 0.38, -0.12, -0.35)) * CFrame.Angles(math.rad(-10), math.rad(s * 40), 0),
			V(0.04, 0.04, 0.9),
			"A",
			{ Glow = true }
		)
	end
	if st >= 2 then
		Kit.dorsal(ctx, "Head", h + V(0, 0.25, 0.1), h + V(0, 0.2, 0.6), 2, 0.35, 0.06, "A", { Tr = 0.2 })
	end
	if st >= 3 then
		Kit.horns(ctx, "Head", h + V(0, 0.3, 0.2), 0.5, "swept", "S")
	end
	return V(0, 0.95, -0.9)
end

-- T2 Fluxcarver: three-legged prism organism, arc dorsal fins, articulated tendrils, charcoal/cyan.
B.FLUXCARVER = function(ctx, st)
	ctx.Materials.P = Enum.Material.Metal
	seg(ctx, "Body", CFrame.new(0, 1.5, 0))
	add(ctx, "Body", "B", CFrame.new(0, 1.5, 0) * CFrame.Angles(0, math.rad(45), 0), V(0.9, 1.1, 0.9), "P")
	add(ctx, "Body", "W", CFrame.new(0, 2.25, 0) * CFrame.Angles(0, math.rad(45), 0), V(0.9, 0.4, 0.9), "P")
	add(ctx, "Body", "W", CFrame.new(0, 0.75, 0) * CFrame.Angles(math.rad(180), math.rad(45), 0), V(0.9, 0.4, 0.9), "S")
	Kit.core(ctx, "Body", V(0, 1.5, -0.5), 0.2)
	for i = 1, 3 do
		local a = math.rad(i * 120 + 30)
		local name = "Leg" .. i
		local hip = V(math.cos(a) * 0.4, 1.0, math.sin(a) * 0.4)
		seg(ctx, name, CFrame.new(hip))
		local knee = V(math.cos(a) * 1.0, 0.9, math.sin(a) * 1.0)
		local foot = V(math.cos(a) * 1.15, 0, math.sin(a) * 1.15)
		add(ctx, name, "E", CFrame.lookAt((hip + knee) / 2, knee), V(0.18, 0.18, (knee - hip).Magnitude * 1.1), "S")
		add(ctx, name, "E", CFrame.lookAt((knee + foot) / 2, foot), V(0.14, 0.14, (foot - knee).Magnitude * 1.1), "S")
		add(ctx, name, "S", CFrame.new(knee), V(0.2, 0.2, 0.2), "A", { Glow = true })
	end
	for _, s in { -1, 1 } do -- big arc dorsal fins
		local name = if s < 0 then "FinL" else "FinR"
		seg(ctx, name, CFrame.new(s * 0.3, 2.1, 0.2))
		for i = 1, 2 + (if st >= 2 then 1 else 0) do
			add(
				ctx,
				name,
				"E",
				CFrame.new(s * (0.45 + i * 0.12), 2.35 + i * 0.15, 0.25 + i * 0.1)
					* CFrame.Angles(math.rad(-20), math.rad(s * 20), math.rad(s * (-35 - i * 10))),
				V(0.06, 1.3 - i * 0.15, 0.55),
				"A",
				{ Tr = 0.3, Mat = Enum.Material.Glass }
			)
		end
	end
	for _, s in { -1, 1 } do -- tendrils
		local name = if s < 0 then "ArmL" else "ArmR"
		seg(ctx, name, CFrame.new(s * 0.45, 1.5, -0.3))
		for i = 1, 3 do
			add(
				ctx,
				name,
				"S",
				CFrame.new(s * (0.55 + i * 0.12), 1.4 - i * 0.18, -0.4 - i * 0.18),
				V(0.16 - i * 0.02, 0.16 - i * 0.02, 0.16 - i * 0.02),
				if i == 3 then "A" else "S",
				{ Glow = i == 3 }
			)
		end
	end
	seg(ctx, "Head", CFrame.new(0, 2.0, -0.4))
	Kit.eyes(ctx, "Head", V(0, 1.85, -0.5), 0.15, 0.2, 0, 0.12, "visor")
	if st >= 3 then
		Kit.crystals(ctx, "Body", V(0, 2.4, 0), 4, 0.8, "A", 1)
	end
	return V(0, 1.2, -0.5)
end

-- T3 Facetclaw: six-limbed crystal predator, asymmetric quartz blade crest, amethyst, silver joints.
B.FACETCLAW = function(ctx, st)
	torso(ctx, V(0, 1.2, 0), V(1.1, 0.85, 2.3))
	sixLegs(ctx, { -0.8, 0, 0.8 }, 1.1, 0.42, 1.0, 0.2, "digi", "P")
	for _, z in { -0.8, 0, 0.8 } do
		for _, s in { -1, 1 } do
			add(
				ctx,
				"Body",
				"S",
				CFrame.new(s * 0.48, 1.08, z),
				V(0.24, 0.24, 0.24),
				"S",
				{ Mat = Enum.Material.Metal, Refl = 0.2 }
			)
		end
	end
	seg(ctx, "Head", CFrame.new(0, 1.35, -1.15))
	local h = V(0, 1.45, -1.5)
	add(ctx, "Head", "B", CFrame.new(h) * CFrame.Angles(0, math.rad(45), 0), V(0.65, 0.5, 0.65), "P")
	add(ctx, "Head", "W", CFrame.new(h + V(0, -0.05, -0.45)), V(0.45, 0.35, 0.45), "P")
	Kit.eyes(ctx, "Head", h, 0.38, 0.2, 0.08, 0.08, "slit")
	-- asymmetric quartz blade crest (more blades on the left)
	for i = 1, 3 + st do
		local x = (if i % 2 == 0 then 0.18 else -0.22) * (1 + i * 0.1)
		add(
			ctx,
			"Body",
			"W",
			CFrame.new(x, 1.7 + i * 0.06, -0.7 + i * 0.35)
				* CFrame.Angles(math.rad(-25), math.rad(180), math.rad(x * -60)),
			V(0.12, 0.6 + (i % 3) * 0.25 + st * 0.08, 0.45),
			"A",
			{ Mat = Enum.Material.Glass, Tr = 0.12, Refl = 0.25 }
		)
	end
	Kit.tail(ctx, V(0, 1.2, 1.15), 3, 1.0, 0.18, 0.08, 10, "P", "blade")
	if st >= 2 then
		for _, s in { -1, 1 } do
			local arm = if s < 0 then "ArmL" else "ArmR"
			seg(ctx, arm, CFrame.new(s * 0.45, 1.35, -0.95))
			add(
				ctx,
				arm,
				"W",
				CFrame.new(s * 0.6, 1.2, -1.35) * CFrame.Angles(math.rad(100), 0, math.rad(s * 10)),
				V(0.08, 0.7, 0.22),
				"A",
				{ Mat = Enum.Material.Glass, Tr = 0.1 }
			)
		end
	end
	if st >= 3 then
		Kit.crystals(ctx, "Head", h + V(0, 0.25, 0.1), 3, 0.6, "A", 3)
	end
	return V(0, 1.15, -1.15)
end

-- T3 Geode Bastion: heavy biped, mineral cuirass, shield forearms, cobalt shoulder crystal, warm core.
B.GEODE_BASTION = function(ctx, st)
	ctx.Materials.P = Enum.Material.Slate
	seg(ctx, "Body", CFrame.new(0, 1.9, 0))
	add(ctx, "Body", "E", CFrame.new(0, 2.0, 0), V(1.6, 1.6, 1.2), "P")
	Kit.plates(ctx, "Body", V(0, 2.05, 0.05), V(1.7, 1.5, 1.2), 3, "P", { Mat = Enum.Material.Slate })
	Kit.core(ctx, "Body", V(0, 2.0, -0.62), 0.22 + st * 0.03)
	for _, s in { -1, 1 } do
		local leg = if s < 0 then "LegBL" else "LegBR"
		seg(ctx, leg, CFrame.new(s * 0.45, 1.2, 0))
		add(ctx, leg, "B", CFrame.new(s * 0.48, 0.65, 0), V(0.55, 1.1, 0.6), "P")
		add(ctx, leg, "W", CFrame.new(s * 0.48, 0.12, -0.35), V(0.65, 0.25, 0.4), "S")
		add(ctx, leg, "B", CFrame.new(s * 0.48, 0.12, 0.05), V(0.65, 0.25, 0.5), "S")
		local arm = if s < 0 then "ArmL" else "ArmR"
		seg(ctx, arm, CFrame.new(s * 0.9, 2.4, 0))
		add(ctx, arm, "E", CFrame.new(s * 1.05, 2.1, -0.05), V(0.45, 0.85, 0.45), "P")
		add(
			ctx,
			arm,
			"B",
			CFrame.new(s * 1.1, 1.45, -0.25) * CFrame.Angles(math.rad(-8), 0, 0),
			V(0.3, 1.05 + st * 0.1, 0.95 + st * 0.1),
			"S",
			{ Mat = Enum.Material.Slate }
		) -- shield forearm
		Kit.stripe(ctx, arm, CFrame.new(s * 1.26, 1.45, -0.25), V(0.03, 0.75, 0.06))
	end
	Kit.crystals(ctx, "Body", V(0.65, 2.75, 0.05), 3 + st, 0.75, "S", 5) -- cobalt shoulder crystal
	seg(ctx, "Head", CFrame.new(0, 2.8, -0.1))
	local h = V(0, 2.95, -0.2)
	add(ctx, "Head", "B", CFrame.new(h), V(0.65, 0.5, 0.6), "P", { Mat = Enum.Material.Slate })
	Kit.eyes(ctx, "Head", h, 0.31, 0.15, 0.02, 0.07, "visor")
	if st >= 3 then
		Kit.crystals(ctx, "Body", V(-0.65, 2.75, 0.05), 3, 0.6, "S", 7)
		Kit.horns(ctx, "Head", h + V(0, 0.25, 0.1), 0.5, "crown", "S")
	end
	return V(0, 2.5, -0.62)
end

-- T3 Auralume: floating feathered ray, layered glassy fins, luminous lilac face, long delicate tail.
B.AURALUME = function(ctx, st)
	local y = 2.1
	torso(ctx, V(0, y, 0), V(0.9, 0.55, 1.5))
	for _, s in { -1, 1 } do
		local name = if s < 0 then "FinL" else "FinR"
		seg(ctx, name, CFrame.new(s * 0.35, y, 0))
		for i = 1, 3 + st do -- feather layers
			local t = (i - 1) / (2 + st)
			add(
				ctx,
				name,
				"E",
				CFrame.new(s * (0.7 + t * 0.9), y + 0.05 - t * 0.15, -0.3 + t * 0.8)
					* CFrame.Angles(0, math.rad(s * (5 + t * 35)), math.rad(s * -10)),
				V(1.2 - t * 0.3, 0.05, 0.42),
				if i % 2 == 0 then "S" else "P",
				{ Tr = 0.25, Mat = Enum.Material.Glass }
			)
		end
	end
	seg(ctx, "Head", CFrame.new(0, y, -0.7))
	local h = V(0, y + 0.1, -0.85)
	add(ctx, "Head", "E", CFrame.new(h), V(0.6, 0.55, 0.55), "P")
	add(ctx, "Head", "E", CFrame.new(h + V(0, 0, -0.18)), V(0.45, 0.4, 0.3), "A", { Glow = true }) -- luminous face
	Kit.eyes(ctx, "Head", h + V(0, 0, -0.08), 0.22, 0.12, 0.03, 0.06, "round")
	Kit.tail(ctx, V(0, y, 0.7), 5 + st, 2.0 + st * 0.3, 0.08, 0.03, -3, "P", "orb")
	if st >= 2 then
		Kit.horns(ctx, "Head", h + V(0, 0.25, 0.1), 0.35, "crown", "W")
	end
	if st >= 3 then
		Kit.ring(ctx, "Body", CFrame.new(0, y + 0.75, 0.1), 0.45, 0.06, 12, "A", { Glow = true }) -- halo
	end
	return V(0, y + 0.3, 0)
end

-- T3 Spectral Lance: slender archerfish-like quadruped, sharp dorsal crest, fin stabilizers, sapphire.
B.SPECTRAL_LANCE = function(ctx, st)
	ctx.Materials.S = Enum.Material.Metal
	torso(ctx, V(0, 1.25, 0), V(0.8, 0.75, 2.1), -6)
	fourLegs(ctx, -0.6, 0.65, 1.15, 0.3, 1.2, 0.17, "digi", "P")
	Kit.plates(ctx, "Body", V(0, 1.38, 0), V(0.82, 0.65, 1.9), 3, "S", { Refl = 0.1 })
	seg(ctx, "Head", CFrame.new(0, 1.5, -1.0))
	local h = V(0, 1.6, -1.35)
	add(ctx, "Head", "E", CFrame.new(h), V(0.6, 0.55, 0.9), "P")
	add(ctx, "Head", "E", CFrame.new(h + V(0, -0.05, -0.55)) * CFrame.Angles(math.rad(5), 0, 0), V(0.25, 0.2, 0.7), "S") -- long snout ("lance")
	Kit.eyes(ctx, "Head", h, 0.25, 0.22, 0.1, 0.11, "round")
	Kit.dorsal(ctx, "Body", V(0, 1.7, -0.6), V(0, 1.6, 0.8), 3 + st, 0.55 + st * 0.12, 0.07, "A", { Glow = true })
	for _, s in { -1, 1 } do -- fin stabilizers
		add(
			ctx,
			"Body",
			"E",
			CFrame.new(s * 0.5, 1.3, 0.55) * CFrame.Angles(math.rad(-15), math.rad(s * 35), math.rad(s * 30)),
			V(0.7 + st * 0.15, 0.05, 0.45),
			"S",
			{ Tr = 0.3, Mat = Enum.Material.Glass }
		)
	end
	Kit.tail(ctx, V(0, 1.25, 1.0), 3, 0.9, 0.14, 0.06, 6, "P", "fan")
	if st >= 3 then
		Kit.horns(ctx, "Head", h + V(0, 0.3, 0.15), 0.45, "swept", "A")
	end
	return V(0, 1.15, -0.95)
end

-- T3 Echo Lynx: angular cave cat, oversized echolocation ears, pale markings, segmented tail.
B.ECHO_LYNX = function(ctx, st)
	torso(ctx, V(0, 1.05, 0), V(0.95, 0.8, 2.0), -3)
	fourLegs(ctx, -0.65, 0.65, 0.95, 0.33, 1.15, 0.22, "digi", "P")
	for i = 1, 3 do
		Kit.stripe(ctx, "Body", CFrame.new(0, 1.3, -0.5 + i * 0.35) * CFrame.Angles(0, 0, 0), V(0.75, 0.08, 0.1), "S")
	end
	seg(ctx, "Head", CFrame.new(0, 1.35, -1.05))
	local h = V(0, 1.5, -1.3)
	add(ctx, "Head", "B", CFrame.new(h) * CFrame.Angles(0, math.rad(45), 0), V(0.65, 0.55, 0.65), "P")
	add(ctx, "Head", "W", CFrame.new(h + V(0, -0.1, -0.42)), V(0.45, 0.3, 0.35), "S")
	Kit.eyes(ctx, "Head", h, 0.32, 0.2, 0.08, 0.1, "slit")
	for _, s in { -1, 1 } do -- oversized ears
		local ear = 0.75 + st * 0.15
		add(
			ctx,
			"Head",
			"W",
			CFrame.new(h + V(s * 0.3, 0.35 + ear * 0.4, 0.15))
				* CFrame.Angles(math.rad(-10), math.rad(180), math.rad(s * -20)),
			V(0.1, ear, ear * 0.6),
			"P"
		)
		add(
			ctx,
			"Head",
			"W",
			CFrame.new(h + V(s * 0.3, 0.33 + ear * 0.38, 0.1))
				* CFrame.Angles(math.rad(-10), math.rad(180), math.rad(s * -20)),
			V(0.11, ear * 0.75, ear * 0.42),
			"A",
			{ Glow = true }
		)
	end
	Kit.tail(ctx, V(0, 1.15, 0.95), 5, 1.5, 0.12, 0.08, 16, "P", if st >= 2 then "orb" else nil)
	if st >= 3 then
		Kit.dorsal(ctx, "Body", V(0, 1.45, -0.6), V(0, 1.4, 0.7), 4, 0.35, 0.06, "A", { Glow = true })
	end
	return V(0, 0.95, -0.95)
end

-- T3 Chorus Node: tripod with a cluster of faceted resonators, asymmetric arms, white stone/violet.
B.CHORUS_NODE = function(ctx, st)
	ctx.Materials.P = Enum.Material.Marble
	seg(ctx, "Body", CFrame.new(0, 1.4, 0))
	add(ctx, "Body", "E", CFrame.new(0, 1.45, 0), V(1.2, 1.0, 1.1), "P")
	add(ctx, "Body", "E", CFrame.new(0, 1.2, -0.1), V(1.0, 0.6, 0.9), "S")
	for i = 1, 3 do
		local a = math.rad(i * 120 + 90)
		local name = "Leg" .. i
		local hip = V(math.cos(a) * 0.4, 1.0, math.sin(a) * 0.4)
		seg(ctx, name, CFrame.new(hip))
		local foot = V(math.cos(a) * 0.85, 0, math.sin(a) * 0.85)
		add(ctx, name, "E", CFrame.lookAt((hip + foot) / 2, foot), V(0.25, 0.25, (foot - hip).Magnitude * 1.1), "P")
		add(
			ctx,
			name,
			"C",
			CFrame.new(foot + V(0, 0.06, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			V(0.12, 0.4, 0.4),
			"S"
		)
	end
	-- resonator cluster: faceted crystals
	Kit.crystals(ctx, "Body", V(0, 1.85, 0.15), 4 + st, 0.9 + st * 0.12, "A", 4)
	for i = 1, (if st >= 2 then 2 else 1) do
		Kit.ring(
			ctx,
			"Body",
			CFrame.new(0, 1.75 + i * 0.12, 0.15),
			0.5 + i * 0.25,
			0.04,
			10,
			"A",
			{ Glow = true, Tr = 0.3 }
		) -- wave rings
	end
	-- asymmetric arms: big left, small right
	seg(ctx, "ArmL", CFrame.new(-0.6, 1.6, -0.2))
	add(
		ctx,
		"ArmL",
		"E",
		CFrame.new(-0.95, 1.35, -0.35) * CFrame.Angles(math.rad(40), 0, math.rad(-30)),
		V(0.3, 0.3, 0.9),
		"P"
	)
	add(ctx, "ArmL", "S", CFrame.new(-1.15, 1.05, -0.65), V(0.4, 0.4, 0.4), "S")
	seg(ctx, "ArmR", CFrame.new(0.55, 1.6, -0.2))
	add(
		ctx,
		"ArmR",
		"E",
		CFrame.new(0.8, 1.45, -0.4) * CFrame.Angles(math.rad(30), 0, math.rad(30)),
		V(0.18, 0.18, 0.6),
		"P"
	)
	seg(ctx, "Head", CFrame.new(0, 1.7, -0.5))
	Kit.eyes(ctx, "Head", V(0, 1.65, -0.5), 0.05, 0, 0, 0.13, "single")
	if st >= 3 then
		Kit.ring(ctx, "Body", CFrame.new(0, 2.95, 0.15), 0.55, 0.07, 12, "W", { Glow = true })
	end
	return V(0, 1.15, -0.55)
end

-- T4 Stormrend: winged drake on four legs, split crown, blade pinions, frost-dark plates.
B.STORMREND = function(ctx, st)
	ctx.Materials.P = Enum.Material.Slate
	torso(ctx, V(0, 1.35, 0), V(1.15, 1.0, 2.4), -5)
	Kit.plates(ctx, "Body", V(0, 1.5, 0), V(1.15, 0.95, 2.2), 3 + st, "P", { Mat = Enum.Material.Slate })
	fourLegs(ctx, -0.75, 0.75, 1.15, 0.42, 1.3, 0.26, "digi", "P")
	seg(ctx, "Head", CFrame.new(0, 1.85, -1.2))
	local h = V(0, 2.15, -1.6)
	add(ctx, "Body", "E", CFrame.lookAt(V(0, 1.6, -1.05), h), V(0.45, 0.45, 0.9), "P") -- neck
	add(ctx, "Head", "E", CFrame.new(h), V(0.65, 0.55, 0.95), "P")
	add(ctx, "Head", "W", CFrame.new(h + V(0, -0.05, -0.6)), V(0.45, 0.32, 0.45), "S")
	if not ctx.Gallery then
		Kit.eyes(ctx, "Head", h, 0.4, 0.22, 0.1, 0.08, "slit")
		Kit.horns(ctx, "Head", h + V(0, 0.2, 0.15), 0.65 + st * 0.12, "split", "S") -- split crown
	end
	Kit.wing(ctx, "WingL", V(-0.45, 1.85, -0.2), -1, 1.6 + st * 0.35, 4 + st, "P", "A", nil)
	Kit.wing(ctx, "WingR", V(0.45, 1.85, -0.2), 1, 1.6 + st * 0.35, 4 + st, "P", "A", nil)
	for i = 1, 2 + st do
		Kit.stripe(ctx, "Body", CFrame.new(0, 1.85 + i * 0.02, -0.4 + i * 0.4), V(0.35, 0.06, 0.16))
	end
	Kit.tail(ctx, V(0, 1.35, 1.15), 5, 2.0, 0.24, 0.08, 8, "P", "blade")
	if st >= 3 then
		Kit.core(ctx, "Body", V(0, 1.4, -1.15), 0.18)
	end
	return V(0, 1.3, -1.15)
end

-- T4 Aegis Colossus: six staggered limbs, enormous shielded head, interlocking plates, amber seams.
B.AEGIS_COLOSSUS = function(ctx, st)
	ctx.Materials.P = Enum.Material.Marble
	torso(ctx, V(0, 1.4, 0.2), V(1.8, 1.4, 2.6))
	Kit.plates(ctx, "Body", V(0, 1.55, 0.2), V(1.9, 1.45, 2.6), 4 + st, "P", { Mat = Enum.Material.Marble })
	for i = 1, 4 + st do
		Kit.stripe(ctx, "Body", CFrame.new(0, 1.6, -0.9 + i * 2.2 / (4 + st)), V(1.94, 0.05, 0.05))
	end
	sixLegs(ctx, { -0.8, 0.15, 1.1 }, 1.0, 0.7, 1.0, 0.38, "pillar", "S")
	seg(ctx, "Head", CFrame.new(0, 1.5, -1.2))
	local h = V(0, 1.5, -1.45)
	add(ctx, "Head", "E", CFrame.new(h), V(1.0, 0.85, 0.8), "S")
	add(
		ctx,
		"Head",
		"E",
		CFrame.new(h + V(0, 0.2, -0.35)) * CFrame.Angles(math.rad(-12), 0, 0),
		V(1.6 + st * 0.18, 1.25 + st * 0.12, 0.45),
		"P",
		{ Mat = Enum.Material.Marble }
	) -- domed head shield
	add(
		ctx,
		"Head",
		"E",
		CFrame.new(h + V(0, 0.2, -0.55)) * CFrame.Angles(math.rad(-12), 0, 0),
		V(0.08, 1.0, 0.1),
		"A",
		{ Glow = true }
	) -- amber seam
	Kit.eyes(ctx, "Head", h + V(0, 0.45, -0.55), 0, 0.4, 0, 0.08, "slit")
	if st >= 2 then
		Kit.dorsal(ctx, "Body", V(0, 2.3, -0.6), V(0, 2.2, 1.2), 3 + st, 0.45, 0.3, "P", { Mat = Enum.Material.Marble })
	end
	if st >= 3 then
		Kit.horns(ctx, "Head", h + V(0, 1.1, -0.45), 0.8, "crown", "A")
		Kit.core(ctx, "Body", V(0, 2.4, 0.2), 0.25)
	end
	return V(0, 2.25, -0.3)
end

-- T4 Seraph Current: floating multi-fin leviathan juvenile, ivory fins, amber eye, gold-blue core.
B.SERAPH_CURRENT = function(ctx, st)
	local y = 2.3
	torso(ctx, V(0, y, 0.2), V(1.0, 0.9, 2.4))
	Kit.core(ctx, "Body", V(0, y - 0.15, -0.35), 0.25)
	for i = 1, 2 + (if st >= 2 then 1 else 0) do
		for _, s in { -1, 1 } do
			local name = if s < 0 then "FinL" else "FinR"
			seg(ctx, name, CFrame.new(s * 0.45, y, 0))
			local z = -0.5 + (i - 1) * 0.85
			add(
				ctx,
				name,
				"E",
				CFrame.new(s * 1.0, y + 0.1 - i * 0.12, z)
					* CFrame.Angles(math.rad(-10), math.rad(s * 25), math.rad(s * (15 + i * 10))),
				V(1.5 - i * 0.25, 0.06, 0.6),
				"P",
				{ Mat = Enum.Material.Marble }
			)
			add(
				ctx,
				name,
				"E",
				CFrame.new(s * 1.05, y + 0.12 - i * 0.12, z + 0.2)
					* CFrame.Angles(math.rad(-10), math.rad(s * 25), math.rad(s * (15 + i * 10))),
				V(1.2 - i * 0.2, 0.04, 0.25),
				"S",
				{ Tr = 0.3, Mat = Enum.Material.Glass }
			)
		end
	end
	seg(ctx, "Head", CFrame.new(0, y, -1.0))
	local h = V(0, y + 0.1, -1.2)
	add(ctx, "Head", "E", CFrame.new(h), V(0.85, 0.7, 0.85), "P")
	Kit.eyes(ctx, "Head", h, 0.32, 0.28, 0.05, 0.12, "round")
	Kit.tail(ctx, V(0, y, 1.35), 5 + st, 2.2 + st * 0.3, 0.3, 0.06, -2, "P", "fan")
	Kit.dorsal(ctx, "Body", V(0, y + 0.45, -0.6), V(0, y + 0.4, 0.9), 2 + st, 0.4, 0.06, "A", { Glow = true })
	if st >= 3 then
		Kit.horns(ctx, "Head", h + V(0, 0.35, 0.15), 0.55, "crown", "A")
	end
	return V(0, y + 0.45, -0.3)
end

-- T4 Apex Raptor: sleek two-legged bird-organism, split wing crests, graphite-violet armor.
B.APEX_RAPTOR = function(ctx, st)
	ctx.Materials.S = Enum.Material.Metal
	seg(ctx, "Body", CFrame.new(0, 1.7, 0))
	add(ctx, "Body", "E", CFrame.new(0, 1.75, 0.15) * CFrame.Angles(math.rad(-15), 0, 0), V(0.9, 0.9, 1.6), "P")
	Kit.plates(ctx, "Body", V(0, 1.85, 0.15), V(0.92, 0.8, 1.5), 3, "S", { Refl = 0.1 })
	Kit.leg(ctx, "LegBL", V(-0.3, 1.4, 0.25), -1, 1.2, 0.2, "digi", "S", "A")
	Kit.leg(ctx, "LegBR", V(0.3, 1.4, 0.25), 1, 1.2, 0.2, "digi", "S", "A")
	seg(ctx, "Head", CFrame.new(0, 2.1, -0.6))
	local h = V(0, 2.45, -0.85)
	add(ctx, "Body", "E", CFrame.lookAt(V(0, 2.0, -0.5), h), V(0.32, 0.32, 0.8), "P")
	add(ctx, "Head", "E", CFrame.new(h), V(0.5, 0.48, 0.7), "P")
	add(
		ctx,
		"Head",
		"W",
		CFrame.new(h + V(0, -0.05, -0.55)) * CFrame.Angles(math.rad(180), 0, 0),
		V(0.18, 0.2, 0.55),
		"S"
	) -- beak
	Kit.eyes(ctx, "Head", h, 0.22, 0.2, 0.08, 0.08, "slit")
	for _, s in { -1, 1 } do -- split head crests
		add(
			ctx,
			"Head",
			"W",
			CFrame.new(h + V(s * 0.15, 0.32, 0.35)) * CFrame.Angles(math.rad(-50), math.rad(180), math.rad(s * -20)),
			V(0.06, 0.55 + st * 0.1, 0.4),
			"A",
			{ Glow = st >= 2 }
		)
	end
	Kit.wing(ctx, "WingL", V(-0.4, 2.0, 0), -1, 1.3 + st * 0.3, 4 + st, "P", "A", nil)
	Kit.wing(ctx, "WingR", V(0.4, 2.0, 0), 1, 1.3 + st * 0.3, 4 + st, "P", "A", nil)
	Kit.tail(ctx, V(0, 1.6, 0.9), 2, 0.8, 0.14, 0.06, -10, "P", "fan")
	if st >= 3 then
		Kit.core(ctx, "Body", V(0, 1.75, -0.65), 0.15)
	end
	return V(0, 1.75, -0.65)
end

-- T4 Glacier Shade: winter stalker, translucent fin ridge, long segmented limbs, white storm marks.
B.GLACIER_SHADE = function(ctx, st)
	ctx.Materials.S = Enum.Material.Ice
	torso(ctx, V(0, 1.6, 0), V(0.95, 0.85, 2.3), -4)
	fourLegs(ctx, -0.75, 0.75, 1.5, 0.35, 1.6, 0.18, "digi", "P")
	for i = 1, 4 do
		Kit.stripe(
			ctx,
			"Body",
			CFrame.new(0, 1.85, -0.75 + i * 0.35) * CFrame.Angles(0, math.rad(i * 15 - 30), 0),
			V(0.9, 0.06, 0.08),
			"W"
		)
	end
	Kit.dorsal(
		ctx,
		"Body",
		V(0, 2.0, -0.8),
		V(0, 1.9, 0.9),
		4 + st,
		0.55 + st * 0.12,
		0.06,
		"A",
		{ Mat = Enum.Material.Glass, Tr = 0.3 }
	)
	seg(ctx, "Head", CFrame.new(0, 1.85, -1.15))
	local h = V(0, 1.95, -1.45)
	add(ctx, "Head", "E", CFrame.new(h), V(0.55, 0.5, 0.95), "P")
	add(ctx, "Head", "W", CFrame.new(h + V(0, -0.08, -0.55)), V(0.35, 0.25, 0.4), "S")
	Kit.eyes(ctx, "Head", h, 0.32, 0.18, 0.1, 0.08, "slit")
	Kit.horns(ctx, "Head", h + V(0, 0.15, 0.25), 0.45 + st * 0.1, "swept", "S")
	Kit.tail(ctx, V(0, 1.55, 1.1), 4, 1.5, 0.15, 0.05, 6, "P", "blade")
	if st >= 3 then
		Kit.crystals(ctx, "Body", V(0, 2.1, 0.3), 3, 0.7, "S", 8)
	end
	return V(0, 1.4, -1.1)
end

-- T4 Obsidian Choir: hovering layered creature, orbital fins, plated tendrils, white energy pattern.
B.OBSIDIAN_CHOIR = function(ctx, st)
	local y = 2.2
	ctx.Materials.P = Enum.Material.Glass
	seg(ctx, "Body", CFrame.new(0, y, 0))
	for i = 1, 3 do -- layered stack
		add(
			ctx,
			"Body",
			"E",
			CFrame.new(0, y + (i - 2) * 0.35, 0),
			V(1.2 - math.abs(i - 2) * 0.35, 0.4, 1.2 - math.abs(i - 2) * 0.35),
			if i == 2 then "S" else "P",
			{ Refl = 0.15 }
		)
	end
	Kit.eyes(ctx, "Body", V(0, y, 0), 0.55, 0, 0, 0.1, "single")
	for i = 1, 3 + st do -- orbital fins on rings
		local a = (i / (3 + st)) * math.pi * 2
		local name = "Orbit" .. i
		seg(ctx, name, CFrame.new(0, y, 0))
		add(
			ctx,
			name,
			"W",
			CFrame.new(math.cos(a) * 1.05, y + math.sin(a * 2) * 0.15, math.sin(a) * 1.05)
				* CFrame.Angles(0, -a, math.rad(90)),
			V(0.08, 0.3, 0.55),
			"P",
			{ Refl = 0.2 }
		)
		add(
			ctx,
			name,
			"S",
			CFrame.new(math.cos(a) * 1.05, y + 0.22, math.sin(a) * 1.05),
			V(0.1, 0.1, 0.1),
			"A",
			{ Glow = true }
		)
	end
	Kit.ring(ctx, "Body", CFrame.new(0, y, 0), 1.25, 0.05, 16, "A", { Glow = true }) -- energy ring
	for i = 1, 3 + st do -- plated tendrils
		local a = (i / (3 + st)) * math.pi * 2 + 0.4
		local name = "Tendril" .. i
		seg(ctx, name, CFrame.new(math.cos(a) * 0.3, y - 0.4, math.sin(a) * 0.3))
		for j = 1, 3 do
			add(
				ctx,
				name,
				"E",
				CFrame.new(math.cos(a) * (0.3 + j * 0.08), y - 0.4 - j * 0.32, math.sin(a) * (0.3 + j * 0.08)),
				V(0.2 - j * 0.03, 0.32, 0.2 - j * 0.03),
				if j == 3 then "A" else "S",
				{ Glow = j == 3 }
			)
		end
	end
	if st >= 3 then
		Kit.horns(ctx, "Body", V(0, y + 0.55, 0), 0.6, "crown", "A")
	end
	return V(0, y + 0.6, -0.3)
end

-- EX Nullwing: two-winged void organism, fractured crown, off-centre floating armor blades, ring.
B.NULLWING = function(ctx, st)
	local y = 2.1
	torso(ctx, V(0, y, 0), V(0.7, 0.9, 0.9))
	Kit.wing(ctx, "WingL", V(-0.3, y + 0.2, 0.05), -1, 1.7 + st * 0.3, 5, "P", "S", nil)
	Kit.wing(ctx, "WingR", V(0.3, y + 0.2, 0.05), 1, 1.7 + st * 0.3, 5, "P", "S", nil)
	seg(ctx, "Head", CFrame.new(0, y + 0.5, -0.1))
	local h = V(0, y + 0.65, -0.2)
	add(ctx, "Head", "E", CFrame.new(h), V(0.5, 0.5, 0.5), "P")
	Kit.eyes(ctx, "Head", h, 0.22, 0, 0, 0.1, "single")
	for i = 1, 4 do -- fractured crown: broken pieces with gaps
		local a = math.rad(-60 + i * 30)
		add(
			ctx,
			"Head",
			"W",
			CFrame.new(h + V(math.sin(a) * 0.35, 0.35 + (i % 2) * 0.1, math.cos(a) * 0.05))
				* CFrame.Angles(0, math.rad(180), -a),
			V(0.1, 0.45, 0.2),
			"W",
			{ Glow = i % 2 == 0 }
		)
	end
	Kit.ring(
		ctx,
		"Body",
		CFrame.new(0, y - 0.1, 0) * CFrame.Angles(math.rad(12), 0, 0),
		0.8,
		0.06,
		14,
		"A",
		{ Glow = true }
	) -- ring motif
	for i = 1, 2 + st do -- off-centre floating blades
		local a = i * 2.1
		add(
			ctx,
			"Body",
			"W",
			CFrame.new(math.cos(a) * 0.9 + 0.2, y - 0.5 + i * 0.2, math.sin(a) * 0.6)
				* CFrame.Angles(math.rad(20 * i), a, 0),
			V(0.06, 0.7, 0.3),
			"S",
			{ Refl = 0.2 }
		)
	end
	if st >= 3 then
		Kit.ring(
			ctx,
			"Body",
			CFrame.new(0, y - 0.1, 0) * CFrame.Angles(math.rad(90), 0, 0),
			1.05,
			0.05,
			16,
			"W",
			{ Glow = true }
		)
	end
	return V(0, y, -0.45)
end

-- EX Archivex: vault-like quadruped, serrated shield panels, archive glyphs, midnight and gold.
B.ARCHIVEX = function(ctx, st)
	ctx.Materials.P = Enum.Material.Metal
	ctx.Materials.S = Enum.Material.Foil
	seg(ctx, "Body", CFrame.new(0, 1.3, 0))
	add(ctx, "Body", "B", CFrame.new(0, 1.35, 0), V(1.5, 1.1, 2.2), "P")
	add(ctx, "Body", "W", CFrame.new(0, 2.1, 0) * CFrame.Angles(0, math.rad(90), 0), V(2.2, 0.4, 1.5), "P")
	for i = 1, 3 + st do -- glyph rows
		Kit.stripe(ctx, "Body", CFrame.new(0, 1.0 + i * 0.18, -1.11), V(0.9 - i * 0.12, 0.05, 0.03))
	end
	for _, s in { -1, 1 } do -- serrated shield panels
		for i = 1, 3 do
			add(ctx, "Body", "B", CFrame.new(s * 0.8, 1.35, -0.7 + (i - 1) * 0.7), V(0.12, 1.0, 0.6), "S")
			add(ctx, "Body", "W", CFrame.new(s * 0.8, 1.95, -0.7 + (i - 1) * 0.7), V(0.12, 0.25, 0.6), "S")
		end
	end
	fourLegs(ctx, -0.75, 0.75, 0.85, 0.55, 0.9, 0.36, "pillar", "P")
	seg(ctx, "Head", CFrame.new(0, 1.4, -1.1))
	local h = V(0, 1.45, -1.35)
	add(ctx, "Head", "B", CFrame.new(h), V(0.9, 0.6, 0.5), "S")
	Kit.eyes(ctx, "Head", h, 0.26, 0.2, 0.02, 0.07, "visor")
	if st >= 2 then
		Kit.core(ctx, "Body", V(0, 2.35, 0), 0.2)
	end
	if st >= 3 then
		Kit.horns(ctx, "Head", h + V(0, 0.3, 0.1), 0.6, "crown", "S")
	end
	return V(0, 1.6, -1.12)
end

-- EX Veilrunner: extra-long six-limbed stealth predator, twin tails, cyan broken stripes.
B.VEILRUNNER = function(ctx, st)
	torso(ctx, V(0, 1.0, 0), V(0.75, 0.6, 3.0), -2)
	sixLegs(ctx, { -1.0, 0, 1.0 }, 0.9, 0.3, 1.1, 0.16, "digi", "P")
	for i = 1, 6 do -- broken stripes (gaps)
		if i ~= 3 then
			Kit.stripe(ctx, "Body", CFrame.new(0, 1.28, -1.2 + i * 0.4), V(0.4, 0.05, 0.18))
		end
	end
	seg(ctx, "Head", CFrame.new(0, 1.15, -1.45))
	local h = V(0, 1.2, -1.85)
	add(ctx, "Head", "E", CFrame.new(h), V(0.5, 0.4, 0.95), "P")
	Kit.eyes(ctx, "Head", h, 0.3, 0.18, 0.08, 0.07, "slit")
	for _, s in { -1, 1 } do -- twin tails
		Kit.tail(ctx, V(s * 0.15, 1.0, 1.45), 4, 1.6 + st * 0.3, 0.1, 0.04, 12 + s * 4, "P", "blade")
	end
	if st >= 2 then
		Kit.dorsal(ctx, "Body", V(0, 1.3, -0.9), V(0, 1.25, 1.0), 4, 0.3, 0.05, "A", { Glow = true })
	end
	if st >= 3 then
		Kit.horns(ctx, "Head", h + V(0, 0.2, 0.2), 0.5, "swept", "A")
	end
	return V(0, 0.85, -1.4)
end

-- EX ZERO Offspring: engineered apex juvenile, asymmetric horns, tendrils, segmented heart-core.
B.ZERO_OFFSPRING = function(ctx, st)
	ctx.Materials.P = Enum.Material.Marble
	seg(ctx, "Body", CFrame.new(0, 1.7, 0))
	add(ctx, "Body", "E", CFrame.new(0, 1.75, 0) * CFrame.Angles(math.rad(10), 0, 0), V(1.1, 1.4, 0.95), "P")
	-- segmented heart core: core + 4 plates around it
	Kit.core(ctx, "Body", V(0, 1.8, -0.48), 0.22 + st * 0.04)
	for i = 1, 4 do
		local a = math.rad(i * 90 + 45)
		add(
			ctx,
			"Body",
			"B",
			CFrame.new(math.cos(a) * 0.35, 1.8 + math.sin(a) * 0.35, -0.5) * CFrame.Angles(0, 0, a),
			V(0.25, 0.1, 0.12),
			"S"
		)
	end
	Kit.leg(ctx, "LegBL", V(-0.35, 1.2, 0.1), -1, 1.0, 0.28, "digi", "P", "S")
	Kit.leg(ctx, "LegBR", V(0.35, 1.2, 0.1), 1, 1.0, 0.28, "digi", "P", "S")
	for _, s in { -1, 1 } do -- tendril arms
		local arm = if s < 0 then "ArmL" else "ArmR"
		seg(ctx, arm, CFrame.new(s * 0.5, 2.15, 0))
		for j = 1, 4 do
			add(
				ctx,
				arm,
				"E",
				CFrame.new(s * (0.6 + j * 0.15), 2.05 - j * 0.22, -0.1 - j * 0.12),
				V(0.17 - j * 0.02, 0.17 - j * 0.02, 0.35),
				if j == 4 then "A" else "S",
				{ Glow = j == 4 }
			)
		end
	end
	seg(ctx, "Head", CFrame.new(0, 2.45, -0.1))
	local h = V(0, 2.65, -0.2)
	add(ctx, "Head", "E", CFrame.new(h), V(0.65, 0.6, 0.7), "P")
	Kit.eyes(ctx, "Head", h, 0.3, 0.16, 0.05, 0.08, "slit")
	-- asymmetric horns: long left, short right
	add(
		ctx,
		"Head",
		"E",
		CFrame.new(h + V(-0.35, 0.45, 0.25)) * CFrame.Angles(math.rad(-40), 0, math.rad(25)),
		V(0.14, 0.14, 1.1 + st * 0.25),
		"S"
	)
	add(
		ctx,
		"Head",
		"E",
		CFrame.new(h + V(0.3, 0.3, 0.15)) * CFrame.Angles(math.rad(-30), 0, math.rad(-30)),
		V(0.12, 0.12, 0.55),
		"S"
	)
	Kit.tail(ctx, V(0, 1.4, 0.45), 4, 1.3, 0.2, 0.06, 6, "P", "orb")
	if st >= 2 then
		Kit.dorsal(ctx, "Body", V(0, 2.3, 0.2), V(0, 1.6, 0.55), 3, 0.4, 0.06, "A", { Glow = true })
	end
	if st >= 3 then
		Kit.wing(ctx, "WingL", V(-0.4, 2.2, 0.3), -1, 1.4, 4, "S", "A", nil)
		Kit.wing(ctx, "WingR", V(0.4, 2.2, 0.3), 1, 1.4, 4, "S", "A", nil)
	end
	return V(0, 1.4, -0.5)
end

---------------------------------------------------------------------------------------------------
-- Public API
---------------------------------------------------------------------------------------------------

CreatureFactory.Builders = B

local function applyMutation(palette: any, mutation: string?): (any, Enum.Material?)
	local info = mutation and MutantConfig.Mutations[mutation]
	if not info or mutation == "Normal" or not info.Color then
		return palette, nil
	end
	local p = table.clone(palette)
	p.Secondary = info.Color
	local ok, mat = pcall(function()
		return (Enum.Material :: any)[info.Material]
	end)
	return p, if ok then mat else nil
end

function CreatureFactory.build(speciesId: string, opts: any?): Model
	local o = opts or {}
	local species = SpeciesConfig.Species[speciesId] or SpeciesConfig.Species.VOLTKIT
	local stage = math.clamp(math.floor(tonumber(o.Stage) or 1), 1, 3)
	local k = species.Size * CreatureFactory.StageScale[stage] * (o.Scale or 1)
	local palette, mutationMat = applyMutation(species.Palette, o.Mutation)
	local ctx = Kit.newCtx(species.Name, palette, stage, k)
	ctx.Gallery = stage == 3 and o.Gallery == true
	-- Field forms inherit the biome tint, leaving collected specimens and previews unchanged.
	if typeof(o.WildTint) == "Color3" then
		ctx.Palette.P = ctx.Palette.P:Lerp(o.WildTint, 0.52)
		ctx.Palette.S = ctx.Palette.S:Lerp(o.WildTint, 0.24)
		ctx.Palette.E = Color3.fromRGB(255, 111, 45)
	end
	if mutationMat and mutationMat ~= Enum.Material.Neon and mutationMat ~= Enum.Material.ForceField then
		ctx.Materials.S = mutationMat
	end
	local builder = B[species.Id] or B.VOLTKIT
	local gemAt = builder(ctx, stage)
	if o.WildBoss == "Tier1Boss" then
		Gallery.warden(ctx)
	end
	if ctx.Gallery then
		Gallery.apply(ctx, species.Id)
	end
	rarityGem(ctx, gemAt + Vector3.new(0, 0, -0.05), o.Rarity)
	-- Legendary+: brighter accents (subtle: only glow parts gain a little size/transparency play).
	local rarity = o.Rarity and RarityConfig.Rarities[o.Rarity]
	local model = ctx.Model
	local top = 0
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "Root" and d.Transparency < 1 then
			local t = d.CFrame.Position.Y + d.Size.Y / 2
			if t > top then
				top = t
			end
			if rarity and rarity.Index >= 5 and d.Material == Enum.Material.Neon then
				d.Transparency = 0
			end
		end
	end
	model:SetAttribute("SpeciesId", species.Id)
	model:SetAttribute("Stage", stage)
	model:SetAttribute("Rarity", o.Rarity or "Common")
	model:SetAttribute("Height", top)
	model:SetAttribute("PartCount", ctx.Count)
	model:SetAttribute("MH_Creature", true)
	return model
end

-- Display name of a species at a stage ("Voltkit" -> "Volthound" at stage 2).
function CreatureFactory.stageName(speciesId: string, stage: number): string
	local species = SpeciesConfig.Species[speciesId]
	if not species then
		return "Unknown"
	end
	return species.StageNames[math.clamp(stage, 1, 3)] or species.Name
end

return CreatureFactory
