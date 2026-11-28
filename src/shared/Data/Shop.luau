--!strict
-- Konstanta toko bibit (M3). Stok dihitung deterministik dari nomor slot waktu, sehingga semua
-- server menghasilkan daftar yang sama dan "lihat stok berikutnya" cukup menghitung slot + 1.

local Shop = {}

export type RarityRule = {
	stock: number, -- jumlah di stok se-server per rotasi
	perPlayerCap: number, -- batas beli satu pemain per rotasi (agar veteran tidak menguras stok)
}

Shop.Slots = 6 -- jenis bibit berbeda per rotasi
Shop.GuaranteedRarity = 1 -- selalu ada satu bibit kelangkaan ini (pemula tidak pernah buntu)
Shop.MaxBuyQuantity = 10 -- batas jumlah per satu permintaan beli

-- Indeks = id kelangkaan (lihat Rarities).
Shop.ByRarity = {
	{ stock = 12, perPlayerCap = 4 }, -- 1 common
	{ stock = 8, perPlayerCap = 3 }, -- 2 uncommon
	{ stock = 4, perPlayerCap = 2 }, -- 3 rare
	{ stock = 2, perPlayerCap = 1 }, -- 4 epic
	{ stock = 1, perPlayerCap = 1 }, -- 5 legendary
	{ stock = 1, perPlayerCap = 1 }, -- 6 mythic
} :: { RarityRule }

return Shop
