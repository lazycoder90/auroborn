--!strict
-- Siklus penjaga sarang (M15): bergantian terjaga (AwakeSeconds) dan terlelap (DozeSeconds).
-- Saat terlelap penjaga diam di rumahnya; pencuri mendapat jeda reaksi lebih panjang dan penjaga
-- mengejar lebih lambat. Fase dihitung dari jam server, jadi deterministik dan sama bagi semua pemain.
-- Logika murni: tanpa layanan Roblox, diuji di tools/test/run.luau.

local Nest = require(script.Parent.Data.Nest)

local GuardianMath = {}

-- Nilai: "awake" | "dozing". Ditulis sebagai string karena pemeriksa tipe lama melebarkan literal pada nilai balik
-- fungsi tabel (lihat typecheck.sh), sehingga uniun literal gagal di pemanggil.
export type Phase = string

-- Panjang satu siklus penuh (detik).
function GuardianMath.cycleSeconds(): number
	return Nest.Guardian.AwakeSeconds + Nest.Guardian.DozeSeconds
end

-- Geseran awal per sarang agar tidak semua penjaga terlelap bersamaan: siklus dibagi rata antar sarang.
function GuardianMath.offsetSeconds(seed: number): number
	local count = math.max(#Nest.BeastIds, 1)
	return (seed % count) * (GuardianMath.cycleSeconds() / count)
end

-- Fase pada waktu `now` (detik, jam server) untuk sarang dengan `seed` (indeks sarang), dan kapan fase itu berakhir.
function GuardianMath.phase(now: number, seed: number): (Phase, number)
	local cycle = GuardianMath.cycleSeconds()
	local t = (now + GuardianMath.offsetSeconds(seed)) % cycle
	if t < Nest.Guardian.AwakeSeconds then
		return "awake", now + (Nest.Guardian.AwakeSeconds - t)
	end
	return "dozing", now + (cycle - t)
end

-- Jeda sebelum penjaga sadar telurnya dicuri; disimpan di carry saat ambil (head start bagi pencuri saat doze).
function GuardianMath.reactionSeconds(phase: Phase): number
	return if phase == "dozing"
		then Nest.Guardian.DozeReactionSeconds
		else Nest.Guardian.ReactionSeconds
end

-- Kecepatan kejar: penjaga yang baru bangun lebih lambat.
function GuardianMath.chaseSpeed(phase: Phase): number
	return if phase == "dozing" then Nest.Guardian.DozeChaseSpeed else Nest.Guardian.ChaseSpeed
end

-- Jarak menyerah per sarang: Nest.GuardianOverrides[beastId].GiveUpDistance bila ada, selain itu angka umum.
function GuardianMath.giveUpDistance(beastId: string): number
	local override = Nest.GuardianOverrides[beastId]
	if override and override.GiveUpDistance then
		return override.GiveUpDistance
	end
	return Nest.Guardian.GiveUpDistance
end

return GuardianMath
