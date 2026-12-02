--!strict
-- Konfigurasi pencahayaan siang cerah dan palet warna permukaan dunia utama.
-- Disimpan sebagai angka/tabel murni (tanpa tipe Roblox) agar dapat diperiksa oleh pengujian Lune.

export type Rgb = { number }

local WorldTheme = {
	Lighting = {
		clockTime = 13.5, -- matahari siang cerah dengan sudut bayangan alami
		brightness = 2.4,
		ambient = { 138, 148, 162 },
		outdoorAmbient = { 156, 170, 188 },
		colorShiftTop = { 255, 248, 232 },
		environmentDiffuseScale = 0.85,
		environmentSpecularScale = 0.8,
		globalShadows = true,
	},
	Sky = {
		sunAngularSize = 14,
		celestialBodiesShown = true,
	},
	Atmosphere = {
		density = 0.2,
		offset = 0.1,
		color = { 198, 226, 255 },
		decay = { 165, 205, 245 },
		glare = 0.15,
		haze = 0.35,
	},
	Bloom = {
		intensity = 0.25,
		size = 20,
		threshold = 1.1,
	},
	ColorCorrection = {
		brightness = 0.03,
		saturation = 0.1,
		contrast = 0.06,
		tintColor = { 255, 252, 245 },
	},
	Lamp = {
		postColor = { 96, 86, 78 },
		bulbColor = { 255, 244, 214 },
		lightEnabled = false, -- siang hari: lentera menjadi ornamen tanpa cahaya berlebih
		lightBrightness = 0,
	},
	Palette = {
		hub = { 218, 212, 198 },
		islandBase = { 106, 170, 94 },
		islandRim = { 196, 190, 174 },
		plotSoil = { 116, 80, 54 },
		bridge = { 162, 124, 86 },
		nestBase = { 126, 158, 98 },
		seaFloor = { 125, 190, 235 },
		kingPedestal = { 228, 222, 210 },
		signWood = { 68, 48, 36 },
		signText = { 255, 248, 232 },
		spawnPad = { 130, 205, 240 },
		furnaceStone = { 128, 122, 114 },
		furnaceChimney = { 102, 96, 90 },
		altarStone = { 156, 152, 144 },
	},
}

return WorldTheme
