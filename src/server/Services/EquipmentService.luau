--!strict
--[[
	EquipmentService
	================
	Backpacks, capsule carriers, the mutant team and enchantments.

	BACKPACKS (final design: the ACTIVE MUTANT LOADOUT)
	  - Permanent items. Every player owns the starter backpack (1 slot). Capacity = how many owned
	    mutants can be in the PvE combat team (TeamLogic). Max 10. A smaller backpack moves the
	    extra team members back to storage (never deletes them).
	  - Bought with coins at the Equipment Shop in the hub. Level + boss requirements come from
	    EquipmentConfig and are checked by BackpackLogic.meetsRequirements, which every future
	    acquisition path (rewards, Robux) must use too, so nothing can skip progression gates.
	  - Equipping: only in a safe zone and never while in combat.

	CAPSULE CARRIERS (v4)
	  - Separate permanent items (CarrierLogic). Capacity = capsules carried at once. Same purchase
	    gates as backpacks. Never switch to a carrier smaller than what you carry now.

	TEAM ("SetTeam" remote): the client sends a list of mutant ids; TeamLogic validates ownership,
	duplicates, capacity, lab assignment, safe zone and combat state, then applies it at once.

	ENCHANTMENTS
	  - Separate items in data.Enchantments. Each backpack has 1 enchantment slot (separate from its
	    capsule capacity). Only the EQUIPPED backpack's enchantments are active.
	  - Applying moves the item (one field changes: AppliedTo), so it can never exist twice.
	  - Same lock as equipping: safe zone, out of combat.
	  - Dropped by enemies and bosses (EnemyService calls RollEnchantDrop). If the inventory is full
	    the drop turns into coins instead.
	  - Robux purchases are prepared in EnchantmentConfig but switched OFF. Nothing here sells them.

	SECURITY: the client only sends ids. Every handler validates types, data loaded, ownership,
	zone and combat state, and makes the change without yielding (no dupes, no half states).

	Signals: LoadoutChanged(player) - fired after the equipped backpack or its enchantments change.
	Other services (CombatService, CapsuleService) listen to refresh health / speed / capacity.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local EquipmentConfig = require(Shared.Config.EquipmentConfig)
local EnchantmentConfig = require(Shared.Config.EnchantmentConfig)
local CombatConfig = require(Shared.Config.CombatConfig)
local GameConfig = require(Shared.Config.GameConfig)
local BackpackLogic = require(Shared.Logic.BackpackLogic)
local CarrierLogic = require(Shared.Logic.CarrierLogic)
local TeamLogic = require(Shared.Logic.TeamLogic)
local EnchantLogic = require(Shared.Logic.EnchantLogic)
local CombatMath = require(Shared.Logic.CombatMath)
local Signal = require(Shared.Util.Signal)
local Validate = require(Shared.Util.Validate)
local Format = require(Shared.Util.Format)

local Loadout = require(script.Parent.Parent.Util.Loadout)
local PlayerDataService = require(script.Parent.PlayerDataService)
local RemoteService = require(script.Parent.RemoteService)
local MapService = require(script.Parent.MapService)
local ZoneService = require(script.Parent.ZoneService)
local EconomyService = require(script.Parent.EconomyService)
local CombatStateService = require(script.Parent.CombatStateService)

local EquipmentService = {}

EquipmentService.LoadoutChanged = Signal.new()

local rng = Random.new()

-- Player-facing messages for the reason codes returned by the pure logic modules.
local BUY_MESSAGES = {
	Unknown = "That backpack doesn't exist.",
	AlreadyOwned = "You already own this backpack.",
	Level = "Requires level %d.",
	Boss = "Defeat the tier boss first.",
	Coins = "Not enough coins.",
}
local EQUIP_MESSAGES: { [string]: string } = {
	Unknown = "That backpack doesn't exist.",
	NotOwned = "You don't own this backpack.",
	AlreadyEquipped = "Already equipped.",
	NotSafeZone = "Change backpacks in a safe zone.",
	InCombat = "You can't change gear while in combat.",
	TooSmall = "Too small for the capsules you carry.",
}
local ENCHANT_MESSAGES = {
	NoSuchEnchant = "You don't have that enchantment.",
	UnknownBackpack = "That backpack doesn't exist.",
	BackpackNotOwned = "You don't own that backpack.",
	Incompatible = "That enchantment doesn't fit there.",
	AlreadyApplied = "Already on that backpack.",
	NotApplied = "That enchantment isn't applied.",
	InCombat = "You can't change gear while in combat.",
	NotSafeZone = "Change enchantments in a safe zone.",
	SlotFull = "That backpack's enchantment slot is full. Remove the old one first.",
}

local function isNearShop(player: Player): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return false
	end
	if not ZoneService:IsInSafeZone(player) then
		return false
	end
	-- Any gear station counts (weapons/armor, backpacks, enchantments are separate stalls since v0.3).
	local limit = GameConfig.StationDistance + GameConfig.DistanceTolerance
	for _, counter in MapService:GetRefs().GearCounters do
		if (root.Position - counter.Position).Magnitude <= limit then
			return true
		end
	end
	return false
end

local function gearContext(player: Player): { InCombat: boolean, InSafeZone: boolean, CarriedCount: number }
	return {
		InCombat = CombatStateService:IsInCombat(player),
		InSafeZone = ZoneService:IsInSafeZone(player),
		CarriedCount = CombatStateService:GetCarriedCount(player),
	}
end

-- Backpacks no longer hold capsules, so carried capsules never block a backpack change.
local function backpackContext(player: Player): { InCombat: boolean, InSafeZone: boolean, CarriedCount: number }
	local context = gearContext(player)
	context.CarriedCount = 0
	return context
end

-- Sets WalkSpeed from base speed, the Swiftness enchantment and the carry slowdown.
function EquipmentService:ApplyMovement(player: Player)
	local data = PlayerDataService:GetData(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not data or not humanoid or humanoid.Health <= 0 then
		return
	end
	-- A fresh character or loadout change also calls this function. Preserve the rig's own jump settings.
	if RunService:IsStudio() and PlayerDataService:IsUsingMockStore() then
		if player:GetAttribute("SurveyMovement") == true then
			if humanoid:GetAttribute("SurveyOriginalPower") == nil then
				humanoid:SetAttribute("SurveyOriginalPower", humanoid.JumpPower)
				humanoid:SetAttribute("SurveyUsePower", humanoid.UseJumpPower)
			end
			humanoid.UseJumpPower = true
			humanoid.JumpPower = GameConfig.Debug.SurveyJumpPower
			humanoid.WalkSpeed = GameConfig.Debug.SurveySpeed
			return
		end
		local normal = humanoid:GetAttribute("SurveyOriginalPower")
		if type(normal) == "number" then
			humanoid.JumpPower = normal
			humanoid.UseJumpPower = humanoid:GetAttribute("SurveyUsePower") == true
			humanoid:SetAttribute("SurveyOriginalPower", nil)
			humanoid:SetAttribute("SurveyUsePower", nil)
		end
	end
	local armor = CombatMath.getArmor(data.Equipment.EquippedArmor, CombatConfig)
	humanoid.WalkSpeed = CombatMath.walkSpeed(
		CombatConfig.BaseWalkSpeed,
		Loadout.bonuses(data).MoveSpeed + (armor.MoveBonus or 0), -- light armor is faster, heavy slower
		CombatStateService:GetCarriedCount(player) > 0,
		GameConfig.CarryWalkSpeedMultiplier
	)
end

-- Capsule capacity (equipped carrier).
function EquipmentService:GetCapacity(player: Player): number
	local data = PlayerDataService:GetData(player)
	return if data then Loadout.capacity(data) else GameConfig.FallbackCarryCapacity
end

-- Mutant team slots (equipped backpack).
function EquipmentService:GetTeamCapacity(player: Player): number
	local data = PlayerDataService:GetData(player)
	return if data then Loadout.teamCapacity(data) else 1
end

function EquipmentService:GetTeam(player: Player): { string }
	local data = PlayerDataService:GetData(player)
	return if data then table.clone(data.Team) else {}
end

local function loadoutChanged(player: Player)
	local data = PlayerDataService:GetData(player)
	if data then
		-- a smaller backpack: the extra team members go back to storage (never deleted)
		TeamLogic.repair(data, Loadout.teamCapacity(data))
		player:SetAttribute("CarryCapacity", Loadout.capacity(data))
		player:SetAttribute("TeamCapacity", Loadout.teamCapacity(data))
		player:SetAttribute("TeamSize", #data.Team)
	end
	EquipmentService:ApplyMovement(player)
	PlayerDataService:MarkDirty(player)
	EquipmentService.LoadoutChanged:Fire(player)
end

---------------------------------------------------------------------------------------------------
-- Backpacks
---------------------------------------------------------------------------------------------------

local function buyBackpack(player: Player, backpackId: any)
	local data = PlayerDataService:GetData(player)
	if not data or not Validate.key(backpackId, EquipmentConfig.Backpacks) then
		return
	end
	if not isNearShop(player) then
		RemoteService:Notify(player, "Visit the Equipment Shop in the hub to buy backpacks.", "Warning")
		return
	end
	local info = EquipmentConfig.Backpacks[backpackId]
	local ok, reason = BackpackLogic.canBuy(data, backpackId, EquipmentConfig)
	if not ok then
		local message = BUY_MESSAGES[reason] or reason
		if reason == "Level" then
			message = string.format(message, info.Requirements.MinLevel)
		end
		RemoteService:Notify(player, message, if reason == "Coins" then "Error" else "Warning")
		return
	end
	-- No yields from the checks above to the ownership change below.
	if not EconomyService:TrySpend(player, info.Cost, "BuyBackpack") then
		RemoteService:Notify(player, BUY_MESSAGES.Coins, "Error")
		return
	end
	data.Equipment.OwnedBackpacks[backpackId] = true
	PlayerDataService:MarkDirty(player)
	RemoteService:Notify(
		player,
		string.format("Bought %s (%d slots)! Equip it in the Gear menu.", info.DisplayName, info.Capacity),
		"Success"
	)
end

local function equipBackpack(player: Player, backpackId: any)
	local data = PlayerDataService:GetData(player)
	if not data or not Validate.key(backpackId, EquipmentConfig.Backpacks) then
		return
	end
	local ok, reason = BackpackLogic.canEquip(data, backpackId, backpackContext(player), EquipmentConfig)
	if not ok then
		RemoteService:Notify(player, EQUIP_MESSAGES[reason] or reason, "Warning")
		return
	end
	data.Equipment.EquippedBackpack = backpackId
	loadoutChanged(player)
	local info = EquipmentConfig.Backpacks[backpackId]
	RemoteService:Notify(player, string.format("Equipped %s (%d slots).", info.DisplayName, info.Capacity), "Success")
end

---------------------------------------------------------------------------------------------------
-- Capsule carriers
---------------------------------------------------------------------------------------------------

local function buyCarrier(player: Player, carrierId: any)
	local data = PlayerDataService:GetData(player)
	if not data or not Validate.key(carrierId, EquipmentConfig.Carriers) then
		return
	end
	if not isNearShop(player) then
		RemoteService:Notify(player, "Visit the Equipment Shop in the hub to buy carriers.", "Warning")
		return
	end
	local info = EquipmentConfig.Carriers[carrierId]
	local ok, reason = CarrierLogic.canBuy(data, carrierId, EquipmentConfig)
	if not ok then
		local message = BUY_MESSAGES[reason] or reason
		if reason == "Level" then
			message = string.format(message, info.Requirements.MinLevel)
		end
		RemoteService:Notify(player, message, if reason == "Coins" then "Error" else "Warning")
		return
	end
	-- No yields from the checks above to the ownership change below.
	if not EconomyService:TrySpend(player, info.Cost, "BuyCarrier") then
		RemoteService:Notify(player, BUY_MESSAGES.Coins, "Error")
		return
	end
	data.Equipment.OwnedCarriers[carrierId] = true
	PlayerDataService:MarkDirty(player)
	RemoteService:Notify(
		player,
		string.format("Bought %s (%d capsule slots)! Equip it in the Gear menu.", info.DisplayName, info.Capacity),
		"Success"
	)
end

local function equipCarrier(player: Player, carrierId: any)
	local data = PlayerDataService:GetData(player)
	if not data or not Validate.key(carrierId, EquipmentConfig.Carriers) then
		return
	end
	local ok, reason = CarrierLogic.canEquip(data, carrierId, gearContext(player), EquipmentConfig)
	if not ok then
		local message = if reason == "TooSmall"
			then "Deposit your capsules first: that carrier has fewer slots."
			else (EQUIP_MESSAGES[reason] or reason)
		RemoteService:Notify(player, message, "Warning")
		return
	end
	data.Equipment.EquippedCarrier = carrierId
	loadoutChanged(player)
	local info = EquipmentConfig.Carriers[carrierId]
	RemoteService:Notify(player, string.format("Equipped %s (%d slots).", info.DisplayName, info.Capacity), "Success")
end

---------------------------------------------------------------------------------------------------
-- Mutant team (backpack loadout)
---------------------------------------------------------------------------------------------------

local TEAM_MESSAGES = {
	BadList = "That team list is not valid.",
	TooMany = "Your backpack has no free slot for that. Get a bigger backpack.",
	Duplicate = "A mutant can only be in the team once.",
	NotOwned = "You don't own that mutant.",
	InLab = "That mutant works in your lab. Unassign it first.",
	InCombat = "You can't change your team during combat.",
	NotSafeZone = "Change your team in your lab or the hub.",
}

local function setTeam(player: Player, ids: any)
	local data = PlayerDataService:GetData(player)
	if not data then
		return
	end
	local ok, reason = TeamLogic.setTeam(data, ids, Loadout.teamCapacity(data), gearContext(player))
	if not ok then
		RemoteService:Notify(player, TEAM_MESSAGES[reason] or reason, "Warning")
		return
	end
	loadoutChanged(player)
	RemoteService:Notify(
		player,
		string.format("Team saved (%d/%d).", #data.Team, Loadout.teamCapacity(data)),
		"Success"
	)
end

---------------------------------------------------------------------------------------------------
-- Enchantments
---------------------------------------------------------------------------------------------------

local function applyEnchantment(player: Player, enchantId: any, backpackId: any)
	local data = PlayerDataService:GetData(player)
	if not data or not Validate.id(enchantId) or not Validate.key(backpackId, EquipmentConfig.Backpacks) then
		return
	end
	local ok, reason =
		EnchantLogic.apply(data, enchantId, backpackId, gearContext(player), EnchantmentConfig, EquipmentConfig)
	if not ok then
		RemoteService:Notify(player, ENCHANT_MESSAGES[reason] or reason, "Warning")
		return
	end
	local item = data.Enchantments[enchantId]
	loadoutChanged(player)
	RemoteService:Notify(
		player,
		string.format(
			"%s applied to %s.",
			EnchantLogic.displayName(item.Type, item.Level, EnchantmentConfig),
			EquipmentConfig.Backpacks[backpackId].DisplayName
		),
		"Success"
	)
end

local function removeEnchantment(player: Player, enchantId: any)
	local data = PlayerDataService:GetData(player)
	if not data or not Validate.id(enchantId) then
		return
	end
	local ok, reason = EnchantLogic.remove(data, enchantId, gearContext(player))
	if not ok then
		RemoteService:Notify(player, ENCHANT_MESSAGES[reason] or reason, "Warning")
		return
	end
	loadoutChanged(player)
	RemoteService:Notify(player, "Enchantment removed. It stays in your inventory.", "Info")
end

--[[
	Gives a player a new enchantment (server rewards only: drops, future quests).
	If the enchantment inventory is full, pays EnchantmentConfig.OverflowCoins instead.
	Returns true if the player got something.
]]
function EquipmentService:GrantEnchantment(player: Player, typeId: string, level: number, source: string): boolean
	local data = PlayerDataService:GetData(player)
	if not data then
		return false
	end
	local item, reason = EnchantLogic.grant(data, typeId, level, function(): string
		return PlayerDataService:MakeId()
	end, os.time(), EnchantmentConfig, source)
	local name = EnchantLogic.displayName(typeId, level, EnchantmentConfig)
	if not item then
		if reason == "InventoryFull" then
			local coins = EnchantmentConfig.OverflowCoins[level] or 0
			EconomyService:AddCoins(player, coins, "EnchantOverflow")
			RemoteService:Notify(
				player,
				string.format("Enchantment bag full: %s sold for %s coins.", name, Format.abbreviate(coins)),
				"Info"
			)
			PlayerDataService:MarkDirty(player)
			return true
		end
		warn(string.format("[EquipmentService] could not grant %s %s: %s", typeId, tostring(level), reason))
		return false
	end
	data.Stats.EnchantmentsFound = (data.Stats.EnchantmentsFound or 0) + 1
	PlayerDataService:MarkDirty(player)
	RemoteService:Notify(
		player,
		string.format(
			"Enchantment found: %s (%s)! Apply it in the Gear menu.",
			name,
			EnchantLogic.effectText(typeId, level, EnchantmentConfig)
		),
		"Success"
	)
	return true
end

-- Rolls the drop table EnchantmentConfig.Drops[dropKey] (enemy id or boss key) for one player.
function EquipmentService:RollEnchantDrop(player: Player, dropKey: string)
	local typeId, level = EnchantLogic.rollDrop(EnchantmentConfig.Drops[dropKey], EnchantmentConfig, function(): number
		return rng:NextNumber()
	end)
	if typeId and level then
		EquipmentService:GrantEnchantment(player, typeId, level, "Drop:" .. dropKey)
	end
end

function EquipmentService:Start()
	RemoteService:OnEvent("BuyBackpack", buyBackpack)
	RemoteService:OnEvent("EquipBackpack", equipBackpack)
	RemoteService:OnEvent("BuyCarrier", buyCarrier)
	RemoteService:OnEvent("EquipCarrier", equipCarrier)
	RemoteService:OnEvent("SetTeam", setTeam)
	RemoteService:OnEvent("ApplyEnchantment", applyEnchantment)
	RemoteService:OnEvent("RemoveEnchantment", removeEnchantment)

	PlayerDataService.PlayerReady:Connect(function(player: Player, data: any)
		player:SetAttribute("CarryCapacity", Loadout.capacity(data))
		player:SetAttribute("TeamCapacity", Loadout.teamCapacity(data))
		player:SetAttribute("TeamSize", #data.Team)
	end)

	if EnchantmentConfig.RobuxPurchasesEnabled then
		-- Deliberately not implemented: premium enchantments must go through MarketplaceService
		-- ProcessReceipt with idempotent receipts and must still respect progression gates.
		warn("[EquipmentService] RobuxPurchasesEnabled is true but Robux enchantments are not implemented.")
	end
end

return EquipmentService
