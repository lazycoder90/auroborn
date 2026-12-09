--!strict
-- Upgrade stasiun (M22): petak kebun, tungku pil, altar tetas. Level 1 gratis (default profil); level 2-5 dibeli dengan
-- Spirit Stone (tidak pernah Robux) dan butuh tier minimal. Altar naik hanya lewat ritual di kuil jalan peziarah
-- (`shrine` = id kuil di WorldLayout.pilgrimRoad.shrines). Angka cost = [proposal], disetel dengan tools/simulate.luau.
-- Kapasitas jatuh ke `capacity`; `batch` = herbal sejenis per slot tungku (sekali jalan, waktu x batch);
-- `speed` = pengali kecepatan seduh/tetas (> 1 lebih cepat).

local Upgrades = {}

export type Level = {
	cost: number, -- Spirit Stone untuk MENCAPAI level ini (level 1 = 0, tidak dibeli)
	minTier: number,
	capacity: number, -- petak / slot tungku / slot tetas
	batch: number?, -- tungku: herbal sejenis per seduhan (nil = 1)
	speed: number?, -- tungku/altar: pengali kecepatan (nil = 1)
	shrine: number?, -- altar: id kuil tempat ritual
}

export type Station = { name: string, levels: { Level } }

Upgrades.Kinds = { "garden", "furnace", "altar" }
Upgrades.MaxLevel = 5

-- Game pass Extra Slots: bonus rata di atas level (sama dengan perilaku sebelum M22).
Upgrades.PassBonus = { garden = 2, furnace = 1, altar = 1 }

Upgrades.Stations = {
	garden = {
		name = "Garden Bed",
		levels = {
			{ cost = 0, minTier = 1, capacity = 4 },
			{ cost = 400, minTier = 2, capacity = 6 },
			{ cost = 2500, minTier = 4, capacity = 9 },
			{ cost = 12000, minTier = 5, capacity = 12 },
			{ cost = 60000, minTier = 7, capacity = 16 },
		},
	},
	furnace = {
		name = "Pill Furnace",
		levels = {
			{ cost = 0, minTier = 2, capacity = 1 },
			{ cost = 600, minTier = 3, capacity = 2 },
			{ cost = 4000, minTier = 4, capacity = 2, batch = 3 },
			{ cost = 20000, minTier = 5, capacity = 3, batch = 3 },
			{ cost = 100000, minTier = 6, capacity = 3, batch = 5, speed = 1.2 },
		},
	},
	altar = {
		name = "Hatching Altar",
		levels = {
			{ cost = 0, minTier = 1, capacity = 1 },
			{ cost = 800, minTier = 3, capacity = 2, shrine = 1 },
			{ cost = 5000, minTier = 4, capacity = 2, speed = 1.15, shrine = 2 },
			{ cost = 25000, minTier = 5, capacity = 3, speed = 1.15, shrine = 3 },
			{ cost = 120000, minTier = 7, capacity = 4, speed = 1.3, shrine = 4 },
		},
	},
} :: { [string]: Station }

function Upgrades.get(kind: string): Station
	local station = Upgrades.Stations[kind]
	assert(station, `Upgrades.get: stasiun '{kind}' tidak ada`)
	return station
end

-- Kapasitas maksimum (level 5 + bonus pass): batas atas untuk tungku dan altar. Petak: GardenMath menjepit lagi ke
-- Config.PlotsPerIsland (16), jadi nilai ini (18) bukan kapasitas petak nyata.
function Upgrades.maxCapacity(kind: string): number
	local levels = Upgrades.get(kind).levels
	return levels[#levels].capacity + (Upgrades.PassBonus :: { [string]: number })[kind]
end

return Upgrades
