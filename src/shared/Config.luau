--!strict
-- Satu tempat untuk nama game dan konstanta global.
-- Mengganti nama game cukup dengan mengubah GameName.

local Config = {
	GameName = "Auroborn", -- nama kerja, nama final menyusul
	MaxPlayers = 8, -- 7 pemain + 1 admin (batas sebenarnya diatur di Place Settings)

	-- Admin ("Elder"): isi dengan UserId. Admin tidak ikut peringkat King.
	AdminUserIds = { 8440305291 } :: { number },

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
	MeditateQiFraction = 0.25, -- Qi meditasi = 25% dari laju Qi/jam yang diharapkan di tingkat itu
	BreakthroughSceneSeconds = 7, -- lama adegan terobosan sebelum hasil keluar
	BreakthroughBonusRadius = 40, -- pemain sedekat ini ikut dapat Qi saat terobosan berhasil
	BreakthroughBonusFraction = 0.05, -- bonus = 5% biaya level pemain itu

	-- Siklus dunia
	NestResetSeconds = 5 * 60,
	OfflineQiCapSeconds = 8 * 60 * 60,
}

return Config
