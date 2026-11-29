--!strict
-- Secret Realm kedua (M15). Bukti "realm baru = berkas data": hanya berkas ini + satu baris di `init.luau` + kosmetik di Data/Cosmetics
-- (plus generalisasi kecil server: penjaga, material, nama penjaga per realm).

local Realm = {
	id = "ember_caldera",
	name = "Ember Caldera",
	description = "A basin of cooling lava, guarded by a Magma Warden.",
	minTier = 3,
	dailyTokenCap = 60,
	theme = {
		ground = { 70, 48, 42 },
		accent = { 255, 110, 40 },
		node = { 255, 160, 70 },
		heartNode = { 255, 235, 170 },
		material = "Basalt", -- nama Enum.Material
	},
	zoneCenter = { 0, 0, -300 },
	zoneRadius = 54,
	nodes = {
		{
			id = "cinder_bloom",
			name = "Cinder Bloom",
			count = 6,
			ring = 0.5,
			tokens = 1,
			cooldownSeconds = 40,
			herb = { id = "moonleaf", sizeId = 3 },
		},
		{
			id = "magma_orchid",
			name = "Magma Orchid",
			count = 3,
			ring = 0.8,
			tokens = 2,
			cooldownSeconds = 90,
			herb = { id = "dewgrass", sizeId = 3 },
		},
	},
	heart = {
		id = "heart_of_caldera",
		name = "Heart of the Caldera",
		tokens = 6,
		cooldownSeconds = 600,
		herb = { id = "dewgrass", sizeId = 4, mutationId = "crimson" },
		-- Penjaga berbeda dari realm pertama: lebih cepat mengejar tetapi lebih lambat bereaksi (nilai bawaan dari init.luau bila tidak diisi).
		guardian = {
			name = "Magma Warden",
			patrolRadius = 14,
			chaseSpeed = 15.5,
			reactionSeconds = 1.8,
			aggroFactor = 1.5,
		},
	},
	rewards = {
		{ id = "aura_emberheart", kind = "aura", cosmeticId = "emberheart", cost = 60 },
		{ id = "title_caldera_walker", kind = "title", cosmeticId = "caldera_walker", cost = 100 },
	},
}

return Realm
