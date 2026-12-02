--!strict
-- Logika kultivasi murni (tanpa layanan Roblox) supaya bisa diuji di luar Studio.
-- Fungsi-fungsi di sini mengubah tabel `state` langsung; server yang memutuskan kapan memanggilnya.

local Realms = require(script.Parent.Data.Realms)

local CultivationMath = {}

CultivationMath.BREAKTHROUGH_PILL = "breakthrough" -- kunci di data.pills

export type State = {
	tier: number,
	level: number,
	qi: number, -- progres di level saat ini
}

export type BreakthroughState = State & {
	breakthroughReadyAt: number,
	lastBreakthroughAt: number,
	firstBreakthroughDone: boolean,
	pills: { [string]: number },
}

-- Qi yang dibutuhkan untuk menyelesaikan level saat ini.
function CultivationMath.cost(state: State): number
	return Realms.qiForLevel(state.tier, state.level)
end

-- Level 10 dengan Qi penuh = siap mencoba terobosan.
function CultivationMath.isReady(state: State): boolean
	return state.level == Realms.LevelsPerTier and state.qi >= CultivationMath.cost(state)
end

-- Menambah Qi dan menaikkan level bila cukup. Di level 10, Qi berhenti di batas penuh
-- (kelebihannya hilang) sampai terobosan berhasil.
-- Mengembalikan (jumlah level naik, Qi yang benar-benar terpakai).
function CultivationMath.addQi(state: State, amount: number): (number, number)
	local remaining = amount
	local applied = 0
	local gained = 0

	while remaining > 0 do
		local cost = CultivationMath.cost(state)
		local room = cost - state.qi

		if state.level >= Realms.LevelsPerTier then
			local add = math.min(room, remaining)
			state.qi += add
			applied += add
			break
		end

		if remaining >= room then
			remaining -= room
			applied += room
			state.qi = 0
			state.level += 1
			gained += 1
		else
			state.qi += remaining
			applied += remaining
			remaining = 0
		end
	end

	return gained, applied
end

-- Memeriksa apakah terobosan boleh dicoba. Mengembalikan (boleh, alasan bila tidak).
-- Alasan: "max_tier", "not_ready", "cooldown", "too_soon", "no_pill".
function CultivationMath.checkBreakthrough(
	state: BreakthroughState,
	now: number
): (boolean, string?)
	if Realms.isMaxTier(state.tier) then
		return false, "max_tier"
	end
	if not CultivationMath.isReady(state) then
		return false, "not_ready"
	end
	if now < state.breakthroughReadyAt then
		return false, "cooldown"
	end
	local tier = Realms.getTier(state.tier)
	if state.lastBreakthroughAt > 0 and now - state.lastBreakthroughAt < tier.minGapSeconds then
		return false, "too_soon"
	end
	if (state.pills[CultivationMath.BREAKTHROUGH_PILL] or 0) < 1 then
		return false, "no_pill"
	end
	return true, nil
end

-- Menjalankan terobosan (anggap checkBreakthrough sudah lolos). `roll` adalah angka 0 <= x < 1.
-- Pil selalu terpakai. Berhasil: naik tingkat, level 1. Gagal: Qi tetap penuh, ada jeda coba lagi.
function CultivationMath.resolveBreakthrough(
	state: BreakthroughState,
	now: number,
	roll: number,
	protected: boolean?
): boolean
	local tier = Realms.getTier(state.tier)
	local pillKey = CultivationMath.BREAKTHROUGH_PILL
	state.pills[pillKey] = (state.pills[pillKey] or 0) - 1

	if roll < tier.breakthroughChance then
		state.tier += 1
		state.level = 1
		state.qi = 0
		state.lastBreakthroughAt = now
		state.breakthroughReadyAt = 0
		state.firstBreakthroughDone = true
		return true
	end

	if protected == true then
		-- Jimat anti-gagal: kegagalan tidak membebani apa pun (pil dikembalikan, tanpa jeda).
		state.pills[pillKey] = (state.pills[pillKey] or 0) + 1
		return false
	end
	state.breakthroughReadyAt = now + tier.failCooldownSeconds
	return false
end

-- Resonansi meditasi (M15) ---------------------------------------------------------------------

export type Point = { x: number, z: number }

-- Jumlah titik LAIN dalam `points` yang berjarak mendatar <= radius (inklusif) dari points[index]; diri sendiri tidak dihitung.
function CultivationMath.neighboursWithin(points: { Point }, index: number, radius: number): number
	local me = points[index]
	if me == nil then
		return 0
	end
	local count = 0
	for i, other in points do
		if i ~= index then
			local dx, dz = other.x - me.x, other.z - me.z
			if dx * dx + dz * dz <= radius * radius then
				count += 1
			end
		end
	end
	return count
end

-- Pengali resonansi: `multiplier` bila tetangga >= minOthers, selain itu 1.
function CultivationMath.resonanceMultiplier(
	others: number,
	minOthers: number,
	multiplier: number
): number
	return if others >= minOthers then multiplier else 1
end

local function safeFactor(value: number?): number
	if type(value) ~= "number" or value ~= value or value <= 0 or value == math.huge then
		return 1
	end
	return value
end

-- Pengali meditasi total = Urat Roh x Puncak x resonansi x faktor harian. Nilai tak valid (nil, NaN, <= 0, inf) = 1.
function CultivationMath.meditationMultiplier(
	vein: number?,
	peak: number?,
	resonance: number?,
	daily: number?
): number
	return safeFactor(vein) * safeFactor(peak) * safeFactor(resonance) * safeFactor(daily)
end

return CultivationMath
