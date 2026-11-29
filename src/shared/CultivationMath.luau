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

return CultivationMath
