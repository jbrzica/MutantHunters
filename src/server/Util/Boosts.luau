--!strict
--[[
	Boosts
	======
	Temporary PvE buffs from consumables (CombatConfig.Consumables with a Boost field):
	  Damage  - weapon damage +BoostAmount (Adrenal Shot)
	  Defense - extra damage reduction +BoostAmount (Shell Tonic), still capped by MaxDamageReduction

	Stored as server-set attributes on the Player (Boost<Kind>Amount, Boost<Kind>Until in server time)
	so the HUD can show a timer. Clients can't change a server attribute, so this is safe. Boosts are
	not saved: they end on leave. The arena never reads them (normalized stats).
]]

local Boosts = {}

function Boosts.apply(player: Player, kind: string, amount: number, seconds: number)
	player:SetAttribute("Boost" .. kind .. "Amount", amount)
	player:SetAttribute("Boost" .. kind .. "Until", workspace:GetServerTimeNow() + seconds)
end

-- Current bonus for a kind (0 when none or expired).
function Boosts.get(player: Player, kind: string): number
	local untilTime = player:GetAttribute("Boost" .. kind .. "Until")
	local amount = player:GetAttribute("Boost" .. kind .. "Amount")
	if type(untilTime) ~= "number" or type(amount) ~= "number" then
		return 0
	end
	if workspace:GetServerTimeNow() >= untilTime then
		return 0
	end
	return math.clamp(amount, 0, 0.5)
end

return Boosts
