--!strict
-- Gelar "Cultivation King" bulanan (M10): angka dan hadiah. Robux tidak terlibat; hadiah tidak pernah berupa tingkat.

local King = {}

King.BoardSize = 10 -- papan peringkat 10 besar
King.ConfirmWindowSeconds = 48 * 60 * 60 -- pemenang sah otomatis bila admin tidak menolak dalam waktu ini
King.HistoryKeep = 36 -- jumlah periode terakhir yang disimpan di riwayat
King.PollSeconds = 30
King.FinalizeGraceSeconds = 120 -- periode baru ditutup resmi setelah masa tenggang ini (skor terakhir dari semua server sempat masuk)
King.CatchUpPeriods = 3 -- periode terakhir yang disusul bila terlewat (server mati saat pergantian) -- selang pengiriman skor, pengecekan periode, dan penyegaran riwayat

-- Skor bulanan hanya dari Qi AKTIVITAS (keputusan pemilik, opsi b): meditasi, binatang (online), pil, herbal mentah. Tidak dihitung:
-- misi, login, offline, bonus saksi terobosan, bantuan Elder, dan Qi debug. Daftar putih: sumber Qi baru tidak otomatis masuk skor.
King.ScoreSources = {
	meditation = true,
	beast = true,
	pill = true,
	raw_herb = true,
} :: { [string]: boolean }

-- Spirit Stone untuk peringkat 2..10 (peringkat 1 mendapat gelar, mahkota, dan lencana, bukan Stone).
King.RankStones = {
	[2] = 6000,
	[3] = 5000,
	[4] = 4000,
	[5] = 3000,
	[6] = 2500,
	[7] = 2000,
	[8] = 1500,
	[9] = 1000,
	[10] = 800,
} :: { [number]: number }

return King
