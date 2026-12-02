--!strict
-- Logika murni umpan balik (M15): selisih Qi antar snapshot HUD (teks "+N Qi" melayang) dan penumpukan per interval.

local JuiceMath = {}

export type Snapshot = { tier: number, level: number, qi: number, cost: number }

-- Qi yang bertambah dari `prev` ke `next`. prev nil atau ganti tingkat = 0 (bar diisi ulang dari nol, bukan
-- kenaikan). Naik level: sisa biaya level lama + Qi di level baru (level yang terlewat di antaranya tidak diketahui
-- dari snapshot, jadi dihitung minimal). Tidak pernah negatif.
function JuiceMath.qiDelta(prev: Snapshot?, next: Snapshot): number
	if prev == nil or prev.tier ~= next.tier then
		return 0
	end
	if next.level == prev.level then
		return math.max(0, next.qi - prev.qi)
	end
	if next.level > prev.level then
		return math.max(0, prev.cost - prev.qi) + math.max(0, next.qi)
	end
	return 0
end

export type Accumulator = { total: number, since: number? }

-- Menumpuk selisih; mengembalikan jumlah yang siap ditampilkan (atau nil) bila sudah lewat `interval` detik
-- sejak tumpukan dimulai. `delta` 0 tidak memulai tumpukan.
function JuiceMath.accumulate(
	acc: Accumulator,
	delta: number,
	now: number,
	interval: number
): number?
	if delta > 0 then
		acc.total += delta
		if acc.since == nil then
			acc.since = now
		end
	end
	local since = acc.since
	if since ~= nil and now - since >= interval and acc.total > 0 then
		local shown = acc.total
		acc.total = 0
		acc.since = nil
		return shown
	end
	return nil
end

-- Guncangan kamera dari "trauma" 0..1: besar = trauma^2 (kecil terasa halus, besar terasa kuat), meluruh linear.
function JuiceMath.shakeMagnitude(trauma: number): number
	local t = math.clamp(if trauma ~= trauma then 0 else trauma, 0, 1)
	return t * t
end

function JuiceMath.decayTrauma(trauma: number, dt: number, perSecond: number): number
	return math.max(0, trauma - dt * perSecond)
end

return JuiceMath
