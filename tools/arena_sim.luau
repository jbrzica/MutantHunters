--!strict
--[[
	Arena balance simulation (plain luau CLI):  luau tools/arena_sim.luau
	Plays bot-vs-bot ranked battles with random legal teams (every catalog species) and prints:
	match length, how matches end, and win rate per species and per role.
	Bots use BattleLogic.botAction (simple rules), so this checks the NUMBERS, not human strategy.
]]
local BattleLogic = require("../src/shared/Logic/BattleLogic")
local BattleConfig = require("../src/shared/Config/BattleConfig")
local SpeciesConfig = require("../src/shared/Config/SpeciesConfig")

local CONFIGS = { Battle = BattleConfig, Species = SpeciesConfig }
local MATCHES = 4000

-- small deterministic RNG (Park-Miller; exact in doubles) so runs are repeatable
local state = 12345
local function rand(n: number): number
	state = (state * 48271) % 2147483647
	return state % n + 1
end

local ids = table.clone(SpeciesConfig.IndexOrder)
local function team(): { string }
	local list = {}
	while #list < 3 do
		local id = ids[rand(#ids)]
		if not table.find(list, id) then
			table.insert(list, id)
		end
	end
	return list
end

local games: { [string]: number } = {}
local wins: { [string]: number } = {}
local reasons: { [string]: number } = {}
local turns = 0
local maxTurns = 0
for m = 1, MATCHES do
	local a, b = team(), team()
	local battle = BattleLogic.new("sim" .. m, m, a, b, CONFIGS) :: any
	while not battle.Over do
		BattleLogic.submit(battle, 1, BattleLogic.botAction(battle, 1, CONFIGS), CONFIGS)
		BattleLogic.submit(battle, 2, BattleLogic.botAction(battle, 2, CONFIGS), CONFIGS)
		BattleLogic.resolve(battle, CONFIGS)
	end
	turns += battle.Turn - 1
	maxTurns = math.max(maxTurns, battle.Turn - 1)
	reasons[battle.Reason] = (reasons[battle.Reason] or 0) + 1
	for side, list in { a, b } do
		for _, id in list do
			games[id] = (games[id] or 0) + 1
			if battle.Winner == side then
				wins[id] = (wins[id] or 0) + 1
			elseif battle.Winner == 0 then
				wins[id] = (wins[id] or 0) + 0.5
			end
		end
	end
end

print(string.format("%d matches, average %.1f turns (max %d)", MATCHES, turns / MATCHES, maxTurns))
for reason, n in reasons do
	print(string.format("  ended by %-9s %5.1f%%", reason, 100 * n / MATCHES))
end
local roleGames: { [string]: number } = {}
local roleWins: { [string]: number } = {}
local rows = {}
for _, id in ids do
	local s = SpeciesConfig.Species[id]
	local rate = (wins[id] or 0) / math.max(1, games[id] or 0)
	table.insert(rows, { id = id, rate = rate, role = s.Role, affinity = s.Affinity })
	roleGames[s.Role] = (roleGames[s.Role] or 0) + (games[id] or 0)
	roleWins[s.Role] = (roleWins[s.Role] or 0) + (wins[id] or 0)
end
table.sort(rows, function(x, y)
	return x.rate > y.rate
end)
print("Win rate by species (bots):")
for _, r in rows do
	print(string.format("  %-14s %-8s %-7s %5.1f%%", r.id, r.role, r.affinity, r.rate * 100))
end
print("Win rate by role:")
for role, g in roleGames do
	print(string.format("  %-8s %5.1f%%", role, 100 * roleWins[role] / g))
end
