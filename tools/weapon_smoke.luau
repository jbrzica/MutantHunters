--!nocheck
--[[
	Weapon art smoke test (OPTIONAL tool, needs Lune).

	Builds every weapon in CombatConfig.Weapons with the real Shared/Art/WeaponArt and checks:
	  * a part named "Handle" exists and the Tool requires it,
	  * at least 3 parts per weapon (a real silhouette, not one stick),
	  * every part is Massless, non-colliding and non-touching (never blocks players),
	  * every non-handle part has a WeldConstraint to the handle,
	  * no part is far from the handle (nothing floating away).
	NOT a Studio test: nothing is rendered and the hold angle (Tool.Grip) is not checked.

	Usage (project root):  lune run tools/weapon_smoke.luau .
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

local CombatConfig = requireShim(path({ "Config", "CombatConfig" }))
local WeaponArt = requireShim(path({ "Art", "WeaponArt" }))

local failures, checked = 0, 0
local function fail(msg)
	failures += 1
	print("FAIL " .. msg)
end
local ids = {}
for id in CombatConfig.Weapons do
	table.insert(ids, id)
end
table.sort(ids)
for _, id in ids do
	local tool = WeaponArt.build(CombatConfig.Weapons[id])
	checked += 1
	local handle = tool:FindFirstChild("Handle")
	if not handle or not tool.RequiresHandle then
		fail(id .. ": no Handle")
	else
		local parts = 0
		for _, d in tool:GetDescendants() do
			if d:IsA("BasePart") then
				parts += 1
				if not d.Massless or d.CanCollide or d.CanTouch then
					fail(id .. "." .. d.Name .. ": must be massless and non-colliding")
				end
				if d ~= handle then
					local weld = d:FindFirstChildOfClass("WeldConstraint")
					if not weld or weld.Part0 ~= handle or weld.Part1 ~= d then
						fail(id .. "." .. d.Name .. ": not welded to the handle")
					end
					if (d.CFrame.Position - handle.CFrame.Position).Magnitude > 4 then
						fail(id .. "." .. d.Name .. ": too far from the handle")
					end
				end
			end
		end
		if parts < 3 then
			fail(id .. ": only " .. parts .. " parts")
		end
	end
end
print(string.format("%d weapons built, %d failure(s)", checked, failures))
if failures > 0 then
	process.exit(1)
end
