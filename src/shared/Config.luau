--!strict
-- Satu tempat untuk nama game dan konstanta global.
-- Mengganti nama game cukup dengan mengubah GameName.

local Config = {
	GameName = "Auroborn", -- nama kerja, nama final menyusul
	MaxPlayers = 8, -- 7 pemain + 1 admin (batas sebenarnya diatur di Place Settings)

	-- Admin ("Elder"): isi dengan UserId. Admin tidak ikut peringkat King.
	AdminUserIds = {} :: { number },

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

	-- Siklus dunia
	NestResetSeconds = 5 * 60,
	OfflineQiCapSeconds = 8 * 60 * 60,
}

return Config
