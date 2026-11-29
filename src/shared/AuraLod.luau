--!strict
-- Tingkat detail aura menurut jarak dan anggaran perangkat (M11). Murni (teruji di Lune): klien memanggilnya tiap detik dan
-- membangun ulang rig hanya bila tingkat detail pemain berubah.
--   full = aura lengkap; lite = cahaya + satu emitter; none = tanpa aura (terlalu jauh / di luar anggaran).

local AuraLod = {}

export type Entry = { id: number, distance: number, isLocal: boolean }

AuraLod.Budgets = {
	desktop = { full = 8, lite = 8 },
	mobile = { full = 3, lite = 4 },
	low = { full = 2, lite = 3 }, -- kualitas grafis rendah dipilih pemain
}

AuraLod.MaxDistance = 150 -- lebih jauh dari ini: tanpa aura

-- Mengembalikan peta id -> "full" | "lite" | "none". Pemain lokal selalu full. Yang terdekat mendapat anggaran lebih dulu;
-- seri jarak diputus id kecil (stabil, tidak berkedip).
function AuraLod.assign(
	entries: { Entry },
	fullBudget: number,
	liteBudget: number,
	maxDistance: number?
): { [number]: string }
	local limit = maxDistance or AuraLod.MaxDistance
	local sorted = table.clone(entries)
	table.sort(sorted, function(a, b)
		if a.isLocal ~= b.isLocal then
			return a.isLocal
		end
		if a.distance ~= b.distance then
			return a.distance < b.distance
		end
		return a.id < b.id
	end)
	local result: { [number]: string } = {}
	local full, lite = 0, 0
	for _, entry in sorted do
		if entry.isLocal then
			result[entry.id] = "full"
			full += 1
		elseif entry.distance > limit or entry.distance ~= entry.distance then
			result[entry.id] = "none"
		elseif full < fullBudget then
			result[entry.id] = "full"
			full += 1
		elseif lite < liteBudget then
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
