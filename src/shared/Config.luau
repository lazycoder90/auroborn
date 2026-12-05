--!strict
-- Satu tempat untuk nama game dan konstanta global.
-- Mengganti nama game cukup dengan mengubah GameName.

local Config = {
	GameName = "Auroborn", -- nama kerja, nama final menyusul
	MaxPlayers = 8, -- 7 pemain + 1 admin (batas sebenarnya diatur di Place Settings)

	-- Catatan: daftar admin ada di src/server/ServerConfig.luau (server saja); modul ini terbaca klien.

	-- Penyimpanan data
	DataStoreName = "PlayerData_v1",
	AutosaveSeconds = 60,
	SessionLockTimeoutSeconds = 180, -- kunci sesi dianggap basi bila tidak diperbarui selama ini
	LoadRetries = 5,
	LoadRetryDelaySeconds = 2,
	ReleaseSaveRetries = 4, -- penyimpanan saat pemain keluar / server mati
	ReleaseSaveRetryDelaySeconds = 1.5,
	GetDataCooldownSeconds = 0.5,

	-- Awal permainan
	StartingSpiritStones = 50,
	StartingPlots = 4,
	TutorialGrowSeconds = 10, -- bibit pertama pemain baru

	-- Kultivasi
	MeditateQiFraction = 0.4, -- Qi meditasi = 40% dari laju Qi/jam yang diharapkan di tingkat itu (M11: dari 25%)
	BreakthroughSceneSeconds = 7, -- lama adegan terobosan sebelum hasil keluar
	BreakthroughLiftStuds = 3, -- M16: pemain melayang setinggi ini selama adegan (dijangkar server)
	BreakthroughLiftSeconds = 1.5, -- lama naik sampai tinggi penuh
	BreakthroughBonusRadius = 40, -- pemain sedekat ini ikut dapat Qi saat terobosan berhasil
	BreakthroughBonusFraction = 0.05, -- bonus = 5% biaya level pemain itu
	-- Resonansi meditasi (M15): bermeditasi dekat ResonanceMinOthers pemain lain yang juga bermeditasi -> pengali kecil.
	-- Pengaruh pacing < 5%/hari: hanya berlaku saat 3+ pemain duduk bersama (lihat docs/design/balance-m11.md).
	ResonanceMultiplier = 1.15,
	ResonanceRadius = 8, -- stud, jarak mendatar ke meditator lain (inklusif)
	ResonanceMinOthers = 2,

	-- Toko & kebun (M3)
	ShopRotationSeconds = 5 * 60, -- stok toko berganti tiap 5 menit (selaras dengan reset sarang)
	PlotsPerIsland = 16, -- slot tanam fisik per pulau (4x4); yang terbuka mengikuti level upgrade petak (M22)
	PlotInteractDistance = 16, -- jarak maksimum pemain ke petak (diperiksa di server)
	ShopInteractDistance = 28, -- jarak maksimum ke kios toko / lapak jual
	MaxStones = 9e15, -- batas aman presisi angka (2^53 ~ 9,007e15)
	MaxItemCount = 1e6,

	-- Fenomena langit & Urat Roh (M6)
	PhenomenonSlotSeconds = 5 * 60, -- fenomena berganti per slot ini (deterministik, sama di semua server)

	-- Sarang & telur (M5)
	NestInteractDistance = 14, -- jarak maksimum ke sarang untuk mengambil telur
	AltarInteractDistance = 22, -- jarak maksimum ke altar tetas di pulau sendiri
	ShrineInteractDistance = 16, -- jarak maksimum ke kuil jalan peziarah untuk ritual upgrade altar (M22)
	UpgradeBedDistance = 40, -- jarak maksimum ke pusat bedeng pulau sendiri untuk upgrade petak (M22)
	FurnaceInteractDistance = 22, -- jarak maksimum ke tungku pulau sendiri (diperiksa di server)
	ReliefSeedHerbId = "moonleaf", -- bibit bantuan bila pemain buntu (tanpa uang, bibit, herbal, atau tanaman)

	-- Rutinitas & pemain baru (M7)
	OfflineTierCapFraction = 0.35, -- sekali kembali, Qi offline maksimal pecahan ini dari total Qi tingkat (tingkat awal tidak terlewati)
	OfflineEfficiency = 0.75, -- Qi offline = (binatang + meditasi dasar) x lama x ini
	MinOfflineSeconds = 60, -- kurang dari ini tidak dihitung (mencegah keluar-masuk cepat)
	NewbieBonusSeconds = 3 * 24 * 60 * 60, -- bonus pemula berlaku sejak profil dibuat
	NewbieQiMultiplier = 2,

	-- Siklus dunia
	NestResetSeconds = 5 * 60,
	OfflineQiCapSeconds = 8 * 60 * 60,

	-- Pacing M12 (temuan audit M11): kembali berulang tidak menggandakan Qi, meditasi diam tidak tanpa batas, binatang tidak melampaui target.
	OfflineCreditRefillSeconds = 24 * 60 * 60, -- jatah detik offline terisi penuh (OfflineQiCapSeconds) dalam waktu ini, bergulir
	MeditateFullSecondsPerDay = 2 * 60 * 60, -- meditasi hari UTC ini: penuh sampai sekian detik
	MeditateReducedFactor = 0.25, -- setelah itu, hasil meditasi dikalikan ini sampai hari UTC berikutnya
	BeastQiCapFraction = 1.2, -- Qi/detik total semua binatang dibatasi pecahan ini dari laju Qi/jam target tingkat pemain
}

return Config
