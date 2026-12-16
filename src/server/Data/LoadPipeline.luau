--!strict
--[[
	LoadPipeline (pure logic)
	=========================
	The steps that run on EVERY load of a player's data: upgrade old saves, fill missing fields and
	fix impossible states. PlayerDataService and tests/DataSchema.spec.luau call this same function,
	so the tested pipeline is exactly the real one.

	Pure: it requires nothing. Everything it needs comes in `deps` (modules + configs) and
	`createDefault` (a function returning fresh default data).
	Returns (data, fixes) where fixes = { [stepName] = number of repairs }.
]]

local LoadPipeline = {}

function LoadPipeline.run(data: any, deps: any, createDefault: () -> any): (any, { [string]: number })
	local d = deps
	local fixes: { [string]: number } = {}
	d.DataSchema.migrate(data)
	d.DataSchema.reconcile(data, createDefault())
	d.DataSchema.sanitize(data)
	-- v0.2: unknown backpacks/enchantments removed, starter backpack guaranteed, level capped at 40
	fixes.Backpack = d.BackpackLogic.repair(data, d.EquipmentConfig)
	fixes.Enchant = d.EnchantLogic.repair(data, d.EnchantmentConfig, d.EquipmentConfig)
	data.Level, data.Xp = d.ProgressionMath.clampProgress(data.Level, data.Xp, d.ProgressionConfig)
	fixes.Research = d.ResearchLogic.repair(data)
	fixes.Slot = d.MutantLogic.repairSlots(data.Mutants, d.EconomyConfig.LabMutantSlots)
	-- v0.3: quest/story/egg containers fixed, unknown quests and eggs dropped, chapter 1 unlocked
	fixes.Quest = d.QuestLogic.repair(data, d.QuestConfig)
	fixes.Egg = d.EggLogic.repair(data, d.EggConfig)
	-- v4: one-time config-based upgrade (carrier matching old backpack capacity, species ids)
	if data.PendingV4 then
		d.CarrierLogic.grantFromBackpacks(data, d.EquipmentConfig)
		d.MutantLogic.remapIndex(data, d.SpeciesConfig)
		data.PendingV4 = nil
	end
	fixes.Carrier = d.CarrierLogic.repair(data, d.EquipmentConfig)
	fixes.Gear = d.GearLogic.repair(data, d.CombatConfig)
	local mutantFixes = 0
	for _, mutant in data.Mutants do
		mutantFixes += d.MutantLogic.repairV4(mutant, d.SpeciesConfig, d.MutantConfig.Growth)
		mutantFixes += d.MutantLogic.syncBaseIncome(mutant, d.RarityConfig, d.BiomeConfig)
	end
	fixes.Mutant = mutantFixes
	fixes.Team = d.TeamLogic.repair(data, d.BackpackLogic.getCapacity(data, d.EquipmentConfig))
	return data, fixes
end

return LoadPipeline
