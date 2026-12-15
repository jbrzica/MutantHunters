--!strict
--[[
	ProgressionService
	==================
	XP, levels, boss completion and tier access.

	  ProgressionService:AddXp(player, amount, source)
	  ProgressionService:MarkBossDefeated(player, bossKey)
	  ProgressionService:CanEnterTier(player, tier) -> (boolean, reason)
	  ProgressionService.LevelChanged -> Signal(player, newLevel, oldLevel)

	Tier access is enforced on the server: a player found inside a tier zone they haven't unlocked
	is sent back to the hub. (Only Tier 1 exists in the prototype; the check is ready for Tier 2+.)
	Unlocking tier N needs BOTH the tier's level (11 / 21 / 31) AND the previous tier's final boss.
	Premium purchases must never call MarkBossDefeated or skip CanEnterTier.

	v0.2: 40 levels in 4 tier bands (ProgressionConfig.Bands). XP gains are multiplied by the Scholar
	enchantment. data.Progression.HighestTierUnlocked remembers which tier unlocks were announced,
	so each "Tier X unlocked!" message is shown only once.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Signal = require(Shared.Util.Signal)
local Validate = require(Shared.Util.Validate)
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local BiomeConfig = require(Shared.Config.BiomeConfig)
local PvPConfig = require(Shared.Config.PvPConfig)
local CombatConfig = require(Shared.Config.CombatConfig)
local ProgressionMath = require(Shared.Logic.ProgressionMath)

local Loadout = require(script.Parent.Parent.Util.Loadout)

local PlayerDataService = require(script.Parent.PlayerDataService)
local RemoteService = require(script.Parent.RemoteService)
local MapService = require(script.Parent.MapService)
local ZoneService = require(script.Parent.ZoneService)
local Leaderstats = require(script.Parent.Parent.Util.Leaderstats)

local ProgressionService = {}

ProgressionService.LevelChanged = Signal.new()

local function refresh(player: Player, data: any)
	Leaderstats.set(player, "Level", data.Level)
	player:SetAttribute("Level", data.Level)
	player:SetAttribute("Tier", ProgressionMath.tierForLevel(data.Level, ProgressionConfig))
end

-- Announces newly unlocked tiers (level + boss) once, and remembers it in saved data.
local function checkTierUnlocks(player: Player, data: any)
	local highest = ProgressionMath.highestUnlockedTier(data.Level, data.DefeatedBosses, BiomeConfig)
	local known = data.Progression.HighestTierUnlocked or 1
	if highest > known then
		data.Progression.HighestTierUnlocked = highest
		PlayerDataService:MarkDirty(player)
		local info = BiomeConfig.Tiers[highest]
		local name = if info then info.Name else ("Tier " .. highest)
		local suffix = if info and info.Implemented then "" else " (coming in a future update)"
		RemoteService:Notify(player, string.format("TIER %d UNLOCKED: %s%s!", highest, name, suffix), "Success")
	end
end

function ProgressionService:Start()
	PlayerDataService.PlayerReady:Connect(function(player: Player, data: any)
		refresh(player, data)
		checkTierUnlocks(player, data)
	end)
	ZoneService.ZoneChanged:Connect(function(player: Player, zone: any)
		if zone.Tier then
			local allowed, reason = ProgressionService:CanEnterTier(player, zone.Tier)
			if not allowed then
				local character = player.Character
				if character then
					character:PivotTo(CFrame.new(MapService:GetRefs().HubGatePosition))
				end
				RemoteService:Notify(player, "This area is locked (" .. reason .. ").", "Warning")
			end
		end
	end)
end

function ProgressionService:GetLevel(player: Player): number
	local data = PlayerDataService:GetData(player)
	return if data then data.Level else 1
end

function ProgressionService:AddXp(player: Player, amount: number, source: string)
	local data = PlayerDataService:GetData(player)
	if not data or not Validate.finiteNumber(amount) or amount <= 0 then
		return
	end
	local oldLevel = data.Level
	local boosted = amount * (1 + Loadout.bonuses(data).XpGain) -- Scholar enchantment
	local newLevel, newXp, gained = ProgressionMath.addXp(data.Level, data.Xp, boosted, ProgressionConfig)
	data.Level = newLevel
	data.Xp = newXp
	PlayerDataService:MarkDirty(player)
	if gained > 0 then
		refresh(player, data)
		RemoteService:Notify(
			player,
			string.format(
				"LEVEL UP! You are now level %d (+%d max health)",
				newLevel,
				gained * CombatConfig.HealthPerLevel
			),
			"Success"
		)
		if oldLevel < PvPConfig.MinLevel and newLevel >= PvPConfig.MinLevel then
			RemoteService:Notify(
				player,
				"PvP unlocked: you can now fight (and be attacked by) other capsule hunters.",
				"Warning"
			)
		end
		ProgressionService.LevelChanged:Fire(player, newLevel, oldLevel)
		checkTierUnlocks(player, data)
	end
end

function ProgressionService:MarkBossDefeated(player: Player, bossKey: string)
	local data = PlayerDataService:GetData(player)
	if not data then
		return
	end
	if not data.DefeatedBosses[bossKey] then
		data.DefeatedBosses[bossKey] = true
		PlayerDataService:MarkDirty(player)
		checkTierUnlocks(player, data)
		for tier, info in BiomeConfig.Tiers do
			if info.RequiredBossKey == bossKey then
				RemoteService:Notify(
					player,
					string.format(
						"Boss defeated! %s requirement complete (also needs level %d).",
						info.Name,
						info.MinLevel
					),
					"Success"
				)
			end
		end
	end
end

function ProgressionService:CanEnterTier(player: Player, tier: number): (boolean, string)
	local data = PlayerDataService:GetData(player)
	if not data then
		return false, "Loading"
	end
	if tier == 1 then
		return true, "Ok"
	end
	return ProgressionMath.canEnterTier(tier, data.Level, data.DefeatedBosses, BiomeConfig)
end

return ProgressionService
