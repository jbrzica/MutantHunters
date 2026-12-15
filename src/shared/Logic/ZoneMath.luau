--!strict
--[[
	ZoneMath (pure logic)
	=====================
	Point-in-box zone checks. Zones are axis-aligned boxes: { Name, Min = {x,y,z}, Max = {x,y,z}, Safe }.
]]

local ZoneMath = {}

function ZoneMath.isInside(x: number, y: number, z: number, box: any): boolean
	local min, max = box.Min, box.Max
	return x >= min[1] and x <= max[1] and y >= min[2] and y <= max[2] and z >= min[3] and z <= max[3]
end

-- Returns the first box in `boxes` containing the point, or `fallback`.
function ZoneMath.findZone(x: number, y: number, z: number, boxes: { any }, fallback: any): any
	for _, box in boxes do
		if ZoneMath.isInside(x, y, z, box) then
			return box
		end
	end
	return fallback
end

-- Horizontal (X/Z) distance between two points, ignoring height. Used by anti-teleport checks.
function ZoneMath.horizontalDistance(ax: number, az: number, bx: number, bz: number): number
	local dx, dz = ax - bx, az - bz
	return math.sqrt(dx * dx + dz * dz)
end

return ZoneMath
