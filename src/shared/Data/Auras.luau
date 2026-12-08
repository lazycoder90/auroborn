--!strict
-- Definisi aura per tingkat kultivasi. Hanya data: AuraController (klien) merakit efeknya.
-- Warna = {r, g, b} 0-255; vektor = {x, y, z}; rentang = {min, max} atau {awal, akhir}.
-- Tekstur diambil dari slot `Data/Assets` (bawaan Roblox sampai tekstur buatan sendiri diunggah).

local Assets = require(script.Parent.Assets)

local Auras = {}

local SPARKLE = Assets.texture("spark")
local SMOKE = Assets.texture("mist")
local PETAL = Assets.texture("petal")
local SOFT = Assets.texture("soft_dot")

export type Light = { color: { number }, brightness: number, range: number }

export type Tier = {
	name: string,
	light: Light?,
	shape: string, -- nama wujud (ditampilkan UI/pratinjau)
	layers: { any },
}

-- Jenis lapisan (`kind`). Semua boleh memakai `minLevel` (baru muncul di level itu: wujud dirakit bertahap)
-- dan `lite = true` (tetap digambar pada detail ringan, supaya siluet wujud terlihat dari jauh).
--   emitter  partikel dari satu titik
--   orbit    benda Neon mengitari tubuh (jumlah bisa naik per level)
--   trail    jejak cahaya di kaki
--   statue   benda Neon menempel di tubuh (goyang/kepak opsional)
--   bolt     petir sesaat ke tanah sekitar
--   ring     cakram bergambar (rune, teratai, matahari, halo) yang berputar; datar atau tegak (`angles`)
--   ribbon   pita Qi melengkung dari tanah sekitar ke tubuh, berputar
--   fan      roda benda (pedang) tegak di punggung, berputar
--   ghost    salinan tembus pandang avatar pemain (kembaran jiwa / raksasa Dharma), meniru geraknya
--   beast    roh binatang raksasa dari spesies pendamping pemain
--   footstep cakram yang mekar di tanah tiap beberapa langkah
Auras.Kinds = {
	emitter = true,
	orbit = true,
	trail = true,
	statue = true,
	bolt = true,
	ring = true,
	ribbon = true,
	fan = true,
	ghost = true,
	beast = true,
	footstep = true,
}

-- Nilai yang tumbuh linear dari level 1 ke 10: `{awal, akhir}`.
function Auras.grow(range: { number }, level: number): number
	local t = math.clamp((level - 1) / 9, 0, 1)
	return range[1] + (range[2] - range[1]) * t
end

-- Lapisan sudah terbuka di level ini?
function Auras.unlocked(layer: any, level: number): boolean
	return layer.minLevel == nil or level >= layer.minLevel
end

-- Skala salinan avatar / roh binatang pada level tertentu.
function Auras.scaleOf(layer: any, level: number): number
	return Auras.grow(layer.scale, level)
end

-- Tinggi pusat salinan avatar di atas akar pemilik supaya kakinya `lift` stud di atas tanah.
-- `rootHeight` = jarak akar avatar ke telapak kaki (berbeda tiap avatar; diukur klien).
function Auras.ghostHeight(scale: number, lift: number, rootHeight: number): number
	return rootHeight * (scale - 1) + lift
end

-- Intensitas 0.4 (level 1) sampai 1.0 (level 10): aura makin terang tiap level.
function Auras.intensity(level: number): number
	local t = math.clamp((level - 1) / 9, 0, 1)
	return 0.4 + 0.6 * t
end

-- Jumlah benda yang mengorbit; bisa bertambah seiring level (`countPerLevels`).
function Auras.orbitCount(layer: any, level: number): number
	if layer.count ~= nil then
		return layer.count
	end
	local count = (layer.countBase or 1) + math.floor((level - 1) / (layer.countPerLevels or 3))
	return if layer.countMax then math.min(count, layer.countMax) else count
end

Auras.Tiers = {
	-- 1. Mortal - "Napas": hanya uap napas tipis. Sengaja polos supaya tingkat berikutnya terasa.
	{
		name = "Mortal",
		shape = "Breath",
		layers = {
			{
				kind = "emitter",
				offset = { 0, 1.6, -0.6 },
				texture = SMOKE,
				color = { 225, 235, 245 },
				color2 = { 255, 255, 255 },
				rate = 3,
				lifetime = { 1, 1.6 },
				speed = { 0.3, 0.7 },
				size = { 0.4, 1.3 },
				transparency = { 0.75, 1 },
				lightEmission = 0,
				spread = 25,
				accel = { 0, 0.5, 0 },
			},
		},
	},

	-- 2. Qi Gathering - "Pusaran Qi": pita Qi berputar masuk ke perut, kuncup teratai mekar di kaki.
	{
		name = "Qi Gathering",
		shape = "Qi Vortex",
		light = { color = { 210, 235, 255 }, brightness = 0.5, range = 9 },
		layers = {
			{
				kind = "ribbon",
				lite = true,
				countBase = 2,
				countPerLevels = 3, -- 2 pita di level 1, 5 di level 10
				radius = { 3, 4.6 },
				y0 = -2.7,
				y1 = 0.9,
				speed = 80,
				width = 0.75,
				curve = 4.5,
				color = { 120, 190, 255 },
			},
			{
				kind = "ring",
				lite = true,
				texture = "lotus",
				ground = 0.08, -- stud di atas tanah (tanah dihitung dari tinggi avatar)
				diameter = { 2.5, 7 }, -- kuncup di level 1, mekar penuh di level 10
				spin = 12,
				color = { 150, 205, 255 },
				transparency = 0.25,
			},
			{
				kind = "emitter",
				offset = { 0, -2.8, 0 },
				texture = SMOKE,
				color = { 120, 150, 215 },
				color2 = { 170, 195, 240 },
				rate = 10,
				lifetime = { 1.8, 2.8 },
				speed = { 0.3, 1 },
				size = { 2, 4 },
				transparency = { 0.8, 1 },
				lightEmission = 0.3,
				spread = 180,
				accel = { 0, 0.8, 0 },
			},
			{
				kind = "emitter",
				offset = { 0, 0, 0 },
				texture = SPARKLE,
				color = { 70, 130, 255 },
				color2 = { 150, 190, 255 },
				rate = 14,
				lifetime = { 1, 1.8 },
				speed = { 0.5, 1.5 },
				size = { 1.2, 0.2 },
				transparency = { 0.1, 1 },
				lightEmission = 0.4,
				spread = 180,
				accel = { 0, 1, 0 },
			},
		},
	},

	-- 3. Foundation - "Formasi Bagua": dua cakram rune berlawanan arah di tanah, pilar cahaya tumbuh per level.
	{
		name = "Foundation",
		shape = "Bagua Formation",
		light = { color = { 80, 170, 255 }, brightness = 0.9, range = 11 },
		layers = {
			{
				kind = "ring",
				lite = true,
				texture = "rune_ring",
				ground = 0.08, -- stud di atas tanah (tanah dihitung dari tinggi avatar)
				diameter = { 8, 11 },
				spin = 24,
				color = { 90, 180, 255 },
				transparency = 0.1,
			},
			{
				kind = "ring",
				texture = "rune_core",
				ground = 0.14,
				diameter = { 4, 5.5 },
				spin = -40,
				color = { 170, 225, 255 },
				transparency = 0.15,
				minLevel = 3,
			},
			{
				kind = "orbit",
				shape = "pillar",
				countBase = 2,
				countPerLevels = 1.5, -- 2 pilar di level 1, 8 di level 10
				countMax = 8,
				radius = 4.6,
				y = -0.6,
				speed = 24,
				size = { 0.28, 4.6, 0.28 },
				color = { 110, 195, 255 },
				transparency = 0.35,
			},
			{
				kind = "emitter",
				offset = { 0, -2.6, 0 },
				texture = SPARKLE,
				color = { 60, 140, 255 },
				color2 = { 150, 200, 255 },
				rate = 16,
				lifetime = { 1, 1.6 },
				speed = { 1, 2.5 },
				size = { 0.9, 0.15 },
				transparency = { 0.05, 1 },
				lightEmission = 0.5,
				spread = 25,
				accel = { 0, 2, 0 },
			},
		},
	},

	-- 4. Golden Core - "Matahari Inti": matahari di punggung dengan cincin armiler, inti emas di dada,
	-- riak emas tiap langkah.
	{
		name = "Golden Core",
		shape = "Core Sun",
		light = { color = { 255, 200, 70 }, brightness = 1.3, range = 13 },
		layers = {
			{
				kind = "ring",
				lite = true,
				texture = "soft_dot",
				offset = { 0, 2.2, 1.9 },
				angles = { 90, 0, 0 },
				diameter = { 3.2, 5 },
				spin = 0,
				color = { 255, 190, 60 },
				transparency = 0.05,
			},
			{
				kind = "ring",
				lite = true,
				texture = "ring",
				offset = { 0, 2.2, 1.85 },
				angles = { 90, 0, 0 },
				diameter = { 4.4, 6.6 },
				spin = 50,
				color = { 255, 215, 110 },
				transparency = 0.05,
			},
			{
				kind = "ring",
				texture = "ring_thin",
				offset = { 0, 2.2, 1.9 },
				angles = { 62, 30, 0 },
				diameter = { 5.4, 7.6 },
				spin = -70,
				color = { 255, 230, 150 },
				transparency = 0.1,
				minLevel = 3,
			},
			{
				kind = "ring",
				texture = "ring_thin",
				offset = { 0, 2.2, 1.9 },
				angles = { 118, -30, 0 },
				diameter = { 6, 8.4 },
				spin = 90,
				color = { 255, 240, 180 },
				transparency = 0.1,
				minLevel = 6,
			},
			{
				kind = "ring",
				texture = "star",
				offset = { 0, 0.6, -0.56 },
				angles = { 90, 0, 0 },
				diameter = { 0.9, 1.5 },
				spin = 30,
				color = { 255, 225, 130 },
				transparency = 0,
			},
			{
				kind = "orbit",
				shape = "ball",
				countBase = 1,
				countPerLevels = 3, -- 1 bola di level 1-3, sampai 4 bola di level 10
				radius = 3.6,
				y = 0.5,
				speed = 110,
				bob = { 0.6, 2 },
				size = { 0.7, 0.7, 0.7 },
				color = { 235, 125, 15 },
				transparency = 0.05,
			},
			{
				kind = "footstep",
				texture = "ring",
				color = { 255, 205, 80 },
				diameter = { 1.5, 5 }, -- mekar dari..sampai selama `lifetime`
				lifetime = 0.9,
				stride = 3.5,
				minLevel = 4,
			},
			{
				kind = "emitter",
				offset = { 0, 0, 0 },
				texture = SPARKLE,
				color = { 255, 185, 40 },
				color2 = { 255, 225, 120 },
				rate = 22,
				lifetime = { 1.2, 2 },
				speed = { 2, 5 },
				size = { 1.1, 0.2 },
				transparency = { 0.05, 1 },
				lightEmission = 0.4,
				spread = 180,
				accel = { 0, 1.5, 0 },
			},
		},
	},

	-- 5. Nascent Soul - "Jiwa Kembar": salinan tembus pandang avatar pemain melayang di belakang dan
	-- meniru geraknya; halo di belakang kepalanya.
	{
		name = "Nascent Soul",
		shape = "Twin Soul",
		light = { color = { 170, 215, 255 }, brightness = 1.5, range = 14 },
		layers = {
			{
				kind = "ghost",
				scale = { 1.15, 1.7 },
				lift = 2.4,
				back = 3.6,
				color = { 70, 150, 255 }, -- biru pekat: warna pucat memutih kena bloom
				transparency = { 0.75, 0.45 }, -- level 1 samar, level 10 pekat
				bob = { 0.35, 1.2 },
			},
			{
				kind = "ring",
				texture = "ring_thin",
				headOfGhost = true,
				angles = { 90, 0, 0 },
				diameter = { 3, 5.5 },
				spin = 30,
				color = { 190, 230, 255 },
				transparency = 0.05,
			},
			{
				kind = "ring",
				lite = true,
				texture = "rune_core",
				ground = 0.08, -- stud di atas tanah (tanah dihitung dari tinggi avatar)
				diameter = { 5, 7 },
				spin = 18,
				color = { 150, 205, 255 },
				transparency = 0.3,
			},
			{
				kind = "orbit",
				shape = "ball",
				countBase = 2,
				countPerLevels = 4, -- 2 bola roh di level 1-4, sampai 4 di level 10
				radius = 4,
				y = 1,
				speed = 70,
				bob = { 0.8, 1.6 },
				size = { 0.6, 0.6, 0.6 },
				color = { 150, 210, 255 },
				transparency = 0.15,
			},
			{
				kind = "emitter",
				offset = { 0, 1, 3 },
				texture = SOFT,
				color = { 150, 205, 255 },
				color2 = { 235, 245, 255 },
				rate = 20,
				lifetime = { 1.4, 2.4 },
				speed = { 1, 3 },
				size = { 0.7, 0.1 },
				transparency = { 0.2, 1 },
				lightEmission = 0.6,
				spread = 180,
				accel = { 0, 2.2, 0 },
			},
		},
	},

	-- 6. Spirit Transformation - "Roh Binatang": roh raksasa spesies pendamping pemain membentang di
	-- belakang; kelopak beterbangan.
	{
		name = "Spirit Transformation",
		shape = "Beast Spirit",
		light = { color = { 255, 190, 225 }, brightness = 1.7, range = 15 },
		layers = {
			{
				kind = "beast",
				fallback = "spirit_crane", -- pemain tanpa pendamping
				scale = { 1.6, 3 },
				lift = 2.5,
				back = 5,
				color = { 255, 90, 170 },
				transparency = { 0.75, 0.5 },
				bob = { 0.5, 0.9 },
			},
			{
				kind = "ring",
				lite = true,
				texture = "lotus",
				ground = 0.08, -- stud di atas tanah (tanah dihitung dari tinggi avatar)
				diameter = { 7, 10 },
				spin = -14,
				color = { 255, 175, 220 },
				transparency = 0.15,
			},
			{
				kind = "orbit",
				shape = "blade",
				countBase = 2,
				countPerLevels = 3, -- 2 pedang di level 1-3, sampai 5 di level 10
				radius = 4.4,
				y = 1.4,
				speed = 95,
				bob = { 0.5, 2 },
				size = { 0.16, 2, 0.16 },
				color = { 170, 215, 255 },
				transparency = 0.1,
			},
			{
				kind = "emitter",
				offset = { 0, 3, 2 },
				texture = PETAL,
				color = { 255, 160, 210 },
				color2 = { 255, 225, 240 },
				rate = 16,
				lifetime = { 2, 3.2 },
				speed = { 1, 3 },
				size = { 0.7, 0.5 },
				transparency = { 0.05, 1 },
				lightEmission = 0.2,
				spread = 180,
				accel = { 0, -1.2, 0 },
			},
			{ kind = "trail", color = { 255, 190, 225 }, lifetime = 0.9, width = 1.8, y = -2.6 },
		},
	},

	-- 7. Tribulation - "Roda Pedang Petaka": pusaran awan pribadi, petir, roda pedang roh di punggung,
	-- retakan menyala di tanah.
	{
		name = "Tribulation",
		shape = "Calamity Sword Wheel",
		light = { color = { 165, 95, 255 }, brightness = 1.9, range = 16 },
		layers = {
			{
				kind = "fan",
				lite = true,
				shape = "blade",
				countBase = 3,
				countPerLevels = 1.5, -- 3 pedang di level 1, 9 di level 10
				countMax = 9,
				radius = 3.2,
				offset = { 0, 1.6, 1.7 },
				speed = 40,
				size = { 0.5, 2.6, 0.14 },
				color = { 150, 95, 255 },
				transparency = 0.1,
			},
			{
				kind = "ring",
				texture = "ring_thin",
				offset = { 0, 1.6, 1.75 },
				angles = { 90, 0, 0 },
				diameter = { 4, 4.6 },
				spin = -60,
				color = { 190, 140, 255 },
				transparency = 0.1,
			},
			{
				kind = "ring",
				texture = "mist",
				raw = true, -- awan gelap tidak diwarnai tint
				dark = true,
				offset = { 0, 9, 0 },
				diameter = { 12, 20 },
				spin = 35,
				color = { 70, 50, 110 },
				transparency = 0.15,
			},
			{
				kind = "ring",
				texture = "ring",
				offset = { 0, 8.9, 0 },
				diameter = { 5, 9 },
				spin = -90,
				color = { 190, 140, 255 },
				transparency = 0.2,
				minLevel = 3,
			},
			{
				kind = "ring",
				texture = "crack",
				ground = 0.08, -- stud di atas tanah (tanah dihitung dari tinggi avatar)
				diameter = { 7, 13 },
				spin = 0,
				color = { 200, 130, 255 },
				transparency = 0.1,
				minLevel = 4,
			},
			{
				kind = "bolt",
				color = { 195, 145, 255 },
				interval = { 0.35, 1.1 },
				reach = 9,
				from = { 0, 8.6, 0 },
			},
			{
				kind = "bolt",
				color = { 225, 190, 255 },
				interval = { 0.6, 1.6 },
				reach = 12,
				from = { 0, 8.6, 0 },
				minLevel = 5,
			},
			{
				kind = "emitter",
				offset = { 0, 0, 0 },
				texture = SPARKLE,
				color = { 170, 100, 255 },
				color2 = { 235, 200, 255 },
				rate = 28,
				lifetime = { 0.6, 1.2 },
				speed = { 3, 7 },
				size = { 0.9, 0.1 },
				transparency = { 0, 1 },
				lightEmission = 0.7,
				spread = 180,
				accel = { 0, 0, 0 },
			},
		},
	},

	-- 8. Immortal - "Dharma Agung": raksasa tembus pandang di belakang yang meniru gerak pemain, halo
	-- langit, sayap, pilar cahaya, teratai mekar di tiap jejak, cincin langit di atas.
	{
		name = "Immortal",
		shape = "Grand Dharma",
		light = { color = { 255, 235, 170 }, brightness = 2.3, range = 20 },
		layers = {
			{
				kind = "ghost",
				scale = { 3.5, 7.5 }, -- level 10: ~40 stud
				lift = 0,
				back = { 7, 13 },
				color = { 255, 220, 130 },
				transparency = { 0.85, 0.6 },
				bob = { 0.6, 0.6 },
			},
			{
				kind = "ring",
				texture = "rune_ring",
				headOfGhost = true, -- ditaruh di belakang kepala raksasa (dihitung dari skalanya)
				angles = { 90, 0, 0 },
				diameter = { 9, 20 },
				spin = 14,
				color = { 255, 225, 130 },
				transparency = 0.05,
			},
			{
				kind = "ring",
				texture = "ring_thin",
				headOfGhost = true,
				angles = { 90, 0, 0 },
				diameter = { 12, 26 },
				spin = -22,
				color = { 255, 240, 190 },
				transparency = 0.1,
				minLevel = 4,
			},
			{
				kind = "ring",
				texture = "rune_ring",
				offset = { 0, 46, 0 },
				diameter = { 30, 70 },
				spin = 6,
				color = { 255, 230, 160 },
				transparency = 0.35,
				minLevel = 7,
			},
			{
				kind = "ring",
				lite = true,
				texture = "lotus",
				ground = 0.08, -- stud di atas tanah (tanah dihitung dari tinggi avatar)
				diameter = { 8, 12 },
				spin = 10,
				color = { 255, 225, 140 },
				transparency = 0.1,
			},
			{
				kind = "statue",
				parts = {
					-- lingkaran cahaya di atas kepala
					{
						shape = "cylinder",
						size = { 0.22, 3.4, 3.4 },
						offset = { 0, 3.7, 0 },
						angles = { 0, 0, 90 },
						color = { 255, 225, 120 },
						transparency = 0.1,
						bob = { 0.15, 1.2 },
					},
					-- sayap energi (tiga bilah per sisi, mengepak pelan)
					{
						shape = "block",
						size = { 0.2, 2.7, 0.8 },
						offset = { -1.5, 1.6, 1.1 },
						angles = { 0, 0, 38 },
						color = { 255, 238, 175 },
						transparency = 0.3,
						flap = { 10, 1.8, -1 },
					},
					{
						shape = "block",
						size = { 0.2, 2.2, 0.7 },
						offset = { -2.3, 0.8, 1.3 },
						angles = { 0, 0, 58 },
						color = { 255, 238, 175 },
						transparency = 0.4,
						flap = { 12, 1.8, -1 },
					},
					{
						shape = "block",
						size = { 0.2, 1.7, 0.6 },
						offset = { -2.8, -0.1, 1.5 },
						angles = { 0, 0, 76 },
						color = { 255, 238, 175 },
						transparency = 0.5,
						flap = { 14, 1.8, -1 },
					},
					{
						shape = "block",
						size = { 0.2, 2.7, 0.8 },
						offset = { 1.5, 1.6, 1.1 },
						angles = { 0, 0, -38 },
						color = { 255, 238, 175 },
						transparency = 0.3,
						flap = { 10, 1.8, 1 },
					},
					{
						shape = "block",
						size = { 0.2, 2.2, 0.7 },
						offset = { 2.3, 0.8, 1.3 },
						angles = { 0, 0, -58 },
						color = { 255, 238, 175 },
						transparency = 0.4,
						flap = { 12, 1.8, 1 },
					},
					{
						shape = "block",
						size = { 0.2, 1.7, 0.6 },
						offset = { 2.8, -0.1, 1.5 },
						angles = { 0, 0, -76 },
						color = { 255, 238, 175 },
						transparency = 0.5,
						flap = { 14, 1.8, 1 },
					},
					-- pilar cahaya ke langit
					{
						shape = "cylinder",
						size = { 120, 2.2, 2.2 },
						offset = { 0, 60, 0 },
						angles = { 0, 0, 90 },
						color = { 255, 235, 160 },
						transparency = 0.9,
					},
				} :: { any },
			},
			{
				kind = "footstep",
				texture = "lotus",
				color = { 255, 225, 140 },
				diameter = { 1.5, 6 },
				lifetime = 1.6,
				stride = 3,
			},
			{
				kind = "emitter",
				offset = { 0, 0, 0 },
				texture = SPARKLE,
				color = { 255, 230, 140 },
				color2 = { 255, 250, 215 },
				rate = 34,
				lifetime = { 1.5, 2.6 },
				speed = { 2, 6 },
				size = { 1.3, 0.2 },
				transparency = { 0.02, 1 },
				lightEmission = 0.5,
				spread = 180,
				accel = { 0, 2.5, 0 },
			},
			{
				kind = "emitter",
				offset = { 0, 6, 3 },
				texture = Assets.texture("feather"),
				color = { 255, 240, 190 },
				color2 = { 255, 255, 235 },
				rate = 8,
				lifetime = { 2.5, 4 },
				speed = { 0.5, 2 },
				size = { 1, 0.8 },
				transparency = { 0.1, 1 },
				lightEmission = 0.3,
				spread = 180,
				accel = { 0, -1, 0 },
				minLevel = 5,
			},
		},
	},
} :: { Tier }

-- Mahkota King (atribut Player "KingRank" = 1): cincin emas + 5 duri di atas kepala; terlihat semua pemain, di tingkat mana pun.
local crownParts: { any } = {
	{
		shape = "cylinder",
		size = { 0.25, 2.5, 2.5 },
		offset = { 0, 3.25, 0 },
		angles = { 0, 0, 90 },
		color = { 255, 205, 70 },
		transparency = 0.05,
		bob = { 0.12, 1.4 },
	},
}
for i = 0, 4 do
	local a = math.rad(i * 72)
	table.insert(crownParts, {
		shape = "block",
		size = { 0.22, 0.95, 0.22 },
		offset = { math.sin(a) * 1.15, 3.8, math.cos(a) * 1.15 },
		color = { 255, 225, 110 },
		transparency = 0.05,
		bob = { 0.12, 1.4 },
	})
end
Auras.Crown = { kind = "statue", parts = crownParts } :: any

return Auras
