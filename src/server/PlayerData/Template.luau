--!strict
-- Bentuk data pemain baru. Kunci yang ditambahkan di sini otomatis diisi ke pemain lama
-- (TableUtil.reconcile). Mengubah makna/bentuk kunci yang sudah ada butuh migrasi, jadi
-- naikkan `dataVersion` dan tulis migrasinya di PlayerData/init.luau.

local Shared = game:GetService("ReplicatedStorage").Shared
local AlbumMath = require(Shared.AlbumMath)
local BlessingMath = require(Shared.BlessingMath)
local Config = require(Shared.Config)
local EggActions = require(Shared.EggActions)
local FurnaceActions = require(Shared.FurnaceActions)
local GardenMath = require(Shared.GardenMath)
local ProductMath = require(Shared.ProductMath)
local RoutineActions = require(Shared.RoutineActions)
local SecretRealmMath = require(Shared.SecretRealmMath)
local SeasonMath = require(Shared.SeasonMath)
local CodesMath = require(Shared.CodesMath)
local SettingsMath = require(Shared.SettingsMath)
local TrainingMath = require(Shared.TrainingMath)

export type Plot = GardenMath.Plot
export type Brew = FurnaceActions.Brew
export type Incubation = EggActions.Incubation
export type Routine = RoutineActions.Routine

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
	seeds: { [string]: number }, -- herbId -> jumlah bibit
	herbs: { [string]: number }, -- kunci item "herbId|sizeId|mutationId" (lihat ItemKey) -> jumlah
	pills: { [string]: number },
	eggs: { EggItem },

	-- Dunia pemain
	plots: { [string]: Plot }, -- kunci "1".."16" (nomor slot tanam); tidak ada kunci = petak kosong
	furnace: { [string]: Brew }, -- kunci "1".."4" (slot tungku); tidak ada kunci = slot kosong
	beasts: { BeastItem },
	hatchery: { [string]: Incubation }, -- kunci "1".."5" (slot altar tetas)
	companion: number, -- indeks di beasts yang mengikuti pemain; 0 = tidak ada (M15)
	upgrades: { garden: number, furnace: number, altar: number }, -- level upgrade stasiun 1..5 (M22, Data/Upgrades)

	-- Rutinitas & pemain baru (M7)
	monetization: ProductMath.State, -- tanda terima, pass, boost, jimat (M8)
	king: { claimed: { [string]: boolean }, formerKing: boolean }, -- hadiah periode yang sudah diambil; lencana Former King (M10)
	routine: Routine, -- login beruntun, misi harian/mingguan
	realm: SecretRealmMath.State, -- token dan hadiah Secret Realm (M12)
	season: SeasonMath.State, -- poin dan hadiah Season Pass (M12)
	blessing: BlessingMath.State, -- Merit berkah senior dan hadiah yang sudah diberikan (M15)
	album: AlbumMath.State, -- album koleksi: penemuan dan tonggak yang diklaim (M15)
	training: TrainingMath.State, -- waktu terbaik dan peringkat Agility (M15)
	codes: CodesMath.State, -- kode tebus yang sudah dipakai (M19)
	settings: SettingsMath.State, -- pengaturan pemain: volume, skala UI, kurangi gerakan, dll (M19)
	tutorial: { step: number }, -- alur 5 menit pertama (6 = selesai)

	-- Waktu
	createdAt: number,
	lastSeen: number, -- untuk Qi offline

	-- Statistik
	stats: {
		qiGainedTotal: number,
		qiGainedMonth: number, -- Qi aktivitas periode King berjalan (mingguan sejak M27; nama lama dipertahankan agar profil tidak perlu migrasi)
		monthKey: string, -- "YYYY_MM" (UTC) bulan yang sedang dihitung di qiGainedMonth
	},
}

local Template: Data = {
	dataVersion = 2,

	tier = 1,
	level = 1,
	qi = 0,
	lastBreakthroughAt = 0,
	breakthroughReadyAt = 0,
	firstBreakthroughDone = false,
	starterPillGranted = false,

	spiritStones = Config.StartingSpiritStones,

	seeds = { moonleaf = 1 }, -- bibit pertama pemain baru (tutorial); profil lama tidak terpengaruh
	herbs = {},
	pills = {},
	eggs = {},

	plots = {},
	furnace = {},
	beasts = {},
	hatchery = {},
	companion = 0,
	upgrades = { garden = 1, furnace = 1, altar = 1 },

	monetization = ProductMath.newState(),
	king = { claimed = {}, formerKing = false },
	routine = RoutineActions.newRoutine(),
	realm = SecretRealmMath.newState(),
	season = SeasonMath.newState(),
	blessing = BlessingMath.newState(),
	album = AlbumMath.newState(),
	training = TrainingMath.newState(),
	codes = CodesMath.newState(),
	settings = SettingsMath.newState(),
	tutorial = { step = 1 },

	createdAt = 0,
	lastSeen = 0,

	stats = {
		qiGainedTotal = 0,
		qiGainedMonth = 0,
		monthKey = "",
	},
}

return Template
