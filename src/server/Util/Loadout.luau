--!strict
--[[
	Loadout
	=======
	Small server helper that turns a player's SAVED DATA into the numbers services need:
	capsule carrier capacity, mutant team slots (backpack), active enchantment bonuses, max health
	and the combat rating (used for balance/matchmaking displays, not for PvP: there is none).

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
local CarrierLogic = require(Shared.Logic.CarrierLogic)
local EnchantLogic = require(Shared.Logic.EnchantLogic)
local CombatMath = require(Shared.Logic.CombatMath)

local Loadout = {}

local ratingWeights = EnchantLogic.getRatingWeights(EnchantmentConfig)

function Loadout.equippedBackpack(data: any): string
	return BackpackLogic.getEquippedId(data, EquipmentConfig)
end

-- Capsules the player can carry (equipped CAPSULE CARRIER).
function Loadout.capacity(data: any): number
	return CarrierLogic.getCapacity(data, EquipmentConfig)
end

-- Mutant team slots (equipped BACKPACK).
function Loadout.teamCapacity(data: any): number
	return BackpackLogic.getCapacity(data, EquipmentConfig)
end

-- Active enchantment bonuses (only the equipped backpack counts).
function Loadout.bonuses(data: any): EnchantLogic.Bonuses
	return EnchantLogic.getActiveBonuses(data, Loadout.equippedBackpack(data), EnchantmentConfig, EquipmentConfig)
end

function Loadout.maxHealth(data: any): number
	return CombatMath.maxHealth(data.Level, data.Equipment.EquippedArmor, CombatConfig, Loadout.bonuses(data).MaxHealth)
end

-- Combat rating: level, armor, weapons AND active enchantments (display / balance only).
function Loadout.rating(data: any): number
	return CombatMath.ratingFromLoadout(data.Level, data.Equipment, CombatConfig, Loadout.bonuses(data), ratingWeights)
end

return Loadout
