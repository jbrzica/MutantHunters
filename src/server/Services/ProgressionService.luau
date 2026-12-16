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
	is pushed a few studs back out of it (v0.3; see ejectFromZone). Every route into a tier (main
	gate, alternative gate, cave exit) ends in the same zone check, so no route can skip it.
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
local CombatConfig = require(Shared.Config.CombatConfig)
local ProgressionMath = require(Shared.Logic.ProgressionMath)
local WorldLogic = require(Shared.Logic.WorldLogic)
local MonetizationConfig = require(Shared.Config.MonetizationConfig)
local MonetizationLogic = require(Shared.Logic.MonetizationLogic)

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

--[[
	A player stands in a tier zone they haven't unlocked. Push them just outside the zone box (a few
	studs, NOT back to the hub: a long teleport would be a free trip home). If that spot is also
	locked, fall back to the hub spawn; CapsuleService's anti-teleport check then drops anything they
	carry where they stood, so the fallback can't be used to extract capsules either.
]]
local function ejectFromZone(player: Player, zone: any, reason: string)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not root or not root:IsA("BasePart") then
		return
	end
	local p = root.Position
	local pushed = WorldLogic.pushOutside(zone, { p.X, p.Y, p.Z }, 6)
	local target = Vector3.new(pushed[1], pushed[2] + 3, pushed[3])
	local landing = ZoneService:GetZoneAt(target)
	local landingOk = landing.Tier == nil or (ProgressionService:CanEnterTier(player, landing.Tier))
	if not landingOk then
		target = MapService:GetRefs().HubSpawn.Position + Vector3.new(0, 4, 0)
	end
	character:PivotTo(CFrame.new(target))
	ZoneService:Refresh(player)
	RemoteService:Notify(player, WorldLogic.accessMessage(reason, zone.Tier, BiomeConfig), "Warning")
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
				ejectFromZone(player, zone, reason)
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
	-- paid XP boost (MonetizationConfig): more XP only; level and boss gates still apply
	boosted *= MonetizationLogic.multiplier(data.Purchases, MonetizationConfig.Products, "Xp", os.time())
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
