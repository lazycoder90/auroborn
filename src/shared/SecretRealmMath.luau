--!strict
-- Jadwal dan hitungan murni Secret Realm (M12): realm aktif dari tanggal, hadiah, token, herbal simpul. Tanpa layanan Roblox.

local Cosmetics = require(script.Parent.Data.Cosmetics)
local ProductMath = require(script.Parent.ProductMath)
local RoutineMath = require(script.Parent.RoutineMath)
local SecretRealms = require(script.Parent.Data.SecretRealms)

local SecretRealmMath = {}

export type Window = {
	windowNo: number, -- 1, 2, 3, ... (1 = jendela pertama sejak EpochSeconds)
	realm: any,
	startsAt: number,
	endsAt: number,
	claimEndsAt: number,
}

export type State = {
	windowNo: number, -- jendela tempat `tokens` dikumpulkan (0 = belum pernah)
	tokens: number,
	day: number, -- hari UTC penghitung harian
	dayTokens: number,
	claimed: { [string]: boolean }, -- id hadiah yang sudah ditukar (permanen)
}

function SecretRealmMath.newState(): State
	return { windowNo = 0, tokens = 0, day = 0, dayTokens = 0, claimed = {} }
end

-- Jendela untuk nomor tertentu (realm bergilir menurut daftar). nil bila daftar kosong atau nomor < 1.
function SecretRealmMath.windowByNo(windowNo: number): Window?
	local count = #SecretRealms.List
	if count == 0 or windowNo < 1 or windowNo ~= windowNo then
		return nil
	end
	local startsAt = SecretRealms.EpochSeconds + (windowNo - 1) * SecretRealms.WindowSeconds
	local endsAt = startsAt + SecretRealms.WindowSeconds
	return {
		windowNo = windowNo,
		realm = SecretRealms.List[(windowNo - 1) % count + 1],
		startsAt = startsAt,
		endsAt = endsAt,
		claimEndsAt = endsAt + SecretRealms.ClaimGraceSeconds,
	}
end

-- Jendela yang aktif pada `now`; nil sebelum EpochSeconds.
function SecretRealmMath.current(now: number): Window?
	if type(now) ~= "number" or now ~= now or now < SecretRealms.EpochSeconds then
		return nil
	end
	return SecretRealmMath.windowByNo(
		math.floor((now - SecretRealms.EpochSeconds) / SecretRealms.WindowSeconds) + 1
	)
end

function SecretRealmMath.nodeReady(lastAt: number?, now: number, cooldown: number): boolean
	return lastAt == nil or now - lastAt >= cooldown or now < lastAt - 1 -- jam mundur tidak mengunci selamanya
end

-- Herbal hasil satu simpul: (herbId, sizeId, mutationId?).
function SecretRealmMath.herbOf(
	node: { herb: { id: string, sizeId: number, mutationId: string? } }
): (string, number, string?)
	return node.herb.id, node.herb.sizeId, node.herb.mutationId
end

-- Mencatat token baru di `state` untuk `window` pada hari UTC `today`; mengembalikan jumlah yang benar-benar diberikan
-- (dibatasi dailyTokenCap). Token jendela sebelumnya hangus bila pemain mulai mengumpulkan di jendela baru.
function SecretRealmMath.award(state: State, window: Window, today: number, want: number): number
	if want ~= want or want <= 0 then
		return 0
	end
	if state.windowNo ~= window.windowNo then
		state.windowNo, state.tokens = window.windowNo, 0
	end
	if state.day ~= today then
		state.day, state.dayTokens = today, 0
	end
	local room = math.max(0, window.realm.dailyTokenCap - state.dayTokens)
	local give = math.min(math.floor(want), room)
	state.tokens += give
	state.dayTokens += give
	return give
end

export type Data = {
	realm: State,
	monetization: ProductMath.State,
}

-- Menukar token dengan hadiah realm milik `state.windowNo` (selama realm itu masih aktif atau dalam masa tenggang).
-- Mengembalikan (berhasil, alasan?).
function SecretRealmMath.exchange(data: Data, now: number, rewardId: unknown): (boolean, string?)
	local state = data.realm
	local window = SecretRealmMath.windowByNo(state.windowNo)
	if window == nil then
		return false, "no_realm"
	end
	if now >= window.claimEndsAt then
		return false, "expired"
	end
	local reward
	for _, r in window.realm.rewards do
		if r.id == rewardId then
			reward = r
		end
	end
	if reward == nil then
		return false, "unknown_reward"
	end
	local ownedKey = `{reward.kind}:{reward.cosmeticId}`
	if state.claimed[reward.id] or data.monetization.cosmetics.owned[ownedKey] then
		return false, "already_owned"
	end
	if state.tokens < reward.cost then
		return false, "not_enough"
	end
	state.tokens -= reward.cost
	state.claimed[reward.id] = true
	data.monetization.cosmetics.owned[ownedKey] = true
	return true, nil
end

-- Pergantian jendela: token milik jendela lama otomatis ditukar dengan hadiah yang terjangkau (termurah dulu) SEBELUM direset,
-- supaya pemain yang belum sempat menukar tidak kehilangan. Mengembalikan jumlah hadiah yang ditukar. Aman dipanggil berulang.
function SecretRealmMath.rollover(data: Data, window: Window): number
	local state = data.realm
	if state.windowNo == 0 or state.windowNo == window.windowNo then
		return 0
	end
	local old = SecretRealmMath.windowByNo(state.windowNo)
	local bought = 0
	if old then
		local rewards = table.clone(old.realm.rewards)
		table.sort(rewards, function(a: any, b: any)
			return a.cost < b.cost
		end)
		for _, r in rewards do
			if state.tokens >= r.cost then
				local ownedKey = `{r.kind}:{r.cosmeticId}`
				if not state.claimed[r.id] and not data.monetization.cosmetics.owned[ownedKey] then
					state.tokens -= r.cost
					state.claimed[r.id] = true
					data.monetization.cosmetics.owned[ownedKey] = true
					bought += 1
				end
			end
		end
	end
	state.windowNo, state.tokens, state.dayTokens = window.windowNo, 0, 0
	return bought
end

-- Hari UTC penghitung harian (dipakai pemanggil server).
SecretRealmMath.dayOf = RoutineMath.dayOf

-- Daftar kesalahan konsistensi data realm (dipakai tes): kosong = sah.
function SecretRealmMath.validateRealm(realm: any): { string }
	local problems = {}
	for _, r in realm.rewards do
		local list = if r.kind == "aura" then Cosmetics.AuraById else Cosmetics.TitleById
		if list[r.cosmeticId] == nil then
			table.insert(problems, `hadiah {r.id}: kosmetik {r.cosmeticId} tidak ada`)
		end
		if r.cost <= 0 or r.cost ~= math.floor(r.cost) then
			table.insert(problems, `hadiah {r.id}: harga harus bulat > 0`)
		end
	end
	return problems
end

return SecretRealmMath
