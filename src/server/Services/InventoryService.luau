--!strict
--[[
	InventoryService
	================
	Equipment shop, armor, weapon upgrades, consumables and loot.

	LOADOUT LOCKING (anti equipment-switching exploit)
	  Armor can only be equipped inside a safe zone AND while not in combat. Combat rating is taken
	  when you leave the safe zone, so you can't look weak to get a "fair" fight and then switch
	  to strong gear.

	ENCHANTMENTS (v0.2): the Haggler bonus raises loot sell value, the Medic bonus raises healing
	from consumables. Both are read from the EQUIPPED backpack only (Util/Loadout).

	All prices come from config on the server. Shop actions require standing near the shop
	counter in the hub (distance checked on the server).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatConfig = require(Shared.Config.CombatConfig)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local GameConfig = require(Shared.Config.GameConfig)
local EconomyMath = require(Shared.Logic.EconomyMath)
local Validate = require(Shared.Util.Validate)
local Format = require(Shared.Util.Format)

local Loadout = require(script.Parent.Parent.Util.Loadout)
local PlayerDataService = require(script.Parent.PlayerDataService)
local RemoteService = require(script.Parent.RemoteService)
local MapService = require(script.Parent.MapService)
local ZoneService = require(script.Parent.ZoneService)
local EconomyService = require(script.Parent.EconomyService)
local CombatStateService = require(script.Parent.CombatStateService)
local CombatService = require(script.Parent.CombatService)

local InventoryService = {}

local consumableCooldowns: { [Player]: { [string]: number } } = {}
local activeRegen: { [Player]: thread } = {}

local function getRoot(player: Player): (Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return humanoid, root
	end
	return nil, nil
end

local function isNear(player: Player, station: BasePart): boolean
	local _, root = getRoot(player)
	if not root then
		return false
	end
	return ZoneService:IsInSafeZone(player)
		and (root.Position - station.Position).Magnitude
			<= GameConfig.StationDistance + GameConfig.DistanceTolerance
end

local function requireShop(player: Player): boolean
	if not isNear(player, MapService:GetRefs().ShopCounter) then
		RemoteService:Notify(player, "Visit the Equipment Shop in the hub to do that.", "Warning")
		return false
	end
	return true
end

function InventoryService:AddLoot(player: Player, itemId: string, amount: number)
	local data = PlayerDataService:GetData(player)
	local info = EconomyConfig.LootItems[itemId]
	if not data or not info or not Validate.finiteNumber(amount) or amount <= 0 then
		return
	end
	local current = data.Inventory.Loot[itemId] or 0
	data.Inventory.Loot[itemId] = math.min(info.MaxStack, current + math.floor(amount))
	PlayerDataService:MarkDirty(player)
end

local function buyItem(player: Player, itemId: any)
	local data = PlayerDataService:GetData(player)
	if not data or not Validate.id(itemId) or not requireShop(player) then
		return
	end
	local armor = CombatConfig.Armor[itemId]
	local consumable = CombatConfig.Consumables[itemId]
	if armor and itemId ~= "None" then
		if data.Equipment.OwnedArmor[itemId] then
			RemoteService:Notify(player, "You already own this armor.", "Info")
			return
		end
		if data.Level < armor.MinLevel then
			RemoteService:Notify(player, string.format("Requires level %d.", armor.MinLevel), "Warning")
			return
		end
		if not EconomyService:TrySpend(player, armor.Cost, "BuyArmor") then
			RemoteService:Notify(player, "Not enough coins.", "Error")
			return
		end
		data.Equipment.OwnedArmor[itemId] = true
		RemoteService:Notify(player, "Bought " .. armor.DisplayName .. "! Equip it from the shop.", "Success")
	elseif consumable then
		local count = data.Inventory.Consumables[itemId] or 0
		if count >= consumable.MaxStack then
			RemoteService:Notify(player, "You can't carry more of these.", "Info")
			return
		end
		if not EconomyService:TrySpend(player, consumable.Cost, "BuyConsumable") then
			RemoteService:Notify(player, "Not enough coins.", "Error")
			return
		end
		data.Inventory.Consumables[itemId] = count + 1
	else
		RemoteService:Reject(player, "BuyItem", "unknown item")
		return
	end
	PlayerDataService:MarkDirty(player)
end

local function equipArmor(player: Player, armorId: any)
	local data = PlayerDataService:GetData(player)
	if not data or not Validate.key(armorId, CombatConfig.Armor) then
		return
	end
	if not data.Equipment.OwnedArmor[armorId] then
		RemoteService:Reject(player, "EquipArmor", "not owned")
		return
	end
	if not ZoneService:IsInSafeZone(player) or CombatStateService:IsInCombat(player) then
		RemoteService:Notify(player, "Loadout locked: change armor in a safe zone when out of combat.", "Warning")
		return
	end
	data.Equipment.EquippedArmor = armorId
	CombatService:RefreshMaxHealth(player, false)
	PlayerDataService:MarkDirty(player)
	RemoteService:Notify(player, "Equipped " .. CombatConfig.Armor[armorId].DisplayName .. ".", "Success")
end

local function upgradeWeapon(player: Player, weaponId: any)
	local data = PlayerDataService:GetData(player)
	if not data or not Validate.key(weaponId, CombatConfig.Weapons) or not requireShop(player) then
		return
	end
	local level = data.Equipment.WeaponLevels[weaponId]
	if not level then
		RemoteService:Reject(player, "UpgradeWeapon", "not owned")
		return
	end
	local weapon = CombatConfig.Weapons[weaponId]
	local cost = EconomyMath.weaponUpgradeCost(weapon, level)
	if not cost then
		RemoteService:Notify(player, "Already max level.", "Info")
		return
	end
	if not EconomyService:TrySpend(player, cost, "UpgradeWeapon") then
		RemoteService:Notify(player, "Not enough coins (" .. Format.abbreviate(cost) .. " needed).", "Error")
		return
	end
	data.Equipment.WeaponLevels[weaponId] = level + 1
	PlayerDataService:MarkDirty(player)
	RemoteService:Notify(player, string.format("%s upgraded to level %d!", weapon.DisplayName, level + 1), "Success")
end

local function useConsumable(player: Player, itemId: any)
	local data = PlayerDataService:GetData(player)
	if not data or not Validate.key(itemId, CombatConfig.Consumables) then
		return
	end
	local info = CombatConfig.Consumables[itemId]
	local humanoid = getRoot(player)
	if not humanoid then
		return
	end
	local count = data.Inventory.Consumables[itemId] or 0
	if count <= 0 then
		RemoteService:Notify(player, "You have no " .. info.DisplayName .. ". Buy more at the shop.", "Info")
		return
	end
	local cooldowns = consumableCooldowns[player]
	if not cooldowns then
		cooldowns = {}
		consumableCooldowns[player] = cooldowns
	end
	local t = os.clock()
	if t < (cooldowns[itemId] or 0) then
		RemoteService:Notify(
			player,
			string.format("%s ready in %d s.", info.DisplayName, math.ceil(cooldowns[itemId] - t)),
			"Info"
		)
		return
	end
	if humanoid.Health >= humanoid.MaxHealth then
		RemoteService:Notify(player, "You are already at full health.", "Info")
		return
	end
	data.Inventory.Consumables[itemId] = count - 1
	cooldowns[itemId] = t + info.Cooldown
	PlayerDataService:MarkDirty(player)
	local healMultiplier = 1 + Loadout.bonuses(data).Healing -- Medic enchantment
	if info.InstantHeal > 0 then
		humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + info.InstantHeal * healMultiplier)
	end
	if info.HealPerSecond > 0 and info.HealDuration > 0 then
		local old = activeRegen[player]
		if old then
			pcall(task.cancel, old)
		end
		activeRegen[player] = task.spawn(function()
			for _ = 1, info.HealDuration do
				task.wait(1)
				if humanoid.Health <= 0 or humanoid.Parent == nil then
					break
				end
				humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + info.HealPerSecond * healMultiplier)
			end
			activeRegen[player] = nil
		end)
	end
end

local function sellLoot(player: Player)
	local data = PlayerDataService:GetData(player)
	if not data then
		return
	end
	if not isNear(player, MapService:GetRefs().SellCounter) then
		RemoteService:Reject(player, "SellLoot", "too far")
		return
	end
	local baseValue = EconomyMath.lootValue(data.Inventory.Loot, EconomyConfig.LootItems)
	-- Haggler enchantment: +X% sell value (rounded down so coins stay whole numbers)
	local value = math.floor(baseValue * (1 + Loadout.bonuses(data).LootValue))
	if value <= 0 then
		RemoteService:Notify(player, "You have no loot to sell. Defeat enemies to collect loot.", "Info")
		return
	end
	-- Clear first, then pay (no yield in between).
	table.clear(data.Inventory.Loot)
	EconomyService:AddCoins(player, value, "SellLoot")
	PlayerDataService:MarkDirty(player)
	RemoteService:Notify(player, "Sold loot for " .. Format.abbreviate(value) .. " coins.", "Success")
end

function InventoryService:Start()
	RemoteService:OnEvent("BuyItem", buyItem)
	RemoteService:OnEvent("EquipArmor", equipArmor)
	RemoteService:OnEvent("UpgradeWeapon", upgradeWeapon)
	RemoteService:OnEvent("UseConsumable", useConsumable)
	MapService:GetRefs().SellPrompt.Triggered:Connect(sellLoot)
	PlayerDataService.PlayerLeaving:Connect(function(player: Player)
		consumableCooldowns[player] = nil
		local regen = activeRegen[player]
		if regen then
			pcall(task.cancel, regen)
			activeRegen[player] = nil
		end
	end)
end

return InventoryService
