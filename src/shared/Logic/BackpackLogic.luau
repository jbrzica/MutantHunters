--!strict
--[[
	BackpackLogic (pure logic)
	==========================
	Rules for owning, buying and equipping backpacks. EquipmentService calls these and then changes
	saved data in the same non-yielding block.

	Saved data (see DataSchema):
	  data.Equipment.OwnedBackpacks   = { [backpackId] = true }
	  data.Equipment.EquippedBackpack = backpackId

	A backpack only changes capsule CAPACITY. Stat bonuses come from enchantments (EnchantLogic).
]]

local BackpackLogic = {}

export type EquipContext = {
	CarriedCount: number, -- capsules carried right now
	InCombat: boolean,
	InSafeZone: boolean,
}

function BackpackLogic.getInfo(backpackId: string?, equipmentConfig: any): any?
	if type(backpackId) ~= "string" then
		return nil
	end
	return equipmentConfig.Backpacks[backpackId]
end

-- The backpack that is really in use: the equipped one if it is valid and owned, else the starter.
function BackpackLogic.getEquippedId(data: any, equipmentConfig: any): string
	local equipment = data.Equipment
	local id = equipment and equipment.EquippedBackpack
	if
		type(id) == "string"
		and equipmentConfig.Backpacks[id]
		and equipment.OwnedBackpacks
		and equipment.OwnedBackpacks[id]
	then
		return id
	end
	return equipmentConfig.StarterBackpack
end

-- Capsule capacity of the equipped backpack (never above MaxBackpackCapacity, never below 1).
function BackpackLogic.getCapacity(data: any, equipmentConfig: any): number
	local info = equipmentConfig.Backpacks[BackpackLogic.getEquippedId(data, equipmentConfig)]
	local capacity = if info then info.Capacity else 1
	return math.clamp(math.floor(capacity), 1, equipmentConfig.MaxBackpackCapacity)
end

function BackpackLogic.owns(data: any, backpackId: string): boolean
	local owned = data.Equipment and data.Equipment.OwnedBackpacks
	return owned ~= nil and owned[backpackId] == true
end

--[[
	Acquisition requirements (level and boss key). Shared by coin purchases now and any future
	Robux/reward path, so no path can skip progression gates.
	Returns (true, "Ok") or (false, "Unknown" | "AlreadyOwned" | "Level" | "Boss").
]]
function BackpackLogic.meetsRequirements(data: any, backpackId: string, equipmentConfig: any): (boolean, string)
	local info = equipmentConfig.Backpacks[backpackId]
	if not info then
		return false, "Unknown"
	end
	if BackpackLogic.owns(data, backpackId) then
		return false, "AlreadyOwned"
	end
	local req = info.Requirements or { MinLevel = 1 }
	if (data.Level or 1) < (req.MinLevel or 1) then
		return false, "Level"
	end
	if req.BossKey and not (data.DefeatedBosses and data.DefeatedBosses[req.BossKey]) then
		return false, "Boss"
	end
	return true, "Ok"
end

-- Can this player buy the backpack with coins right now? Adds a coin check to the requirements.
function BackpackLogic.canBuy(data: any, backpackId: string, equipmentConfig: any): (boolean, string)
	local ok, reason = BackpackLogic.meetsRequirements(data, backpackId, equipmentConfig)
	if not ok then
		return ok, reason
	end
	local info = equipmentConfig.Backpacks[backpackId]
	if (data.Coins or 0) < info.Cost then
		return false, "Coins"
	end
	return true, "Ok"
end

--[[
	Can the player equip this backpack now?
	Reasons: "Unknown" | "NotOwned" | "AlreadyEquipped" | "NotSafeZone" | "InCombat" | "TooSmall"
	"TooSmall" = it has fewer slots than the capsules you are carrying right now.
]]
function BackpackLogic.canEquip(
	data: any,
	backpackId: string,
	context: EquipContext,
	equipmentConfig: any
): (boolean, string)
	local info = equipmentConfig.Backpacks[backpackId]
	if not info then
		return false, "Unknown"
	end
	if not BackpackLogic.owns(data, backpackId) then
		return false, "NotOwned"
	end
	if BackpackLogic.getEquippedId(data, equipmentConfig) == backpackId then
		return false, "AlreadyEquipped"
	end
	if context.InCombat then
		return false, "InCombat"
	end
	if not context.InSafeZone then
		return false, "NotSafeZone"
	end
	if info.Capacity < context.CarriedCount then
		return false, "TooSmall"
	end
	return true, "Ok"
end

--[[
	Fixes impossible backpack data (runs on every load). Never removes a backpack that exists in
	config, so players never lose permanent items. Returns the number of fixes.
]]
function BackpackLogic.repair(data: any, equipmentConfig: any): number
	local fixes = 0
	local equipment = data.Equipment
	if type(equipment.OwnedBackpacks) ~= "table" then
		equipment.OwnedBackpacks = {}
		fixes += 1
	end
	local owned = equipment.OwnedBackpacks
	for id, value in owned do
		if type(id) ~= "string" or not equipmentConfig.Backpacks[id] or value ~= true then
			owned[id] = nil -- unknown ids (e.g. a removed item) or junk values
			fixes += 1
		end
	end
	if not owned[equipmentConfig.StarterBackpack] then
		owned[equipmentConfig.StarterBackpack] = true
		fixes += 1
	end
	local equipped = equipment.EquippedBackpack
	if type(equipped) ~= "string" or not owned[equipped] then
		equipment.EquippedBackpack = equipmentConfig.StarterBackpack
		fixes += 1
	end
	return fixes
end

return BackpackLogic
