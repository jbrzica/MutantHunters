--!strict
--[[
	EquipmentProgression (pure logic)
	=================================
	Checks the OVERLAPPING PROGRESSION rule for any equipment category (backpacks, melee weapons,
	ranged weapons, armor, scientists). Each item is described by { Id, Tier, Grade, Power }.

	Rules checked (T = a tier that has a next tier with standard items):
	  1. "EliteNotAboveOwnTier": an elite item of tier T must be better than every standard item of T
	     (otherwise there is no reason to grind for it).
	  2. "EliteOutperformsNextTier": an elite item of tier T must NOT be better than the BEST standard
	     item of tier T+1 (confirmed design rule).
	  3. "EliteBelowNextTierWorst": an elite item of tier T should be at least as good as the WEAKEST
	     standard item of tier T+1 ("comparable to average next-tier equipment").
	  4. "TierBestDecreases": the best standard item of tier T+1 must not be worse than tier T's best.

	checkOverlap returns a list of readable violation strings (empty = the category is fine).
]]

export type Entry = { Id: string, Tier: number, Grade: string, Power: number }

local EquipmentProgression = {}

type Range = { Min: number, Max: number }

local function standardRanges(entries: { Entry }): { [number]: Range }
	local ranges: { [number]: Range } = {}
	for _, e in entries do
		if e.Grade == "Standard" then
			local r = ranges[e.Tier]
			if not r then
				ranges[e.Tier] = { Min = e.Power, Max = e.Power }
			else
				r.Min = math.min(r.Min, e.Power)
				r.Max = math.max(r.Max, e.Power)
			end
		end
	end
	return ranges
end

function EquipmentProgression.checkOverlap(entries: { Entry }): { string }
	local violations: { string } = {}
	local ranges = standardRanges(entries)
	for _, e in entries do
		if e.Grade == "Elite" then
			local own = ranges[e.Tier]
			if own and e.Power <= own.Max then
				table.insert(
					violations,
					string.format(
						"EliteNotAboveOwnTier: %s (%g) <= best tier %d standard (%g)",
						e.Id,
						e.Power,
						e.Tier,
						own.Max
					)
				)
			end
			local nextTier = ranges[e.Tier + 1]
			if nextTier then
				if e.Power > nextTier.Max then
					table.insert(
						violations,
						string.format(
							"EliteOutperformsNextTier: %s (%g) > best tier %d standard (%g)",
							e.Id,
							e.Power,
							e.Tier + 1,
							nextTier.Max
						)
					)
				end
				if e.Power < nextTier.Min then
					table.insert(
						violations,
						string.format(
							"EliteBelowNextTierWorst: %s (%g) < weakest tier %d standard (%g)",
							e.Id,
							e.Power,
							e.Tier + 1,
							nextTier.Min
						)
					)
				end
			end
		end
	end
	for tier, range in ranges do
		local nextTier = ranges[tier + 1]
		if nextTier and nextTier.Max < range.Max then
			table.insert(
				violations,
				string.format(
					"TierBestDecreases: tier %d best (%g) < tier %d best (%g)",
					tier + 1,
					nextTier.Max,
					tier,
					range.Max
				)
			)
		end
	end
	table.sort(violations)
	return violations
end

-- Converts EquipmentConfig.Backpacks into entries (Power = capsule capacity).
function EquipmentProgression.backpackEntries(equipmentConfig: any): { Entry }
	local entries: { Entry } = {}
	for id, info in equipmentConfig.Backpacks do
		table.insert(entries, { Id = id, Tier = info.Tier, Grade = info.Grade, Power = info.Capacity })
	end
	return entries
end

-- Weapons of one Kind ("Melee" / "Ranged") from CombatConfig.Weapons (Power = DPS at level 1).
function EquipmentProgression.weaponEntries(combatConfig: any, kind: string): { Entry }
	local entries: { Entry } = {}
	for id, w in combatConfig.Weapons do
		if w.Kind == kind then
			table.insert(entries, { Id = id, Tier = w.Tier, Grade = w.Grade, Power = w.Damage / w.Cooldown })
		end
	end
	return entries
end

-- Armor from CombatConfig.Armor (Power = effective health of a level-1 player). "None" is skipped.
function EquipmentProgression.armorEntries(combatConfig: any): { Entry }
	local entries: { Entry } = {}
	for id, a in combatConfig.Armor do
		if id ~= "None" then
			local power = (combatConfig.BaseHealth + a.BonusHealth) / (1 - a.DamageReduction)
			table.insert(entries, { Id = id, Tier = a.Tier, Grade = a.Grade, Power = power })
		end
	end
	return entries
end

return EquipmentProgression
