--!strict
--[[
	BattleLogic (pure)
	==================
	The ranked arena battle engine: 1v1, 3 mutants each, simultaneous hidden turns.
	Pure and deterministic (no Roblox APIs, no randomness in damage): the server runs it, the tests
	run it, and the same inputs always give the same result.

	  new(id, seed, teamA, teamB, configs)          configs = { Battle, Species }
	  validate(battle, side, action, configs)       -> (ok, reason)
	  submit(battle, side, action, configs)         -> (ok, reason)   stores the hidden choice
	  ready(battle)                                  -> both sides locked in
	  resolve(battle, configs)                       -> { log lines }  (missing choice = Pass)
	  forfeit(battle, side, reason)
	  botAction(battle, side, configs)              tactical practice bot (deterministic)
	  view(battle, side)                             what one player may see (no hidden choices)

	Action = { Kind = "Move", Move = id } | { Kind = "Switch", To = 1..3 } | { Kind = "Pass" }
	See BattleConfig for every number and docs/GAME_DESIGN.md (Arena) for the rules in words.
]]

local BattleLogic = {}

export type Unit = {
	SpeciesId: string,
	Name: string,
	Role: string,
	Affinity: string,
	MaxHp: number,
	Hp: number,
	Atk: number,
	Def: number,
	Spd: number,
	Moves: { string },
	Cooldowns: { [string]: number },
	Status: { [string]: number },
}
export type Action = { Kind: string, Move: string?, To: number? }
export type Side = {
	Units: { Unit },
	Active: number,
	Energy: number,
	LastGuardTurn: number,
	Timeouts: number,
	Pending: Action?,
	GuardThisTurn: number,
}
export type Battle = {
	Id: string,
	Seed: number,
	Turn: number,
	Sides: { Side },
	Over: boolean,
	Winner: number?, -- 1 / 2, 0 = draw
	Reason: string?, -- "KO" | "TurnLimit" | "Forfeit" | "Afk"
	Log: { string }, -- last resolved turn
}

-- Ranked stats: role budget + small species offsets. Rarity/level/stage/gear are NOT inputs.
function BattleLogic.makeUnit(speciesId: string, configs: any): Unit?
	local species = configs.Species.Species[speciesId]
	if not species then
		return nil
	end
	local base = configs.Battle.RoleStats[species.Role]
	local scale = configs.Battle.OffsetScale
	local o = species.Battle
	local hp = base.Hp + o.Hp * scale.Hp
	local moves = {}
	for _, id in species.Moves do
		if configs.Battle.Moves[id] then
			table.insert(moves, id)
		end
	end
	if not table.find(moves, "Guard") then
		table.insert(moves, "Guard") -- everyone can guard
	end
	return {
		SpeciesId = speciesId,
		Name = species.Name,
		Role = species.Role,
		Affinity = species.Affinity,
		MaxHp = hp,
		Hp = hp,
		Atk = base.Atk + o.Atk * scale.Atk,
		Def = base.Def + o.Def * scale.Def,
		Spd = base.Spd + o.Spd * scale.Spd,
		Moves = moves,
		Cooldowns = {},
		Status = {},
	}
end

local function newSide(team: { string }, configs: any): Side?
	if #team ~= configs.Battle.TeamSize then
		return nil
	end
	local units = {}
	for _, speciesId in team do
		local unit = BattleLogic.makeUnit(speciesId, configs)
		if not unit then
			return nil
		end
		table.insert(units, unit)
	end
	local energy: number = configs.Battle.StartEnergy
	return {
		Units = units,
		Active = 1,
		Energy = energy,
		LastGuardTurn = -10,
		Timeouts = 0,
		Pending = nil,
		GuardThisTurn = 0,
	}
end

function BattleLogic.new(id: string, seed: number, teamA: { string }, teamB: { string }, configs: any): Battle?
	local a = newSide(teamA, configs)
	local b = newSide(teamB, configs)
	if not a or not b then
		return nil
	end
	return { Id = id, Seed = seed, Turn = 1, Sides = { a, b }, Over = false, Winner = nil, Reason = nil, Log = {} }
end

local function active(side: Side): Unit
	return side.Units[side.Active]
end

local function alive(unit: Unit): boolean
	return unit.Hp > 0
end

local function livingCount(side: Side): number
	local n = 0
	for _, unit in side.Units do
		if alive(unit) then
			n += 1
		end
	end
	return n
end

function BattleLogic.validate(battle: Battle, sideIndex: number, action: any, configs: any): (boolean, string)
	if battle.Over then
		return false, "Over"
	end
	local side = battle.Sides[sideIndex]
	if not side then
		return false, "BadSide"
	end
	if type(action) ~= "table" or type(action.Kind) ~= "string" then
		return false, "BadAction"
	end
	if action.Kind == "Pass" then
		return true, "Ok"
	elseif action.Kind == "Switch" then
		local to = action.To
		if type(to) ~= "number" or to ~= math.floor(to) or not side.Units[to] then
			return false, "BadSwitch"
		end
		if to == side.Active then
			return false, "AlreadyActive"
		end
		if not alive(side.Units[to]) then
			return false, "Fainted"
		end
		return true, "Ok"
	elseif action.Kind == "Move" then
		local unit = active(side)
		local moveId = action.Move
		local move = type(moveId) == "string" and configs.Battle.Moves[moveId]
		if not move or not table.find(unit.Moves, moveId :: string) then
			return false, "UnknownMove"
		end
		if not alive(unit) then
			return false, "Fainted"
		end
		if (unit.Cooldowns[moveId :: string] or 0) > 0 then
			return false, "Cooldown"
		end
		if side.Energy < move.Energy then
			return false, "Energy"
		end
		return true, "Ok"
	end
	return false, "BadAction"
end

function BattleLogic.submit(battle: Battle, sideIndex: number, action: any, configs: any): (boolean, string)
	local ok, reason = BattleLogic.validate(battle, sideIndex, action, configs)
	if not ok then
		return false, reason
	end
	if battle.Sides[sideIndex].Pending then
		return false, "AlreadyLocked"
	end
	-- Store a clean copy (never keep client tables).
	battle.Sides[sideIndex].Pending = { Kind = action.Kind, Move = action.Move, To = action.To }
	return true, "Ok"
end

function BattleLogic.ready(battle: Battle): boolean
	return battle.Sides[1].Pending ~= nil and battle.Sides[2].Pending ~= nil
end

local function statusMult(unit: Unit, up: string, down: string, cfg: any): number
	local m = 1
	if (unit.Status[up] or 0) > 0 then
		m *= cfg.Status[up]
	end
	if (unit.Status[down] or 0) > 0 then
		m *= cfg.Status[down]
	end
	return m
end

function BattleLogic.speed(unit: Unit, cfg: any): number
	return unit.Spd * (if (unit.Status.SpdDown or 0) > 0 then cfg.Status.SpdDown else 1)
end

function BattleLogic.affinityMultiplier(attacker: string, defender: string, cfg: any): number
	if cfg.Beats[attacker] == defender then
		return cfg.Advantage
	elseif cfg.Beats[defender] == attacker then
		return cfg.Disadvantage
	end
	return 1
end

-- Damage of `move` from `user` to `target`, with the target side's guard (0..1).
function BattleLogic.damage(user: Unit, target: Unit, move: any, guard: number, cfg: any): number
	local atk = user.Atk * statusMult(user, "AtkUp", "AtkDown", cfg)
	local def = target.Def * statusMult(target, "DefUp", "DefDown", cfg)
	local raw = (move.Power or 0) * atk / math.max(1, def) * cfg.DamageScale
	raw *= BattleLogic.affinityMultiplier(user.Affinity, target.Affinity, cfg)
	if (target.Status.Marked or 0) > 0 then
		raw *= cfg.Status.Marked
	end
	local blocked = math.clamp(guard * (1 - (move.Pierce or 0)), 0, 0.9)
	raw *= 1 - blocked
	return math.max(cfg.MinDamage, math.floor(raw))
end

local function applyStatuses(unit: Unit, list: { [string]: number }?, cfg: any)
	if not list then
		return
	end
	for name, turns in list do
		-- refresh, never stack beyond the cap
		unit.Status[name] = math.min(cfg.MaxStatusTurns, math.max(unit.Status[name] or 0, turns))
	end
end

local function cleanse(unit: Unit, cfg: any)
	for name in table.clone(unit.Status) do
		if cfg.HarmfulStatus[name] then
			unit.Status[name] = nil
		end
	end
end

-- Side that wins ties this turn: alternates, starting from the seed (fair over a match).
function BattleLogic.tieFirst(battle: Battle): number
	return ((battle.Seed + battle.Turn) % 2) + 1
end

local function finish(battle: Battle, winner: number, reason: string)
	battle.Over = true
	battle.Winner = winner
	battle.Reason = reason
end

function BattleLogic.forfeit(battle: Battle, sideIndex: number, reason: string?)
	if not battle.Over then
		finish(battle, 3 - sideIndex, reason or "Forfeit")
	end
end

-- Disconnects before the first resolved turn are neutral. An explicit forfeit
-- still counts even on turn one, so keep it separate from a connection loss.
function BattleLogic.disconnect(battle: Battle, sideIndex: number)
	if battle.Over then
		return
	end
	if battle.Turn <= 1 then
		battle.Over = true
		battle.Winner = nil
		battle.Reason = "Aborted"
	else
		BattleLogic.forfeit(battle, sideIndex)
	end
end

local function hpFraction(side: Side): number
	local hp, max = 0, 0
	for _, unit in side.Units do
		hp += math.max(0, unit.Hp)
		max += unit.MaxHp
	end
	return if max > 0 then hp / max else 0
end

local function checkEnd(battle: Battle, cfg: any)
	local aAlive = livingCount(battle.Sides[1])
	local bAlive = livingCount(battle.Sides[2])
	if aAlive == 0 and bAlive == 0 then
		finish(battle, 0, "KO")
	elseif aAlive == 0 then
		finish(battle, 2, "KO")
	elseif bAlive == 0 then
		finish(battle, 1, "KO")
	elseif battle.Turn > cfg.MaxTurns then
		-- Turn limit: living count, then remaining HP fraction, then draw.
		if aAlive ~= bAlive then
			finish(battle, if aAlive > bAlive then 1 else 2, "TurnLimit")
		else
			local fa, fb = hpFraction(battle.Sides[1]), hpFraction(battle.Sides[2])
			if math.abs(fa - fb) < 1e-9 then
				finish(battle, 0, "TurnLimit")
			else
				finish(battle, if fa > fb then 1 else 2, "TurnLimit")
			end
		end
	end
end

function BattleLogic.resolve(battle: Battle, configs: any): { string }
	local cfg = configs.Battle
	local log: { string } = {}
	battle.Log = log
	if battle.Over then
		return log
	end
	local actions: { Action } = {}
	for i, side in battle.Sides do
		local action: Action = { Kind = "Pass" } :: Action
		if side.Pending then
			side.Timeouts = 0
			action = side.Pending :: Action
		else
			side.Timeouts += 1
		end
		-- Re-validate at resolve time (state may have changed since lock-in).
		if action.Kind ~= "Pass" and not BattleLogic.validate(battle, i, action, configs) then
			action = { Kind = "Pass" } :: Action
		end
		actions[i] = action
		side.Pending = nil
		side.GuardThisTurn = 0
	end
	for i, side in battle.Sides do
		if side.Timeouts >= cfg.AfkForfeitTurns then
			table.insert(log, string.format("[S%d] did not act for %d turns and forfeits.", i, side.Timeouts))
			finish(battle, 3 - i, "Afk")
			return log
		end
	end

	local tie = BattleLogic.tieFirst(battle)
	local order = { tie, 3 - tie }

	-- 1. Switches
	for _, i in order do
		local action = actions[i]
		if action.Kind == "Switch" then
			local side = battle.Sides[i]
			local from = active(side).Name
			side.Active = action.To :: number
			table.insert(log, string.format("[S%d] recalls %s and sends out %s.", i, from, active(side).Name))
		end
	end
	-- 2. Guards are up for the whole turn, whoever moves first.
	for _, i in order do
		local action = actions[i]
		local move = action.Kind == "Move" and cfg.Moves[action.Move :: string]
		if move and move.Kind == "Guard" then
			local side = battle.Sides[i]
			local guard = move.Guard or 0
			if side.LastGuardTurn == battle.Turn - 1 then
				guard *= cfg.GuardRepeatFactor -- no endless guard stalling
			end
			side.GuardThisTurn = guard
			side.LastGuardTurn = battle.Turn
		end
	end
	-- 3. Moves in order: priority, then speed, then the alternating tie-break.
	local movers = {}
	for _, i in order do
		if actions[i].Kind == "Move" then
			table.insert(movers, i)
		elseif actions[i].Kind == "Pass" then
			table.insert(log, string.format("[S%d] %s waits.", i, active(battle.Sides[i]).Name))
		end
	end
	table.sort(movers, function(a: number, b: number): boolean
		local ma = cfg.Moves[actions[a].Move :: string]
		local mb = cfg.Moves[actions[b].Move :: string]
		if ma.Priority ~= mb.Priority then
			return ma.Priority > mb.Priority
		end
		local sa = BattleLogic.speed(active(battle.Sides[a]), cfg)
		local sb = BattleLogic.speed(active(battle.Sides[b]), cfg)
		if sa ~= sb then
			return sa > sb
		end
		return a == tie
	end)
	for _, i in movers do
		local side = battle.Sides[i]
		local foe = battle.Sides[3 - i]
		local user = active(side)
		local moveId = actions[i].Move :: string
		local move = cfg.Moves[moveId]
		if not alive(user) then
			table.insert(log, string.format("[S%d] %s is down and can't act.", i, user.Name))
			continue
		end
		side.Energy -= move.Energy
		if move.Cooldown > 0 then
			user.Cooldowns[moveId] = move.Cooldown + 1 -- +1: this turn's end-of-turn tick
		end
		local target = active(foe)
		if move.Kind == "Attack" then
			if alive(target) then
				local dealt = BattleLogic.damage(user, target, move, foe.GuardThisTurn, cfg)
				target.Hp = math.max(0, target.Hp - dealt)
				local eff = BattleLogic.affinityMultiplier(user.Affinity, target.Affinity, cfg)
				local note = if eff > 1 then " It's strong!" elseif eff < 1 then " Resisted." else ""
				if foe.GuardThisTurn > 0 then
					note ..= " (guarded)"
				end
				table.insert(
					log,
					string.format(
						"[S%d] %s used %s: %d damage to %s.%s",
						i,
						user.Name,
						move.Name,
						dealt,
						target.Name,
						note
					)
				)
				applyStatuses(target, move.Target, cfg)
				if target.Hp <= 0 then
					table.insert(log, string.format("%s is knocked out!", target.Name))
				end
			else
				table.insert(log, string.format("[S%d] %s used %s, but there was no target.", i, user.Name, move.Name))
			end
		elseif move.Kind == "Guard" then
			table.insert(
				log,
				string.format(
					"[S%d] %s used %s (blocks %d%%).",
					i,
					user.Name,
					move.Name,
					math.floor(side.GuardThisTurn * 100 + 0.5)
				)
			)
		elseif move.Kind == "Heal" then
			if move.Cleanse then
				cleanse(user, cfg)
			end
			local amount = math.floor(user.MaxHp * (move.Heal or 0))
			user.Hp = math.min(user.MaxHp, user.Hp + amount)
			table.insert(log, string.format("[S%d] %s used %s and healed %d.", i, user.Name, move.Name, amount))
		elseif move.Kind == "Energy" then
			side.Energy = math.min(cfg.MaxEnergy, side.Energy + (move.Gain or 0))
			table.insert(log, string.format("[S%d] %s used %s (+%d energy).", i, user.Name, move.Name, move.Gain or 0))
		else -- Buff / Debuff
			if move.Cleanse then
				cleanse(user, cfg)
			end
			if move.Drain then
				foe.Energy = math.max(0, foe.Energy - move.Drain)
			end
			if move.Target then
				applyStatuses(target, move.Target, cfg)
			end
			table.insert(log, string.format("[S%d] %s used %s.", i, user.Name, move.Name))
		end
		applyStatuses(user, move.Self, cfg)
	end

	-- 4. End of turn: burn, status and cooldown timers, energy, forced switches.
	for i, side in battle.Sides do
		for _, unit in side.Units do
			if alive(unit) and (unit.Status.Burn or 0) > 0 then
				local burn = math.max(1, math.floor(unit.MaxHp * cfg.Status.BurnFraction))
				unit.Hp = math.max(0, unit.Hp - burn)
				table.insert(log, string.format("[S%d] %s takes %d burn damage.", i, unit.Name, burn))
			end
			for name, turns in table.clone(unit.Status) do
				unit.Status[name] = if turns > 1 then turns - 1 else nil
			end
			for id, turns in table.clone(unit.Cooldowns) do
				unit.Cooldowns[id] = if turns > 1 then turns - 1 else nil
			end
		end
		side.Energy = math.min(cfg.MaxEnergy, side.Energy + cfg.EnergyPerTurn)
		if not alive(active(side)) then
			for index, unit in side.Units do
				if alive(unit) then
					side.Active = index -- forced switch: first living reserve (deterministic, same for both)
					table.insert(log, string.format("[S%d] sends out %s.", i, unit.Name))
					break
				end
			end
		end
	end
	battle.Turn += 1
	checkEnd(battle, cfg)
	return log
end

--[[
	Practice bot: a readable tactical rule list (no RP is ever awarded against it).
	  1. a move that knocks out the target, 2. heal when below 40%, 3. switch away from a bad
	  affinity matchup when a reserve beats the target, 4. strongest affordable attack, 5. guard.
]]
function BattleLogic.botAction(battle: Battle, sideIndex: number, configs: any): Action
	local cfg = configs.Battle
	local side = battle.Sides[sideIndex]
	local foe = battle.Sides[3 - sideIndex]
	local user = active(side)
	local target = active(foe)
	local usable = {}
	for _, id in user.Moves do
		if BattleLogic.validate(battle, sideIndex, { Kind = "Move", Move = id }, configs) then
			table.insert(usable, id)
		end
	end
	local bestId, bestDamage = nil, -1
	for _, id in usable do
		local move = cfg.Moves[id]
		if move.Kind == "Attack" then
			local dmg = BattleLogic.damage(user, target, move, 0, cfg)
			if dmg >= target.Hp then
				return { Kind = "Move", Move = id }
			end
			if dmg > bestDamage then
				bestId, bestDamage = id, dmg
			end
		end
	end
	if user.Hp < user.MaxHp * 0.4 then
		for _, id in usable do
			if cfg.Moves[id].Kind == "Heal" then
				return { Kind = "Move", Move = id }
			end
		end
	end
	if BattleLogic.affinityMultiplier(target.Affinity, user.Affinity, cfg) > 1 then
		for index, unit in side.Units do
			if
				index ~= side.Active
				and alive(unit)
				and BattleLogic.affinityMultiplier(unit.Affinity, target.Affinity, cfg) > 1
			then
				return { Kind = "Switch", To = index }
			end
		end
	end
	-- Set up a buff on the first turns if nothing is urgent.
	if battle.Turn <= 2 then
		for _, id in usable do
			local kind = cfg.Moves[id].Kind
			if kind == "Buff" or kind == "Debuff" then
				return { Kind = "Move", Move = id }
			end
		end
	end
	if bestId then
		return { Kind = "Move", Move = bestId }
	end
	return { Kind = "Move", Move = "Guard" }
end

-- What one side may see: everything except the opponent's hidden choice.
function BattleLogic.view(battle: Battle, sideIndex: number): any
	local function unitView(unit: Unit): any
		local status = table.clone(unit.Status)
		return {
			SpeciesId = unit.SpeciesId,
			Name = unit.Name,
			Role = unit.Role,
			Affinity = unit.Affinity,
			Hp = unit.Hp,
			MaxHp = unit.MaxHp,
			Moves = table.clone(unit.Moves),
			Cooldowns = table.clone(unit.Cooldowns),
			Status = status,
		}
	end
	local function sideView(side: Side, own: boolean): any
		local units = {}
		for _, unit in side.Units do
			table.insert(units, unitView(unit))
		end
		return { Units = units, Active = side.Active, Energy = side.Energy, Locked = side.Pending ~= nil, Own = own }
	end
	-- Log lines use [S1]/[S2]; rewrite them as You / Opponent for this viewer.
	local lines = {}
	for _, line in battle.Log do
		local text = string.gsub(line, "%[S(%d)%]", function(n: string): string
			return if tonumber(n) == sideIndex then "You:" else "Opponent:"
		end)
		table.insert(lines, text)
	end
	return {
		Id = battle.Id,
		Turn = battle.Turn,
		Me = sideView(battle.Sides[sideIndex], true),
		Foe = sideView(battle.Sides[3 - sideIndex], false),
		Over = battle.Over,
		Result = if not battle.Over
			then nil
			elseif battle.Winner == nil then "Aborted"
			elseif battle.Winner == 0 then "Draw"
			elseif battle.Winner == sideIndex then "Win"
			else "Loss",
		Reason = battle.Reason,
		Log = lines,
	}
end

return BattleLogic
