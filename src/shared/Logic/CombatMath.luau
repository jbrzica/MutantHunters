--!strict
--[[
	CombatMath (pure logic)
	=======================
	Health, damage and COMBAT RATING formulas.

	Combat rating measures how strong a player's loadout really is (not just their level):
	    effectiveHealth = maxHealth / (1 - armorDamageReduction) * defenseBuff
	    dps             = best weapon damage per second * damageBuff
	    rating          = sqrt(effectiveHealth * dps)
	Doubling either health or damage multiplies rating by ~1.41. Used for balance reports and arena matchmaking hints.

	v0.2: active enchantment bonuses (EnchantLogic.getActiveBonuses) are included:
	    MaxHealth / Armor bonuses go straight into effective health,
	    other stats multiply the rating by (1 + bonus * RatingWeight), see EnchantmentConfig.
	Only OWNED weapons count toward DPS.
]]

export type Equipment = { OwnedArmor: { [string]: boolean }, EquippedArmor: string, WeaponLevels: { [string]: number } }

local CombatMath = {}

function CombatMath.getArmor(armorId: string?, combatConfig: any): any
	return combatConfig.Armor[armorId or "None"] or combatConfig.Armor.None
end

-- `bonusHealth` = flat extra health from enchantments (optional).
function CombatMath.maxHealth(level: number, armorId: string?, combatConfig: any, bonusHealth: number?): number
	local armor = CombatMath.getArmor(armorId, combatConfig)
	return combatConfig.BaseHealth
		+ math.max(0, level - 1) * combatConfig.HealthPerLevel
		+ armor.BonusHealth
		+ math.max(0, bonusHealth or 0)
end

-- Total damage reduction from armor plus bonuses (enchantment, Shell Tonic), capped at
-- combatConfig.MaxDamageReduction (0.8) so nobody is ever close to invulnerable.
function CombatMath.totalReduction(armorId: string?, combatConfig: any, bonusReduction: number?): number
	local armor = CombatMath.getArmor(armorId, combatConfig)
	local cap = combatConfig.MaxDamageReduction or 0.8
	return math.clamp(armor.DamageReduction + math.max(0, bonusReduction or 0), 0, cap)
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

-- Damage after the victim's armor (+ optional enchantment reduction). Never negative.
function CombatMath.damageAfterArmor(
	damage: number,
	armorId: string?,
	combatConfig: any,
	bonusReduction: number?
): number
	if damage <= 0 then
		return 0
	end
	-- Whole numbers only (easy to read in the UI), and a landed hit always does at least MinDamage.
	local after = damage * (1 - CombatMath.totalReduction(armorId, combatConfig, bonusReduction))
	return math.max(combatConfig.MinDamage or 1, math.floor(after + 0.5))
end

-- Walk speed from base speed, a move-speed bonus (0.06 = +6%, negative for heavy armor, never
-- below -20%) and the carrying slowdown.
function CombatMath.walkSpeed(baseSpeed: number, moveBonus: number?, carrying: boolean, carryMultiplier: number): number
	local speed = baseSpeed * (1 + math.max(-0.2, moveBonus or 0))
	if carrying then
		speed *= carryMultiplier
	end
	return speed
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

--[[
	Rating straight from saved data (level + equipment + active enchantments). Used by balance tools and the HUD.
	`bonuses` = EnchantLogic.getActiveBonuses(...) (optional), `ratingWeights` =
	EnchantLogic.getRatingWeights(EnchantmentConfig) (optional).
]]
function CombatMath.ratingFromLoadout(
	level: number,
	equipment: Equipment,
	combatConfig: any,
	bonuses: { [string]: number }?,
	ratingWeights: { [string]: number }?
): number
	local bestDps = 0
	for weaponId, weaponLevel in equipment.WeaponLevels do
		if combatConfig.Weapons[weaponId] then -- only weapons the player owns
			bestDps = math.max(bestDps, CombatMath.weaponDps(weaponId, weaponLevel, combatConfig))
		end
	end
	local b = bonuses or {}
	local rating = CombatMath.combatRating({
		MaxHealth = CombatMath.maxHealth(level, equipment.EquippedArmor, combatConfig, b.MaxHealth),
		DamageReduction = CombatMath.totalReduction(equipment.EquippedArmor, combatConfig, b.Armor),
		BestDps = bestDps,
	})
	if ratingWeights then
		local multiplier = 1
		for stat, weight in ratingWeights do
			local value = b[stat]
			if value and value > 0 and weight > 0 then
				multiplier += value * weight
			end
		end
		rating *= multiplier
	end
	return rating
end

return CombatMath
