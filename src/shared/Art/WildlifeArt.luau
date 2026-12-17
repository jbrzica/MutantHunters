--!strict
-- Local presentation rigs for wild encounters. These never replace the server's physical NPC.
local Config = script.Parent.Parent.Config
local Wildlife = require(Config.WildlifeConfig)
local Species = require(Config.SpeciesConfig).Species
local Factory = require(script.Parent.CreatureFactory)
local Kit = require(script.Parent.CreatureKit)
local v, rgb = Vector3.new, Color3.fromRGB
local at, add, seg = Kit.cf, Kit.add, Kit.seg
local glow = { Glow = true }
local Art = {}

local function eyes(ctx: Kit.Ctx, x: number, y: number, z: number, r: number)
	for _, s in { -1, 1 } do
		add(ctx, "Head", "E", at(x * s, y, z), v(r, r * 1.29, r * 0.89), "D")
		add(ctx, "Head", "E", at(x * s, y, z - r * 0.23), v(r * 0.65, r * 0.91, r * 0.62), "E", glow)
		add(ctx, "Head", "E", at(x * s - r * 0.09, y + r * 0.18, z - r * 0.53), v(r * 0.2, r * 0.21, r * 0.1), "W")
	end
end

local function slime(ctx: Kit.Ctx)
	seg(ctx, "Body", at(0, 0.64, 0))
	seg(ctx, "Head", at(0, 1.04, -0.23))
	add(ctx, "Body", "E", at(0, 0.51, 0), v(2.42, 1.1, 2.06), "S")
	add(ctx, "Head", "E", at(0, 1.01, -0.14), v(2.03, 1.91, 1.76), "P", { Tr = 0.16 })
	add(ctx, "Body", "E", at(0, 0.88, -0.14), v(1.45, 1.42, 1.32), "A", { Tr = 0.33 })
	eyes(ctx, 0.39, 1.14, -0.946, 0.34)
	add(ctx, "Head", "E", at(0, 0.822, -1.013), v(0.37, 0.096, 0.069), "D")
	for i = 1, 7 do
		local t = i * math.pi * 2 / 7
		add(ctx, "Body", "E", at(0.96 * math.sin(t), 0.23, 0.86 * math.cos(t)), v(0.72, 0.44, 0.73), "S")
	end
	for i = 1, 3 do
		add(
			ctx,
			"Head",
			"E",
			at(0.35 * i - 0.8, 1.83, 0.07, -15, 0, 33 - i * 22),
			v(0.28, 0.59 + 0.27 * (i % 2), 0.31),
			"A"
		)
	end
	for i = 0, 4 do
		local t = i * 0.65
		add(
			ctx,
			"Head",
			"S",
			at(0.71 * math.cos(t), 1.5 + 0.2 * math.sin(t), -0.62),
			v(1, 1, 1) * (0.082 + i * 0.014),
			"W",
			{ Tr = 0.25 }
		)
	end
end

local function rat(ctx: Kit.Ctx)
	seg(ctx, "Body", at(0, 0.73, 0))
	seg(ctx, "Head", at(0, 0.92, -0.78))
	add(ctx, "Body", "E", at(0, 0.77, 0.12, 3), v(1.35, 1.18, 2.17), "P")
	add(ctx, "Body", "E", at(0, 0.53, -0.19), v(1.21, 0.77, 1.73), "S")
	add(ctx, "Head", "E", at(0, 0.94, -1.04), v(1.21, 1.03, 1.24), "P")
	add(ctx, "Head", "E", at(0, 0.74, -1.57), v(0.84, 0.56, 0.74), "S")
	add(ctx, "Head", "E", at(0, 0.88, -1.91), v(0.26, 0.19, 0.14), "D")
	eyes(ctx, 0.347, 1.083, -1.49, 0.24)
	for _, s in { -1, 1 } do
		add(ctx, "Head", "E", at(s * 0.49, 1.37, -0.79, 18, 0, -s * 28), v(0.56, 0.76, 0.29), "P")
		add(ctx, "Head", "E", at(s * 0.49, 1.37, -0.89, 18, 0, -s * 28), v(0.37, 0.53, 0.17), rgb(208, 132, 135))
		add(ctx, "Head", "B", at(s * 0.084, 0.55, -1.84, 10), v(0.15, 0.26, 0.128), "W")
		for i = 0, 1 do
			local leg = (if i == 0 then "LegF" else "LegB") .. (if s < 0 then "L" else "R")
			local z = -0.65 + i * 1.34
			seg(ctx, leg, at(s * 0.48, 0.71, z))
			add(ctx, leg, "E", at(s * 0.47, 0.43, z), v(0.44, 0.74, 0.59), "P")
			add(ctx, leg, "E", at(s * 0.48, 0.13, z - 0.13), v(0.37, 0.26, 0.61), "S")
		end
	end
	for i = 1, 4 do
		local id = "Tail" .. i
		seg(ctx, id, at(0, 0.72, 0.91 + i * 0.34))
		add(
			ctx,
			id,
			"E",
			at(0, 0.66 + i * 0.12, 0.82 + i * 0.34, -19),
			v(0.23 - i * 0.026, 0.21 - i * 0.022, 0.61),
			"A"
		)
	end
end

local function sprout(ctx: Kit.Ctx, bramble: boolean)
	seg(ctx, "Body", at(0, 0.94, 0))
	seg(ctx, "Head", at(0, 1.35, -0.08))
	add(ctx, "Body", "E", at(0, 0.93, 0), v(1.33, 1.45, 1.11), "S")
	add(ctx, "Head", "E", at(0, 1.34, -0.14), v(1.46, 1.12, 1.21), "S")
	add(ctx, "Head", "E", at(0, 1.96, 0), v(2.44, 0.84, 2.13), "P")
	add(ctx, "Head", "E", at(0, 1.78, 0), v(2.28, 0.52, 2.05), "A")
	eyes(ctx, 0.29, 1.33, -0.697, 0.225)
	for i = 1, 7 do
		local t = i * math.pi * 2 / 7
		local pos = at(math.sin(t) * 0.81, 2.21, math.cos(t) * 0.67, 0, i * 360 / 7)
		add(ctx, "Head", if bramble then "W" else "E", pos, v(0.31, if bramble then 0.69 else 0.16, 0.37), "W")
	end
	for _, s in { -1, 1 } do
		local leg = if s < 0 then "LegFL" else "LegFR"
		seg(ctx, leg, at(s * 0.33, 0.65, 0))
		add(ctx, leg, "E", at(s * 0.35, 0.29, -0.05), v(0.54, 0.59, 0.62), "P")
		add(ctx, "Body", "E", at(s * 0.73, 1.05, 0, 0, 0, -s * 41), v(0.35, 0.93, 0.34), "P")
	end
end

function Art.build(id: string, boss: boolean, size: Vector3, tint: Color3): (Model, string)
	local species = Wildlife.Rig[id]
	local model: Model
	local plan = "Ground"
	if species then
		plan = Species[species].Plan
		local stage = if boss then 3 elseif size.Y >= 3.3 then 2 else 1
		model = Factory.build(species, { Stage = stage, WildTint = tint, WildBoss = if boss then id else nil })
	else
		assert(Wildlife.Original[id], "Missing wildlife art: " .. id)
		local ctx = Kit.newCtx(
			id,
			{
				Primary = { 121, 217, 73 },
				Secondary = { 65, 151, 73 },
				Accent = { 187, 247, 66 },
				Eye = { 255, 106, 38 },
			},
			1,
			1
		)
		ctx.Palette.P = tint:Lerp(rgb(162, 186, 133), 0.13)
		if id == "ToxicSlime" then
			slime(ctx)
		elseif id == "MutantRat" then
			ctx.Palette.S = rgb(198, 166, 135)
			ctx.Palette.A = rgb(177, 111, 136)
			rat(ctx)
		else
			ctx.Palette.S = rgb(213, 205, 158)
			ctx.Palette.A = rgb(237, 159, 68)
			sprout(ctx, id == "BrambleSprout")
		end
		model = ctx.Model
	end
	local bounds = model:GetExtentsSize()
	local scale = math.min((size.Y + 0.54) * 1.17 / bounds.Y, size.X * 1.52 / bounds.X, size.Z * 1.63 / bounds.Z)
	model:ScaleTo(scale)
	model.Name = "Wild_" .. id
	return model, plan
end
return Art
