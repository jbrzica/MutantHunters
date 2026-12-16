--!strict
--[[
	CarrierLogic (pure logic)
	=========================
	Rules for the CAPSULE CARRIER: owning, buying and equipping carriers, and how many capsules a
	player can carry. (The backpack is the mutant team loadout, see TeamLogic/BackpackLogic.)

	Saved data (DataSchema v4):
	  data.Equipment.OwnedCarriers   = { [carrierId] = true }
	  data.Equipment.EquippedCarrier = carrierId

	Same shape as BackpackLogic on purpose, so both are easy to read side by side.
]]

local CarrierLogic = {}

export type EquipContext = {
	CarriedCount: number, -- capsules carried right now
	InCombat: boolean,
	InSafeZone: boolean,
}

-- The carrier really in use: the equipped one if valid and owned, else the starter.
function CarrierLogic.getEquippedId(data: any, equipmentConfig: any): string
	local equipment = data.Equipment
	local id = equipment and equipment.EquippedCarrier
	if
		type(id) == "string"
		and equipmentConfig.Carriers[id]
		and type(equipment.OwnedCarriers) == "table"
		and equipment.OwnedCarriers[id]
	then
		return id
	end
	return equipmentConfig.StarterCarrier
end

-- Capsules the player may carry at once (1 .. MaxCarrierCapacity).
function CarrierLogic.getCapacity(data: any, equipmentConfig: any): number
	local info = equipmentConfig.Carriers[CarrierLogic.getEquippedId(data, equipmentConfig)]
	local capacity = if info then info.Capacity else 1
	return math.clamp(math.floor(capacity), 1, equipmentConfig.MaxCarrierCapacity)
end

function CarrierLogic.owns(data: any, carrierId: string): boolean
	local owned = data.Equipment and data.Equipment.OwnedCarriers
	return type(owned) == "table" and owned[carrierId] == true
end

-- Level + boss gate. Every acquisition path (coins, quest, future Robux) must call this.
-- Returns (true, "Ok") or (false, "Unknown" | "AlreadyOwned" | "Level" | "Boss").
function CarrierLogic.meetsRequirements(data: any, carrierId: string, equipmentConfig: any): (boolean, string)
	local info = equipmentConfig.Carriers[carrierId]
	if not info then
		return false, "Unknown"
	end
	if CarrierLogic.owns(data, carrierId) then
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

function CarrierLogic.canBuy(data: any, carrierId: string, equipmentConfig: any): (boolean, string)
	local ok, reason = CarrierLogic.meetsRequirements(data, carrierId, equipmentConfig)
	if not ok then
		return ok, reason
	end
	if (data.Coins or 0) < equipmentConfig.Carriers[carrierId].Cost then
		return false, "Coins"
	end
	return true, "Ok"
end

--[[
	Reasons: "Unknown" | "NotOwned" | "AlreadyEquipped" | "InCombat" | "NotSafeZone" | "TooSmall"
	"TooSmall" = fewer slots than capsules carried right now (never silently drop capsules).
]]
function CarrierLogic.canEquip(
	data: any,
	carrierId: string,
	context: EquipContext,
	equipmentConfig: any
): (boolean, string)
	local info = equipmentConfig.Carriers[carrierId]
	if not info then
		return false, "Unknown"
	end
	if not CarrierLogic.owns(data, carrierId) then
		return false, "NotOwned"
	end
	if CarrierLogic.getEquippedId(data, equipmentConfig) == carrierId then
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

-- The cheapest carrier with at least `capacity` slots (used by the v4 migration).
function CarrierLogic.carrierForCapacity(capacity: number, equipmentConfig: any): string
	local best = equipmentConfig.StarterCarrier
	local bestCapacity = 0
	for _, id in equipmentConfig.CarrierOrder do
		local info = equipmentConfig.Carriers[id]
		if info.Capacity <= capacity and info.Capacity > bestCapacity then
			best, bestCapacity = id, info.Capacity
		end
	end
	return best
end

--[[
	v4 upgrade (runs once per old save): grants the carrier matching each owned backpack's OLD
	capsule capacity, and equips the biggest one, so nobody loses carrying capacity. Backpacks are
	kept (they are now the mutant team loadout). Returns the carrier id equipped.
	LegacyBackpackCapacity lists backpacks whose capacity changed in v4 (their old value counts).
]]
function CarrierLogic.grantFromBackpacks(data: any, equipmentConfig: any): string
	local equipment = data.Equipment
	if type(equipment.OwnedCarriers) ~= "table" then
		equipment.OwnedCarriers = {}
	end
	local best = equipmentConfig.StarterCarrier
	local bestCapacity = 0
	if type(equipment.OwnedBackpacks) == "table" then
		for backpackId, owned in equipment.OwnedBackpacks do
			local info = equipmentConfig.Backpacks[backpackId]
			if owned == true and info then
				local legacy = equipmentConfig.LegacyBackpackCapacity or {}
				local capacity = legacy[backpackId] or info.Capacity
				local carrierId = CarrierLogic.carrierForCapacity(capacity, equipmentConfig)
				equipment.OwnedCarriers[carrierId] = true
				local carrierCapacity = equipmentConfig.Carriers[carrierId].Capacity
				if carrierCapacity > bestCapacity then
					best, bestCapacity = carrierId, carrierCapacity
				end
			end
		end
	end
	equipment.OwnedCarriers[equipmentConfig.StarterCarrier] = true
	equipment.EquippedCarrier = best
	return best
end

--[[
	Fixes impossible carrier data (runs on every load). Never removes a carrier that exists in
	config. Returns the number of fixes.
]]
function CarrierLogic.repair(data: any, equipmentConfig: any): number
	local fixes = 0
	local equipment = data.Equipment
	if type(equipment.OwnedCarriers) ~= "table" then
		equipment.OwnedCarriers = {}
		fixes += 1
	end
	local owned = equipment.OwnedCarriers
	for id, value in owned do
		if type(id) ~= "string" or not equipmentConfig.Carriers[id] or value ~= true then
			owned[id] = nil
			fixes += 1
		end
	end
	if not owned[equipmentConfig.StarterCarrier] then
		owned[equipmentConfig.StarterCarrier] = true
		fixes += 1
	end
	if type(equipment.EquippedCarrier) ~= "string" or not owned[equipment.EquippedCarrier] then
		equipment.EquippedCarrier = equipmentConfig.StarterCarrier
		fixes += 1
	end
	return fixes
end

return CarrierLogic
