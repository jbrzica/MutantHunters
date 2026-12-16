--!strict
--[[
	GearLogic (pure logic)
	======================
	Rules for buying, upgrading, equipping and selling weapons and armor. InventoryService calls these
	and then changes data with no yields in between. Everything is decided from saved data + config:
	the client only sends an item id.

	  meetsRequirements  level + boss gate (the same gate premium purchases must respect)
	  canBuyWeapon / canBuyArmor
	  upgradeCost        coins + tier material for the next weapon level
	  sellPrice / canSellWeapon / canSellArmor   (starter and equipped gear are protected)
	  canEquipWeapon     a weapon goes in the slot of its Kind (Melee / Ranged)
	  repair             load-time fix: unknown ids dropped, levels clamped (with refund), slots valid

	Pure: no Roblox APIs, no require. Configs are passed in.
]]

local GearLogic = {}

-- Returns (ok, reason) where reason is "Level" or "Boss" when locked.
function GearLogic.meetsRequirements(data: any, minLevel: number, bossKey: string?): (boolean, string?)
	if (data.Level or 1) < minLevel then
		return false, "Level"
	end
	if bossKey and not (data.DefeatedBosses and data.DefeatedBosses[bossKey]) then
		return false, "Boss"
	end
	return true, nil
end

function GearLogic.canBuyWeapon(data: any, weaponId: string, combatConfig: any): (boolean, string?)
	local weapon = combatConfig.Weapons[weaponId]
	if not weapon then
		return false, "Unknown"
	end
	if data.Equipment.WeaponLevels[weaponId] then
		return false, "Owned"
	end
	if weapon.Cost <= 0 then
		return false, "Starter"
	end
	local ok, reason = GearLogic.meetsRequirements(data, weapon.Requirements.MinLevel, weapon.Requirements.BossKey)
	if not ok then
		return false, reason
	end
	if data.Coins < weapon.Cost then
		return false, "Coins"
	end
	return true, nil
end

function GearLogic.canBuyArmor(data: any, armorId: string, combatConfig: any): (boolean, string?)
	local armor = combatConfig.Armor[armorId]
	if not armor or armorId == "None" then
		return false, "Unknown"
	end
	if data.Equipment.OwnedArmor[armorId] then
		return false, "Owned"
	end
	local ok, reason = GearLogic.meetsRequirements(data, armor.MinLevel, armor.BossKey)
	if not ok then
		return false, reason
	end
	if data.Coins < armor.Cost then
		return false, "Coins"
	end
	return true, nil
end

--[[
	Cost of upgrading from `level` to `level + 1`. Returns (coins, materialId?, materialCount) or nil
	when the weapon is already at max level. Elite weapons need twice the material.
]]
function GearLogic.upgradeCost(weapon: any, level: number, combatConfig: any): (number?, string?, number)
	if level >= weapon.MaxLevel then
		return nil, nil, 0
	end
	local coins = math.floor(weapon.UpgradeBaseCost * weapon.UpgradeCostGrowth ^ (level - 1)) -- = EconomyMath.weaponUpgradeCost
	local count = combatConfig.UpgradeMaterialCount[level + 1] or 0
	if count > 0 and weapon.Grade == "Elite" then
		count *= 2
	end
	local material = if count > 0 then combatConfig.UpgradeMaterial[weapon.Tier] else nil
	return coins, material, if material then count else 0
end

-- Coins paid for selling an item that cost `cost`.
function GearLogic.sellPrice(cost: number, combatConfig: any): number
	return math.floor(math.max(0, cost) * combatConfig.GearSellFraction)
end

function GearLogic.canSellWeapon(data: any, weaponId: string, combatConfig: any): (boolean, string?)
	local weapon = combatConfig.Weapons[weaponId]
	if not weapon or not data.Equipment.WeaponLevels[weaponId] then
		return false, "NotOwned"
	end
	if weapon.Cost <= 0 then
		return false, "Starter"
	end
	if data.Equipment.EquippedMelee == weaponId or data.Equipment.EquippedRanged == weaponId then
		return false, "Equipped"
	end
	return true, nil
end

function GearLogic.canSellArmor(data: any, armorId: string, combatConfig: any): (boolean, string?)
	local armor = combatConfig.Armor[armorId]
	if not armor or armorId == "None" or not data.Equipment.OwnedArmor[armorId] then
		return false, "NotOwned"
	end
	if data.Equipment.EquippedArmor == armorId then
		return false, "Equipped"
	end
	return true, nil
end

-- Returns (ok, slotField) where slotField is "EquippedMelee" or "EquippedRanged".
function GearLogic.canEquipWeapon(data: any, weaponId: string, combatConfig: any): (boolean, string?)
	local weapon = combatConfig.Weapons[weaponId]
	if not weapon or not data.Equipment.WeaponLevels[weaponId] then
		return false, nil
	end
	return true, if weapon.Kind == "Melee" then "EquippedMelee" else "EquippedRanged"
end

--[[
	Load-time repair. Returns the number of fixes.
	  * unknown weapons / armor removed (starter weapons are guaranteed by DataSchema.reconcile)
	  * weapon levels clamped to 1..MaxLevel; levels above the max (older saves had 10 levels) are
	    refunded at today's upgrade prices so nobody loses coins they spent
	  * equipped slots must hold an owned weapon of the right kind, else the starter weapon
]]
function GearLogic.repair(data: any, combatConfig: any): number
	local fixes = 0
	local equipment = data.Equipment
	for weaponId, level in equipment.WeaponLevels do
		local weapon = combatConfig.Weapons[weaponId]
		if not weapon then
			equipment.WeaponLevels[weaponId] = nil
			fixes += 1
		elseif type(level) ~= "number" or level < 1 then
			equipment.WeaponLevels[weaponId] = 1
			fixes += 1
		elseif level > weapon.MaxLevel then
			local refund = 0
			for l = weapon.MaxLevel, math.floor(level) - 1 do
				refund += math.floor(weapon.UpgradeBaseCost * weapon.UpgradeCostGrowth ^ (l - 1))
			end
			data.Coins += refund
			equipment.WeaponLevels[weaponId] = weapon.MaxLevel
			fixes += 1
		end
	end
	for armorId in equipment.OwnedArmor do
		if not combatConfig.Armor[armorId] then
			equipment.OwnedArmor[armorId] = nil
			fixes += 1
		end
	end
	equipment.OwnedArmor.None = true
	if not equipment.OwnedArmor[equipment.EquippedArmor] then
		equipment.EquippedArmor = "None"
		fixes += 1
	end
	local starters = combatConfig.StarterWeapons
	for _, slot in { { "EquippedMelee", "Melee" }, { "EquippedRanged", "Ranged" } } do
		local field, kind = slot[1], slot[2]
		local current = equipment[field]
		local weapon = combatConfig.Weapons[current]
		if not weapon or weapon.Kind ~= kind or not equipment.WeaponLevels[current] then
			local fallback = nil
			for _, id in starters do
				local w = combatConfig.Weapons[id]
				if w and w.Kind == kind and equipment.WeaponLevels[id] then
					fallback = id
					break
				end
			end
			equipment[field] = fallback
			fixes += 1
		end
	end
	return fixes
end

return GearLogic
