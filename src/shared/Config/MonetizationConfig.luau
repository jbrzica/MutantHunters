--!strict
--[[
	MonetizationConfig
	==================
	Developer products and game passes. **Every Id is nil on purpose**: real ids only exist after
	the owners create the products in the Creator Dashboard (see STUDIO_SETUP.md). A product or pass
	without an Id is shown as "Not available" and can never be bought or granted.
	Never put a made-up id here.

	Rules (tested in tests/Monetization.spec.luau):
	  * nothing here bypasses level or boss gates, grants arena RP, or changes ranked battle stats
	  * boosts are deterministic: a fixed multiplier for a fixed time, extended (not stacked) by
	    buying again, and capped by MaxBoostSeconds
	  * boosts only multiply PvE earnings (BoostedCoinReasons / all XP); selling, refunds and lab
	    income are not boosted, so a boost cannot be turned into a wealth loop
	  * passes are convenience or cosmetic only
	  * no randomized paid items
]]

export type Product = {
	Id: number?, -- Creator Dashboard developer product id; nil = not configured (disabled)
	DisplayName: string,
	Description: string,
	Kind: "Boost",
	Boost: "Xp" | "Coins",
	Multiplier: number,
	Seconds: number,
}

export type Pass = {
	Id: number?, -- Creator Dashboard game pass id; nil = not configured (disabled)
	DisplayName: string,
	Description: string,
	Perk: string, -- what PlayerMetaService / the UI turns on (cosmetic / convenience)
}

local MonetizationConfig = {}

-- Master switch. Even when true, nothing can be bought until a real Id is filled in.
MonetizationConfig.Enabled = true

MonetizationConfig.MaxBoostSeconds = 6 * 3600 -- a boost can be extended up to 6 hours ahead

-- AddCoins reasons that a coin boost multiplies (earned by playing). The part before ":" is
-- matched, so "Quest:QT2_ContainmentReadings" counts as Quest.
MonetizationConfig.BoostedCoinReasons = { EnemyKill = true, Quest = true, Event = true } :: { [string]: boolean }

MonetizationConfig.Products = {
	XpBoost30 = {
		Id = nil,
		DisplayName = "Field Notes (2x XP, 30 min)",
		Description = "Double hunter XP for 30 minutes of real time.",
		Kind = "Boost",
		Boost = "Xp",
		Multiplier = 2,
		Seconds = 1800,
	},
	CoinBoost30 = {
		Id = nil,
		DisplayName = "Bounty Contract (1.5x coins, 30 min)",
		Description = "1.5x coins from creatures, quests and events for 30 minutes.",
		Kind = "Boost",
		Boost = "Coins",
		Multiplier = 1.5,
		Seconds = 1800,
	},
} :: { [string]: Product }

MonetizationConfig.Passes = {
	FieldAgent = {
		Id = nil,
		DisplayName = "Field Agent",
		Description = "A teal agent badge on your nameplate and HUD. Cosmetic only.",
		Perk = "AgentBadge",
	},
	LabDecor = {
		Id = nil,
		DisplayName = "Lab Decor Kit",
		Description = "Warm lights and banners in your laboratory. Cosmetic only.",
		Perk = "LabDecor",
	},
} :: { [string]: Pass }

-- Receipts older than this are pruned from saves (Roblox retries unprocessed receipts much sooner).
MonetizationConfig.ReceiptKeepSeconds = 60 * 24 * 3600

return MonetizationConfig
