--!strict
-- Secret Realm ketiga (M20): bukti kedua bahwa realm baru = satu berkas data + satu baris di `init.luau` + kosmetik di Data/Cosmetics.

local Realm = {
	id = "rime_spire",
	name = "Rime Spire",
	description = "A frozen needle of stone above the clouds, guarded by a Gale Warden.",
	minTier = 4,
	dailyTokenCap = 60,
	theme = {
		ground = { 150, 175, 190 },
		accent = { 120, 210, 230 },
		node = { 150, 235, 220 },
		heartNode = { 235, 255, 250 },
		material = "Slate", -- nama Enum.Material
	},
	zoneCenter = { 0, 0, -300 },
	zoneRadius = 54,
	nodes = {
		{
			id = "gale_lily",
			name = "Gale Lily",
			count = 6,
			ring = 0.5,
			tokens = 1,
			cooldownSeconds = 40,
			herb = { id = "moonleaf", sizeId = 3 },
		},
		{
			id = "spire_orchid",
			name = "Spire Orchid",
			count = 3,
			ring = 0.8,
			tokens = 2,
			cooldownSeconds = 90,
			herb = { id = "dewgrass", sizeId = 3 },
		},
	},
	heart = {
		id = "heart_of_spire",
		name = "Heart of the Spire",
		tokens = 6,
		cooldownSeconds = 600,
		herb = { id = "dewgrass", sizeId = 4 },
		guardian = {
			name = "Gale Warden",
			patrolRadius = 16,
			chaseSpeed = 14.5,
			reactionSeconds = 1.4,
			aggroFactor = 1.7,
		},
	},
	rewards = {
		{ id = "sword_frostblade", kind = "sword", cosmeticId = "frostblade", cost = 120 },
		{ id = "title_spire_climber", kind = "title", cosmeticId = "spire_climber", cost = 100 },
	},
}

return Realm
