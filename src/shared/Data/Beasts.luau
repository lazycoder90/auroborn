--!strict
-- 4 binatang roh saat rilis. Model yang sama dipakai untuk induk penjaga (besar) dan peliharaan (kecil).
-- Qi/detik akhir = baseQiPerSecond x Rarities.beastQiMult x Sizes.beastQiMult.

local Beasts = {}

export type Beast = {
	id: string,
	name: string,
	unlockTier: number, -- tingkat kultivasi yang membuka sarangnya
	baseQiPerSecond: number,
	baseHatchSeconds: number, -- dikali Sizes.timeMult
}

Beasts.List = {
	{
		id = "spirit_chicken",
		name = "Spirit Chicken",
		unlockTier = 1,
		baseQiPerSecond = 0.03,
		baseHatchSeconds = 120,
	},
	{
		id = "spirit_wolf",
		name = "Spirit Wolf",
		unlockTier = 3,
		baseQiPerSecond = 0.15,
		baseHatchSeconds = 600,
	},
	{
		id = "spirit_crane",
		name = "Spirit Crane",
		unlockTier = 5,
		baseQiPerSecond = 0.6,
		baseHatchSeconds = 3600,
	},
	{
		id = "young_dragon",
		name = "Young Dragon",
		unlockTier = 7,
		baseQiPerSecond = 2.2,
		baseHatchSeconds = 21600,
	},
} :: { Beast }

Beasts.ById = {} :: { [string]: Beast }
for _, beast in Beasts.List do
	Beasts.ById[beast.id] = beast
end

function Beasts.get(id: string): Beast
	local beast = Beasts.ById[id]
	assert(beast, `Beasts.get: binatang '{id}' tidak ada`)
	return beast
end

return Beasts
