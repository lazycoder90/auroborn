--!strict
-- Secret Realm pertama (M12). Realm baru = satu berkas data seperti ini + daftar di `init.luau`; kode membangun zona dari data.

local Realm = {
	id = "frozen_lotus_hollow",
	name = "Frozen Lotus Hollow",
	description = "A hidden valley of ice lotuses, guarded by a Frost Warden.",
	minTier = 2, -- tingkat minimal untuk masuk
	dailyTokenCap = 60, -- batas Realm Token per hari UTC per pemain
	-- Tampilan zona (warna dipakai bagian dunia; seni diganti kelak tanpa ubah kode)
	theme = {
		ground = { 190, 220, 240 },
		accent = { 150, 225, 255 },
		node = { 170, 235, 255 },
		heartNode = { 255, 255, 255 },
	},
	zoneCenter = { 0, 0, -300 }, -- pusat pulau zona (jauh dari hub)
	zoneRadius = 54,
	-- Titik simpul yang bisa dipanen. `count` posisi tersebar melingkar di radius `ring` (pecahan zoneRadius).
	nodes = {
		{
			id = "rime_blossom",
			name = "Rime Blossom",
			count = 5,
			ring = 0.55,
			tokens = 1,
			cooldownSeconds = 40, -- per pemain per simpul
			herb = { id = "moonleaf", sizeId = 3 },
		},
		{
			id = "ice_orchid",
			name = "Ice Orchid",
			count = 3,
			ring = 0.8,
			tokens = 2,
			cooldownSeconds = 90,
			herb = { id = "dewgrass", sizeId = 3 },
		},
	},
	-- Simpul pusat dijaga: lebih banyak token, herbal bermutasi khas realm.
	heart = {
		id = "heart_lotus",
		name = "Heart Lotus",
		tokens = 6,
		cooldownSeconds = 600,
		herb = { id = "dewgrass", sizeId = 4, mutationId = "prismatic" }, -- bernilai kecil sebagai pil; hadiah utama = token
		guardian = { name = "Frost Warden", patrolRadius = 12 },
	},
	-- Hadiah permanen yang bisa ditukar dengan Realm Token (hanya selama realm aktif + masa tenggang).
	rewards = {
		{ id = "aura_frost", kind = "aura", cosmeticId = "frost", cost = 60 },
		{ id = "title_wanderer", kind = "title", cosmeticId = "frost_wanderer", cost = 100 },
	},
}

export type Node = {
	id: string,
	name: string,
	count: number,
	ring: number,
	tokens: number,
	cooldownSeconds: number,
	herb: { id: string, sizeId: number, mutationId: string? },
}
export type Reward = { id: string, kind: string, cosmeticId: string, cost: number }

return Realm
