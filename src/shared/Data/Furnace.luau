--!strict
-- Konstanta tungku pil (M4). Angka awal; diseimbangkan penuh di M11 (uji pacing di tools/test/run.luau
-- menjaga laju Qi per slot tetap dekat target tiap tingkat).

local Furnace = {}

Furnace.UnlockTier = 2 -- tungku terbuka di Qi Gathering
Furnace.MaxSlots = 4 -- level 5 (3 slot) + bonus game pass; kapasitas nyata dari Data/Upgrades

-- Waktu seduh pil Qi = growSeconds x faktor x size.timeMult. Faktor 0,6 membuat satu slot menghasilkan
-- Qi/jam yang mendekati target tingkat tempat kelangkaan herbal itu relevan (lihat uji pacing).
Furnace.QiBrewFactor = 0.6

-- Makan herbal mentah: hanya sampai tingkat ini, dengan efisiensi di bawah pil. Menjembatani tutorial
-- (Mortal belum punya tungku tetapi butuh 100 Qi dalam ±5 menit).
Furnace.RawHerbMaxTier = 1
Furnace.RawHerbEfficiency = 0.5

export type Recipe = {
	rarity: number, -- kelangkaan herbal yang dibutuhkan (id di Rarities)
	count: number, -- jumlah herbal
	brewSeconds: number,
}

-- Pil Terobosan per tingkat ASAL (tingkat 1 memakai pil awal gratis). Maksimal 1 pil dipegang sekaligus
-- dan hanya bisa diseduh saat tidak memegang/menyeduh satu pun, jadi resep murah tidak bisa ditimbun
-- untuk tingkat yang lebih tinggi.
Furnace.BreakthroughRecipes = {
	[2] = { rarity = 2, count = 3, brewSeconds = 120 },
	[3] = { rarity = 3, count = 3, brewSeconds = 300 },
	[4] = { rarity = 4, count = 3, brewSeconds = 900 },
	[5] = { rarity = 5, count = 3, brewSeconds = 2700 },
	[6] = { rarity = 5, count = 5, brewSeconds = 5400 },
	[7] = { rarity = 6, count = 3, brewSeconds = 14400 },
} :: { [number]: Recipe }

return Furnace
