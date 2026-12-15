--!strict
--[[
	CombatMath (pure logic)
	=======================
	Health, damage and COMBAT RATING formulas.

	Combat rating measures how strong a player's loadout really is (not just their level):
	    effectiveHealth = maxHealth / (1 - armorDamageReduction) * defenseBuff
	    dps             = best weapon damage per second * damageBuff
	    rating          = sqrt(effectiveHealth * dps)
	Doubling either health or damage multiplies rating by ~1.41. PvP compares ratings (see PvPRules).
]]

export type Equipment = { OwnedArmor: { [string]: boolean }, EquippedArmor: string, WeaponLevels: { [string]: number } }

local CombatMath = {}

function CombatMath.getArmor(armorId: string?, combatConfig: any): any
	return combatConfig.Armor[armorId or "None"] or combatConfig.Armor.None
end

function CombatMath.maxHealth(level: number, armorId: string?, combatConfig: any): number
	local armor = CombatMath.getArmor(armorId, combatConfig)
	return combatConfig.BaseHealth + math.max(0, level - 1) * combatConfig.HealthPerLevel + armor.BonusHealth
end

function CombatMath.weaponDamage(weaponId: string, level: number, combatConfig: any): number
	local weapon = combatConfig.Weapons[weaponId]
	if not weapon then
		return 0
	end
	local clampedLevel = math.clamp(level, 1, weapon.MaxLevel)
	return weapon.Damage * (1 + (clampedLevel - 1) * weapon.DamagePerLevel)
end

function CombatMath.weaponDps(weaponId: string, level: number, combatConfig: any): number
	local weapon = combatConfig.Weapons[weaponId]
	if not weapon then
		return 0
	end
	return CombatMath.weaponDamage(weaponId, level, combatConfig) / weapon.Cooldown
end

-- Damage after the victim's armor. Never negative.
function CombatMath.damageAfterArmor(damage: number, armorId: string?, combatConfig: any): number
	local armor = CombatMath.getArmor(armorId, combatConfig)
	return math.max(0, damage * (1 - math.clamp(armor.DamageReduction, 0, 0.9)))
end

export type RatingInput = {
	MaxHealth: number,
	DamageReduction: number,
	BestDps: number,
	DamageBuff: number?,
	DefenseBuff: number?,
}

function CombatMath.combatRating(input: RatingInput): number
	local reduction = math.clamp(input.DamageReduction, 0, 0.9)
	local effectiveHealth = input.MaxHealth / (1 - reduction) * (input.DefenseBuff or 1)
	local dps = input.BestDps * (input.DamageBuff or 1)
	return math.sqrt(math.max(0, effectiveHealth) * math.max(0, dps))
end

-- Rating straight from saved data (level + equipment). Used by PvPService.
function CombatMath.ratingFromLoadout(level: number, equipment: Equipment, combatConfig: any): number
	local armor = CombatMath.getArmor(equipment.EquippedArmor, combatConfig)
	local bestDps = 0
	for weaponId in combatConfig.Weapons do
		local weaponLevel = equipment.WeaponLevels[weaponId] or 1
		bestDps = math.max(bestDps, CombatMath.weaponDps(weaponId, weaponLevel, combatConfig))
	end
	return CombatMath.combatRating({
		MaxHealth = CombatMath.maxHealth(level, equipment.EquippedArmor, combatConfig),
		DamageReduction = armor.DamageReduction,
		BestDps = bestDps,
	})
end

return CombatMath
