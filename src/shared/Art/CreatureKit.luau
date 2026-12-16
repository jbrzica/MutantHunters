--!strict
--[[
	CreatureKit
	===========
	Low-level geometry helpers for the procedural creature models (used by CreatureFactory).

	Conventions (every creature):
	  * The model faces -Z (forward), +Y is up, the ROOT is at ground level under the body centre.
	  * Every visual part belongs to a SEGMENT (attribute "Seg": Body, Head, Tail1, LegFL, WingL ...).
	    Each segment has an invisible pivot part "Seg_<name>" where it rotates (hip, neck, wing root).
	    CreatureAnimator (client) moves segments around their pivot with BulkMoveTo; nothing here
	    uses physics: every part is Anchored, CanCollide/CanTouch/CanQuery = false, Massless.
	  * Shapes: "E" ellipsoid (Part + SpecialMesh Sphere), "B" block, "W" wedge (slope faces -Z/up),
	    "C" cylinder (axis = part X), "S" ball. No mesh asset ids are used.
	  * All authoring numbers are for stage-1 size 1; ctx.K scales positions and sizes.

	Palette keys: "P" primary, "S" secondary, "A" accent (glows), "E" eye, "D" dark, "W" white,
	or a Color3.
]]

local CreatureKit = {}

export type Ctx = {
	Model: Model,
	Root: BasePart,
	K: number,
	Stage: number,
	Palette: { [string]: Color3 },
	Materials: { [string]: Enum.Material },
	Count: number,
	Segs: { [string]: BasePart },
	GlowScale: number,
	Gallery: boolean?,
}

local function c3(rgb: { number }): Color3
	return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end
CreatureKit.c3 = c3

function CreatureKit.cf(x: number, y: number, z: number, rx: number?, ry: number?, rz: number?): CFrame
	return CFrame.new(x, y, z) * CFrame.Angles(math.rad(rx or 0), math.rad(ry or 0), math.rad(rz or 0))
end

local function scaled(ctx: Ctx, cf: CFrame): CFrame
	local p = cf.Position * ctx.K
	return cf - cf.Position + p
end

function CreatureKit.newCtx(name: string, palette: any, stage: number, k: number): Ctx
	local model = Instance.new("Model")
	model.Name = name
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(1, 1, 1)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanTouch = false
	root.CanQuery = false
	root.CFrame = CFrame.new()
	root.Parent = model
	model.PrimaryPart = root
	local colors: { [string]: Color3 } = {
		P = c3(palette.Primary),
		S = c3(palette.Secondary),
		A = c3(palette.Accent),
		E = c3(palette.Eye),
		D = Color3.fromRGB(18, 18, 24),
		W = Color3.fromRGB(245, 245, 240),
	}
	return {
		Model = model,
		Root = root,
		K = k,
		Stage = stage,
		Palette = colors,
		Materials = { P = Enum.Material.SmoothPlastic, S = Enum.Material.SmoothPlastic },
		Count = 0,
		Segs = {},
		GlowScale = 1,
	}
end

-- Declares a segment pivot (where it rotates) in model space.
function CreatureKit.seg(ctx: Ctx, name: string, pivot: CFrame)
	if ctx.Segs[name] then
		return
	end
	local p = Instance.new("Part")
	p.Name = "Seg_" .. name
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CFrame = scaled(ctx, pivot)
	p:SetAttribute("SegPivot", name)
	p.Parent = ctx.Model
	ctx.Segs[name] = p
end

local function colorOf(ctx: Ctx, key: any): Color3
	if typeof(key) == "Color3" then
		return key
	end
	return ctx.Palette[key] or ctx.Palette.P
end

--[[
	Adds one visual part. shape: "E" | "B" | "W" | "C" | "S". cf/size in authoring units.
	opts: Mat (Enum.Material), Tr (transparency), Glow (true = Neon accent), Refl (reflectance)
]]
function CreatureKit.add(
	ctx: Ctx,
	segName: string,
	shape: string,
	cf: CFrame,
	size: Vector3,
	key: any,
	opts: any?
): BasePart
	local o = opts or {}
	local part: BasePart
	if shape == "W" then
		part = Instance.new("WedgePart")
	else
		local p = Instance.new("Part")
		if shape == "C" then
			p.Shape = Enum.PartType.Cylinder
		elseif shape == "S" then
			p.Shape = Enum.PartType.Ball
		end
		part = p
	end
	ctx.Count += 1
	part.Name = segName .. "_" .. ctx.Count
	part.Size =
		Vector3.new(math.max(0.05, size.X * ctx.K), math.max(0.05, size.Y * ctx.K), math.max(0.05, size.Z * ctx.K))
	part.CFrame = scaled(ctx, cf)
	part.Color = colorOf(ctx, key)
	if o.Glow then
		part.Material = Enum.Material.Neon
	elseif o.Mat then
		part.Material = o.Mat
	elseif type(key) == "string" and ctx.Materials[key] then
		part.Material = ctx.Materials[key]
	else
		part.Material = Enum.Material.SmoothPlastic
	end
	part.Transparency = o.Tr or 0
	part.Reflectance = o.Refl or 0
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	part.CastShadow = not o.Glow
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if shape == "E" then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
	end
	part:SetAttribute("Seg", segName)
	part.Parent = ctx.Model
	return part
end

local add = CreatureKit.add

---------------------------------------------------------------------------------------------------
-- Reusable anatomy
---------------------------------------------------------------------------------------------------

--[[
	A pair of eyes on a head. center = head centre; fwd = distance forward (-Z) to the eye surface,
	spread = half distance between eyes, up = height offset, r = eye radius. style: "round" (cute,
	big highlight), "slit" (predator), "visor" (one band), "single" (one big eye).
]]
function CreatureKit.eyes(
	ctx: Ctx,
	segName: string,
	center: Vector3,
	fwd: number,
	spread: number,
	up: number,
	r: number,
	style: string?
)
	local st = style or "round"
	if st == "visor" then
		add(
			ctx,
			segName,
			"B",
			CFrame.new(center + Vector3.new(0, up, -fwd)),
			Vector3.new(spread * 2.4, r * 0.8, r * 0.6),
			"E",
			{ Glow = true }
		)
		return
	end
	if st == "single" then
		add(
			ctx,
			segName,
			"E",
			CFrame.new(center + Vector3.new(0, up, -fwd)),
			Vector3.new(r * 2.2, r * 1.7, r * 1.2),
			"W"
		)
		add(
			ctx,
			segName,
			"E",
			CFrame.new(center + Vector3.new(0, up, -fwd - r * 0.45)),
			Vector3.new(r * 1.3, r * 1.3, r * 0.6),
			"E",
			{ Glow = true }
		)
		add(
			ctx,
			segName,
			"E",
			CFrame.new(center + Vector3.new(0, up, -fwd - r * 0.7)),
			Vector3.new(r * 0.45, r * 0.9, r * 0.3),
			"D"
		)
		return
	end
	for _, side in { -1, 1 } do
		local p = center + Vector3.new(side * spread, up, -fwd)
		if st == "slit" then
			add(
				ctx,
				segName,
				"E",
				CFrame.new(p) * CFrame.Angles(0, 0, math.rad(side * -18)),
				Vector3.new(r * 2.1, r * 1.25, r * 1.0),
				"E",
				{ Glow = true }
			)
			add(
				ctx,
				segName,
				"E",
				CFrame.new(p + Vector3.new(0, 0, -r * 0.35)),
				Vector3.new(r * 0.35, r * 1.1, r * 0.4),
				"D"
			)
		else
			add(ctx, segName, "E", CFrame.new(p), Vector3.new(r * 2, r * 2.1, r * 1.2), "D")
			add(
				ctx,
				segName,
				"E",
				CFrame.new(p + Vector3.new(0, 0, -r * 0.25)),
				Vector3.new(r * 1.35, r * 1.45, r * 0.9),
				"E",
				{ Glow = true }
			)
			add(
				ctx,
				segName,
				"S",
				CFrame.new(p + Vector3.new(side * -r * 0.3, r * 0.4, -r * 0.6)),
				Vector3.new(r * 0.55, r * 0.55, r * 0.55),
				"W",
				{ Glow = true }
			)
		end
	end
end

--[[
	A jointed leg from a hip. side = -1 (left) / 1 (right); splay = outward angle (deg);
	style: "digi" (digitigrade: back-bent), "pillar" (straight thick), "spider" (high knee, sprawled)
	Returns the foot position.
]]
function CreatureKit.leg(
	ctx: Ctx,
	segName: string,
	hip: Vector3,
	side: number,
	len: number,
	thick: number,
	style: string,
	key: any,
	clawKey: any?
)
	CreatureKit.seg(ctx, segName, CFrame.new(hip))
	local footY = 0
	local total = hip.Y - footY
	if style == "pillar" then
		local top = hip + Vector3.new(side * thick * 0.25, 0, 0)
		add(
			ctx,
			segName,
			"E",
			CFrame.new(top + Vector3.new(0, -total * 0.25, 0)),
			Vector3.new(thick * 1.25, total * 0.65, thick * 1.25),
			key
		)
		add(
			ctx,
			segName,
			"C",
			CFrame.new(top.X, total * 0.32, top.Z) * CFrame.Angles(0, 0, math.rad(90)),
			Vector3.new(total * 0.62, thick, thick),
			key
		)
		add(
			ctx,
			segName,
			"C",
			CFrame.new(top.X, thick * 0.18, top.Z) * CFrame.Angles(0, 0, math.rad(90)),
			Vector3.new(thick * 0.36, thick * 1.35, thick * 1.35),
			"S"
		)
		for i = -1, 1 do
			add(
				ctx,
				segName,
				"W",
				CFrame.new(top.X + i * thick * 0.35, thick * 0.12, top.Z - thick * 0.62),
				Vector3.new(thick * 0.24, thick * 0.24, thick * 0.36),
				clawKey or "D"
			)
		end
		return Vector3.new(top.X, 0, top.Z)
	elseif style == "spider" then
		local knee = hip + Vector3.new(side * len * 0.55, total * 0.45, 0)
		local foot = Vector3.new(hip.X + side * len * 0.95, 0, hip.Z)
		local function bone(a: Vector3, b: Vector3, t: number, k: any)
			local mid = (a + b) / 2
			local d = (b - a)
			add(
				ctx,
				segName,
				"E",
				CFrame.lookAt(mid, b) * CFrame.Angles(0, 0, 0),
				Vector3.new(t, t, d.Magnitude * 1.08),
				k
			)
		end
		bone(hip, knee, thick, key)
		bone(knee, foot + Vector3.new(0, 0.05, 0), thick * 0.7, key)
		add(ctx, segName, "S", CFrame.new(knee), Vector3.new(thick * 0.95, thick * 0.95, thick * 0.95), "S")
		return foot
	end
	-- digitigrade: thigh forward-down, shin back-down, long foot forward
	local knee = hip + Vector3.new(side * thick * 0.15, -total * 0.42, -len * 0.18)
	local ankle = Vector3.new(hip.X + side * thick * 0.2, total * 0.2, hip.Z + len * 0.14)
	local toe = Vector3.new(ankle.X, 0.08, ankle.Z - len * 0.24)
	local function bone(a: Vector3, b: Vector3, t: number, k: any)
		local mid = (a + b) / 2
		add(ctx, segName, "E", CFrame.lookAt(mid, b), Vector3.new(t, t, (b - a).Magnitude * 1.15), k)
	end
	bone(hip, knee, thick * 1.35, key)
	bone(knee, ankle, thick * 0.85, key)
	bone(ankle, toe, thick * 0.75, key)
	for i = -1, 1, 2 do
		add(
			ctx,
			segName,
			"W",
			CFrame.new(toe + Vector3.new(i * thick * 0.18, 0.02, -thick * 0.35)) * CFrame.Angles(0, 0, 0),
			Vector3.new(thick * 0.2, thick * 0.3, thick * 0.4),
			clawKey or "D"
		)
	end
	return toe
end

-- A curved tapering tail made of segments. dir = initial direction (normalized), curl = degrees of
-- upward curve per segment. Each piece is its own animation segment Tail1..TailN.
function CreatureKit.tail(
	ctx: Ctx,
	base: Vector3,
	n: number,
	len: number,
	r0: number,
	r1: number,
	curl: number,
	key: any,
	endStyle: string?
)
	local pos = base
	local pitch = math.rad(-8)
	local last = pos
	for i = 1, n do
		local name = "Tail" .. i
		CreatureKit.seg(ctx, name, CFrame.new(pos))
		local t = (i - 1) / math.max(1, n - 1)
		local r = r0 + (r1 - r0) * t
		local step = len / n
		local dir = Vector3.new(0, math.sin(pitch), math.cos(pitch))
		local nextPos = pos + dir * step
		add(
			ctx,
			name,
			"E",
			CFrame.lookAt((pos + nextPos) / 2, nextPos),
			Vector3.new(r * 2, r * 2, step * 1.35),
			if i % 2 == 0 then "S" else key
		)
		pitch += math.rad(curl)
		last = pos
		pos = nextPos
	end
	local tip = "Tail" .. n
	if endStyle == "fork" then
		for _, side in { -1, 1 } do
			add(
				ctx,
				tip,
				"W",
				CFrame.new(pos + Vector3.new(side * r1 * 1.2, 0.1, 0.25))
					* CFrame.Angles(math.rad(-70), math.rad(side * 25), 0),
				Vector3.new(r1 * 0.7, r1 * 3.2, r1 * 1.6),
				"A",
				{ Glow = true }
			)
		end
	elseif endStyle == "fan" then
		add(
			ctx,
			tip,
			"E",
			CFrame.new(pos + Vector3.new(0, 0.15, 0.2)),
			Vector3.new(r1 * 7, r1 * 1.0, r1 * 4.5),
			"A",
			{ Tr = 0.25 }
		)
	elseif endStyle == "blade" then
		add(
			ctx,
			tip,
			"W",
			CFrame.new(pos + Vector3.new(0, 0.2, 0.25)) * CFrame.Angles(math.rad(90), 0, 0),
			Vector3.new(r1 * 0.6, r1 * 4.5, r1 * 3),
			"A",
			{ Glow = true }
		)
	elseif endStyle == "orb" then
		add(ctx, tip, "S", CFrame.new(pos), Vector3.new(r1 * 2.6, r1 * 2.6, r1 * 2.6), "A", { Glow = true })
	end
	return pos, last
end

-- A row of dorsal fins/plates along the back. from/to = start/end points on the spine.
function CreatureKit.dorsal(
	ctx: Ctx,
	segName: string,
	from: Vector3,
	to: Vector3,
	n: number,
	h: number,
	w: number,
	key: any,
	opts: any?
)
	for i = 1, n do
		local t = (i - 0.5) / n
		local p = from:Lerp(to, t)
		local hh = h * (1 - math.abs(t - 0.4) * 0.9)
		add(
			ctx,
			segName,
			"W",
			CFrame.new(p + Vector3.new(0, hh * 0.45, 0)) * CFrame.Angles(0, math.rad(180), 0),
			Vector3.new(w, hh, hh * 1.1),
			key,
			opts
		)
	end
end

-- Overlapping armor plates following a dome (ellipsoid) surface: rows of flattened ellipsoids.
function CreatureKit.plates(
	ctx: Ctx,
	segName: string,
	center: Vector3,
	size: Vector3,
	rows: number,
	key: any,
	opts: any?
)
	for i = 1, rows do
		local t = (i - 0.5) / rows
		local z = (t - 0.5) * size.Z * 0.95
		local scaleY = math.sqrt(math.max(0.05, 1 - (2 * z / size.Z) ^ 2))
		add(
			ctx,
			segName,
			"E",
			CFrame.new(center + Vector3.new(0, size.Y * 0.08, z)) * CFrame.Angles(math.rad(-6), 0, 0),
			Vector3.new(size.X * 1.04 * scaleY, size.Y * 1.04 * scaleY, size.Z / rows * 1.35),
			key,
			opts
		)
	end
end

-- A swept wing made of blade feathers fanning out from a root. side -1/1.
function CreatureKit.wing(
	ctx: Ctx,
	segName: string,
	root: Vector3,
	side: number,
	span: number,
	n: number,
	key: any,
	tipKey: any?,
	opts: any?
)
	CreatureKit.seg(ctx, segName, CFrame.new(root))
	add(
		ctx,
		segName,
		"E",
		CFrame.new(root + Vector3.new(side * span * 0.25, 0.1, 0)) * CFrame.Angles(0, 0, math.rad(side * -12)),
		Vector3.new(span * 0.6, 0.35, 0.55),
		key
	)
	for i = 1, n do
		local t = (i - 1) / math.max(1, n - 1)
		local angle = -15 + t * 55
		local len = span * (0.9 - t * 0.35)
		local p = root + Vector3.new(side * span * (0.35 + t * 0.3), 0.15 - t * 0.1, 0.1 + t * 0.4)
		local blade = CFrame.new(p) * CFrame.Angles(0, math.rad(side * (90 - angle)), 0) * CFrame.new(0, 0, -len * 0.5)
		add(
			ctx,
			segName,
			"W",
			blade * CFrame.Angles(0, 0, math.rad(90)),
			Vector3.new(0.18, len * 0.22, len),
			if i == n and tipKey then tipKey else key,
			opts
		)
	end
end

-- Thin glowing stripes (markings) on a body: flattened ellipsoids hugging the surface.
function CreatureKit.stripe(ctx: Ctx, segName: string, at: CFrame, size: Vector3, key: any?)
	add(ctx, segName, "E", at, size, key or "A", { Glow = true })
end

-- A crystal cluster: tilted slim blocks with wedge tips.
function CreatureKit.crystals(ctx: Ctx, segName: string, base: Vector3, n: number, h: number, key: any, seed: number)
	for i = 1, n do
		local a = (i / n) * math.pi * 2 + seed
		local tilt = 18 + (i % 3) * 9
		local hh = h * (0.6 + ((i * 37 + seed * 11) % 10) / 22)
		local w = h * 0.22
		local c = CFrame.new(base + Vector3.new(math.cos(a) * w * 0.9, 0, math.sin(a) * w * 0.9))
			* CFrame.Angles(math.rad(tilt * math.sin(a)), a, math.rad(tilt * math.cos(a)))
		add(
			ctx,
			segName,
			"B",
			c * CFrame.new(0, hh * 0.35, 0),
			Vector3.new(w, hh * 0.7, w),
			key,
			{ Mat = Enum.Material.Glass, Tr = 0.15, Refl = 0.15 }
		)
		add(
			ctx,
			segName,
			"W",
			c * CFrame.new(0, hh * 0.85, w * 0.25),
			Vector3.new(w, hh * 0.3, w * 0.5),
			key,
			{ Mat = Enum.Material.Glass, Tr = 0.15 }
		)
		add(
			ctx,
			segName,
			"W",
			c * CFrame.new(0, hh * 0.85, -w * 0.25) * CFrame.Angles(0, math.rad(180), 0),
			Vector3.new(w, hh * 0.3, w * 0.5),
			key,
			{ Mat = Enum.Material.Glass, Tr = 0.15 }
		)
	end
end

-- A glowing core (orb inside a ring of plates). Used for "heart" motifs and stage-3 apex forms.
function CreatureKit.core(ctx: Ctx, segName: string, at: Vector3, r: number, key: any?)
	add(ctx, segName, "S", CFrame.new(at), Vector3.new(r * 2, r * 2, r * 2), key or "A", { Glow = true })
	add(
		ctx,
		segName,
		"C",
		CFrame.new(at) * CFrame.Angles(0, math.rad(90), 0),
		Vector3.new(r * 0.5, r * 2.7, r * 2.7),
		"S",
		{ Mat = Enum.Material.Metal }
	)
end

-- A hollow ring (halo / orbit / wave) made of n short bars around a circle in the XZ plane of `at`.
-- (A Cylinder part would be a solid disc, which reads badly.)
function CreatureKit.ring(
	ctx: Ctx,
	segName: string,
	at: CFrame,
	radius: number,
	thick: number,
	n: number,
	key: any,
	opts: any?
)
	local chord = 2 * radius * math.sin(math.pi / n) * 1.08
	for i = 1, n do
		local a = (i / n) * math.pi * 2
		local c = at * CFrame.new(math.cos(a) * radius, 0, math.sin(a) * radius) * CFrame.Angles(0, -a, 0)
		add(ctx, segName, "B", c, Vector3.new(thick, thick, chord), key, opts)
	end
end

-- Pair of horns. style "split" (forked ridge), "swept" (back), "crown" (ring of spikes)
function CreatureKit.horns(ctx: Ctx, segName: string, at: Vector3, size: number, style: string, key: any?)
	local k = key or "S"
	if style == "crown" then
		for i = -2, 2 do
			local h = size * (1 - math.abs(i) * 0.18)
			add(
				ctx,
				segName,
				"W",
				CFrame.new(at + Vector3.new(i * size * 0.28, h * 0.45, math.abs(i) * size * 0.12))
					* CFrame.Angles(math.rad(-10), math.rad(180), math.rad(i * -12)),
				Vector3.new(size * 0.18, h, size * 0.35),
				k
			)
		end
		return
	end
	for _, side in { -1, 1 } do
		if style == "split" then
			add(
				ctx,
				segName,
				"W",
				CFrame.new(at + Vector3.new(side * size * 0.22, size * 0.38, 0))
					* CFrame.Angles(math.rad(-25), math.rad(180), math.rad(side * -18)),
				Vector3.new(size * 0.22, size * 0.9, size * 0.6),
				k
			)
		else
			add(
				ctx,
				segName,
				"E",
				CFrame.new(at + Vector3.new(side * size * 0.35, size * 0.25, size * 0.45))
					* CFrame.Angles(math.rad(-55), 0, math.rad(side * 20)),
				Vector3.new(size * 0.22, size * 0.22, size * 1.3),
				k
			)
		end
	end
end

return CreatureKit
