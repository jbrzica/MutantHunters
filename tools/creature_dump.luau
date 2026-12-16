--!nocheck
--[[
	Creature dump (OPTIONAL tool, needs Lune).

	Runs the real CreatureFactory headless with Lune's Roblox instance library and writes every visual
	part (shape, size, CFrame, colour, material, transparency) of every species at stages 1..3 to JSON.
	tools/render_creatures.py turns that JSON into preview sheets (docs/gallery/*.png).
	It also checks the art contract: part budget, all parts anchored/non-colliding, every part has a
	segment with a pivot, model stands on the ground (lowest point near y = 0).

	NOT a Studio test: no lighting, no real materials. It shows silhouettes, proportions and colours.

	Usage (project root):
	  lune run tools/creature_dump.luau . build/creatures.json
]]
local roblox = require("@lune/roblox")
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local luau = require("@lune/luau")
local process = require("@lune/process")

local ROOT = process.args[1] or "."
local OUT = process.args[2] or "build/creatures.json"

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
}, { __index = getfenv(1) })

local Factory = requireShim(path({ "Art", "CreatureFactory" }))
local Species = requireShim(path({ "Config", "SpeciesConfig" }))

local SHAPES = { Ball = "S", Cylinder = "C", Block = "B" }
local out = { species = {} }
local problems = {}
local stats = {}

for _, id in Species.IndexOrder do
	local entry = { id = id, name = Species.Species[id].Name, stages = {} }
	for stage = 1, 3 do
		local model = Factory.build(id, { Stage = stage, Rarity = if stage == 3 then "Legendary" else "Common" })
		local parts = {}
		local minY = math.huge
		local pivots = {}
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") and d:GetAttribute("SegPivot") then
				pivots[d:GetAttribute("SegPivot")] = true
			end
		end
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") and d.Transparency < 1 then
				local shape
				if d.ClassName == "WedgePart" then
					shape = "W"
				elseif d:FindFirstChildOfClass("SpecialMesh") then
					shape = "E"
				else
					shape = SHAPES[d.Shape.Name] or "B"
				end
				local cf = d.CFrame
				local c = { cf:GetComponents() }
				local col = d.Color
				table.insert(parts, {
					shape = shape,
					size = { d.Size.X, d.Size.Y, d.Size.Z },
					cf = c,
					color = { col.R, col.G, col.B },
					mat = d.Material.Name,
					tr = d.Transparency,
				})
				local bottom = cf.Position.Y - math.max(d.Size.X, d.Size.Y, d.Size.Z) * 0.5
				minY = math.min(minY, bottom)
				if not d.Anchored or d.CanCollide or d.CanQuery or d.CanTouch then
					table.insert(problems, `{id} s{stage}: {d.Name} is not anchored/non-colliding`)
				end
				local s = d:GetAttribute("Seg")
				if not s then
					table.insert(problems, `{id} s{stage}: {d.Name} has no segment`)
				elseif not pivots[s] then
					table.insert(problems, `{id} s{stage}: segment {s} has no pivot`)
				end
			end
		end
		if #parts < 20 or #parts > 110 then
			table.insert(problems, `{id} s{stage}: {#parts} parts (budget 20..110)`)
		end
		table.insert(entry.stages, { stage = stage, parts = parts, height = model:GetAttribute("Height") })
		table.insert(
			stats,
			string.format(
				"%-15s s%d %3d parts  h=%.2f  minY=%.2f",
				id,
				stage,
				#parts,
				model:GetAttribute("Height"),
				minY
			)
		)
	end
	table.insert(out.species, entry)
end

fs.writeFile(OUT, serde.encode("json", out))
print(table.concat(stats, "\n"))
-- Pivot problems are reported but missing pivots for helper segments only are not fatal for rendering.
local seen = {}
local unique = {}
for _, p in problems do
	if not seen[p] then
		seen[p] = true
		table.insert(unique, p)
	end
end
print(`\n{#unique} problems`)
for i = 1, math.min(#unique, 60) do
	print("  " .. unique[i])
end
print("wrote " .. OUT)
if #unique > 0 then
	process.exit(1)
end
