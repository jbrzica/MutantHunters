--!strict
--[[
	EggConfig
	=========
	Mystery Eggs and Exiled Eggs: OPTIONAL rewards from quests, hidden courses and cave secrets.
	Normal capsules stay the main progression. No egg can ever be bought with Robux (no paid random
	rewards); MonetizationService does not exist and must be reviewed against Roblox rules first.

	Family is the ORIGIN of a creature ("Mystery" or "Exiled"). It is NOT a rarity: an egg rolls one of
	the same seven rarities (Common..Exotic) and one of the normal mutations, so you can get e.g. a
	Legendary Exiled Lumenwing with the Golden mutation.

	SECURITY DECISION (PROVISIONAL, see QUEST_DESIGN.md "Egg security"):
	  SecuredOnReceipt = true  -> the egg goes straight into the player's saved collection when the
	                              quest/hidden reward is claimed. It cannot be dropped or stolen in PvP.
	  (false is NOT implemented yet: it would need eggs to be carried like capsules and extracted.)
	Eggs are opened in a safe zone (hub or labs) with the OpenEgg request; the mutant joins the
	player's mutants (unplaced) exactly like a researched capsule.
	Pure data: no Roblox APIs, no require.
]]

local EggConfig = {}

EggConfig.SecuredOnReceipt = true
EggConfig.MaxStoredEggs = 30 -- extra eggs beyond this are refused (quest stays claimable later)
EggConfig.Tier = 1 -- eggs make Tier 1 value mutants (no income inflation from optional content)

-- Original placeholder creatures. Exiled species are an exclusive collection.
EggConfig.Species = {
	Mystery = {
		{ Name = "Glowcap Hopper", Color = { 90, 170, 255 }, Scale = 0.9 },
		{ Name = "Tunnel Moth", Color = { 200, 190, 150 }, Scale = 0.8 },
		{ Name = "Rustshell Beetle", Color = { 170, 90, 50 }, Scale = 1.0 },
	},
	Exiled = {
		{ Name = "Exiled Lumenwing", Color = { 160, 120, 255 }, Scale = 1.0 },
		{ Name = "Exiled Gravemaw", Color = { 60, 70, 80 }, Scale = 1.2 },
		{ Name = "Exiled Shardback", Color = { 120, 230, 230 }, Scale = 1.1 },
		{ Name = "Exiled Hollow Seer", Color = { 240, 240, 200 }, Scale = 0.9 },
	},
	EchoWisp = { { Name = "Echo Wisp", Color = { 140, 220, 255 }, Scale = 0.8 } },
	FallsDrifter = { { Name = "Falls Drifter", Color = { 100, 200, 180 }, Scale = 0.9 } },
} :: { [string]: { { Name: string, Color: { number }, Scale: number } } }

--[[
	Egg types. Weights = rarity chances (must add to 100, all seven rarities listed).
	MutationLuck > 1 makes rarer mutations more likely (same formula as capsule research).
]]
EggConfig.Eggs = {
	EGG_MYSTERY_STARTER = {
		DisplayName = "Starter Mystery Egg",
		Family = "Mystery",
		Pool = "Mystery",
		MutationLuck = 1,
		Weights = { Common = 45, Uncommon = 30, Rare = 17, Epic = 6, Legendary = 1.6, Mythic = 0.35, Exotic = 0.05 },
	},
	EGG_MYSTERY_CAVE = {
		DisplayName = "Cave Mystery Egg",
		Family = "Mystery",
		Pool = "Mystery",
		MutationLuck = 1.3,
		Weights = { Common = 30, Uncommon = 30, Rare = 24, Epic = 11, Legendary = 4, Mythic = 0.85, Exotic = 0.15 },
	},
	EGG_MYSTERY_DEEP = {
		DisplayName = "Deep Mystery Egg",
		Family = "Mystery",
		Pool = "Mystery",
		MutationLuck = 1.6,
		Weights = { Common = 15, Uncommon = 25, Rare = 30, Epic = 19, Legendary = 8, Mythic = 2.4, Exotic = 0.6 },
	},
	EGG_SECRET_ECHO = {
		DisplayName = "Echo Egg",
		Family = "Mystery",
		Pool = "EchoWisp",
		MutationLuck = 2,
		Weights = { Common = 0.5, Uncommon = 10, Rare = 35, Epic = 32, Legendary = 17, Mythic = 4.5, Exotic = 1 },
	},
	EGG_SECRET_FALLS = {
		DisplayName = "Falls Egg",
		Family = "Mystery",
		Pool = "FallsDrifter",
		MutationLuck = 2,
		Weights = { Common = 0.5, Uncommon = 10, Rare = 35, Epic = 32, Legendary = 17, Mythic = 4.5, Exotic = 1 },
	},
	EGG_EXILED_NEST = {
		DisplayName = "Exiled Nest Egg",
		Family = "Exiled",
		Pool = "Exiled",
		MutationLuck = 1.5,
		Weights = { Common = 10, Uncommon = 25, Rare = 32, Epic = 20, Legendary = 9.5, Mythic = 2.8, Exotic = 0.7 },
	},
	EGG_EXILED_SANCTUM = {
		DisplayName = "Sanctum Exiled Egg",
		Family = "Exiled",
		Pool = "Exiled",
		MutationLuck = 2,
		Weights = { Common = 2, Uncommon = 14, Rare = 32, Epic = 30, Legendary = 16, Mythic = 5, Exotic = 1 },
	},
} :: { [string]: any }

return EggConfig
