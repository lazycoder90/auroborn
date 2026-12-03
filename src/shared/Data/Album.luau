--!strict
-- Album koleksi (M15): tiga halaman (Herb, Beast, Cosmetics). Hadiah tonggak = Spirit Stone sekali, dan gelar "Collector" saat semua
-- halaman mencapai separuh. Tidak memberi Qi atau kecepatan. Angka Stone adalah titik awal dan disetel pemilik.

local Album = {}

export type Milestone = {
	id: string,
	page: string, -- "herbs" | "beasts" | "cosmetics" | "all" (semua halaman minimal sebesar persen ini)
	percent: number, -- 1..100
	stones: number,
	titleId: string?, -- gelar kosmetik yang diberikan (id di Data/Cosmetics.Titles)
}

Album.Pages = { "herbs", "beasts", "cosmetics" }

Album.Milestones = {
	{ id = "herbs_25", page = "herbs", percent = 25, stones = 200 },
	{ id = "herbs_50", page = "herbs", percent = 50, stones = 600 },
	{ id = "herbs_100", page = "herbs", percent = 100, stones = 2500 },
	{ id = "beasts_25", page = "beasts", percent = 25, stones = 200 },
	{ id = "beasts_50", page = "beasts", percent = 50, stones = 600 },
	{ id = "beasts_100", page = "beasts", percent = 100, stones = 2500 },
	{ id = "cosmetics_50", page = "cosmetics", percent = 50, stones = 400 },
	{ id = "cosmetics_100", page = "cosmetics", percent = 100, stones = 1500 },
	{ id = "collector", page = "all", percent = 50, stones = 1000, titleId = "collector" },
} :: { Milestone }

-- Kosmetik yang tidak dihitung di halaman Cosmetics (hadiah album sendiri).
Album.ExcludedCosmetics = { ["title:collector"] = true } :: { [string]: boolean }

return Album
