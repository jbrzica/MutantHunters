--!strict
--[[
	Validate
	========
	Type checks for values that arrive from the CLIENT through RemoteEvents.
	Exploiters can send ANY value (wrong types, huge strings, NaN, infinity). Every remote handler
	must check its arguments with these helpers before using them.
]]

local Validate = {}

-- A string of at most maxLength characters.
function Validate.string(value: any, maxLength: number): boolean
	return type(value) == "string" and #value > 0 and #value <= maxLength
end

-- An id like a GUID or a config key: letters, digits, dashes, underscores, at most 64 chars.
function Validate.id(value: any): boolean
	return type(value) == "string" and #value > 0 and #value <= 64 and string.match(value, "^[%w%-_{}]+$") ~= nil
end

-- A real number (not NaN, not infinity).
function Validate.finiteNumber(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

function Validate.boolean(value: any): boolean
	return type(value) == "boolean"
end

-- A Vector3 with finite components and a usable length. Returns the normalized vector or nil.
function Validate.direction(value: any): Vector3?
	if typeof(value) ~= "Vector3" then
		return nil
	end
	local v = value :: Vector3
	if not (Validate.finiteNumber(v.X) and Validate.finiteNumber(v.Y) and Validate.finiteNumber(v.Z)) then
		return nil
	end
	if v.Magnitude < 0.01 then
		return nil
	end
	return v.Unit
end

-- A key that exists in the given table (e.g. a weapon id that exists in CombatConfig.Weapons).
function Validate.key(value: any, tbl: { [any]: any }): boolean
	return Validate.id(value) and tbl[value] ~= nil
end

return Validate
