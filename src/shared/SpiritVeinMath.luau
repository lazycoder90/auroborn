--!strict
-- Logika murni Urat Roh: titik aktif per slot (deterministik) dan siapa yang mendapat bonus (rebutan kapasitas).

local SeededRandom = require(script.Parent.Util.SeededRandom)
local ShopMath = require(script.Parent.ShopMath)
local SpiritVein = require(script.Parent.Data.SpiritVein)

local SpiritVeinMath = {}

local SALT = 11

function SpiritVeinMath.slotOf(now: number): number
	return ShopMath.slotIndex(now, SpiritVein.SlotSeconds)
end

function SpiritVeinMath.slotEndsAt(slot: number): number
	return ShopMath.slotEndsAt(slot, SpiritVein.SlotSeconds)
end

-- Indeks titik aktif pada slot (1..jumlah titik). Slot genap memakai titik bernomor genap dan slot ganjil titik
-- bernomor ganjil, jadi slot berurutan TIDAK PERNAH sama (urat benar-benar "berpindah") tanpa perlu riwayat.
-- Pilihan dalam setiap himpunan diundi deterministik, sama di semua server.
function SpiritVeinMath.spotForSlot(slot: number): number
	local count = #SpiritVein.AnglesDegrees
	assert(count % 2 == 0, "SpiritVein.AnglesDegrees harus berjumlah genap")
	local rng = SeededRandom.new(ShopMath.seedForSlot(slot, SALT))
	local pick = math.floor(rng() * (count / 2)) -- 0 .. count/2 - 1
	return pick * 2 + 1 + slot % 2
end

-- Posisi titik relatif pusat hub (x, z), dari indeks titik.
function SpiritVeinMath.position(spot: number): (number, number)
	local degrees = SpiritVein.AnglesDegrees[spot]
	assert(degrees, `SpiritVeinMath.position: titik {spot} tidak ada`)
	local radians = math.rad(degrees)
	return math.sin(radians) * SpiritVein.HubRadius, math.cos(radians) * SpiritVein.HubRadius
end

export type Claim = { id: number, since: number, tie: number? }

-- Kunci pemecah seri deterministik per (slot, pemain): saat banyak pemain menunggu di titik berikutnya dan
-- terstempel waktu yang sama ketika urat pindah, pemenangnya diundi secara adil (bukan urutan daftar pemain).
function SpiritVeinMath.tieBreak(userId: number, slot: number): number
	return ShopMath.seedForSlot(slot, userId % 1000003)
end

-- Dari semua pemain yang sedang bermeditasi di titik, `capacity` pertama (menurut waktu masuk, lalu id)
-- yang mendapat bonus. Mengembalikan himpunan id.
function SpiritVeinMath.winners(claims: { Claim }, capacity: number): { [number]: boolean }
	local sorted = table.clone(claims)
	table.sort(sorted, function(a, b)
		if a.since ~= b.since then
			return a.since < b.since
		end
		local ta, tb = a.tie or a.id, b.tie or b.id
		if ta ~= tb then
			return ta < tb
		end
		return a.id < b.id
	end)
	local result: { [number]: boolean } = {}
	for i = 1, math.min(capacity, #sorted) do
		result[sorted[i].id] = true
	end
	return result
end

-- Rotasi anti-AFK (M20): pemegang yang sudah menempati titik lebih dari `maxHold` detik menyerahkan kursi kepada pemain lain
-- yang menunggu. Tanpa rebutan (klaim <= kapasitas) semua tetap menang; kursi sisa tetap diberikan ke pemegang lama.
function SpiritVeinMath.winnersRotating(
	claims: { Claim },
	capacity: number,
	now: number,
	maxHold: number
): { [number]: boolean }
	if #claims <= capacity then
		return SpiritVeinMath.winners(claims, capacity)
	end
	local fresh: { Claim }, stale: { Claim } = {}, {}
	for _, claim in claims do
		table.insert(if now - claim.since <= maxHold then fresh else stale, claim)
	end
	local result = SpiritVeinMath.winners(fresh, capacity)
	local taken = 0
	for _ in result do
		taken += 1
	end
	if taken < capacity then
		for id in SpiritVeinMath.winners(stale, capacity - taken) do
			result[id] = true
		end
	end
	return result
end

return SpiritVeinMath
