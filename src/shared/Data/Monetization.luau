--!strict
-- Parameter efek produk Robux (M8). Harga Robux ditetapkan di Creator Dashboard, BUKAN di sini; yang di sini hanya
-- efeknya (durasi, pengali, jumlah). Angka awal, diseimbangkan di M11. Tingkat kultivasi tidak pernah dijual.

local Monetization = {}

Monetization.DoubleQiSeconds = 15 * 60
Monetization.DoubleQiMultiplier = 2
Monetization.LuckSeconds = 15 * 60
Monetization.LuckPotionBoost = 1.5 -- pengali bobot ukuran besar (>= ukuran 4) selama ramuan aktif
Monetization.LuckMutationMultiplier = 1.5 -- pengali peluang mutasi saat ramuan aktif
Monetization.LuckPassBoost = 1.1 -- game pass Fortune: +10% bobot ukuran besar (permanen)
Monetization.RunSeconds = 10 * 60
Monetization.RunPotionMultiplier = 1.25
Monetization.RunPassMultiplier = 1.2
Monetization.FasterTimersMultiplier = 1.25 -- game pass: timer 25% lebih cepat (untuk timer yang BARU dimulai)
Monetization.LongOfflineSeconds = 16 * 60 * 60 -- game pass: batas Qi offline 8 jam -> 16 jam
Monetization.ProtectGraceSeconds = 5 -- jimat pelindung: penjaga tidak bisa menangkap selama ini setelah tertangkap
Monetization.CallPhenomenonCooldownSeconds = 5 * 60 -- jeda antar "panggil fenomena" (se-server)
Monetization.PendingSeconds = 120 -- pilihan target pembelian berlaku selama ini
Monetization.ReceiptKeep = 200 -- jumlah tanda terima terakhir yang diingat per pemain (anti pembelian ganda)

-- Paket Spirit Stone (harga bibit termurah 10, termahal 150.000).
Monetization.StonePacks = {
	StonePackSmall = 1000,
	StonePackMedium = 6000,
	StonePackLarge = 20000,
} :: { [string]: number }

-- Produk/pass yang mengubah hasil ACAK dan berbayar: tunduk pada kebijakan "paid random items"
-- (peluang ditampilkan; dimatikan bila PolicyService membatasi pemain).
Monetization.PaidRandom = {
	StonePackSmall = true,
	StonePackMedium = true,
	StonePackLarge = true,
	RestockShop = true, -- stok toko diundi acak
	RefillNest = true, -- telur sarang diundi acak
	LuckPotion = true,
	LuckBoost = true,
} :: { [string]: boolean }

-- Pass yang belum dikerjakan di tahap ini (ditunda): tidak bisa dibeli.
Monetization.Deferred = {
	SeasonPremium = "Season pass arrives with the first season (M12).",
} :: { [string]: string }

return Monetization
