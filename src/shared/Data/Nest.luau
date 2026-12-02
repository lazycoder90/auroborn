--!strict
-- Angka sarang, penjaga, dan altar tetas (M5). Diseimbangkan penuh di M11.

local Nest = {}

Nest.RefillSeconds = 300 -- lonceng reset se-server tiap 5 menit (selaras rotasi toko)
Nest.EggsPerNest = 4 -- telur per sarang tiap isi ulang

-- Bobot kelangkaan telur per binatang (id kelangkaan -> bobot). Sarang tingkat rendah tidak menjatuhkan telur epic ke atas.
Nest.RarityWeights = {
	spirit_chicken = {
		{ rarity = 1, weight = 70 },
		{ rarity = 2, weight = 25 },
		{ rarity = 3, weight = 5 },
	},
	spirit_wolf = {
		{ rarity = 1, weight = 50 },
		{ rarity = 2, weight = 30 },
		{ rarity = 3, weight = 15 },
		{ rarity = 4, weight = 5 },
	},
	spirit_crane = {
		{ rarity = 2, weight = 35 },
		{ rarity = 3, weight = 35 },
		{ rarity = 4, weight = 22 },
		{ rarity = 5, weight = 8 },
	},
	young_dragon = {
		{ rarity = 3, weight = 35 },
		{ rarity = 4, weight = 35 },
		{ rarity = 5, weight = 22 },
		{ rarity = 6, weight = 8 },
	},
} :: { [string]: { { rarity: number, weight: number } } }

-- Sarang yang ada (4 binatang rilis; zona menurut tingkat membuka).
Nest.BeastIds = { "spirit_chicken", "spirit_wolf", "spirit_crane", "young_dragon" }

Nest.Guardian = {
	ChaseSpeed = 20, -- stud/detik (pemain berlari 16)
	ReactionSeconds = 0.8, -- jeda sebelum penjaga sadar telur dicuri
	PatrolSpeed = 6,
	PatrolRadius = 14,
	CatchRadius = 4.5,
	StunSeconds = 3,
	GiveUpDistance = 80, -- penjaga kembali ke sarang bila target lebih jauh dari ini dari sarang (M15: >= 0,8 x jalur hutan liar)
	-- Siklus terjaga/terlelap (M15, lihat GuardianMath). Saat terlelap: diam di rumah, reaksi lebih lama, kejar lebih lambat.
	AwakeSeconds = 45,
	DozeSeconds = 15,
	DozeReactionSeconds = 2.5,
	DozeChaseSpeed = 18,
}

-- Penyesuaian per sarang (kunci = beastId, nilai = subset kunci Guardian). Kosong = semua memakai Nest.Guardian.
Nest.GuardianOverrides = {} :: { [string]: { GiveUpDistance: number? } }

Nest.HatchSlotsBase = 1
Nest.HatchSlotsExtra = 2 -- mulai tingkat ExtraSlotTier
Nest.HatchExtraSlotTier = 4
Nest.MaxEggs = 12 -- telur di tas
Nest.MaxBeasts = 12 -- binatang yang dimiliki
Nest.BeastTickSeconds = 5 -- Qi binatang diberikan tiap interval ini

return Nest
