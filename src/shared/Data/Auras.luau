--!strict
-- Definisi aura per tingkat kultivasi. Hanya data: AuraController (klien) merakit efeknya.
-- Warna = {r, g, b} 0-255; vektor = {x, y, z}; rentang = {min, max} atau {awal, akhir}.
-- Tekstur bawaan Roblox dipakai sebagai pengganti sementara sampai tekstur buatan sendiri (Krita) siap.

local Auras = {}

local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

export type Light = { color: { number }, brightness: number, range: number }

export type Tier = {
	name: string,
	light: Light?,
	layers: { any }, -- tiap lapisan punya `kind`: "emitter" | "orbit" | "trail"
}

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
	return (layer.countBase or 1) + math.floor((level - 1) / (layer.countPerLevels or 3))
end

Auras.Tiers = {
	-- 1. Mortal: belum ada aura.
	{ name = "Mortal", layers = {} },

	-- 2. Qi Gathering: kabut putih di kaki.
	{
		name = "Qi Gathering",
		light = { color = { 210, 235, 255 }, brightness = 0.5, range = 9 },
		layers = {
			{
				kind = "emitter",
				offset = { 0, -2.8, 0 },
				texture = SMOKE,
				color = { 120, 150, 215 },
				color2 = { 170, 195, 240 },
				rate = 45,
				lifetime = { 1.8, 2.8 },
				speed = { 0.3, 1 },
				size = { 3, 6.5 },
				transparency = { 0.3, 1 },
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
				size = { 1.4, 0.2 },
				transparency = { 0.1, 1 },
				lightEmission = 0.2,
				spread = 180,
				accel = { 0, 1, 0 },
			},
		},
	},

	-- 3. Foundation: cincin cahaya biru berputar di tanah (garis putus-putus yang mengorbit).
	{
		name = "Foundation",
		light = { color = { 80, 170, 255 }, brightness = 0.9, range = 11 },
		layers = {
			{
				kind = "orbit",
				shape = "dash",
				count = 12,
				radius = 3.4,
				y = -2.8,
				speed = 70,
				size = { 0.35, 0.12, 1.2 },
				color = { 80, 170, 255 },
				transparency = 0.15,
			},
			{
				kind = "emitter",
				offset = { 0, -2.6, 0 },
				texture = SPARKLE,
				color = { 60, 140, 255 },
				color2 = { 150, 200, 255 },
				rate = 12,
				lifetime = { 1, 1.6 },
				speed = { 1, 2.5 },
				size = { 0.9, 0.15 },
				transparency = { 0.05, 1 },
				lightEmission = 0.2,
				spread = 25,
				accel = { 0, 2, 0 },
			},
		},
	},

	-- 4. Golden Core: bola emas mengorbit, serbuk emas, jejak langkah bercahaya.
	{
		name = "Golden Core",
		light = { color = { 255, 200, 70 }, brightness = 1.3, range = 13 },
		layers = {
			{
				kind = "orbit",
				shape = "ball",
				countBase = 1,
				countPerLevels = 3, -- 1 bola di level 1-3, sampai 4 bola di level 10
				radius = 3.6,
				y = 0.5,
				speed = 110,
				bob = { 0.6, 2 },
				size = { 0.9, 0.9, 0.9 },
				color = { 235, 125, 15 },
				transparency = 0.05,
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
				lightEmission = 0.15,
				spread = 180,
				accel = { 0, 1.5, 0 },
			},
			{
				kind = "trail",
				color = { 255, 205, 80 },
				lifetime = 0.7,
				width = 1.6, -- jarak antar dua titik jejak (stud)
				y = -2.6,
			},
		},
	},

	-- 5. Nascent Soul: siluet roh melayang di belakang, bola roh mengorbit.
	{
		name = "Nascent Soul",
		light = { color = { 170, 215, 255 }, brightness = 1.5, range = 14 },
		layers = {
			{
				kind = "statue",
				parts = {
					-- kepala dan tubuh siluet (di belakang punggung, bergoyang pelan)
					{
						shape = "ball",
						size = { 1.7, 1.7, 1.7 },
						offset = { 0, 4.4, 3.4 },
						color = { 190, 225, 255 },
						transparency = 0.55,
						bob = { 0.35, 1.4 },
					},
					{
						shape = "ball",
						size = { 2.6, 4.2, 1.3 },
						offset = { 0, 1.7, 3.4 },
						color = { 160, 205, 255 },
						transparency = 0.68,
						bob = { 0.35, 1.4 },
					},
				} :: { any },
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
				size = { 0.7, 0.7, 0.7 },
				color = { 150, 210, 255 },
				transparency = 0.15,
			},
			{
				kind = "emitter",
				offset = { 0, 0, 2 },
				texture = SPARKLE,
				color = { 150, 205, 255 },
				color2 = { 235, 245, 255 },
				rate = 24,
				lifetime = { 1.4, 2.4 },
				speed = { 1, 3 },
				size = { 1, 0.15 },
				transparency = { 0.05, 1 },
				lightEmission = 0.4,
				spread = 180,
				accel = { 0, 2.2, 0 },
			},
		},
	},

	-- 6. Spirit Transformation: kelopak teratai di kaki + pedang cahaya mengorbit.
	{
		name = "Spirit Transformation",
		light = { color = { 255, 190, 225 }, brightness = 1.7, range = 15 },
		layers = {
			{
				kind = "orbit",
				shape = "petal",
				count = 8,
				radius = 3,
				y = -2.4,
				speed = 28,
				size = { 0.9, 0.16, 1.7 },
				color = { 255, 170, 215 },
				transparency = 0.2,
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
				offset = { 0, -2.6, 0 },
				texture = SPARKLE,
				color = { 255, 160, 210 },
				color2 = { 255, 225, 240 },
				rate = 20,
				lifetime = { 1.3, 2.2 },
				speed = { 1, 3.5 },
				size = { 1.1, 0.2 },
				transparency = { 0.05, 1 },
				lightEmission = 0.35,
				spread = 120,
				accel = { 0, 1.8, 0 },
			},
			{ kind = "trail", color = { 255, 190, 225 }, lifetime = 0.9, width = 1.8, y = -2.6 },
		},
	},

	-- 7. Tribulation: awan gelap kecil di atas kepala dan petir ungu yang menyambar di sekitar tubuh.
	{
		name = "Tribulation",
		light = { color = { 165, 95, 255 }, brightness = 1.9, range = 16 },
		layers = {
			{
				kind = "statue",
				parts = {
					{
						shape = "ball",
						size = { 4, 2.2, 4 },
						offset = { 0, 7, 0 },
						color = { 42, 30, 62 },
						transparency = 0.2,
						material = "SmoothPlastic",
						bob = { 0.3, 0.9 },
					},
					{
						shape = "ball",
						size = { 3, 1.8, 3 },
						offset = { 1.8, 7.4, 0.6 },
						color = { 55, 40, 80 },
						transparency = 0.25,
						material = "SmoothPlastic",
						bob = { 0.35, 1.1 },
					},
					{
						shape = "ball",
						size = { 3, 1.8, 3 },
						offset = { -1.8, 7.2, -0.6 },
						color = { 50, 36, 74 },
						transparency = 0.25,
						material = "SmoothPlastic",
						bob = { 0.3, 1.3 },
					},
				} :: { any },
			},
			{
				kind = "bolt",
				color = { 195, 145, 255 },
				interval = { 0.35, 1.1 },
				reach = 9,
				from = { 0, 6.6, 0 },
			},
			{
				kind = "bolt",
				color = { 225, 190, 255 },
				interval = { 0.6, 1.6 },
				reach = 12,
				from = { 0, 6.6, 0 },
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

	-- 8. Immortal: lingkaran cahaya, sayap energi, dan pilar cahaya ke langit.
	{
		name = "Immortal",
		light = { color = { 255, 235, 170 }, brightness = 2.3, range = 20 },
		layers = {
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
				kind = "orbit",
				shape = "ball",
				count = 6,
				radius = 4.6,
				y = 0.2,
				speed = 60,
				bob = { 1, 1.5 },
				size = { 0.6, 0.6, 0.6 },
				color = { 255, 225, 110 },
				transparency = 0.1,
			},
			{ kind = "trail", color = { 255, 235, 150 }, lifetime = 1.1, width = 2, y = -2.6 },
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
