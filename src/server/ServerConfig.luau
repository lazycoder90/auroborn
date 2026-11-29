--!strict
-- Konfigurasi KHUSUS SERVER. Folder ini dipetakan ke ServerScriptService, jadi tidak pernah
-- direplikasi ke klien. Hal yang tidak boleh terbaca pemain (daftar admin, kunci, dsb.)
-- ditaruh di sini, bukan di shared/Config.

local ServerConfig = {
	-- Admin ("Elder"): UserId. Admin tidak ikut peringkat King.
	AdminUserIds = { 8440305291 } :: { number },

	-- Periode King dalam detik; nil = bulan kalender UTC. Hanya dipakai uji (debug /kingperiod) agar "bulan" bisa dipendekkan.
	KingPeriodSeconds = nil :: number?,
	-- Jendela konfirmasi admin dalam detik; nil = Data/King.ConfirmWindowSeconds (48 jam). Hanya uji.
	KingConfirmWindowSeconds = nil :: number?,
}

return ServerConfig
