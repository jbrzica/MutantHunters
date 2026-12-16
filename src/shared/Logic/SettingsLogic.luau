--!strict
--[[
	SettingsLogic (pure)
	====================
	Applies a settings change sent by a client. Only known keys with the right type are accepted;
	numbers are clamped. Returns true when something changed. Unknown keys are ignored, so an old
	or modified client can never write arbitrary data into the save.
]]

local SettingsLogic = {}

-- key -> { Kind, Min?, Max? }. Keep in step with DataSchema.createDefault().Settings.
SettingsLogic.Schema = {
	ReducedMotion = { Kind = "boolean" },
	CameraShake = { Kind = "boolean" },
	DamageNumbers = { Kind = "boolean" },
	MusicVolume = { Kind = "number", Min = 0, Max = 1 },
	SfxVolume = { Kind = "number", Min = 0, Max = 1 },
} :: { [string]: { Kind: string, Min: number?, Max: number? } }

function SettingsLogic.apply(settings: { [string]: any }, incoming: any): boolean
	if type(incoming) ~= "table" then
		return false
	end
	local changed = false
	for key, rule in SettingsLogic.Schema do
		local value = incoming[key]
		if rule.Kind == "boolean" and type(value) == "boolean" then
			if settings[key] ~= value then
				settings[key] = value
				changed = true
			end
		elseif
			rule.Kind == "number"
			and type(value) == "number"
			and value == value
			and value ~= math.huge
			and value ~= -math.huge
		then
			local clamped = math.clamp(value, rule.Min or 0, rule.Max or 1)
			-- two decimals is plenty for a volume slider and keeps saves small
			clamped = math.floor(clamped * 100 + 0.5) / 100
			if settings[key] ~= clamped then
				settings[key] = clamped
				changed = true
			end
		end
	end
	return changed
end

return SettingsLogic
