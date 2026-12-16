--!strict
--[[
	Telegraph
	=========
	Ground warnings for enemy and boss attacks. Every shape is drawn BEFORE the attack lands, stays for
	the warning time, and is removed automatically. Red = will hurt, green = safe spot.

	Parts are Anchored, CanCollide/CanQuery/CanTouch = false: they never block movement, never block
	server raycasts (weapons, line of sight) and can't be used to trigger anything.
	The shapes match BossLogic's hit tests exactly (same origin, direction, length and width).
]]

local Build = require(script.Parent.Build)

local Telegraph = {}

local DANGER = Color3.fromRGB(255, 50, 40)
local SAFE = Color3.fromRGB(80, 255, 140)
local HEIGHT = 0.25

local function finish(part: BasePart, seconds: number)
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	task.delay(seconds, function()
		part:Destroy()
	end)
end

local function flat(dir: Vector3): Vector3
	local d = Vector3.new(dir.X, 0, dir.Z)
	if d.Magnitude < 1e-3 then
		return Vector3.new(0, 0, -1)
	end
	return d.Unit
end

-- A filled circle of `radius` around `center` (center.Y = ground).
function Telegraph.circle(parent: Instance, center: Vector3, radius: number, seconds: number, safe: boolean?): BasePart
	local part = Build.disc(
		"Telegraph",
		center + Vector3.new(0, if safe then HEIGHT * 2 else HEIGHT, 0),
		radius * 2,
		HEIGHT,
		if safe then SAFE else DANGER,
		Enum.Material.Neon,
		parent
	)
	part.Transparency = if safe then 0.55 else 0.45
	finish(part, seconds)
	return part
end

-- A ring: danger between inner and outer, the centre drawn safe (burst).
function Telegraph.ring(parent: Instance, center: Vector3, inner: number, outer: number, seconds: number)
	Telegraph.circle(parent, center, outer, seconds)
	Telegraph.circle(parent, center, inner, seconds, true)
end

-- A strip from `origin` along `dir`, `length` long and `width` wide (rush, beam, shot, lane).
function Telegraph.rect(
	parent: Instance,
	origin: Vector3,
	dir: Vector3,
	length: number,
	width: number,
	seconds: number,
	safe: boolean?
): BasePart
	local d = flat(dir)
	local mid = origin + d * (length / 2)
	local part = Build.part({
		Name = "Telegraph",
		Size = Vector3.new(width, HEIGHT, length),
		CFrame = CFrame.lookAt(mid + Vector3.new(0, HEIGHT, 0), mid + Vector3.new(0, HEIGHT, 0) + d),
		Color = if safe then SAFE else DANGER,
		Material = Enum.Material.Neon,
		Transparency = if safe then 0.6 else 0.45,
		Parent = parent,
	})
	finish(part, seconds)
	return part
end

-- A cone drawn as a fan of strips (reads clearly from above and from the side).
function Telegraph.cone(
	parent: Instance,
	origin: Vector3,
	dir: Vector3,
	range: number,
	angleDeg: number,
	seconds: number
)
	local d = flat(dir)
	local base = math.atan2(d.Z, d.X)
	local rays = 7
	local half = math.rad(angleDeg / 2)
	-- strip width so neighbouring strips touch at the far end
	local width = math.max(2, 2 * range * math.sin(half / (rays - 1)) + 1)
	for i = 0, rays - 1 do
		local a = base - half + (2 * half) * (i / (rays - 1))
		Telegraph.rect(parent, origin, Vector3.new(math.cos(a), 0, math.sin(a)), range, width, seconds)
	end
end

-- A full circle except the safe gaps (sweep). Gap angles use math.atan2(dz, dx).
function Telegraph.sweep(
	parent: Instance,
	center: Vector3,
	radius: number,
	gaps: { number },
	gapDeg: number,
	seconds: number
)
	Telegraph.circle(parent, center, radius, seconds)
	local chord = 2 * (radius * 0.6) * math.sin(math.rad(gapDeg / 2))
	for _, a in gaps do
		Telegraph.rect(
			parent,
			center + Vector3.new(0, HEIGHT, 0),
			Vector3.new(math.cos(a), 0, math.sin(a)),
			radius,
			math.max(3, chord),
			seconds,
			true
		)
	end
end

-- A small glowing projectile that travels from `from` to `to` in `seconds` (visual only).
function Telegraph.projectile(parent: Instance, from: Vector3, to: Vector3, seconds: number, color: Color3)
	local ball = Build.part({
		Name = "Projectile",
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * 1.6,
		Position = from,
		Color = color,
		Material = Enum.Material.Neon,
		Parent = parent,
	})
	finish(ball, seconds + 0.05)
	local start = os.clock()
	task.spawn(function()
		while ball.Parent do
			local t = math.clamp((os.clock() - start) / seconds, 0, 1)
			ball.Position = from:Lerp(to, t)
			if t >= 1 then
				break
			end
			task.wait()
		end
	end)
end

return Telegraph
