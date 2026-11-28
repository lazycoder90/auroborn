--!strict
-- Definisi aura per tingkat kultivasi. Hanya data: AuraController (klien) merakit efeknya.
-- Warna = {r, g, b} 0-255; vektor = {x, y, z}; rentang = {min, max} atau {awal, akhir}.
-- Tekstur bawaan Roblox dipakai sebagai pengganti sementara sampai tekstur buatan sendiri (Krita) siap.
-- Tingkat 5-8 diisi di M9.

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

	-- 5-8: diisi di M9.
	{ name = "Nascent Soul", layers = {} },
	{ name = "Spirit Transformation", layers = {} },
	{ name = "Tribulation", layers = {} },
	{ name = "Immortal", layers = {} },
} :: { Tier }

return Auras
