--!strict
--[[
	EnchantLogic (pure logic)
	=========================
	Enchantments are unique inventory items (each has its own id), saved in data.Enchantments:

	  data.Enchantments[id] = { Id, Type, Level, AppliedTo = backpackId or nil, ObtainedAt, Source }

	WHY "AppliedTo" LIVES ON THE ENCHANTMENT
	  The link is stored in ONE place only. An enchantment can therefore never be applied to two
	  backpacks at once, and moving it to another backpack is a single assignment (no copy step that
	  could duplicate it). Slot limits are checked before every assignment, and repair() fixes any
	  impossible state on load.

	ACTIVE BONUSES
	  Only enchantments applied to the CURRENTLY EQUIPPED backpack count. Bonuses never change
	  backpack capacity.
]]

local EnchantLogic = {}

-- Every stat an enchantment can change. Keep in sync with EnchantmentConfig.Types[*].Stat.
EnchantLogic.Stats = {
	"HealthRegen",
	"MoveSpeed",
	"Armor",
	"MaxHealth",
	"LootValue",
	"XpGain",
	"PvEDamage",
	"Healing",
	"MutantIncome",
}

-- Short player-facing names for each stat.
EnchantLogic.StatLabels = {
	HealthRegen = "health regen",
	MoveSpeed = "move speed",
	Armor = "damage reduction",
	MaxHealth = "max health",
	LootValue = "loot value",
	XpGain = "XP",
	PvEDamage = "damage vs enemies",
	Healing = "healing",
	MutantIncome = "mutant income",
} :: { [string]: string }

export type Bonuses = { [string]: number }

export type Context = { InCombat: boolean, InSafeZone: boolean }

function EnchantLogic.emptyBonuses(): Bonuses
	local bonuses: Bonuses = {}
	for _, stat in EnchantLogic.Stats do
		bonuses[stat] = 0
	end
	return bonuses
end

function EnchantLogic.isValidLevel(level: any, enchantConfig: any): boolean
	return type(level) == "number" and level == math.floor(level) and level >= 1 and level <= enchantConfig.MaxLevel
end

-- Bonus value for one enchantment type at one level (0 if invalid).
function EnchantLogic.getValue(typeId: string, level: number, enchantConfig: any): number
	local info = enchantConfig.Types[typeId]
	if not info or not EnchantLogic.isValidLevel(level, enchantConfig) then
		return 0
	end
	return info.Values[level] or 0
end

-- "Swiftness II"
function EnchantLogic.displayName(typeId: string, level: number, enchantConfig: any): string
	local info = enchantConfig.Types[typeId]
	local name = if info then info.DisplayName else typeId
	return name .. " " .. (enchantConfig.LevelNames[level] or tostring(level))
end

-- Formats a bonus value: "+6% move speed", "+2 HP/s", "+35 max health".
function EnchantLogic.formatBonus(stat: string, value: number, format: string): string
	local label = EnchantLogic.StatLabels[stat] or stat
	if format == "Percent" then
		return string.format("+%g%% %s", math.floor(value * 1000 + 0.5) / 10, label)
	elseif format == "PerSecond" then
		return string.format("+%g HP/s", value)
	end
	return string.format("+%g %s", value, label)
end

-- "+6% move speed" style text for one enchantment item.
function EnchantLogic.effectText(typeId: string, level: number, enchantConfig: any): string
	local info = enchantConfig.Types[typeId]
	if not info then
		return "?"
	end
	return EnchantLogic.formatBonus(info.Stat, EnchantLogic.getValue(typeId, level, enchantConfig), info.Format)
end

--[[
	Readable list of the active bonuses, in config order, e.g. { "+6% move speed", "+35 max health" }.
	`bonuses` comes from getActiveBonuses (already capped).
]]
function EnchantLogic.describeBonuses(bonuses: Bonuses, enchantConfig: any): { string }
	local lines: { string } = {}
	local seen: { [string]: boolean } = {}
	for _, typeId in enchantConfig.TypeOrder do
		local info = enchantConfig.Types[typeId]
		local value = bonuses[info.Stat] or 0
		if value > 0 and not seen[info.Stat] then
			seen[info.Stat] = true
			table.insert(lines, EnchantLogic.formatBonus(info.Stat, value, info.Format))
		end
	end
	return lines
end

local function countOwned(data: any): number
	local n = 0
	for _ in data.Enchantments do
		n += 1
	end
	return n
end

--[[
	Adds a new enchantment item to the player's inventory (server rewards only).
	Returns (item, "Ok") or (nil, "UnknownType" | "BadLevel" | "InventoryFull").
]]
function EnchantLogic.grant(
	data: any,
	typeId: string,
	level: number,
	makeId: () -> string,
	now: number,
	enchantConfig: any,
	source: string?
): (any?, string)
	if not enchantConfig.Types[typeId] then
		return nil, "UnknownType"
	end
	if not EnchantLogic.isValidLevel(level, enchantConfig) then
		return nil, "BadLevel"
	end
	if countOwned(data) >= enchantConfig.MaxOwned then
		return nil, "InventoryFull"
	end
	local id = makeId()
	if data.Enchantments[id] then
		return nil, "DuplicateId"
	end
	local item = { Id = id, Type = typeId, Level = level, AppliedTo = nil, ObtainedAt = now, Source = source or "Drop" }
	data.Enchantments[id] = item
	return item, "Ok"
end

-- Enchantments currently applied to one backpack, sorted by id (stable order).
function EnchantLogic.appliedTo(data: any, backpackId: string): { any }
	local list = {}
	for _, item in data.Enchantments do
		if item.AppliedTo == backpackId then
			table.insert(list, item)
		end
	end
	table.sort(list, function(a: any, b: any): boolean
		return a.Id < b.Id
	end)
	return list
end

local function slotsOf(backpackId: string, equipmentConfig: any): number
	local info = equipmentConfig.Backpacks[backpackId]
	return if info then math.max(0, info.EnchantSlots or 0) else 0
end

--[[
	Applies (or MOVES) an enchantment to a backpack.
	Reasons: "NoSuchEnchant" | "UnknownBackpack" | "BackpackNotOwned" | "Incompatible" |
	         "AlreadyApplied" | "InCombat" | "NotSafeZone" | "SlotFull"
	On success the enchantment's AppliedTo is the new backpack (removed from any previous one).
]]
function EnchantLogic.apply(
	data: any,
	enchantId: string,
	backpackId: string,
	context: Context,
	enchantConfig: any,
	equipmentConfig: any
): (boolean, string)
	local item = data.Enchantments[enchantId]
	if not item or not enchantConfig.Types[item.Type] then
		return false, "NoSuchEnchant"
	end
	if not equipmentConfig.Backpacks[backpackId] then
		return false, "UnknownBackpack"
	end
	if not (data.Equipment.OwnedBackpacks and data.Equipment.OwnedBackpacks[backpackId]) then
		return false, "BackpackNotOwned"
	end
	if not enchantConfig.CompatibleSlots.Backpack then
		return false, "Incompatible"
	end
	if item.AppliedTo == backpackId then
		return false, "AlreadyApplied"
	end
	if context.InCombat then
		return false, "InCombat"
	end
	if not context.InSafeZone then
		return false, "NotSafeZone"
	end
	if #EnchantLogic.appliedTo(data, backpackId) >= slotsOf(backpackId, equipmentConfig) then
		return false, "SlotFull"
	end
	item.AppliedTo = backpackId -- single assignment = move, never a copy
	return true, "Ok"
end

-- Takes an enchantment off its backpack (it stays in the inventory).
-- Reasons: "NoSuchEnchant" | "NotApplied" | "InCombat" | "NotSafeZone"
function EnchantLogic.remove(data: any, enchantId: string, context: Context): (boolean, string)
	local item = data.Enchantments[enchantId]
	if not item then
		return false, "NoSuchEnchant"
	end
	if item.AppliedTo == nil then
		return false, "NotApplied"
	end
	if context.InCombat then
		return false, "InCombat"
	end
	if not context.InSafeZone then
		return false, "NotSafeZone"
	end
	item.AppliedTo = nil
	return true, "Ok"
end

--[[
	Total bonuses that are ACTIVE now: only enchantments on the equipped backpack, at most its
	EnchantSlots of them (defensive), with caps from EnchantmentConfig.
	`equippedBackpackId` comes from BackpackLogic.getEquippedId.
]]
function EnchantLogic.getActiveBonuses(
	data: any,
	equippedBackpackId: string,
	enchantConfig: any,
	equipmentConfig: any
): Bonuses
	local bonuses = EnchantLogic.emptyBonuses()
	local applied = EnchantLogic.appliedTo(data, equippedBackpackId)
	local slots = slotsOf(equippedBackpackId, equipmentConfig)
	for index, item in applied do
		if index > slots then
			break
		end
		local info = enchantConfig.Types[item.Type]
		if info and bonuses[info.Stat] ~= nil then
			bonuses[info.Stat] += EnchantLogic.getValue(item.Type, item.Level, enchantConfig)
		end
	end
	bonuses.Armor = math.min(bonuses.Armor, enchantConfig.MaxBonusArmor)
	bonuses.MoveSpeed = math.min(bonuses.MoveSpeed, enchantConfig.MaxBonusMoveSpeed)
	return bonuses
end

-- Stat -> PvP rating weight (used by CombatMath.ratingFromLoadout).
function EnchantLogic.getRatingWeights(enchantConfig: any): { [string]: number }
	local weights: { [string]: number } = {}
	for _, info in enchantConfig.Types do
		weights[info.Stat] = math.max(weights[info.Stat] or 0, info.RatingWeight or 0)
	end
	return weights
end

--[[
	Rolls an enchantment drop. `dropTable` = EnchantmentConfig.Drops[enemyId] (may be nil).
	Returns (typeId, level) or (nil, nil) when nothing drops.
]]
function EnchantLogic.rollDrop(dropTable: any?, enchantConfig: any, rng: () -> number): (string?, number?)
	if not dropTable or rng() >= dropTable.Chance then
		return nil, nil
	end
	local totalType = 0
	for _, typeId in enchantConfig.TypeOrder do
		totalType += math.max(0, enchantConfig.Types[typeId].DropWeight)
	end
	local typeId: string? = nil
	local r = rng() * totalType
	for _, id in enchantConfig.TypeOrder do
		r -= math.max(0, enchantConfig.Types[id].DropWeight)
		if r < 0 then
			typeId = id
			break
		end
	end
	typeId = typeId or enchantConfig.TypeOrder[#enchantConfig.TypeOrder]
	local totalLevel = 0
	for _, w in dropTable.LevelWeights do
		totalLevel += math.max(0, w)
	end
	local level = 1
	local rl = rng() * totalLevel
	for index, w in dropTable.LevelWeights do
		rl -= math.max(0, w)
		if rl < 0 then
			level = index
			break
		end
	end
	return typeId, math.clamp(level, 1, enchantConfig.MaxLevel)
end

--[[
	Fixes impossible enchantment data on load. Returns the number of fixes.
	  - removes entries with an unknown type or junk shape (an unknown type cannot do anything)
	  - clamps levels to 1..MaxLevel
	  - detaches enchantments from backpacks the player does not own
	  - if a backpack has more enchantments than slots, detaches the extras (keeps the lowest ids)
	Detaching never deletes the item: the player keeps it in the inventory.
]]
function EnchantLogic.repair(data: any, enchantConfig: any, equipmentConfig: any): number
	local fixes = 0
	if type(data.Enchantments) ~= "table" then
		data.Enchantments = {}
		return 1
	end
	for key, item in data.Enchantments do
		if type(item) ~= "table" or item.Id ~= key or not enchantConfig.Types[item.Type] then
			data.Enchantments[key] = nil
			fixes += 1
		else
			if not EnchantLogic.isValidLevel(item.Level, enchantConfig) then
				local level = tonumber(item.Level) or 1
				item.Level = math.clamp(math.floor(if level == level then level else 1), 1, enchantConfig.MaxLevel)
				fixes += 1
			end
			local target = item.AppliedTo
			if
				target ~= nil
				and (
					type(target) ~= "string"
					or not equipmentConfig.Backpacks[target]
					or not data.Equipment.OwnedBackpacks[target]
				)
			then
				item.AppliedTo = nil
				fixes += 1
			end
		end
	end
	for backpackId in data.Equipment.OwnedBackpacks do
		local applied = EnchantLogic.appliedTo(data, backpackId)
		local slots = slotsOf(backpackId, equipmentConfig)
		for index = slots + 1, #applied do
			applied[index].AppliedTo = nil
			fixes += 1
		end
	end
	return fixes
end

return EnchantLogic
