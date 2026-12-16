--!nocheck
--[[
	Map smoke test (OPTIONAL tool, needs Lune: https://github.com/lune-org/lune, e.g. `rokit add lune-org/lune`)

	Runs the real MapBuilder + WorldGenerator headless with Lune's Roblox instance library and checks:
	generated build, 16 labs facing their configured approaches, markers found, no marker problems, rebuild replaces the
	old generated World, authored mode leaves the hand-built World completely unchanged, a missing lab
	plot gives a clear error, Generated mode refuses to delete an authored World, and a foreign
	Workspace.Runtime is not deleted.

	NOT a Studio test: no physics, no terrain voxels (Terrain calls are stubbed), no events/prompts firing.

	Usage (project root):
	  rojo sourcemap default.project.json -o sourcemap.json
	  lune run tools/map_smoke_test.luau .
]]
-- (nil access, wrong property names, wrong types) and checks the marker/runtime contract.
local roblox = require("@lune/roblox")
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local luau = require("@lune/luau")
local process = require("@lune/process")

local ROOT = process.args[1]
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame

-- Terrain stubs: record calls, report cells.
local terrainCalls = { FillBlock = 0, FillBall = 0 }
local fakeCells = 0
roblox.implementMethod("Terrain", "FillBlock", function(_self, cf, size, material)
	assert(typeof(cf) == "CFrame" and typeof(size) == "Vector3" and typeof(material) == "EnumItem", "FillBlock args")
	terrainCalls.FillBlock += 1
end)
roblox.implementMethod("Terrain", "FillBall", function(_self, center, radius, material)
	assert(typeof(center) == "Vector3" and type(radius) == "number" and typeof(material) == "EnumItem", "FillBall args")
	terrainCalls.FillBall += 1
end)
roblox.implementMethod("Terrain", "CountCells", function()
	return fakeCells
end)

local game = Instance.new("DataModel")
local Workspace = game:GetService("Workspace")
local terrain = Instance.new("Terrain")
terrain.Name = "Terrain"
terrain.Parent = Workspace

-- Proxies -----------------------------------------------------------------------------------------
local real = setmetatable({}, { __mode = "k" }) -- proxy -> instance
local proxies = setmetatable({}, { __mode = "v" }) -- instance -> proxy
local wrap, unwrap

local function unwrapAll(...)
	local t = table.pack(...)
	for i = 1, t.n do
		t[i] = unwrap(t[i])
	end
	return table.unpack(t, 1, t.n)
end
local function wrapAll(...)
	local t = table.pack(...)
	for i = 1, t.n do
		t[i] = wrap(t[i])
	end
	return table.unpack(t, 1, t.n)
end

local proxyMeta = {}
proxyMeta.__index = function(self, key)
	local inst = real[self]
	if key == "Position" then
		return inst.CFrame.Position
	elseif key == "WaitForChild" then
		key = "FindFirstChild"
	elseif key == "LookVector" then
		return inst.CFrame.LookVector
	end
	local value = inst[key]
	if type(value) == "function" then
		return function(_, ...)
			return wrapAll(value(inst, unwrapAll(...)))
		end
	end
	return wrap(value)
end
proxyMeta.__newindex = function(self, key, value)
	local inst = real[self]
	value = unwrap(value)
	if key == "Position" then
		local ok, old = pcall(function()
			return inst.CFrame
		end)
		local rot = if ok then old - old.Position else CFrame.new()
		inst.CFrame = CFrame.new(value) * rot
		return
	end
	inst[key] = value
end
proxyMeta.__tostring = function(self)
	return tostring(real[self])
end
proxyMeta.__eq = function(a, b)
	return real[a] == real[b]
end

wrap = function(value)
	if typeof(value) == "Instance" then
		local p = proxies[value]
		if not p then
			p = setmetatable({}, proxyMeta)
			real[p] = value
			proxies[value] = p
		end
		return p
	elseif type(value) == "table" and getmetatable(value) == nil then
		local out = {}
		for k, v in value do
			out[k] = wrap(v)
		end
		return out
	end
	return value
end
unwrap = function(value)
	if type(value) == "table" and real[value] then
		return real[value]
	end
	return value
end

local function typeofShim(value)
	if type(value) == "table" and real[value] then
		return "Instance"
	end
	return typeof(value)
end

-- CollectionService shim (uses Lune instance tags)
local CollectionService = {}
function CollectionService:AddTag(inst, tag)
	unwrap(inst):AddTag(tag)
end
function CollectionService:GetTagged(tag)
	local list = {}
	for _, d in game:GetDescendants() do
		if d:HasTag(tag) then
			table.insert(list, wrap(d))
		end
	end
	return list
end

-- Random shim (Park-Miller)
local Random = {}
Random.__index = Random
function Random.new(seed)
	return setmetatable({ s = (math.floor(seed or os.clock() * 1000) % 2147483646) + 1 }, Random)
end
function Random:NextNumber(a, b)
	self.s = (self.s * 16807) % 2147483647
	local r = self.s / 2147483647
	if a then
		return a + (b - a) * r
	end
	return r
end
function Random:NextInteger(a, b)
	return math.floor(self:NextNumber(a, b + 1))
end

-- Module tree from the Rojo sourcemap --------------------------------------------------------------
local sourcemap = serde.decode("json", fs.readFile(ROOT .. "/sourcemap.json"))
local fileOf = {} -- instance -> file path
local function build(node, parent)
	local inst
	if node.className == "DataModel" then
		inst = game
	elseif parent == game then
		inst = game:GetService(node.className)
	else
		inst = Instance.new(node.className)
		inst.Name = node.name
		inst.Parent = parent
	end
	for _, path in node.filePaths or {} do
		if string.match(path, "%.luau$") then
			fileOf[inst] = path
		end
	end
	for _, child in node.children or {} do
		build(child, inst)
	end
end
build(sourcemap, nil)

local gameProxy = wrap(game)
local gameShim = setmetatable({}, {
	__index = function(_, key)
		if key == "GetService" then
			return function(_, name)
				if name == "CollectionService" then
					return CollectionService
				end
				return wrap(game:GetService(name))
			end
		end
		return gameProxy[key]
	end,
})

local cache = {}
local env
local envValues
local function requireShim(moduleProxy)
	local inst = unwrap(moduleProxy)
	if cache[inst] ~= nil then
		return cache[inst]
	end
	local path = fileOf[inst]
	assert(path, "require: no file for " .. tostring(inst))
	local source = fs.readFile(ROOT .. "/" .. path)
	local moduleEnv = { script = wrap(inst) }
	for k, v in envValues do
		moduleEnv[k] = v
	end
	local chunk = luau.load(source, { debugName = path, environment = moduleEnv })
	local result = chunk()
	cache[inst] = result
	return result
end

local warnings = {}
env = setmetatable({
	game = gameShim,
	workspace = wrap(Workspace),
	Instance = {
		new = function(className, parent)
			local inst = Instance.new(className)
			if parent then
				inst.Parent = unwrap(parent)
			end
			return wrap(inst)
		end,
	},
	require = requireShim,
	typeof = typeofShim,
	Random = Random,
	warn = function(...)
		table.insert(warnings, table.concat({ ... }, " "))
	end,
	Vector3 = roblox.Vector3,
	Vector2 = roblox.Vector2,
	CFrame = roblox.CFrame,
	Color3 = roblox.Color3,
	UDim = roblox.UDim,
	UDim2 = roblox.UDim2,
	Enum = roblox.Enum,
	NumberRange = roblox.NumberRange,
}, { __index = getfenv(1) })
envValues = {}
for k, v in env do
	envValues[k] = v
end

-- Tests -------------------------------------------------------------------------------------------
local failures = 0
local function check(name, ok, detail)
	print((if ok then "PASS " else "FAIL ") .. name .. (if detail then ("  [" .. tostring(detail) .. "]") else ""))
	if not ok then
		failures += 1
	end
end

local MapBuilderModule = game:GetService("ServerScriptService").Server.World.MapBuilder
local MapBuilder = requireShim(wrap(MapBuilderModule))

-- Studio "Baseplate" template objects (must be removed in generated mode only)
local base = Instance.new("Part")
base.Name = "Baseplate"
base.Parent = Workspace

-- 1) Generated mode on an empty place
local ok, refs = pcall(MapBuilder.build)
check("generated build runs", ok, if ok then nil else refs)
if not ok then
	process.exit(1)
end
local world = Workspace:FindFirstChild("World")
check("World created with MH_Generated", world ~= nil and world:GetAttribute("MH_Generated") == true)
check("Runtime created with MH_Runtime", Workspace:FindFirstChild("Runtime"):GetAttribute("MH_Runtime") == true)
check("template Baseplate removed in generated mode", Workspace:FindFirstChild("Baseplate") == nil)
check("terrain written (empty place)", terrainCalls.FillBlock > 0, terrainCalls.FillBlock .. " FillBlock")
check("mode Generated", refs.Mode == "Generated")
check("16 labs", #refs.Labs == 16)
check("no marker problems", #refs.Problems == 0, table.concat(refs.Problems, " | "))
local layout = requireShim(wrap(game:GetService("ReplicatedStorage").Shared.Config.MapLayout))
local doorsOk = true
for _, lab in refs.Labs do
	-- The plots now follow several streets and terraces.
	local coords, yaw = layout.GetLabPlacement(lab.Index)
	local expected = Vector3.new(math.sin(yaw), 0, math.cos(yaw))
	local origin = Vector3.new(coords[1], coords[2], coords[3])
	if lab.Facing:Dot(expected) < 0.99 or (lab.Center-origin).Magnitude > 0.01 then
		doorsOk = false
		print("  lab", lab.Index, "facing", lab.Facing, "center", lab.Center)
	end
	if real[lab.Model].Parent ~= Workspace.Runtime.PlayerBases then
		doorsOk = false
	end
end
check("each lab matches its configured plot and direction; labs live in Runtime.PlayerBases", doorsOk)
local overlap = false
for i, a in refs.Labs do
	for j, b in refs.Labs do
		if i < j then
			local za, zb = a.ZoneBox, b.ZoneBox
			if za.Min[1] < zb.Max[1] and za.Max[1] > zb.Min[1] and za.Min[3] < zb.Max[3] and za.Max[3] > zb.Min[3] then
				overlap = true
			end
		end
	end
end
check("lab zones don't overlap", not overlap)
check("stations found", refs.ShopCounter ~= nil and refs.SellPrompt ~= nil and #refs.GearCounters == 3)
check("capsule spawns", #refs.CapsuleSpawns > 0, #refs.CapsuleSpawns)
local caveCount = 0
for _, sp in refs.CapsuleSpawns do
	if sp.Cave then
		caveCount += 1
	end
end
check("cave capsule spawns", caveCount > 0, caveCount)
check("enemy spawns", #refs.EnemySpawns > 0, #refs.EnemySpawns)
local WC = requireShim(wrap(game:GetService("ReplicatedStorage").Shared.Config.WorldConfig))
local CC = requireShim(wrap(game:GetService("ReplicatedStorage").Shared.Config.CaveConfig))
check("guardians (world + cave)", #refs.Guardians == #WC.Guardians + #CC.Guardians, #refs.Guardians)
local arenas = 0
for _ in refs.BossArenas do
	arenas += 1
end
check("boss arenas (world + cave)", arenas == #WC.BossArenas + #CC.BossArenas, arenas)
local npcs = 0
for _ in refs.Npcs do
	npcs += 1
end
check("NPC markers (cave + open world)", npcs == #CC.NpcPlacements + #WC.SurfaceNpcs, npcs)
local courses = 0
for _ in refs.Courses do
	courses += 1
end
check("parkour courses", courses == #CC.Courses + #CC.SurfaceCourses, courses)
-- Stage E: every tier has enemies, capsule spawns (including a lucky hidden one) and quest objects
for tier = 1, 4 do
	local enemiesInTier, capsulesInTier, lucky = 0, 0, 0
	for _, sp in refs.EnemySpawns do
		if sp.Tier == tier then
			enemiesInTier += 1
		end
	end
	for _, sp in refs.CapsuleSpawns do
		if sp.Tier == tier and not sp.Cave then
			capsulesInTier += 1
			if sp.Luck > 1 then
				lucky += 1
			end
		end
	end
	check("tier " .. tier .. " enemy spawns", enemiesInTier >= 10, enemiesInTier)
	check("tier " .. tier .. " capsule spawns", capsulesInTier >= 15, capsulesInTier)
	if tier >= 2 then
		check("tier " .. tier .. " hidden lucky capsule sites", lucky >= 2, lucky)
	end
end
local objectsOk = true
for _, object in WC.SurfaceObjects do
	if not refs.QuestObjects[object.ObjectId] then
		objectsOk = false
		print("  missing quest object", object.ObjectId)
	end
end
check("open-world quest objects", objectsOk)
check("warnings during generated build", #warnings == 0, table.concat(warnings, " | "))

local childCount = #world:GetDescendants()
print(
	"  generated world descendants:",
	childCount,
	" terrain FillBlock:",
	terrainCalls.FillBlock,
	" FillBall:",
	terrainCalls.FillBall
)

-- 2) Rebuild in generated mode: the old generated world is replaced, not duplicated
local ok2 = pcall(MapBuilder.build)
local worlds = 0
for _, c in Workspace:GetChildren() do
	if c.Name == "World" then
		worlds += 1
	end
end
check("generated rebuild replaces the old World", ok2 and worlds == 1)

-- 3) Authored: turn the current World into a "hand-built" one
local authored = Workspace:FindFirstChild("World")
authored:SetAttribute("MH_Generated", nil)
local marker = Instance.new("Part")
marker.Name = "HandBuiltRock"
marker.Parent = authored
local before = #authored:GetDescendants()
fakeCells = 12345 -- sculpted terrain exists
terrainCalls.FillBlock = 0
warnings = {}
local ok3, refs3 = pcall(MapBuilder.build)
check("authored build runs", ok3, if ok3 then nil else refs3)
check("authored mode detected", ok3 and refs3.Mode == "Authored")
check("authored World is the same instance", Workspace:FindFirstChild("World") == authored)
check(
	"authored World untouched (same descendant count)",
	#authored:GetDescendants() == before,
	#authored:GetDescendants() .. " vs " .. before
)
check("hand-built part still there", authored:FindFirstChild("HandBuiltRock") ~= nil)
check("terrain not written in authored mode", terrainCalls.FillBlock == 0)
check("authored: 16 labs rebuilt in Runtime", ok3 and #refs3.Labs == 16)

-- 4) Missing lab plot in an authored world -> clear error, world untouched
local plot = nil
for _, d in authored:GetDescendants() do
	if d:HasTag("MH_LabPlot") and d:GetAttribute("LabIndex") == 7 then
		plot = d
	end
end
plot:RemoveTag("MH_LabPlot")
local ok4, err4 = pcall(MapBuilder.build)
check(
	"missing lab plot stops with a clear error",
	not ok4 and string.find(tostring(err4), "missing lab plot 7") ~= nil,
	err4
)
check(
	"world still untouched after the error",
	Workspace:FindFirstChild("World") == authored and #authored:GetDescendants() == before
)
plot:AddTag("MH_LabPlot")

-- 5) Generated mode forced while an authored World exists -> refuses to delete it
local WorldConfig = requireShim(wrap(game:GetService("ReplicatedStorage").Shared.Config.WorldConfig))
WorldConfig.MapMode = "Generated"
local ok5, err5 = pcall(MapBuilder.build)
check(
	"Generated mode refuses to delete an authored World",
	not ok5 and string.find(tostring(err5), "Refusing") ~= nil,
	err5
)
check("authored World still there", Workspace:FindFirstChild("World") == authored)
WorldConfig.MapMode = "Auto"

-- 6) A foreign Workspace.Runtime is not deleted
Workspace.Runtime:SetAttribute("MH_Runtime", nil)
local ok6, err6 = pcall(MapBuilder.build)
check("foreign Runtime folder is not deleted", not ok6 and Workspace:FindFirstChild("Runtime") ~= nil, err6)

print(string.format("\n%d failure(s)", failures))
process.exit(if failures == 0 then 0 else 1)