--!strict
-- Season Pass (M12): musim 28 hari, 30 tingkat, jalur gratis + premium. Poin musim dari misi, login, dan terobosan.
-- Hadiah tidak pernah menjual Qi atau tingkat kultivasi: Spirit Stone, bibit, dan kosmetik. Premium = game pass `SeasonPremium`.

local Season = {}

export type Reward = {
	stones: number?,
	seeds: { [string]: number }?,
	cosmetic: { kind: string, id: string }?, -- kind "aura" | "title"
}

Season.EpochSeconds = 1795996800 -- 2026-11-30 00:00 UTC (Senin): awal musim pertama
Season.WindowSeconds = 28 * 86400
Season.ClaimGraceSeconds = 3 * 86400 -- hadiah musim lalu masih bisa diambil sekian lama setelah musim berakhir
Season.TierCount = 30
Season.PointsPerTier = 60

-- Poin per kejadian (diberikan server).
Season.Points = {
	mission_daily = 10,
	mission_weekly = 40,
	login = 10,
	breakthrough = 50,
} :: { [string]: number }

Season.List = {
	{ id = "season_1", name = "Season of the Frost Lotus" },
} :: { { id: string, name: string } }

-- Hadiah tiap tingkat. Gratis: Stone tiap tingkat, bibit tiap kelipatan 5. Premium: lebih banyak Stone + 3 kosmetik musiman.
Season.Free = {} :: { [number]: Reward }
Season.Premium = {} :: { [number]: Reward }
for tier = 1, Season.TierCount do
	local free: Reward = { stones = 80 + 12 * tier }
	if tier % 5 == 0 then
		free.seeds = { moonleaf = 3 }
	end
	Season.Free[tier] = free
	Season.Premium[tier] = { stones = 120 + 18 * tier }
end
Season.Premium[10].cosmetic = { kind = "aura", id = "ember" }
Season.Premium[20].cosmetic = { kind = "title", id = "season_vanguard" }
Season.Premium[30].cosmetic = { kind = "aura", id = "moonstone" }

return Season
