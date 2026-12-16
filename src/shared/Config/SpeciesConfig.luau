--!strict
--[[
	SpeciesConfig
	=============
	The original creature catalog: 24 normal species (6 per tier) + 4 Exiled species.

	A mutant is: Species (this table) + Rarity (RarityConfig) + Tier (where its capsule came from) +
	Origin ("Standard" or "Exiled", a collection TAG, never a rarity) + Stage (1..3 evolution) + Level.
	Every species can roll every rarity (rarity changes value and PvE power, never the look of the body).

	Roles (CompanionConfig / BattleConfig define what they do):
	  Attacker  single target damage            Tank     threat + damage reduction for the team
	  Healer    bounded healing on a cooldown   Scout    fast hits, capsule/secret scan, team speed
	  Support   bounded buffs/debuffs

	Affinity (ranked battles): Bio -> Flux -> Alloy -> Crystal -> Bio (each is strong against the next).

	Palette colors are {R, G, B}: Primary (dominant), Secondary, Accent (restrained emissive), Eye.
	The 3D models are built by shared/Art/CreatureFactory from Plan + the species builder.
	Battle = ranked stat offsets around the role template (BattleConfig.RoleStats). Offsets must sum to 0
	so every species has the same ranked budget (tested).
	Production = lab income trait (1.0 = normal). Bounded 0.8..1.3.
	Pure data: no Roblox APIs, no require.
]]

export type Species = {
	Id: string,
	Name: string,
	HomeTier: number,
	Role: string,
	Affinity: string,
	Origin: string,
	Plan: string,
	Size: number, -- overall model scale at stage 1 (studs, roughly body length / 4)
	Palette: { Primary: { number }, Secondary: { number }, Accent: { number }, Eye: { number } },
	Motif: string,
	Moves: { string },
	Battle: { Hp: number, Atk: number, Def: number, Spd: number },
	Production: number,
	StageNames: { string },
}

local SpeciesConfig = {}

SpeciesConfig.Roles = { "Attacker", "Tank", "Healer", "Scout", "Support" } :: { string }
SpeciesConfig.Affinities = { "Bio", "Flux", "Alloy", "Crystal" } :: { string }

local function s(def: any): any
	return def
end

SpeciesConfig.Species = {
	-- TIER 1: Mutant Forest ------------------------------------------------------------------------
	VOLTKIT = s({
		Name = "Voltkit",
		HomeTier = 1,
		Role = "Attacker",
		Affinity = "Flux",
		Plan = "Quadruped",
		Size = 1.0,
		Palette = {
			Primary = { 236, 170, 64 },
			Secondary = { 54, 62, 74 },
			Accent = { 70, 230, 210 },
			Eye = { 255, 190, 60 },
		},
		Motif = "Low electric raptor-cat: forked tail, swept cheeks, teal insulating back fins. Pounces.",
		Moves = { "Strike", "VoltPounce", "Overcharge", "Guard" },
		Battle = { Hp = -5, Atk = 5, Def = -5, Spd = 5 },
		Production = 1.0,
		StageNames = { "Voltkit", "Volthound", "Stormkit Prime" },
	}),
	PEBBLEHORN = s({
		Name = "Pebblehorn",
		HomeTier = 1,
		Role = "Tank",
		Affinity = "Alloy",
		Plan = "Hexapod",
		Size = 1.0,
		Palette = {
			Primary = { 128, 120, 108 },
			Secondary = { 84, 70, 58 },
			Accent = { 120, 220, 170 },
			Eye = { 200, 255, 220 },
		},
		Motif = "Compact armadillo-like hexapod, layered stone-chitin shell, split horn ridge. Braces on impact.",
		Moves = { "Strike", "ShellBash", "Fortify", "Taunt" },
		Battle = { Hp = 5, Atk = -5, Def = 5, Spd = -5 },
		Production = 1.05,
		StageNames = { "Pebblehorn", "Boulderhorn", "Cragmantle" },
	}),
	LUMIFIN = s({
		Name = "Lumifin",
		HomeTier = 1,
		Role = "Healer",
		Affinity = "Bio",
		Plan = "Floater",
		Size = 0.9,
		Palette = {
			Primary = { 236, 232, 222 },
			Secondary = { 150, 200, 210 },
			Accent = { 120, 255, 200 },
			Eye = { 40, 60, 80 },
		},
		Motif = "Small floating amphibian ray, paired translucent fins, pearl body with a soft mint core.",
		Moves = { "Strike", "MendPulse", "Soothe", "Guard" },
		Battle = { Hp = 0, Atk = -5, Def = 0, Spd = 5 },
		Production = 1.1,
		StageNames = { "Lumifin", "Lumiray", "Pearl Seraph" },
	}),
	NEEDLEWISP = s({
		Name = "Needlewisp",
		HomeTier = 1,
		Role = "Attacker",
		Affinity = "Bio",
		Plan = "Insectoid",
		Size = 0.9,
		Palette = {
			Primary = { 46, 82, 170 },
			Secondary = { 220, 226, 236 },
			Accent = { 120, 200, 255 },
			Eye = { 255, 240, 120 },
		},
		Motif = "Four-limbed insectoid, long angled forelimbs, raised dorsal dart crest, cobalt wing cases.",
		Moves = { "Strike", "DartVolley", "PinningShot", "Guard" },
		Battle = { Hp = -5, Atk = 5, Def = 0, Spd = 0 },
		Production = 0.95,
		StageNames = { "Needlewisp", "Needlelance", "Quillmonarch" },
	}),
	RIDGECRAWLER = s({
		Name = "Ridgecrawler",
		HomeTier = 1,
		Role = "Scout",
		Affinity = "Crystal",
		Plan = "Lizard",
		Size = 1.0,
		Palette = {
			Primary = { 214, 150, 52 },
			Secondary = { 70, 52, 40 },
			Accent = { 255, 220, 120 },
			Eye = { 40, 220, 160 },
		},
		Motif = "Long low lizard with fan-like sensor ears, striped amber plates, springy tail.",
		Moves = { "Strike", "QuickDash", "Scan", "Guard" },
		Battle = { Hp = 0, Atk = 0, Def = -5, Spd = 5 },
		Production = 1.0,
		StageNames = { "Ridgecrawler", "Ridgerunner", "Sunfan Strider" },
	}),
	VINESHELL = s({
		Name = "Vineshell",
		HomeTier = 1,
		Role = "Support",
		Affinity = "Bio",
		Plan = "Crab",
		Size = 1.0,
		Palette = {
			Primary = { 74, 120, 60 },
			Secondary = { 160, 120, 60 },
			Accent = { 220, 210, 90 },
			Eye = { 20, 30, 20 },
		},
		Motif = "Sturdy crab-like crawler, geometric leaf back crest, vine tendons, gold-green joints.",
		Moves = { "Strike", "Bulwark", "Entangle", "Guard" },
		Battle = { Hp = 5, Atk = -5, Def = 5, Spd = -5 },
		Production = 1.15,
		StageNames = { "Vineshell", "Bramblecarapace", "Verdant Bastion" },
	}),
	-- TIER 2: Toxic Wasteland ----------------------------------------------------------------------
	CINDERJAW = s({
		Name = "Cinderjaw",
		HomeTier = 2,
		Role = "Attacker",
		Affinity = "Alloy",
		Plan = "Biped",
		Size = 1.2,
		Palette = {
			Primary = { 38, 36, 40 },
			Secondary = { 92, 80, 74 },
			Accent = { 255, 120, 30 },
			Eye = { 255, 180, 60 },
		},
		Motif = "Broad two-legged furnace reptile, segmented jaw guard, ceramic plates, orange fracture lines.",
		Moves = { "Strike", "MoltenBite", "Overcharge", "Guard" },
		Battle = { Hp = 5, Atk = 5, Def = -5, Spd = -5 },
		Production = 0.95,
		StageNames = { "Cinderjaw", "Kilnjaw", "Furnace Tyrant" },
	}),
	SLAGBACK = s({
		Name = "Slagback",
		HomeTier = 2,
		Role = "Tank",
		Affinity = "Alloy",
		Plan = "Quadruped",
		Size = 1.25,
		Palette = {
			Primary = { 110, 78, 56 },
			Secondary = { 184, 110, 60 },
			Accent = { 255, 90, 60 },
			Eye = { 255, 220, 140 },
		},
		Motif = "Thick industrial rhino creature, forged-plate carapace, broad copper head shield, vents.",
		Moves = { "Strike", "ShellBash", "Fortify", "Taunt" },
		Battle = { Hp = 0, Atk = 0, Def = 5, Spd = -5 },
		Production = 1.0,
		StageNames = { "Slagback", "Forgeback", "Anvil Behemoth" },
	}),
	VAPORVEIL = s({
		Name = "Vaporveil",
		HomeTier = 2,
		Role = "Healer",
		Affinity = "Flux",
		Plan = "Floater",
		Size = 1.1,
		Palette = {
			Primary = { 90, 150, 200 },
			Secondary = { 70, 160, 120 },
			Accent = { 150, 255, 210 },
			Eye = { 20, 40, 50 },
		},
		Motif = "Hovering manta-like filter, curved translucent-blue fins with jade veins, hanging feelers.",
		Moves = { "Strike", "MendPulse", "Purify", "Guard" },
		Battle = { Hp = 5, Atk = -5, Def = 0, Spd = 0 },
		Production = 1.1,
		StageNames = { "Vaporveil", "Mistmantle", "Aether Filter" },
	}),
	RUSTSPIKE = s({
		Name = "Rustspike",
		HomeTier = 2,
		Role = "Attacker",
		Affinity = "Alloy",
		Plan = "Mantis",
		Size = 1.15,
		Palette = {
			Primary = { 176, 46, 40 },
			Secondary = { 80, 60, 50 },
			Accent = { 255, 170, 60 },
			Eye = { 255, 250, 200 },
		},
		Motif = "Tall mantis silhouette, folded scarlet wing cases, narrow front claws, shoulder crest.",
		Moves = { "Strike", "SpineBarrage", "PinningShot", "Guard" },
		Battle = { Hp = -5, Atk = 5, Def = 0, Spd = 0 },
		Production = 0.95,
		StageNames = { "Rustspike", "Rustlancer", "Scarlet Executor" },
	}),
	COILFANG = s({
		Name = "Coilfang",
		HomeTier = 2,
		Role = "Scout",
		Affinity = "Bio",
		Plan = "Serpent",
		Size = 1.1,
		Palette = {
			Primary = { 176, 132, 70 },
			Secondary = { 120, 66, 44 },
			Accent = { 60, 230, 210 },
			Eye = { 255, 220, 80 },
		},
		Motif = "Segmented serpent with small balancing fins, brass/rust pattern, turquoise sensor whiskers.",
		Moves = { "Strike", "QuickDash", "Scan", "Guard" },
		Battle = { Hp = -5, Atk = 0, Def = 0, Spd = 5 },
		Production = 1.0,
		StageNames = { "Coilfang", "Coilglider", "Brass Leviathan" },
	}),
	FLUXCARVER = s({
		Name = "Fluxcarver",
		HomeTier = 2,
		Role = "Support",
		Affinity = "Flux",
		Plan = "Tripod",
		Size = 1.1,
		Palette = {
			Primary = { 50, 54, 62 },
			Secondary = { 90, 100, 112 },
			Accent = { 60, 220, 255 },
			Eye = { 160, 255, 255 },
		},
		Motif = "Three-legged prism organism, large arc dorsal fins, articulated tendrils, charcoal/cyan.",
		Moves = { "Strike", "Overclock", "Disrupt", "Guard" },
		Battle = { Hp = 0, Atk = 0, Def = 0, Spd = 0 },
		Production = 1.05,
		StageNames = { "Fluxcarver", "Fluxwarden", "Arc Sovereign" },
	}),
	-- TIER 3: Crystal Expanse ----------------------------------------------------------------------
	FACETCLAW = s({
		Name = "Facetclaw",
		HomeTier = 3,
		Role = "Attacker",
		Affinity = "Crystal",
		Plan = "Hexapod",
		Size = 1.2,
		Palette = {
			Primary = { 70, 40, 100 },
			Secondary = { 190, 196, 210 },
			Accent = { 220, 170, 255 },
			Eye = { 255, 255, 255 },
		},
		Motif = "Six-limbed crystalline predator, asymmetric quartz blade crest, amethyst body, silver joints.",
		Moves = { "Strike", "PrismRend", "Overcharge", "Guard" },
		Battle = { Hp = 0, Atk = 5, Def = 0, Spd = -5 },
		Production = 0.95,
		StageNames = { "Facetclaw", "Facetreaver", "Amethyst Sovereign" },
	}),
	GEODE_BASTION = s({
		Name = "Geode Bastion",
		HomeTier = 3,
		Role = "Tank",
		Affinity = "Crystal",
		Plan = "Golem",
		Size = 1.3,
		Palette = {
			Primary = { 96, 92, 110 },
			Secondary = { 60, 90, 190 },
			Accent = { 255, 180, 90 },
			Eye = { 255, 200, 120 },
		},
		Motif = "Heavy biped with a layered mineral cuirass, shield forearms, cobalt crystal shoulder, warm core.",
		Moves = { "Strike", "ShellBash", "Fortify", "Taunt" },
		Battle = { Hp = 5, Atk = 0, Def = 0, Spd = -5 },
		Production = 1.0,
		StageNames = { "Geode Bastion", "Geode Citadel", "Mountain Heart" },
	}),
	AURALUME = s({
		Name = "Auralume",
		HomeTier = 3,
		Role = "Healer",
		Affinity = "Crystal",
		Plan = "Floater",
		Size = 1.1,
		Palette = {
			Primary = { 210, 196, 236 },
			Secondary = { 160, 190, 255 },
			Accent = { 200, 230, 255 },
			Eye = { 60, 40, 110 },
		},
		Motif = "Floating feathered ray, layered glassy fins, luminous pale lilac face, long delicate tail.",
		Moves = { "Strike", "MendPulse", "Soothe", "Guard" },
		Battle = { Hp = 0, Atk = -5, Def = 5, Spd = 0 },
		Production = 1.1,
		StageNames = { "Auralume", "Aurawing", "Halo Choir" },
	}),
	SPECTRAL_LANCE = s({
		Name = "Spectral Lance",
		HomeTier = 3,
		Role = "Attacker",
		Affinity = "Flux",
		Plan = "Quadruped",
		Size = 1.1,
		Palette = {
			Primary = { 30, 44, 90 },
			Secondary = { 70, 110, 200 },
			Accent = { 120, 210, 255 },
			Eye = { 220, 250, 255 },
		},
		Motif = "Slender archerfish-like quadruped, sharp dorsal crest, fin stabilizers, navy/sapphire plates.",
		Moves = { "Strike", "LanceBeam", "PinningShot", "Guard" },
		Battle = { Hp = -5, Atk = 5, Def = -5, Spd = 5 },
		Production = 0.95,
		StageNames = { "Spectral Lance", "Spectral Harpoon", "Sapphire Trident" },
	}),
	ECHO_LYNX = s({
		Name = "Echo Lynx",
		HomeTier = 3,
		Role = "Scout",
		Affinity = "Bio",
		Plan = "Quadruped",
		Size = 1.05,
		Palette = {
			Primary = { 56, 50, 96 },
			Secondary = { 220, 220, 236 },
			Accent = { 80, 230, 255 },
			Eye = { 120, 255, 255 },
		},
		Motif = "Angular cat-like cave hunter, oversized echolocation ears, pale markings, segmented tail.",
		Moves = { "Strike", "QuickDash", "Scan", "Guard" },
		Battle = { Hp = 0, Atk = 0, Def = -5, Spd = 5 },
		Production = 1.0,
		StageNames = { "Echo Lynx", "Echo Stalker", "Resonance Prowler" },
	}),
	CHORUS_NODE = s({
		Name = "Chorus Node",
		HomeTier = 3,
		Role = "Support",
		Affinity = "Crystal",
		Plan = "Tripod",
		Size = 1.15,
		Palette = {
			Primary = { 226, 222, 214 },
			Secondary = { 120, 100, 150 },
			Accent = { 190, 120, 255 },
			Eye = { 190, 120, 255 },
		},
		Motif = "Tripod organism with a cluster of faceted resonators on its back, asymmetric arms, violet waves.",
		Moves = { "Strike", "Overclock", "Resonate", "Guard" },
		Battle = { Hp = 0, Atk = 0, Def = 5, Spd = -5 },
		Production = 1.1,
		StageNames = { "Chorus Node", "Chorus Spire", "Grand Resonator" },
	}),
	-- TIER 4: Forbidden Summit ---------------------------------------------------------------------
	STORMREND = s({
		Name = "Stormrend",
		HomeTier = 4,
		Role = "Attacker",
		Affinity = "Flux",
		Plan = "Drake",
		Size = 1.35,
		Palette = {
			Primary = { 40, 48, 64 },
			Secondary = { 150, 170, 190 },
			Accent = { 80, 170, 255 },
			Eye = { 160, 220, 255 },
		},
		Motif = "Winged drake predator on four legs, split crown, blade-shaped pinions, frost-dark plates.",
		Moves = { "Strike", "StormDive", "Overcharge", "Guard" },
		Battle = { Hp = 0, Atk = 5, Def = -5, Spd = 0 },
		Production = 0.95,
		StageNames = { "Stormrend", "Stormlord", "Tempest Regent" },
	}),
	AEGIS_COLOSSUS = s({
		Name = "Aegis Colossus",
		HomeTier = 4,
		Role = "Tank",
		Affinity = "Alloy",
		Plan = "Hexapod",
		Size = 1.45,
		Palette = {
			Primary = { 200, 192, 176 },
			Secondary = { 92, 86, 82 },
			Accent = { 255, 176, 60 },
			Eye = { 255, 200, 90 },
		},
		Motif = "Massive six-limbed stance, enormous shielded head, interlocking ceramic plates, amber seams.",
		Moves = { "Strike", "ShellBash", "Fortify", "Taunt" },
		Battle = { Hp = 5, Atk = -5, Def = 5, Spd = -5 },
		Production = 1.0,
		StageNames = { "Aegis Colossus", "Aegis Titan", "Bulwark Eternal" },
	}),
	SERAPH_CURRENT = s({
		Name = "Seraph Current",
		HomeTier = 4,
		Role = "Healer",
		Affinity = "Bio",
		Plan = "Floater",
		Size = 1.3,
		Palette = {
			Primary = { 236, 228, 210 },
			Secondary = { 110, 160, 220 },
			Accent = { 255, 210, 120 },
			Eye = { 255, 170, 50 },
		},
		Motif = "Floating multi-fin leviathan juvenile, curved ivory fins, oval amber eye, gold-blue core.",
		Moves = { "Strike", "MendPulse", "Purify", "Guard" },
		Battle = { Hp = 5, Atk = -5, Def = 0, Spd = 0 },
		Production = 1.15,
		StageNames = { "Seraph Current", "Seraph Tide", "Celestine Leviathan" },
	}),
	APEX_RAPTOR = s({
		Name = "Apex Raptor",
		HomeTier = 4,
		Role = "Attacker",
		Affinity = "Crystal",
		Plan = "Bird",
		Size = 1.2,
		Palette = {
			Primary = { 58, 52, 74 },
			Secondary = { 120, 100, 150 },
			Accent = { 210, 120, 255 },
			Eye = { 255, 230, 140 },
		},
		Motif = "Sleek two-legged bio-engineered bird-organism, split wing crests, graphite-violet armor.",
		Moves = { "Strike", "LanceBeam", "PinningShot", "Guard" },
		Battle = { Hp = -5, Atk = 5, Def = 0, Spd = 0 },
		Production = 0.95,
		StageNames = { "Apex Raptor", "Apex Harrier", "Zenith Talon" },
	}),
	GLACIER_SHADE = s({
		Name = "Glacier Shade",
		HomeTier = 4,
		Role = "Scout",
		Affinity = "Crystal",
		Plan = "Quadruped",
		Size = 1.25,
		Palette = {
			Primary = { 36, 88, 96 },
			Secondary = { 236, 244, 248 },
			Accent = { 170, 240, 255 },
			Eye = { 200, 255, 255 },
		},
		Motif = "Four-legged winter stalker, translucent fin ridge, long segmented limbs, white storm markings.",
		Moves = { "Strike", "QuickDash", "Scan", "Guard" },
		Battle = { Hp = 0, Atk = 0, Def = -5, Spd = 5 },
		Production = 1.0,
		StageNames = { "Glacier Shade", "Glacier Phantom", "Whiteout Sovereign" },
	}),
	OBSIDIAN_CHOIR = s({
		Name = "Obsidian Choir",
		HomeTier = 4,
		Role = "Support",
		Affinity = "Flux",
		Plan = "Orbiter",
		Size = 1.2,
		Palette = {
			Primary = { 44, 30, 60 },
			Secondary = { 90, 70, 120 },
			Accent = { 240, 240, 255 },
			Eye = { 240, 240, 255 },
		},
		Motif = "Hovering layered bio-tech creature with orbital fins and plated tendrils, white energy pattern.",
		Moves = { "Strike", "Overclock", "Disrupt", "Guard" },
		Battle = { Hp = 0, Atk = 0, Def = 0, Spd = 0 },
		Production = 1.1,
		StageNames = { "Obsidian Choir", "Obsidian Cantor", "Nocturne Engine" },
	}),
	-- EXILED (origin tag; hidden chambers, storyline, secret boss, eggs) -----------------------------
	NULLWING = s({
		Name = "Nullwing",
		HomeTier = 3,
		Role = "Support",
		Affinity = "Flux",
		Origin = "Exiled",
		Plan = "Nullwing",
		Size = 1.15,
		Palette = {
			Primary = { 22, 22, 30 },
			Secondary = { 70, 70, 90 },
			Accent = { 255, 255, 255 },
			Eye = { 255, 255, 255 },
		},
		Motif = "Two-winged void organism, fractured central crown, off-centre floating armor blades, ring motif.",
		Moves = { "Strike", "Overclock", "Disrupt", "Guard" },
		Battle = { Hp = -5, Atk = 0, Def = 0, Spd = 5 },
		Production = 1.2,
		StageNames = { "Nullwing", "Nullcrown", "Hollow Halo" },
	}),
	ARCHIVEX = s({
		Name = "Archivex",
		HomeTier = 2,
		Role = "Tank",
		Affinity = "Alloy",
		Origin = "Exiled",
		Plan = "Vault",
		Size = 1.3,
		Palette = {
			Primary = { 28, 34, 60 },
			Secondary = { 200, 160, 80 },
			Accent = { 255, 210, 110 },
			Eye = { 255, 220, 120 },
		},
		Motif = "Vault-like engineered quadruped, serrated shield panels, archive glyphs, midnight and antique gold.",
		Moves = { "Strike", "ShellBash", "Fortify", "Taunt" },
		Battle = { Hp = 5, Atk = -5, Def = 5, Spd = -5 },
		Production = 1.2,
		StageNames = { "Archivex", "Archivault", "Codex Monolith" },
	}),
	VEILRUNNER = s({
		Name = "Veilrunner",
		HomeTier = 1,
		Role = "Scout",
		Affinity = "Bio",
		Origin = "Exiled",
		Plan = "Veilrunner",
		Size = 1.15,
		Palette = {
			Primary = { 30, 34, 40 },
			Secondary = { 70, 80, 90 },
			Accent = { 60, 240, 255 },
			Eye = { 120, 255, 255 },
		},
		Motif = "Extra-long six-limbed stealth predator, twin-tail silhouette, cyan broken-stripe markings.",
		Moves = { "Strike", "QuickDash", "PinningShot", "Guard" },
		Battle = { Hp = -5, Atk = 5, Def = -5, Spd = 5 },
		Production = 1.2,
		StageNames = { "Veilrunner", "Veilstalker", "Umbral Sprinter" },
	}),
	ZERO_OFFSPRING = s({
		Name = "ZERO Offspring",
		HomeTier = 4,
		Role = "Attacker",
		Affinity = "Crystal",
		Origin = "Exiled",
		Plan = "Zero",
		Size = 1.25,
		Palette = {
			Primary = { 230, 230, 236 },
			Secondary = { 40, 40, 52 },
			Accent = { 255, 60, 120 },
			Eye = { 255, 80, 140 },
		},
		Motif = "Engineered apex juvenile, asymmetric horns, articulated tendrils, geometric segmented heart-core.",
		Moves = { "Strike", "PrismRend", "Overcharge", "Guard" },
		Battle = { Hp = 0, Atk = 5, Def = 0, Spd = -5 },
		Production = 1.25,
		StageNames = { "ZERO Offspring", "ZERO Ascendant", "ZERO Designate Prime" },
	}),
} :: { [string]: Species }

-- Fill derived fields so every entry is complete (Id, Origin default).
for id, def in SpeciesConfig.Species do
	def.Id = id
	def.Origin = def.Origin or "Standard"
end

-- Stable display / pool order per tier (normal species only). Exiled come from special sources.
SpeciesConfig.TierPools = {
	[1] = { "VOLTKIT", "PEBBLEHORN", "LUMIFIN", "NEEDLEWISP", "RIDGECRAWLER", "VINESHELL" },
	[2] = { "CINDERJAW", "SLAGBACK", "VAPORVEIL", "RUSTSPIKE", "COILFANG", "FLUXCARVER" },
	[3] = { "FACETCLAW", "GEODE_BASTION", "AURALUME", "SPECTRAL_LANCE", "ECHO_LYNX", "CHORUS_NODE" },
	[4] = { "STORMREND", "AEGIS_COLOSSUS", "SERAPH_CURRENT", "APEX_RAPTOR", "GLACIER_SHADE", "OBSIDIAN_CHOIR" },
} :: { [number]: { string } }
SpeciesConfig.ExiledPool = { "NULLWING", "ARCHIVEX", "VEILRUNNER", "ZERO_OFFSPRING" } :: { string }

-- Catalog order for the collection index.
SpeciesConfig.IndexOrder = {} :: { string }
for tier = 1, 4 do
	for _, id in SpeciesConfig.TierPools[tier] do
		table.insert(SpeciesConfig.IndexOrder, id)
	end
end
for _, id in SpeciesConfig.ExiledPool do
	table.insert(SpeciesConfig.IndexOrder, id)
end

-- Old (v0.1-v0.3) species names -> new species ids (save migration v4). Unknown names map by tier.
SpeciesConfig.LegacyNames = {
	["Sludge Rat"] = "RIDGECRAWLER",
	["Spore Toad"] = "LUMIFIN",
	["Moss Hound"] = "VOLTKIT",
	["Glowbug Swarm"] = "NEEDLEWISP",
	["Thornback Boar"] = "PEBBLEHORN",
	["Acid Newt"] = "LUMIFIN",
	["Fungal Stag"] = "VINESHELL",
	["Blight Owl"] = "NEEDLEWISP",
	["Rotwood Treant"] = "VINESHELL",
	["Prismatic Wisp"] = "LUMIFIN",
	["Glowcap Hopper"] = "VOLTKIT",
	["Tunnel Moth"] = "NEEDLEWISP",
	["Rustshell Beetle"] = "PEBBLEHORN",
	["Exiled Lumenwing"] = "NULLWING",
	["Exiled Gravemaw"] = "ARCHIVEX",
	["Exiled Shardback"] = "VEILRUNNER",
	["Exiled Hollow Seer"] = "ZERO_OFFSPRING",
	["Echo Wisp"] = "ECHO_LYNX",
	["Falls Drifter"] = "LUMIFIN",
} :: { [string]: string }

return SpeciesConfig
