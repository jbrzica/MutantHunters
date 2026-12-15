--!strict
--[[
	Format
	======
	Number and time formatting for the UI.
]]

local Format = {}

-- 1234567 -> "1.23M", 950 -> "950"
function Format.abbreviate(n: number): string
	if n ~= n then
		return "0"
	end
	local abs = math.abs(n)
	local values = { 1e15, 1e12, 1e9, 1e6, 1e3 }
	local suffixes = { "Q", "T", "B", "M", "K" }
	for index, value in values do
		if abs >= value then
			local text = string.format("%.2f%s", n / value, suffixes[index])
			text = string.gsub(text, "%.?0+([A-Z])$", "%1") -- "1.50K" -> "1.5K", "2.00M" -> "2M"
			return text
		end
	end
	if abs < 10 and n % 1 ~= 0 then
		return string.format("%.1f", n)
	end
	return tostring(math.floor(n))
end

-- 75 -> "1:15", 3725 -> "1:02:05"
function Format.time(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	local h = s // 3600
	local m = (s % 3600) // 60
	local sec = s % 60
	if h > 0 then
		return string.format("%d:%02d:%02d", h, m, sec)
	end
	return string.format("%d:%02d", m, sec)
end

return Format
