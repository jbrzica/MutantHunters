--!strict
--[[
	LabLogic (pure logic)
	=====================
	Laboratory upgrade level helpers. The saved level is data.Lab.UpgradeLevel (1..LabConfig.MaxLevel).
	Upgrades are prepared but not sold yet (LabConfig.UpgradesEnabled = false).
]]

local LabLogic = {}

function LabLogic.getLevel(data: any, labConfig: any): number
	local lab = data.Lab
	local level = if type(lab) == "table" then tonumber(lab.UpgradeLevel) else nil
	if not level or level ~= level then
		return 1
	end
	return math.clamp(math.floor(level), 1, labConfig.MaxLevel)
end

-- Limits for the player's current lab level (capsule storage, pedestals, scientist slots, space).
function LabLogic.getLimits(data: any, labConfig: any): any
	return labConfig.Levels[LabLogic.getLevel(data, labConfig)]
end

--[[
	Could the player upgrade to the next level? (For the future upgrade shop.)
	Reasons: "Disabled" | "MaxLevel" | "Level" | "Boss" | "Coins"
]]
function LabLogic.canUpgrade(data: any, labConfig: any): (boolean, string)
	if not labConfig.UpgradesEnabled then
		return false, "Disabled"
	end
	local current = LabLogic.getLevel(data, labConfig)
	if current >= labConfig.MaxLevel then
		return false, "MaxLevel"
	end
	local nextInfo = labConfig.Levels[current + 1]
	local req = nextInfo.Requirements
	if (data.Level or 1) < req.MinLevel then
		return false, "Level"
	end
	if req.BossKey and not (data.DefeatedBosses and data.DefeatedBosses[req.BossKey]) then
		return false, "Boss"
	end
	if (data.Coins or 0) < (nextInfo.UpgradeCost or 0) then
		return false, "Coins"
	end
	return true, "Ok"
end

--[[
	Lab allocation (v0.3, 16 labs): the lowest free lab index, or nil when every lab is taken.
	isTaken(index) says whether a lab has an owner. BaseService calls this and claims the lab in the
	same step (no yields), so two joining players can never get the same lab.
]]
function LabLogic.pickFreeLab(labCount: number, isTaken: (number) -> boolean): number?
	for index = 1, labCount do
		if not isTaken(index) then
			return index
		end
	end
	return nil
end

return LabLogic
