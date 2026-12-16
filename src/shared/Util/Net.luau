--!strict
--[[
	Net
	===
	The list of every RemoteEvent in the game and a helper to get them.

	  ToServer events: the client asks the server to do something. The SERVER VALIDATES EVERYTHING.
	  ToClient events: the server tells the client something (UI updates, effects).

	The server creates the remotes (Net.createAll) inside ReplicatedStorage.Remotes.
	Clients get them with Net.get("Name"), which waits until the server has created them.

	To add a new remote: add its name to the right list below, then handle it with
	RemoteService:OnEvent("Name", handler) on the server.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = {}

Net.ToServer = {
	"DropCapsule", -- ()
	"ToggleLabDoor", -- ()
	"PlaceMutant", -- (mutantId: string, place: boolean)
	"SellMutant", -- (mutantId: string)
	"FavoriteMutant", -- (mutantId: string, favorite: boolean)
	"TrainMutant", -- (mutantId: string)
	"EvolveMutant", -- (mutantId: string)
	"UpgradeScientist", -- (scientistId: string)
	"HireScientist", -- ()
	"BuyItem", -- (itemId: string)
	"EquipArmor", -- (armorId: string)
	"EquipWeapon", -- (weaponId: string) puts an owned weapon in its slot (Melee / Ranged)
	"SellGear", -- (kind: "Weapon" | "Armor", itemId: string) sells unequipped, non-starter gear
	"UpgradeWeapon", -- (weaponId: string)
	"UseConsumable", -- (itemId: string)
	"Attack", -- (weaponId: string, aimDirection: Vector3)
	"BuyBackpack", -- (backpackId: string)
	"BuyCarrier", -- (carrierId: string)
	"EquipCarrier", -- (carrierId: string)
	"SetTeam", -- (mutantIds: { string }) backpack combat team
	"EquipBackpack", -- (backpackId: string)
	"ApplyEnchantment", -- (enchantmentId: string, backpackId: string)
	"RemoveEnchantment", -- (enchantmentId: string)
	"RequestSync", -- ()
	"QuestAction", -- (action: "Accept" | "Claim" | "Abandon", questId: string)
	"OpenEgg", -- (eggId: string)
	"ArenaQueue", -- (mode: "Ranked" | "Practice", team: { speciesId x3 })
	"ArenaCancel", -- ()
	"ArenaAction", -- (battleId: string, turn: number, kind: "Move" | "Switch" | "Pass", arg: string | number?)
	"ArenaForfeit", -- (battleId: string)
	"ArenaClaimTitles", -- ()
	"ArenaOpen", -- () asks for the current arena state (summary, queue state, live battle view)
	"SaveSettings", -- (settings: { [string]: boolean | number }) SettingsLogic.Schema keys only
	"TutorialAction", -- (action: "Skip" | "Restart")
	"BuyProduct", -- (productKey: string) shows the Roblox purchase prompt if the product is configured
	"BuyPass", -- (passKey: string) shows the Roblox game pass prompt if the pass is configured
	"DevMockPurchase", -- (productKey: string) STUDIO + mock data store only: labeled test purchase
	"DevCommand", -- (command: string, arg: string?) STUDIO + mock data store only (DevService)
}

Net.ToClient = {
	"DataSync", -- (snapshot: table)
	"Notify", -- (message: string, kind: "Info" | "Success" | "Warning" | "Error")
	"HitEffect", -- (from: Vector3, to: Vector3, weaponKind: string, hit: boolean)
	"Dialogue", -- (view: { NpcId, Name, Title, Lines, QuestId?, QuestName?, Summary?, Status? })
	"ArenaQueueStatus", -- (status: { State: "Idle" | "Searching" | "Matched", Mode?, Since?, Message? })
	"ArenaUpdate", -- (view: BattleLogic.view + Deadline, Mode, OpponentName, OpponentRank, RpDelta?)
}

local FOLDER_NAME = "Remotes"

-- SERVER ONLY: creates all remotes. Called once by RemoteService.
function Net.createAll(): Folder
	assert(RunService:IsServer(), "Net.createAll can only be called on the server")
	local folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME) :: Folder?
	if not folder then
		local newFolder = Instance.new("Folder")
		newFolder.Name = FOLDER_NAME
		newFolder.Parent = ReplicatedStorage
		folder = newFolder
	end
	assert(folder, "Remotes folder missing")
	for _, list in { Net.ToServer, Net.ToClient } do
		for _, name in list do
			if not folder:FindFirstChild(name) then
				local remote = Instance.new("RemoteEvent")
				remote.Name = name
				remote.Parent = folder
			end
		end
	end
	return folder
end

-- Returns a RemoteEvent by name (waits for it on the client).
function Net.get(name: string): RemoteEvent
	local folder = ReplicatedStorage:WaitForChild(FOLDER_NAME, 30)
	assert(folder, "Remotes folder was not created by the server")
	local remote = folder:WaitForChild(name, 30)
	assert(remote and remote:IsA("RemoteEvent"), "Unknown remote: " .. name)
	return remote
end

return Net
