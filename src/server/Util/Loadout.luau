--!strict
--[[
	Loadout
	=======
	Small server helper that turns a player's SAVED DATA into the numbers services need:
	backpack capacity, active enchantment bonuses, max health and PvP combat rating.

	It only reads data and calls pure logic, so any service can use it without depending on other
	services (no circular requires). Everything here is recalculated from data on demand, so it can
	never get out of sync with what is saved.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local EquipmentConfig = require(Shared.Config.EquipmentConfig)
local EnchantmentConfig = require(Shared.Config.EnchantmentConfig)
local CombatConfig = require(Shared.Config.CombatConfig)
local BackpackLogic = require(Shared.Logic.BackpackLogic)
local EnchantLogic = require(Shared.Logic.EnchantLogic)
local CombatMath = require(Shared.Logic.CombatMath)

local Loadout = {}

local ratingWeights = EnchantLogic.getRatingWeights(EnchantmentConfig)

function Loadout.equippedBackpack(data: any): string
	return BackpackLogic.getEquippedId(data, EquipmentConfig)
end

function Loadout.capacity(data: any): number
	return BackpackLogic.getCapacity(data, EquipmentConfig)
end

-- Active enchantment bonuses (only the equipped backpack counts).
function Loadout.bonuses(data: any): EnchantLogic.Bonuses
	return EnchantLogic.getActiveBonuses(data, Loadout.equippedBackpack(data), EnchantmentConfig, EquipmentConfig)
end

function Loadout.maxHealth(data: any): number
	return CombatMath.maxHealth(data.Level, data.Equipment.EquippedArmor, CombatConfig, Loadout.bonuses(data).MaxHealth)
end

-- PvP combat rating: level, armor, weapons AND active enchantments.
function Loadout.rating(data: any): number
	return CombatMath.ratingFromLoadout(data.Level, data.Equipment, CombatConfig, Loadout.bonuses(data), ratingWeights)
end

return Loadout
