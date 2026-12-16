--!strict
--[[
	BattleConfig
	============
	Rules data for the ranked 1v1 turn-based mutant arena (BattleLogic). The ONLY PvP in the game.

	NORMALIZED: ranked stats come from the species ROLE + its small Battle offsets (SpeciesConfig),
	never from rarity, level, stage, gear, enchantments, backpack size or purchases. A Common Lv1
	and an Exotic Lv20 of the same species are identical in ranked. Progression shows as discovered
	species (more strategies), forms and cosmetics, not stats.

	Turn: both players pick an action in secret (TurnSeconds). Order: switches, then guards, then
	priority, then speed, then a seeded alternating tie-break. Energy starts at 3, +1 per turn, max 5.
	Affinity cycle (modest): Bio > Alloy > Flux > Crystal > Bio  (x1.2 / x0.85).
	Match limit 25 turns: more living mutants wins, then higher remaining HP fraction, else draw.
]]

local BattleConfig = {}

BattleConfig.TeamSize = 3
BattleConfig.TurnSeconds = 12
BattleConfig.MaxTurns = 25
BattleConfig.StartEnergy = 3
BattleConfig.EnergyPerTurn = 1
BattleConfig.MaxEnergy = 5
BattleConfig.AfkForfeitTurns = 3 -- this many timed-out turns in a row = forfeit
BattleConfig.DamageScale = 0.5
BattleConfig.MinDamage = 1
BattleConfig.MaxStatusTurns = 3
BattleConfig.GuardRepeatFactor = 0.5 -- guarding twice in a row: the second guard is half as strong

-- Role stat budgets (all equal total value; offsets from SpeciesConfig adjust them slightly).
BattleConfig.RoleStats = {
	Attacker = { Hp = 96, Atk = 28, Def = 18, Spd = 24 },
	Tank = { Hp = 124, Atk = 20, Def = 27, Spd = 12 },
	Healer = { Hp = 116, Atk = 23, Def = 24, Spd = 22 },
	Scout = { Hp = 108, Atk = 29, Def = 21, Spd = 32 },
	Support = { Hp = 114, Atk = 24, Def = 24, Spd = 18 },
} :: { [string]: { Hp: number, Atk: number, Def: number, Spd: number } }
BattleConfig.OffsetScale = { Hp = 2, Atk = 1, Def = 1, Spd = 1 } -- species offset (+-5) x this

-- attacker affinity -> defender affinity it beats
BattleConfig.Beats = { Bio = "Alloy", Alloy = "Flux", Flux = "Crystal", Crystal = "Bio" }
BattleConfig.Advantage = 1.2
BattleConfig.Disadvantage = 0.85

--[[
	Moves. Kind: Attack | Guard | Heal | Buff | Debuff | Energy
	  Power     damage power (Attack)          Hits      split into this many hits (display)
	  Energy    cost                            Cooldown  turns before it can be used again
	  Priority  higher acts first (Guard = 2)   Guard     fraction of damage blocked this turn
	  Heal      fraction of max HP              Gain      energy gained (Energy kind)
	  Self / Target = { Status = turns }        statuses: AtkUp, AtkDown, DefUp, DefDown, SpdDown,
	                                            Marked (+20% damage taken), Burn (6% max HP / turn)
	  Cleanse   removes the user's harmful statuses   Pierce  ignores this fraction of guard
	  Drain     target loses this much energy
]]
export type Move = {
	Name: string,
	Kind: string,
	Text: string,
	Power: number?,
	Hits: number?,
	Energy: number,
	Cooldown: number,
	Priority: number,
	Guard: number?,
	Heal: number?,
	Gain: number?,
	Self: { [string]: number }?,
	Target: { [string]: number }?,
	Cleanse: boolean?,
	Pierce: number?,
	Drain: number?,
}

BattleConfig.Moves = {
	Strike = {
		Name = "Strike",
		Kind = "Attack",
		Text = "Quick basic attack.",
		Power = 40,
		Energy = 0,
		Cooldown = 0,
		Priority = 0,
	},
	Guard = {
		Name = "Guard",
		Kind = "Guard",
		Text = "Block 50% of damage this turn.",
		Guard = 0.5,
		Energy = 0,
		Cooldown = 0,
		Priority = 2,
	},
	QuickDash = {
		Name = "Quick Dash",
		Kind = "Attack",
		Text = "Fast hit that acts early.",
		Power = 42,
		Energy = 1,
		Cooldown = 0,
		Priority = 1,
	},
	VoltPounce = {
		Name = "Volt Pounce",
		Kind = "Attack",
		Text = "Heavy electric leap.",
		Power = 70,
		Energy = 2,
		Cooldown = 1,
		Priority = 0,
	},
	Overcharge = {
		Name = "Overcharge",
		Kind = "Buff",
		Text = "+30% attack for 2 turns.",
		Energy = 1,
		Cooldown = 3,
		Priority = 0,
		Self = { AtkUp = 2 },
	},
	ShellBash = {
		Name = "Shell Bash",
		Kind = "Attack",
		Text = "Hit and raise defense for 2 turns.",
		Power = 50,
		Energy = 2,
		Cooldown = 2,
		Priority = 0,
		Self = { DefUp = 2 },
	},
	Fortify = {
		Name = "Fortify",
		Kind = "Buff",
		Text = "+40% defense for 2 turns.",
		Energy = 1,
		Cooldown = 3,
		Priority = 0,
		Self = { DefUp = 2 },
	},
	Taunt = {
		Name = "Taunt",
		Kind = "Debuff",
		Text = "Target's attack -20% for 2 turns.",
		Energy = 1,
		Cooldown = 2,
		Priority = 0,
		Target = { AtkDown = 2 },
	},
	Scan = {
		Name = "Scan",
		Kind = "Debuff",
		Text = "Mark the target: +20% damage taken for 2 turns.",
		Energy = 0,
		Cooldown = 3,
		Priority = 1,
		Target = { Marked = 2 },
	},
	PinningShot = {
		Name = "Pinning Shot",
		Kind = "Attack",
		Text = "Hit and slow the target for 2 turns.",
		Power = 45,
		Energy = 1,
		Cooldown = 2,
		Priority = 0,
		Target = { SpdDown = 2 },
	},
	Overclock = {
		Name = "Overclock",
		Kind = "Energy",
		Text = "Gain 2 energy.",
		Gain = 2,
		Energy = 0,
		Cooldown = 4,
		Priority = 0,
	},
	MendPulse = {
		Name = "Mend Pulse",
		Kind = "Heal",
		Text = "Heal 30% of max health.",
		Heal = 0.3,
		Energy = 2,
		Cooldown = 3,
		Priority = 0,
	},
	Soothe = {
		Name = "Soothe",
		Kind = "Heal",
		Text = "Heal 15% and remove harmful effects.",
		Heal = 0.15,
		Cleanse = true,
		Energy = 1,
		Cooldown = 2,
		Priority = 0,
	},
	Purify = {
		Name = "Purify",
		Kind = "Buff",
		Text = "Remove harmful effects, +defense for 2 turns.",
		Cleanse = true,
		Energy = 1,
		Cooldown = 3,
		Priority = 1,
		Self = { DefUp = 2 },
	},
	Disrupt = {
		Name = "Disrupt",
		Kind = "Debuff",
		Text = "Target loses 1 energy and 20% attack for 2 turns.",
		Drain = 1,
		Energy = 1,
		Cooldown = 3,
		Priority = 0,
		Target = { AtkDown = 2 },
	},
	PrismRend = {
		Name = "Prism Rend",
		Kind = "Attack",
		Text = "Devastating crystal slash.",
		Power = 76,
		Energy = 3,
		Cooldown = 2,
		Priority = 0,
	},
	LanceBeam = {
		Name = "Lance Beam",
		Kind = "Attack",
		Text = "Beam that ignores half of a guard.",
		Power = 70,
		Pierce = 0.5,
		Energy = 3,
		Cooldown = 2,
		Priority = 0,
	},
	StormDive = {
		Name = "Storm Dive",
		Kind = "Attack",
		Text = "Huge dive; your defense drops for 1 turn.",
		Power = 90,
		Energy = 3,
		Cooldown = 2,
		Priority = 0,
		Self = { DefDown = 1 },
	},
	SpineBarrage = {
		Name = "Spine Barrage",
		Kind = "Attack",
		Text = "Three quick spines.",
		Power = 60,
		Hits = 3,
		Energy = 2,
		Cooldown = 1,
		Priority = 0,
	},
	Resonate = {
		Name = "Resonate",
		Kind = "Heal",
		Text = "Heal 10% and +30% attack for 2 turns.",
		Heal = 0.1,
		Energy = 2,
		Cooldown = 3,
		Priority = 0,
		Self = { AtkUp = 2 },
	},
	MoltenBite = {
		Name = "Molten Bite",
		Kind = "Attack",
		Text = "Bite that burns for 3 turns.",
		Power = 55,
		Energy = 2,
		Cooldown = 3,
		Priority = 0,
		Target = { Burn = 3 },
	},
	Entangle = {
		Name = "Entangle",
		Kind = "Debuff",
		Text = "Slow the target and lower its attack for 2 turns.",
		Energy = 1,
		Cooldown = 3,
		Priority = 0,
		Target = { SpdDown = 2, AtkDown = 2 },
	},
	DartVolley = {
		Name = "Dart Volley",
		Kind = "Attack",
		Text = "Fast ranged volley.",
		Power = 55,
		Energy = 2,
		Cooldown = 1,
		Priority = 1,
	},
	Bulwark = {
		Name = "Bulwark",
		Kind = "Guard",
		Text = "Block 70% of damage this turn.",
		Guard = 0.7,
		Energy = 2,
		Cooldown = 3,
		Priority = 2,
	},
} :: { [string]: Move }

-- Status multipliers
BattleConfig.Status = {
	AtkUp = 1.3,
	AtkDown = 0.8,
	DefUp = 1.4,
	DefDown = 0.8,
	SpdDown = 0.6,
	Marked = 1.2,
	BurnFraction = 0.06,
}
BattleConfig.HarmfulStatus = { AtkDown = true, DefDown = true, SpdDown = true, Marked = true, Burn = true }

-- Free loaner roster: one of each role + affinity spread, so every player can enter ranked.
BattleConfig.Loaners = { "VOLTKIT", "PEBBLEHORN", "LUMIFIN", "RIDGECRAWLER", "VINESHELL", "VAPORVEIL" }

return BattleConfig
