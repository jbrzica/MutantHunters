--!strict
--[[
	EventConfig
	===========
	Server events (EventService + EventLogic). One event runs at a time per server, on a
	configurable cadence, so players are never spammed. Events are optional: nothing in progression
	waits for one.

	Every event:
	  * picks a tier that at least one player on the server may enter (never a tier nobody can reach),
	    and never below MinTier
	  * is announced AnnounceSeconds before it starts (banner + a beacon in the world)
	  * runs for Duration seconds, then cleans up everything it created, even if nobody took part
	  * rewards each qualifying player once (EventLogic.claim), scaled by the tier's value multiplier

	Participation keys (EventLogic.qualifies):
	  Kills       - event enemies you got kill credit for
	  StaySeconds - seconds spent in the event tier's open world (not a safe zone) while it runs
	  Found       - you found the event's object (Exiled Signal)

	Reward = { Coins, Xp, Material } where Material is a count of the tier's upgrade material
	(CombatConfig.UpgradeMaterial). Coins and Xp are multiplied by BiomeConfig.Tiers[t].ValueMultiplier.
]]

local EventConfig = {}

EventConfig.Enabled = true

EventConfig.Schedule = {
	FirstDelay = 480, -- seconds after the server starts before the first event is announced
	MinGap = 900, -- seconds between the end of one event and the announcement of the next
	MaxGap = 1500,
	AnnounceSeconds = 45, -- warning before an event starts
	-- Studio only: multiply every delay by this so events can be tested quickly. Ignored in live servers.
	StudioScale = 0.1,
	ParticipationTick = 2, -- seconds between StaySeconds samples
}

export type EventDef = {
	DisplayName: string,
	Description: string, -- one short line for the banner
	Duration: number,
	Weight: number,
	MinTier: number,
	Participation: { [string]: number },
	Reward: { Coins: number, Xp: number, Material: number },
	-- kind-specific
	Count: number?, -- Outbreak: elites spawned; CapsuleStorm: capsules per wave
	Waves: number?, -- CapsuleStorm
	Luck: number?, -- CapsuleStorm capsule luck
	HazardDamage: number?, -- ToxicNight: hazard damage multiplier in the event tier
	BeaconSeconds: number?, -- ExiledSignal: hold time on the prompt
}

EventConfig.Events = {
	MutationOutbreak = {
		DisplayName = "Mutation Outbreak",
		Description = "Mutated elites are loose. Take them down before the outbreak burns out.",
		Duration = 300,
		Weight = 3,
		MinTier = 1,
		Count = 4,
		Participation = { Kills = 1 },
		Reward = { Coins = 120, Xp = 180, Material = 2 },
	},
	ContainmentBreach = {
		DisplayName = "Containment Breach",
		Description = "A specimen broke out of containment. Team up and bring it down.",
		Duration = 420,
		Weight = 2,
		MinTier = 1,
		Participation = { Kills = 1 },
		Reward = { Coins = 250, Xp = 350, Material = 3 },
	},
	CapsuleStorm = {
		DisplayName = "Capsule Storm",
		Description = "Capsules are falling across the zone. Grab them and get them home.",
		Duration = 240,
		Weight = 2,
		MinTier = 1,
		Count = 4,
		Waves = 4,
		Luck = 1.25,
		Participation = { StaySeconds = 60 },
		Reward = { Coins = 60, Xp = 80, Material = 1 },
	},
	ExiledSignal = {
		DisplayName = "Exiled Signal",
		Description = "An unknown signal is broadcasting nearby. Find its source.",
		Duration = 300,
		Weight = 1,
		MinTier = 2, -- gated: only once a player has reached the Toxic Wasteland
		BeaconSeconds = 2,
		Participation = { Found = 1 },
		Reward = { Coins = 200, Xp = 250, Material = 2 },
	},
	ToxicNight = {
		DisplayName = "Toxic Night",
		Description = "Hazards surge in the dark. Brave the zone for a bigger payout.",
		Duration = 360,
		Weight = 2,
		MinTier = 1,
		HazardDamage = 1.5,
		Participation = { StaySeconds = 120 },
		Reward = { Coins = 180, Xp = 240, Material = 3 },
	},
} :: { [string]: EventDef }

-- Fixed display order (UI, docs, tests).
EventConfig.Order = { "MutationOutbreak", "ContainmentBreach", "CapsuleStorm", "ExiledSignal", "ToxicNight" }

return EventConfig
