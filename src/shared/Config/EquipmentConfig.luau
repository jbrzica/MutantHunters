--!strict
--[[
	EquipmentConfig
	===============
	Backpacks and the OVERLAPPING EQUIPMENT PROGRESSION catalog.

	BACKPACKS
	---------
	FINAL DESIGN: a backpack is the ACTIVE MUTANT LOADOUT. Capacity = how many owned mutants can be
	in the combat team (deployed in PvE fights). It does NOT carry capsules any more: newly found
	capsules go into the separate CAPSULE CARRIER (EquipmentConfig.Carriers below).
	Extra stats come only from enchantments (see EnchantmentConfig). Backpacks are permanent.

	  Capacity     - mutant team slots
	  EnchantSlots - how many enchantments can be applied at once (1 for every backpack for now)
	  Cost         - in-game coins (0 = free / starter)
	  Requirements - MinLevel and an optional BossKey that must be defeated before BUYING it.
	                 Premium (Robux) purchases must check these too. Never bypass them.
	  Grade        - "Standard" or "Elite" (see below)

	OVERLAPPING PROGRESSION (confirmed design principle, numbers are PROVISIONAL)
	----------------------------------------------------------------------------
	Elite equipment from tier T may be about as good as AVERAGE tier T+1 equipment, but must never
	be better than the BEST standard tier T+1 equipment. Elite items cost much more and/or need a
	boss key, so players choose between grinding their tier for elite gear or moving on.
	Owning elite equipment never unlocks a biome (tier access only checks level + boss).

	The rule is checked automatically for every category in tests/EquipmentProgression.spec.luau
	using the `Power` numbers in EquipmentConfig.Catalog. If you change a number and the test fails,
	the new value breaks the overlap rule.

	This module must stay "pure": no Roblox APIs, no require() calls.
]]

export type Requirements = {
	MinLevel: number,
	BossKey: string?, -- boss that must be defeated before this item can be acquired
}

export type BackpackInfo = {
	DisplayName: string,
	Tier: number,
	Grade: "Standard" | "Elite",
	Capacity: number,
	EnchantSlots: number,
	Cost: number,
	Requirements: Requirements,
	Color: { number },
}

export type CatalogEntry = {
	Id: string,
	Tier: number,
	Grade: "Standard" | "Elite",
	Power: number, -- one comparable number per category (see CatalogPowerMeaning)
	Implemented: boolean, -- false = representative future item (definition only, not in the game yet)
}

local EquipmentConfig = {}

-- Every player owns and starts with this backpack. It can never be lost or sold.
EquipmentConfig.StarterBackpack = "T1_Pouch"

-- Hard upper limit for any backpack (planned maximum). Tests check no backpack exceeds it.
EquipmentConfig.MaxBackpackCapacity = 10

EquipmentConfig.Grades = { "Standard", "Elite" }

--[[
	Backpack definitions. Capacities per tier (confirmed by the developers):
	  Tier 1: 1, 2, 3      Tier 2: 3, 4, 5      Tier 3: 6, 7, 8      Tier 4: 8, 9, 10
	Elite capacities (PROVISIONAL): Tier 1 = 4, Tier 2 = 7, Tier 3 = 9.
	Costs and level requirements are PROVISIONAL balance values.
]]
EquipmentConfig.Backpacks = {
	-- Tier 1 ----------------------------------------------------------------------------------
	T1_Pouch = {
		DisplayName = "Scavenger Pouch",
		Tier = 1,
		Grade = "Standard",
		Capacity = 1,
		EnchantSlots = 1,
		Cost = 0,
		Requirements = { MinLevel = 1 },
		Color = { 150, 120, 90 },
	},
	T1_Satchel = {
		DisplayName = "Forest Satchel",
		Tier = 1,
		Grade = "Standard",
		Capacity = 2,
		EnchantSlots = 1,
		Cost = 450,
		Requirements = { MinLevel = 2 },
		Color = { 110, 150, 70 },
	},
	T1_Rucksack = {
		DisplayName = "Hunter Rucksack",
		Tier = 1,
		Grade = "Standard",
		Capacity = 3,
		EnchantSlots = 1,
		Cost = 1600,
		Requirements = { MinLevel = 5 },
		Color = { 80, 140, 60 },
	},
	T1_EliteHauler = {
		DisplayName = "Rot-Hide Hauler (Elite)",
		Tier = 1,
		Grade = "Elite",
		Capacity = 4,
		EnchantSlots = 1,
		Cost = 9000,
		Requirements = { MinLevel = 8, BossKey = "Tier1Boss" },
		Color = { 200, 170, 40 },
	},
	-- Tier 2 ----------------------------------------------------------------------------------
	T2_Duffel = {
		DisplayName = "Hazard Duffel",
		Tier = 2,
		Grade = "Standard",
		Capacity = 3,
		EnchantSlots = 1,
		Cost = 4000,
		Requirements = { MinLevel = 11, BossKey = "Tier1Boss" },
		Color = { 200, 220, 40 },
	},
	T2_FieldPack = {
		DisplayName = "Wasteland Field Pack",
		Tier = 2,
		Grade = "Standard",
		Capacity = 4,
		EnchantSlots = 1,
		Cost = 8000,
		Requirements = { MinLevel = 13, BossKey = "Tier1Boss" },
		Color = { 190, 200, 60 },
	},
	T2_ExpeditionPack = {
		DisplayName = "Expedition Pack",
		Tier = 2,
		Grade = "Standard",
		Capacity = 5,
		EnchantSlots = 1,
		Cost = 15000,
		Requirements = { MinLevel = 16, BossKey = "Tier1Boss" },
		Color = { 170, 190, 80 },
	},
	T2_EliteHauler = {
		DisplayName = "Toxic Titan Hauler (Elite)",
		Tier = 2,
		Grade = "Elite",
		Capacity = 6,
		EnchantSlots = 1,
		Cost = 80000,
		Requirements = { MinLevel = 18, BossKey = "Tier2Boss" },
		Color = { 230, 200, 30 },
	},
	-- Tier 3 ----------------------------------------------------------------------------------
	T3_CargoPack = {
		DisplayName = "Facility Cargo Pack",
		Tier = 3,
		Grade = "Standard",
		Capacity = 6,
		EnchantSlots = 1,
		Cost = 45000,
		Requirements = { MinLevel = 21, BossKey = "Tier2Boss" },
		Color = { 150, 150, 170 },
	},
	T3_Hardshell = {
		DisplayName = "Hardshell Carrier",
		Tier = 3,
		Grade = "Standard",
		Capacity = 7,
		EnchantSlots = 1,
		Cost = 90000,
		Requirements = { MinLevel = 24, BossKey = "Tier2Boss" },
		Color = { 130, 130, 160 },
	},
	T3_VaultPack = {
		DisplayName = "Vault Pack",
		Tier = 3,
		Grade = "Standard",
		Capacity = 8,
		EnchantSlots = 1,
		Cost = 160000,
		Requirements = { MinLevel = 27, BossKey = "Tier2Boss" },
		Color = { 110, 110, 150 },
	},
	T3_EliteHauler = {
		DisplayName = "Containment Hauler (Elite)",
		Tier = 3,
		Grade = "Elite",
		Capacity = 9,
		EnchantSlots = 1,
		Cost = 850000,
		Requirements = { MinLevel = 28, BossKey = "Tier3Boss" },
		Color = { 220, 200, 60 },
	},
	-- Tier 4 ----------------------------------------------------------------------------------
	T4_VoidSack = {
		DisplayName = "Void Sack",
		Tier = 4,
		Grade = "Standard",
		Capacity = 8,
		EnchantSlots = 1,
		Cost = 350000,
		Requirements = { MinLevel = 31, BossKey = "Tier3Boss" },
		Color = { 90, 30, 140 },
	},
	T4_RiftPack = {
		DisplayName = "Rift Pack",
		Tier = 4,
		Grade = "Standard",
		Capacity = 9,
		EnchantSlots = 1,
		Cost = 700000,
		Requirements = { MinLevel = 34, BossKey = "Tier3Boss" },
		Color = { 110, 40, 170 },
	},
	T4_Singularity = {
		DisplayName = "Singularity Pack",
		Tier = 4,
		Grade = "Standard",
		Capacity = 10,
		EnchantSlots = 1,
		Cost = 1400000,
		Requirements = { MinLevel = 38, BossKey = "Tier3Boss" },
		Color = { 140, 60, 220 },
	},
} :: { [string]: BackpackInfo }

--[[
	CAPSULE CARRIERS (v4). Separate from the backpack. Capacity = capsules carried at once; every
	capsule uses one slot whatever its rarity. Cheaper than backpacks (an affordable upgrade path).
	Requirements work exactly like backpacks (CarrierLogic.meetsRequirements): no purchase path may
	skip the level or boss gate. Old saves get the carrier matching their old backpack capacity
	(DataSchema migration 4), so nobody loses carrying capacity.
]]
EquipmentConfig.StarterCarrier = "C1_Clip"
EquipmentConfig.MaxCarrierCapacity = 10
EquipmentConfig.Carriers = {
	C1_Clip = {
		DisplayName = "Specimen Clip",
		Tier = 1,
		Capacity = 1,
		Cost = 0,
		Requirements = { MinLevel = 1 },
		Color = { 120, 130, 140 },
	},
	C1_Belt = {
		DisplayName = "Field Belt",
		Tier = 1,
		Capacity = 2,
		Cost = 350,
		Requirements = { MinLevel = 2 },
		Color = { 90, 170, 160 },
	},
	C1_Rig = {
		DisplayName = "Collector Rig",
		Tier = 1,
		Capacity = 3,
		Cost = 1200,
		Requirements = { MinLevel = 5 },
		Color = { 70, 190, 170 },
	},
	C2_Harness = {
		DisplayName = "Hazard Harness",
		Tier = 2,
		Capacity = 4,
		Cost = 5000,
		Requirements = { MinLevel = 11, BossKey = "Tier1Boss" },
		Color = { 200, 200, 60 },
	},
	C2_Frame = {
		DisplayName = "Sealed Frame",
		Tier = 2,
		Capacity = 5,
		Cost = 12000,
		Requirements = { MinLevel = 15, BossKey = "Tier1Boss" },
		Color = { 220, 170, 50 },
	},
	C3_Lattice = {
		DisplayName = "Prism Lattice",
		Tier = 3,
		Capacity = 6,
		Cost = 35000,
		Requirements = { MinLevel = 21, BossKey = "Tier2Boss" },
		Color = { 150, 110, 230 },
	},
	C3_Cradle = {
		DisplayName = "Resonance Cradle",
		Tier = 3,
		Capacity = 7,
		Cost = 65000,
		Requirements = { MinLevel = 24, BossKey = "Tier2Boss" },
		Color = { 170, 130, 250 },
	},
	C3_Vault = {
		DisplayName = "Crystal Vault",
		Tier = 3,
		Capacity = 8,
		Cost = 110000,
		Requirements = { MinLevel = 27, BossKey = "Tier2Boss" },
		Color = { 190, 150, 255 },
	},
	C4_Array = {
		DisplayName = "Summit Array",
		Tier = 4,
		Capacity = 9,
		Cost = 300000,
		Requirements = { MinLevel = 31, BossKey = "Tier3Boss" },
		Color = { 230, 230, 240 },
	},
	C4_Nexus = {
		DisplayName = "Null Nexus",
		Tier = 4,
		Capacity = 10,
		Cost = 650000,
		Requirements = { MinLevel = 35, BossKey = "Tier3Boss" },
		Color = { 240, 90, 220 },
	},
} :: { [string]: any }

-- Backpacks whose capacity changed in v4 (old capsule capacity, used only by the v4 carrier grant).
EquipmentConfig.LegacyBackpackCapacity = { T2_EliteHauler = 7 }

EquipmentConfig.CarrierOrder = {
	"C1_Clip",
	"C1_Belt",
	"C1_Rig",
	"C2_Harness",
	"C2_Frame",
	"C3_Lattice",
	"C3_Cradle",
	"C3_Vault",
	"C4_Array",
	"C4_Nexus",
} :: { string }

-- Display order in the UI (and the order tests walk through).
EquipmentConfig.BackpackOrder = {
	"T1_Pouch",
	"T1_Satchel",
	"T1_Rucksack",
	"T1_EliteHauler",
	"T2_Duffel",
	"T2_FieldPack",
	"T2_ExpeditionPack",
	"T2_EliteHauler",
	"T3_CargoPack",
	"T3_Hardshell",
	"T3_VaultPack",
	"T3_EliteHauler",
	"T4_VoidSack",
	"T4_RiftPack",
	"T4_Singularity",
} :: { string }

--[[
	Overlapping progression catalog for the OTHER equipment categories.
	These are representative definitions so the rule can be designed and tested now. Only entries
	with Implemented = true exist in the game; the others are placeholders for future tiers.

	What "Power" means per category (one number that is easy to compare):
	  MeleeWeapons / RangedWeapons : base DPS at weapon level 1 (Damage / Cooldown)
	  Armor                        : effective health of a level-1 player (100 + BonusHealth) / (1 - DamageReduction)
	  Scientists                   : research Speed multiplier at scientist level 1
	Implemented entries are cross-checked against CombatConfig / ScientistConfig by the tests.
]]
EquipmentConfig.CatalogPowerMeaning = {
	MeleeWeapons = "Base DPS at level 1",
	RangedWeapons = "Base DPS at level 1",
	Armor = "Effective health at player level 1",
	Scientists = "Research speed at level 1",
}

EquipmentConfig.Catalog = {
	MeleeWeapons = {
		{ Id = "ToxicMachete", Tier = 1, Grade = "Standard", Power = 30, Implemented = true },
		{ Id = "T1_EliteRotCleaver", Tier = 1, Grade = "Elite", Power = 45, Implemented = false },
		{ Id = "T2_SerratedAxe", Tier = 2, Grade = "Standard", Power = 40, Implemented = false },
		{ Id = "T2_ChainBlade", Tier = 2, Grade = "Standard", Power = 55, Implemented = false },
		{ Id = "T2_EliteToxicScythe", Tier = 2, Grade = "Elite", Power = 85, Implemented = false },
		{ Id = "T3_ShockBaton", Tier = 3, Grade = "Standard", Power = 75, Implemented = false },
		{ Id = "T3_PlasmaBlade", Tier = 3, Grade = "Standard", Power = 110, Implemented = false },
		{ Id = "T3_EliteContainmentSaber", Tier = 3, Grade = "Elite", Power = 160, Implemented = false },
		{ Id = "T4_VoidEdge", Tier = 4, Grade = "Standard", Power = 140, Implemented = false },
		{ Id = "T4_RiftReaper", Tier = 4, Grade = "Standard", Power = 200, Implemented = false },
	},
	RangedWeapons = {
		{ Id = "SporeBlaster", Tier = 1, Grade = "Standard", Power = 22, Implemented = true },
		{ Id = "T1_EliteSporeCannon", Tier = 1, Grade = "Elite", Power = 34, Implemented = false },
		{ Id = "T2_AcidRepeater", Tier = 2, Grade = "Standard", Power = 30, Implemented = false },
		{ Id = "T2_SludgeLauncher", Tier = 2, Grade = "Standard", Power = 42, Implemented = false },
		{ Id = "T2_EliteCorrosionRifle", Tier = 2, Grade = "Elite", Power = 64, Implemented = false },
		{ Id = "T3_TaserRifle", Tier = 3, Grade = "Standard", Power = 56, Implemented = false },
		{ Id = "T3_PulseCarbine", Tier = 3, Grade = "Standard", Power = 82, Implemented = false },
		{ Id = "T3_EliteRailgun", Tier = 3, Grade = "Elite", Power = 120, Implemented = false },
		{ Id = "T4_VoidLance", Tier = 4, Grade = "Standard", Power = 105, Implemented = false },
		{ Id = "T4_SingularityGun", Tier = 4, Grade = "Standard", Power = 150, Implemented = false },
	},
	Armor = {
		-- "None" is not listed: it is the absence of armor, not a progression item.
		{ Id = "ScrapVest", Tier = 1, Grade = "Standard", Power = 133.3, Implemented = true },
		{ Id = "HazmatSuit", Tier = 1, Grade = "Standard", Power = 187.5, Implemented = true },
		{ Id = "T1_EliteRotPlate", Tier = 1, Grade = "Elite", Power = 230, Implemented = false },
		{ Id = "T2_HazardRig", Tier = 2, Grade = "Standard", Power = 210, Implemented = false },
		{ Id = "T2_LeadLinedSuit", Tier = 2, Grade = "Standard", Power = 280, Implemented = false },
		{ Id = "T2_EliteToxinWard", Tier = 2, Grade = "Elite", Power = 380, Implemented = false },
		{ Id = "T3_RiotShell", Tier = 3, Grade = "Standard", Power = 340, Implemented = false },
		{ Id = "T3_PowerFrame", Tier = 3, Grade = "Standard", Power = 470, Implemented = false },
		{ Id = "T3_EliteContainmentArmor", Tier = 3, Grade = "Elite", Power = 640, Implemented = false },
		{ Id = "T4_VoidWeave", Tier = 4, Grade = "Standard", Power = 580, Implemented = false },
		{ Id = "T4_RiftAegis", Tier = 4, Grade = "Standard", Power = 820, Implemented = false },
	},
	Scientists = {
		-- Tier 1 scientists are the existing coin hires (Common/Uncommon). Higher tiers are future.
		{ Id = "Common", Tier = 1, Grade = "Standard", Power = 1.0, Implemented = true },
		{ Id = "Uncommon", Tier = 1, Grade = "Standard", Power = 1.15, Implemented = true },
		{ Id = "T1_EliteFieldResearcher", Tier = 1, Grade = "Elite", Power = 1.45, Implemented = false },
		{ Id = "T2_ToxicologistJunior", Tier = 2, Grade = "Standard", Power = 1.3, Implemented = false },
		{ Id = "T2_ToxicologistSenior", Tier = 2, Grade = "Standard", Power = 1.6, Implemented = false },
		{ Id = "T2_EliteToxicologist", Tier = 2, Grade = "Elite", Power = 2.0, Implemented = false },
		{ Id = "T3_GeneticistJunior", Tier = 3, Grade = "Standard", Power = 1.8, Implemented = false },
		{ Id = "T3_GeneticistSenior", Tier = 3, Grade = "Standard", Power = 2.2, Implemented = false },
		{ Id = "T3_EliteGeneticist", Tier = 3, Grade = "Elite", Power = 2.6, Implemented = false },
		{ Id = "T4_VoidPhysicist", Tier = 4, Grade = "Standard", Power = 2.4, Implemented = false },
		{ Id = "T4_RiftTheorist", Tier = 4, Grade = "Standard", Power = 3.2, Implemented = false },
	},
} :: { [string]: { CatalogEntry } }

return EquipmentConfig
