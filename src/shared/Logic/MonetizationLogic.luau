--!strict
--[[
	MonetizationLogic (pure)
	========================
	Receipt bookkeeping and boost math for MonetizationService. No Roblox APIs.

	purchases = data.Purchases = { Receipts = { [purchaseId] = time }, Passes = { [key] = true },
	                               Boosts = { Xp = expiresAt, Coins = expiresAt } }
]]

local MonetizationLogic = {}

-- Product key for a Roblox product id, only for configured products (Id ~= nil).
function MonetizationLogic.productByRobloxId(products: { [string]: any }, robloxId: number): string?
	for key, product in products do
		if product.Id ~= nil and product.Id == robloxId then
			return key
		end
	end
	return nil
end

function MonetizationLogic.isConfigured(entry: any): boolean
	return entry ~= nil and type(entry.Id) == "number" and entry.Id > 0
end

-- True if this purchase id was already granted (idempotency: never grant twice).
function MonetizationLogic.alreadyGranted(purchases: any, purchaseId: string): boolean
	return purchases.Receipts[purchaseId] ~= nil
end

-- Seconds of boost left (0 when none).
function MonetizationLogic.boostRemaining(purchases: any, boost: string, now: number): number
	local untilTime = purchases.Boosts and purchases.Boosts[boost]
	if type(untilTime) ~= "number" then
		return 0
	end
	return math.max(0, untilTime - now)
end

-- Can another `seconds` be bought without passing the cap? (the shop refuses to prompt otherwise)
function MonetizationLogic.canExtend(
	purchases: any,
	boost: string,
	seconds: number,
	now: number,
	maxSeconds: number
): boolean
	return MonetizationLogic.boostRemaining(purchases, boost, now) + seconds <= maxSeconds
end

--[[
	Records the receipt and applies the product. Returns false (and changes nothing) when the
	purchase id was already granted. Boosts extend from max(now, current end), clamped to the cap.
]]
function MonetizationLogic.grant(
	purchases: any,
	product: any,
	purchaseId: string,
	now: number,
	maxSeconds: number
): boolean
	if MonetizationLogic.alreadyGranted(purchases, purchaseId) then
		return false
	end
	purchases.Receipts[purchaseId] = now
	if product.Kind == "Boost" then
		purchases.Boosts = purchases.Boosts or {}
		local start = math.max(now, purchases.Boosts[product.Boost] or 0)
		purchases.Boosts[product.Boost] = math.min(start + product.Seconds, now + maxSeconds)
	end
	return true
end

-- Multiplier currently active for a boost kind (1 when none).
function MonetizationLogic.multiplier(purchases: any, products: { [string]: any }, boost: string, now: number): number
	if MonetizationLogic.boostRemaining(purchases, boost, now) <= 0 then
		return 1
	end
	local best = 1
	for _, product in products do
		if product.Kind == "Boost" and product.Boost == boost then
			best = math.max(best, product.Multiplier)
		end
	end
	return best
end

-- Removes receipts older than keepSeconds. Returns how many were removed.
function MonetizationLogic.prune(purchases: any, now: number, keepSeconds: number): number
	local removed = 0
	for id, at in purchases.Receipts do
		if type(at) ~= "number" or now - at > keepSeconds then
			purchases.Receipts[id] = nil
			removed += 1
		end
	end
	return removed
end

return MonetizationLogic
