--!strict
-- Format angka besar untuk tampilan (1.2K, 3.45M, ...). Hanya untuk ditampilkan: jangan pernah
-- mengurai kembali teks hasilnya menjadi angka.

local NumberFormat = {}

local SUFFIXES = { "K", "M", "B", "T", "Qa", "Qi" }

-- `decimals` 0-3. Pembulatan dilakukan dulu; bila hasilnya mencapai 1000 naik ke akhiran berikutnya
-- (999.950 -> "1.00M", bukan "1000.00K").
function NumberFormat.compact(value: number, decimals: number?): string
	if value ~= value then
		return "0"
	end
	if value == math.huge then
		return "∞"
	end
	if value == -math.huge then
		return "-∞"
	end
	local places = math.clamp(math.floor(decimals or 1), 0, 3)
	local negative = value < 0
	local magnitude = math.abs(value)

	local text: string
	if magnitude < 1000 then
		text = string.format("%d", math.floor(magnitude))
	else
		local index = 0
		local scaled = magnitude
		while scaled >= 1000 and index < #SUFFIXES do
			scaled /= 1000
			index += 1
		end
		local factor = 10 ^ places
		local rounded = math.floor(scaled * factor + 0.5) / factor
		if rounded >= 1000 and index < #SUFFIXES then
			rounded /= 1000
			index += 1
		end
		text = string.format("%." .. places .. "f", rounded) .. SUFFIXES[index]
	end
	return if negative and magnitude >= 1 then "-" .. text else text
end

-- "m:ss" atau "h:mm:ss" untuk hitung mundur.
function NumberFormat.clock(seconds: number): string
	local total = math.max(0, math.ceil(seconds))
	local h = total // 3600
	local m = (total % 3600) // 60
	local s = total % 60
	if h > 0 then
		return string.format("%d:%02d:%02d", h, m, s)
	end
	return string.format("%d:%02d", m, s)
end

-- Durasi ringkas dua satuan terbesar: "5s", "4m 20s", "2h 5m", "1d 5h". Negatif/NaN -> "0s".
function NumberFormat.duration(seconds: number): string
	if seconds ~= seconds or seconds == -math.huge then
		return "0s"
	end
	if seconds == math.huge then
		return "∞"
	end
	local total = math.max(0, math.ceil(seconds))
	if total >= 86400 then
		return string.format("%dd %dh", total // 86400, (total % 86400) // 3600)
	elseif total >= 3600 then
		return string.format("%dh %dm", total // 3600, (total % 3600) // 60)
	elseif total >= 60 then
		return string.format("%dm %ds", total // 60, total % 60)
	end
	return `{total}s`
end

return NumberFormat
