--!strict
-- Hitungan murni Season Pass (M12): jadwal musim, poin, tingkat, klaim hadiah. Tanpa layanan Roblox.

local Config = require(script.Parent.Config)
local Cosmetics = require(script.Parent.Data.Cosmetics)
local ProductMath = require(script.Parent.ProductMath)
local SeasonData = require(script.Parent.Data.Season)

local SeasonMath = {}

export type Window = {
	seasonNo: number,
	season: SeasonData.SeasonDef,
	startsAt: number,
	endsAt: number,
	claimEndsAt: number,
}

export type State = {
	seasonNo: number, -- musim tempat `points` dikumpulkan (0 = belum pernah)
	points: number,
	free: { [string]: boolean }, -- tingkat (teks) jalur gratis yang sudah diambil
	premium: { [string]: boolean },
}

export type Data = {
	season: State,
	spiritStones: number,
	seeds: { [string]: number },
	monetization: ProductMath.State,
}

function SeasonMath.newState(): State
	return { seasonNo = 0, points = 0, free = {}, premium = {} }
end

function SeasonMath.windowByNo(seasonNo: number): Window?
	local count = #SeasonData.List
	if count == 0 or seasonNo ~= seasonNo or seasonNo < 1 then
		return nil
	end
	local startsAt = SeasonData.EpochSeconds + (seasonNo - 1) * SeasonData.WindowSeconds
	local endsAt = startsAt + SeasonData.WindowSeconds
	return {
		seasonNo = seasonNo,
		season = SeasonData.List[(seasonNo - 1) % count + 1],
		startsAt = startsAt,
		endsAt = endsAt,
		claimEndsAt = endsAt + SeasonData.ClaimGraceSeconds,
	}
end

function SeasonMath.current(now: number): Window?
	if type(now) ~= "number" or now ~= now or now < SeasonData.EpochSeconds then
		return nil
	end
	return SeasonMath.windowByNo(
		math.floor((now - SeasonData.EpochSeconds) / SeasonData.WindowSeconds) + 1
	)
end

-- Tingkat yang sudah dicapai dari poin (0..TierCount).
function SeasonMath.tierOf(points: number): number
	if points ~= points or points < 0 then
		return 0
	end
	return math.min(SeasonData.TierCount, math.floor(points / SeasonData.PointsPerTier))
end

-- Menambah poin untuk kejadian `kind` di musim `window`. Poin musim lama hangus bila pemain mulai mengumpulkan di musim baru.
-- Mengembalikan poin yang ditambahkan (0 bila kejadian tidak dikenal atau musim penuh).
function SeasonMath.award(state: State, window: Window, kind: string): number
	local worth = SeasonData.Points[kind]
	if worth == nil then
		return 0
	end
	if state.seasonNo ~= window.seasonNo then
		state.seasonNo, state.points, state.free, state.premium = window.seasonNo, 0, {}, {}
	end
	local cap = SeasonData.TierCount * SeasonData.PointsPerTier
	local give = math.min(worth, cap - state.points)
	if give <= 0 then
		return 0
	end
	state.points += give
	return give
end

local function applyReward(data: Data, reward: SeasonData.Reward)
	if reward.stones then
		data.spiritStones = math.min(data.spiritStones + reward.stones, Config.MaxStones)
	end
	if reward.seeds then
		for id, n in reward.seeds do
			data.seeds[id] = math.min((data.seeds[id] or 0) + n, Config.MaxItemCount)
		end
	end
	if reward.cosmetic then
		data.monetization.cosmetics.owned[`{reward.cosmetic.kind}:{reward.cosmetic.id}`] = true
	end
end

-- Pergantian musim: semua hadiah yang sudah dicapai tetapi belum diambil di musim lama diklaim otomatis (premium hanya bila
-- `premiumOwned`) SEBELUM poin direset, supaya pemain (termasuk pembeli premium) tidak kehilangan apa pun. Mengembalikan jumlah hadiah.
function SeasonMath.rollover(data: Data, window: Window, premiumOwned: boolean): number
	local state = data.season
	if state.seasonNo == 0 or state.seasonNo == window.seasonNo then
		return 0
	end
	local count = 0
	local oldWindow = SeasonMath.windowByNo(state.seasonNo)
	local oldSeason = if oldWindow then oldWindow.season else nil
	local reached = SeasonMath.tierOf(state.points)
	for tier = 1, reached do
		local key = tostring(tier)
		if not state.free[key] then
			state.free[key] = true
			applyReward(data, SeasonData.rewardFor(oldSeason, "free", tier))
			count += 1
		end
		if premiumOwned and not state.premium[key] then
			state.premium[key] = true
			applyReward(data, SeasonData.rewardFor(oldSeason, "premium", tier))
			count += 1
		end
	end
	state.seasonNo, state.points, state.free, state.premium = window.seasonNo, 0, {}, {}
	return count
end

-- Mengambil hadiah `tier` di jalur `track` ("free" | "premium") dari musim milik `data.season`.
-- Mengembalikan (berhasil, alasan?, hadiah?). Premium butuh `premiumOwned` (game pass terverifikasi server).
function SeasonMath.claim(
	data: Data,
	now: number,
	tier: unknown,
	track: unknown,
	premiumOwned: boolean
): (boolean, string?, SeasonData.Reward?)
	local state = data.season
	local window = SeasonMath.windowByNo(state.seasonNo)
	if window == nil then
		return false, "no_season", nil
	end
	if now >= window.claimEndsAt then
		return false, "expired", nil
	end
	if
		type(tier) ~= "number"
		or tier ~= math.floor(tier)
		or tier < 1
		or tier > SeasonData.TierCount
		or (track ~= "free" and track ~= "premium")
	then
		return false, "bad_request", nil
	end
	if SeasonMath.tierOf(state.points) < tier then
		return false, "locked", nil
	end
	if track == "premium" and not premiumOwned then
		return false, "premium_required", nil
	end
	local claimed = if track == "free" then state.free else state.premium
	local key = tostring(tier)
	if claimed[key] then
		return false, "already_claimed", nil
	end
	local reward = SeasonData.rewardFor(window.season, track :: string, tier)
	claimed[key] = true
	applyReward(data, reward)
	return true, nil, reward
end

-- Daftar kesalahan konsistensi data musim (dipakai tes).
function SeasonMath.validate(): { string }
	local problems = {}
	for _, season in SeasonData.List do
		for tier = 1, SeasonData.TierCount do
			for _, track in { "free", "premium" } do
				local r = SeasonData.rewardFor(season, track, tier)
				if r == nil then
					table.insert(problems, `{season.id} tingkat {tier}: hadiah hilang`)
				elseif r.cosmetic then
					local list = if r.cosmetic.kind == "aura"
						then Cosmetics.AuraById
						else Cosmetics.TitleById
					if list[r.cosmetic.id] == nil then
						table.insert(
							problems,
							`{season.id} tingkat {tier}: kosmetik {r.cosmetic.id} tidak ada`
						)
					end
				end
			end
		end
	end
	return problems
end

return SeasonMath
