--!strict
-- Konfigurasi pencahayaan siang cerah, air, dan palet warna permukaan dunia utama.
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
	-- Terrain tanah: helai rumput dimatikan (tinjauan pemilik M16: petak tidak terlihat di balik rumput
	-- lebat) dan warna material Grass dibuat hijau rata menyerupai lantai rumput.
	Terrain = {
		decoration = false,
		grassColor = { 104, 168, 86 },
	},
	-- Air sungai cincin (Terrain Water); geometri sungai ada di Data/WorldLayout.
	Water = {
		color = { 96, 178, 222 },
		transparency = 0.35,
		waveSize = 0.08,
		waveSpeed = 8,
		reflectance = 0.6,
	},
	Foundations = {
		floorHeight = 2, -- tebal Base pulau, Hub, dan NestBase (puncak Y=0 -> dasar Y=-2)
		bridgeHeight = 1, -- tebal jembatan (puncak Y=0 -> dasar Y=-1)
		rimHeight = 0.6, -- tebal bingkai batu pulau
		rimCenterY = -0.4, -- pusat Y Rim -> puncak -0,10, dasar -0,70
	},
	Palette = {
		hub = { 218, 212, 198 },
		islandBase = { 106, 170, 94 },
		islandRim = { 196, 190, 174 },
		plotSoil = { 116, 80, 54 },
		plotBed = { 92, 66, 44 },
		eventLot = { 232, 214, 150 },
		bridge = { 162, 124, 86 },
		bridgeRail = { 120, 86, 56 },
		nestBase = { 126, 158, 98 },
		kingPedestal = { 228, 222, 210 },
		signWood = { 68, 48, 36 },
		signText = { 255, 248, 232 },
		spawnPad = { 130, 205, 240 },
		furnaceStone = { 128, 122, 114 },
		furnaceChimney = { 102, 96, 90 },
		altarStone = { 156, 152, 144 },
		treeTrunk = { 104, 72, 46 },
		treeCanopy = { 70, 142, 72 },
		rock = { 132, 128, 122 },
		torii = { 164, 52, 40 },
		banner = { 214, 178, 72 },
		pavilionPost = { 120, 48, 36 },
		pavilionRoof = { 58, 92, 74 },
		pavilionFloor = { 230, 224, 212 },
		finial = { 255, 214, 120 },
	},
	-- Warna bunga liar di sela pulau (dipilih bergilir per bunga).
	Flowers = {
		{ 255, 120, 150 },
		{ 255, 220, 90 },
		{ 170, 150, 255 },
		{ 255, 255, 255 },
	},
}

return WorldTheme
