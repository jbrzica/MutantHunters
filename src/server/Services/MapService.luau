--!strict
--[[
	MapService
	==========
	Builds the greybox map once at startup (see World/MapBuilder.luau) and gives other services
	direct references to important parts, so nobody has to search the workspace by name.
]]

local World = script.Parent.Parent:WaitForChild("World")
local MapBuilder = require(World.MapBuilder)

local MapService = {}

local refs: MapBuilder.MapRefs

function MapService:Init()
	local started = os.clock()
	refs = MapBuilder.build()
	print(string.format("[MapService] map built in %.2f s", os.clock() - started))
end

function MapService:GetRefs(): MapBuilder.MapRefs
	return refs
end

function MapService:GetLab(index: number): MapBuilder.LabRefs?
	return refs.Labs[index]
end

return MapService
