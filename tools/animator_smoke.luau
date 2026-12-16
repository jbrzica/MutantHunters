--!nocheck
--[[
	Animator smoke test (OPTIONAL tool, needs Lune).

	Builds every species at stages 1..3 with the real CreatureFactory, creates a CreatureAnimator
	and runs every clip for a few frames. Checks:
	  * every visual part is animated (in a segment or rigid with the body),
	  * a neutral pose keeps parts close to their authored position (no exploding rigs),
	  * clips move parts a bounded amount (no part flies away),
	workspace:BulkMoveTo is emulated (sets each part's CFrame). NOT a Studio test: no rendering.

	Usage (project root):  lune run tools/animator_smoke.luau .
]]
local roblox = require("@lune/roblox")
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local ROOT = process.args[1] or "."

-- A "script" path object: script.Parent / script.Child behave like the Rojo tree of src/shared.
local PathMeta = {}
local function path(parts)
	return setmetatable({ _parts = parts }, PathMeta)
end
PathMeta.__index = function(self, key)
	local parts = rawget(self, "_parts")
	if key == "Parent" then
		local p = table.clone(parts)
		table.remove(p)
		return path(p)
	end
	local p = table.clone(parts)
	table.insert(p, key)
	return path(p)
end

local cache = {}
local env
local function requireShim(p)
	local rel = table.concat(rawget(p, "_parts"), "/")
	if cache[rel] then
		return cache[rel]
	end
	local file = ROOT .. "/src/shared/" .. rel .. ".luau"
	local source = fs.readFile(file)
	-- Lune copies the environment table's own fields only (no __index chain), so copy them.
	local moduleEnv = { script = p }
	for k, v in env do
		moduleEnv[k] = v
	end
	local result = luau.load(source, { debugName = rel, environment = moduleEnv })()
	cache[rel] = result
	return result
end

env = setmetatable({
	require = requireShim,
	Instance = roblox.Instance,
	Vector3 = roblox.Vector3,
	CFrame = roblox.CFrame,
	Color3 = roblox.Color3,
	Enum = roblox.Enum,
	typeof = typeof,
	math = math,
	table = table,
	string = string,
	pcall = pcall,
	tonumber = tonumber,
	type = type,
	pairs = pairs,
	ipairs = ipairs,
	setmetatable = setmetatable,
	error = error,
	print = print,
	os = os,
	getmetatable = getmetatable,
	workspace = nil, -- set below
}, { __index = getfenv(1) })

-- Fake workspace: BulkMoveTo sets CFrames the same way Roblox does (without physics events).
env.workspace = {
	BulkMoveTo = function(_self, parts, cframes)
		for i, part in parts do
			part.CFrame = cframes[i]
		end
	end,
}

local CFrame = roblox.CFrame
local SpeciesConfig = requireShim(path({ "Config", "SpeciesConfig" }))
local CreatureFactory = requireShim(path({ "Art", "CreatureFactory" }))
local CreatureAnimator = requireShim(path({ "Art", "CreatureAnimator" }))

local failures = 0
local checked = 0
local function fail(msg)
	failures += 1
	print("FAIL " .. msg)
end

local function visualParts(model)
	local list = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "Root" and d:GetAttribute("SegPivot") == nil then
			table.insert(list, d)
		end
	end
	return list
end

for _, id in SpeciesConfig.IndexOrder do
	local species = SpeciesConfig.Species[id]
	for stage = 1, 3 do
		local model = CreatureFactory.build(id, { Stage = stage, Rarity = "Epic" })
		local parts = visualParts(model)
		local original = {}
		for _, p in parts do
			original[p] = p.CFrame
		end
		local anim = CreatureAnimator.new(model, species.Plan)
		local covered = #anim.Rigid
		for _, segment in anim.Segments do
			covered += #segment.Parts
		end
		if covered ~= #parts then
			fail(string.format("%s s%d: %d of %d parts animated", id, stage, covered, #parts))
		end
		local height = model:GetAttribute("Height") or 3
		-- Neutral pose at the origin: parts stay near their authored places.
		anim.Phase = 0
		anim:update(CFrame.new(), 0, 0, true)
		local worst = 0
		for _, p in parts do
			worst = math.max(worst, (p.CFrame.Position - original[p].Position).Magnitude)
		end
		local float = anim.Float and 1.2 or 0
		if worst > height * 0.25 + float + 0.3 then
			fail(string.format("%s s%d: neutral pose moved a part %.2f studs", id, stage, worst))
		end
		-- Every clip, a few frames, while moving: bounded displacement.
		for _, clip in { "Attack", "Hit", "Reveal", "Recall" } do
			anim:play(clip)
			anim.ClipStart = os.clock() - 0.1
			for frame = 1, 5 do
				anim:update(CFrame.new(), frame * 0.13, 1, true)
			end
			for _, p in parts do
				local d = (p.CFrame.Position - original[p].Position).Magnitude
				if d > height * 1.2 + 3 then
					fail(string.format("%s s%d %s: part moved %.2f studs", id, stage, clip, d))
					break
				end
			end
		end
		-- Far LOD uses Model:PivotTo, which Lune's instance library does not implement: not checked
		-- here (reported once below). Studio check: see docs/TEST_REPORT.md.
		anim:destroy()
		checked += 1
	end
end

print("NOTE far-LOD path (Model:PivotTo) not checked: not available in Lune")
print(string.format("%d rigs checked, %d failure(s)", checked, failures))
if failures > 0 then
	process.exit(1)
end
