--!strict
-- Art direction only. Existing enemy IDs, combat profiles and drops stay in CombatConfig.
local Wildlife = {}
-- Three stationary objectives retain their recognizable telegraph geometry.
Wildlife.Objectives = { WardenHeartwood = true, PrismCore = true, PhaseTarget = true } :: { [string]: boolean }
Wildlife.Original =
	{ ToxicSlime = true, MutantRat = true, SporeCreature = true, BrambleSprout = true } :: { [string]: boolean }
Wildlife.Rig = {
	SporeBeast = "VINESHELL",
	RadioactiveStalker = "VEILRUNNER",
	MutatedWolf = "VOLTKIT",
	EliteSporeBeast = "PEBBLEHORN",
	ExperimentalGolem = "GEODE_BASTION",
	CapsuleGuardian = "FLUXCARVER",
	CorruptedGuardian = "CHORUS_NODE",
	ContainmentGuardian = "ARCHIVEX",
	SludgeCrawler = "RIDGECRAWLER",
	TunnelLurker = "NEEDLEWISP",
	ExiledHusk = "ZERO_OFFSPRING",
	PipeCrawler = "RUSTSPIKE",
	SlagHound = "SLAGBACK",
	AcidSpitter = "COILFANG",
	VentBrute = "CINDERJAW",
	FurnaceSentry = "FLUXCARVER",
	SlagWhelp = "SLAGBACK",
	ShardSkitter = "FACETCLAW",
	GeodeRam = "SPECTRAL_LANCE",
	PrismSniper = "AURALUME",
	LatticeKnight = "CHORUS_NODE",
	CrystalWarden = "GEODE_BASTION",
	ShardMote = "AURALUME",
	SummitHusk = "AEGIS_COLOSSUS",
	FrostRaptor = "APEX_RAPTOR",
	StormCaster = "SERAPH_CURRENT",
	ZeroProwler = "GLACIER_SHADE",
	ApexSentinel = "OBSIDIAN_CHOIR",
	ZeroDrone = "NULLWING",
	Tier1Boss = "VINESHELL",
	SporeMatriarch = "NEEDLEWISP",
	ContainmentSentinel = "ARCHIVEX",
	ExiledWarden = "NULLWING",
	SlagMatron = "SLAGBACK",
	CorrosionEngine = "FLUXCARVER",
	Tier2Boss = "CINDERJAW",
	FacetStalker = "ECHO_LYNX",
	ResonantColossus = "GEODE_BASTION",
	Tier3Boss = "SPECTRAL_LANCE",
	RimeclawAlpha = "STORMREND",
	DesignatePrototype = "AEGIS_COLOSSUS",
	Tier4Boss = "ZERO_OFFSPRING",
} :: { [string]: string }
Wildlife.Limit = 10
Wildlife.Range = 98
Wildlife.BossRange = 152
Wildlife.DetailRange = 64
return Wildlife
