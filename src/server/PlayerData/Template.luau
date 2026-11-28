--!strict
-- Bentuk data pemain baru. Kunci yang ditambahkan di sini otomatis diisi ke pemain lama
-- (TableUtil.reconcile). Mengubah makna/bentuk kunci yang sudah ada butuh migrasi, jadi
-- naikkan `dataVersion` dan tulis migrasinya di PlayerData/init.luau.

local Config = require(game:GetService("ReplicatedStorage").Shared.Config)

export type Plot = {
	herbId: string,
	plantedAt: number, -- os.time()
	sizeId: number,
	mutationId: string?,
}

export type EggItem = {
	beastId: string,
	rarity: number,
	sizeId: number,
}

export type BeastItem = {
	beastId: string,
	rarity: number,
	sizeId: number,
	hatchedAt: number,
}

export type Data = {
	dataVersion: number,

	-- Kultivasi
	tier: number,
	level: number,
	qi: number, -- progres di level saat ini (bukan total)
	lastBreakthroughAt: number, -- 0 = belum pernah
	breakthroughReadyAt: number, -- terobosan tidak boleh dicoba sebelum waktu ini
	firstBreakthroughDone: boolean,
	starterPillGranted: boolean, -- Pil Terobosan pertama sudah diberikan (sekali seumur profil)

	-- Ekonomi
	spiritStones: number,

	-- Barang
	herbs: { [string]: number }, -- herbId -> jumlah (varian ukuran/mutasi menyusul di M3)
	pills: { [string]: number },
	eggs: { EggItem },

	-- Dunia pemain
	plots: { Plot },
	beasts: { BeastItem },

	-- Waktu
	createdAt: number,
	lastSeen: number, -- untuk Qi offline

	-- Statistik
	stats: {
		qiGainedTotal: number,
		qiGainedMonth: number,
		monthKey: string, -- "YYYY_MM" (UTC) bulan yang sedang dihitung di qiGainedMonth
	},
}

local Template: Data = {
	dataVersion = 1,

	tier = 1,
	level = 1,
	qi = 0,
	lastBreakthroughAt = 0,
	breakthroughReadyAt = 0,
	firstBreakthroughDone = false,
	starterPillGranted = false,

	spiritStones = Config.StartingSpiritStones,

	herbs = {},
	pills = {},
	eggs = {},

	plots = {},
	beasts = {},

	createdAt = 0,
	lastSeen = 0,

	stats = {
		qiGainedTotal = 0,
		qiGainedMonth = 0,
		monthKey = "",
	},
}

return Template
