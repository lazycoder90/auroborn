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

export type SeasonDef = {
	id: string,
	name: string,
	cosmetics: { [number]: { kind: string, id: string } }, -- kosmetik premium per tingkat (10/20/30); tiap musim punya sendiri
}

-- Musim bergilir menurut daftar (28 hari tiap musim). Musim baru = satu entri di sini + kosmetik di Data/Cosmetics.
Season.List = {
	{
		id = "season_1",
		name = "Season of the Frost Lotus",
		cosmetics = {
			[10] = { kind = "aura", id = "ember" },
			[20] = { kind = "title", id = "season_vanguard" },
			[30] = { kind = "aura", id = "moonstone" },
		},
	},
	{
		id = "season_2",
		name = "Season of the Ember Court",
		cosmetics = {
			[10] = { kind = "aura", id = "sunforge" },
			[20] = { kind = "title", id = "season_ember_knight" },
			[30] = { kind = "aura", id = "ashveil" },
		},
	},
	{
		id = "season_3",
		name = "Season of the Storm Spire",
		cosmetics = {
			[10] = { kind = "sword", id = "emberedge" },
			[20] = { kind = "title", id = "season_storm_herald" },
			[30] = { kind = "aura", id = "stormveil" },
		},
	},
} :: { SeasonDef }

Season.ById = {} :: { [string]: SeasonDef }
for _, def in Season.List do
	Season.ById[def.id] = def
end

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

-- Hadiah satu tingkat pada musim tertentu: jalur gratis sama tiap musim; premium sama + kosmetik musim itu di tingkat 10/20/30.
function Season.rewardFor(season: SeasonDef?, track: string, tier: number): Reward
	if track == "free" then
		return Season.Free[tier]
	end
	local base = Season.Premium[tier]
	local cosmetic = if season then season.cosmetics[tier] else nil
	if cosmetic == nil then
		return base
	end
	return { stones = base.stones, seeds = base.seeds, cosmetic = cosmetic }
end

return Season
