--!strict
--[[
	LootRoller (pure logic)
	=======================
	Rolls an enemy's loot table. Each entry: { ItemId, Chance (0..1), Min, Max }.
	`rng` returns numbers in [0, 1). Returns { [itemId] = count }.
]]

local LootRoller = {}

function LootRoller.roll(lootTable: { any }, rng: () -> number): { [string]: number }
	local result: { [string]: number } = {}
	for _, entry in lootTable do
		if rng() < entry.Chance then
			local span = math.max(0, entry.Max - entry.Min)
			local count = entry.Min + math.floor(math.clamp(rng(), 0, 0.9999999999) * (span + 1))
			if count > 0 then
				result[entry.ItemId] = (result[entry.ItemId] or 0) + count
			end
		end
	end
	return result
end

return LootRoller
