--!strict
-- Tingkat detail aura menurut jarak dan anggaran perangkat (M11). Murni (teruji di Lune): klien memanggilnya tiap detik dan
-- membangun ulang rig hanya bila tingkat detail pemain berubah.
--   full = aura lengkap; lite = cahaya + satu emitter + lapisan siluet (`lite` di Data/Auras); none = tanpa aura (terlalu jauh / di luar anggaran).

local AuraLod = {}

export type Entry = { id: number, distance: number, isLocal: boolean }

AuraLod.Budgets = {
	desktop = { full = 8, lite = 8 },
	mobile = { full = 3, lite = 4 },
	low = { full = 2, lite = 3 }, -- kualitas grafis rendah dipilih pemain
}

AuraLod.MaxDistance = 150 -- lebih jauh dari ini: tanpa aura
AuraLod.StickyFactor = 0.85 -- histeresis peringkat: yang sebelumnya full dihitung 15% lebih dekat
AuraLod.StickyFactorLimit = 1.1 -- histeresis jarak: yang sebelumnya terlihat boleh sampai 110% batas

-- Mengembalikan peta id -> "full" | "lite" | "none". Pemain lokal selalu full. Yang terdekat mendapat anggaran lebih dulu;
-- seri jarak diputus id kecil (stabil, tidak berkedip).
function AuraLod.assign(
	entries: { Entry },
	fullBudget: number,
	liteBudget: number,
	maxDistance: number?,
	previous: { [number]: string }?
): { [number]: string }
	local limit = maxDistance or AuraLod.MaxDistance
	-- Histeresis (audit M11): yang sebelumnya `full` dianggap sedikit lebih dekat, dan yang sebelumnya tidak `none` boleh sedikit
	-- melewati batas jarak, supaya pemain di sekitar batas peringkat/jarak tidak berkedip (rig dibangun ulang tiap detik).
	local function effective(e: Entry): number
		local was = if previous then previous[e.id] else nil
		return if was == "full" then e.distance * AuraLod.StickyFactor else e.distance
	end
	local function limitFor(e: Entry): number
		local was = if previous then previous[e.id] else nil
		return if was ~= nil and was ~= "none" then limit * AuraLod.StickyFactorLimit else limit
	end
	local sorted = table.clone(entries)
	table.sort(sorted, function(a, b)
		if a.isLocal ~= b.isLocal then
			return a.isLocal
		end
		local da, db = effective(a), effective(b)
		if da ~= db then
			return da < db
		end
		return a.id < b.id
	end)
	local result: { [number]: string } = {}
	local full, lite = 0, 0
	for _, entry in sorted do
		local far = not entry.isLocal
			and (entry.distance > limitFor(entry) or entry.distance ~= entry.distance)
		if entry.isLocal or (not far and full < fullBudget) then
			result[entry.id] = "full"
			full += 1
		elseif not far and lite < liteBudget then
			result[entry.id] = "lite"
			lite += 1
		else
			result[entry.id] = "none"
		end
	end
	return result
end

-- Pilihan anggaran menurut perangkat: `touchOnly` = layar sentuh tanpa papan ketik; `qualityLevel` (1-21, nil = tak diketahui).
function AuraLod.budgetFor(
	touchOnly: boolean,
	qualityLevel: number?
): { full: number, lite: number }
	if qualityLevel ~= nil and qualityLevel <= 4 then
		return AuraLod.Budgets.low
	end
	if touchOnly then
		return AuraLod.Budgets.mobile
	end
	return AuraLod.Budgets.desktop
end

return AuraLod
