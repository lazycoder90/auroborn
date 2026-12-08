--!strict
-- Konfigurasi pencahayaan senja abadi, air, dan palet warna permukaan dunia utama.
-- Disimpan sebagai angka/tabel murni (tanpa tipe Roblox) agar dapat diperiksa oleh pengujian Lune.

export type Rgb = { number }

local WorldTheme = {
	-- Senja abadi (M23): matahari rendah keemasan dengan langit ungu, supaya aura dan lentera menonjol
	-- tanpa menggelapkan aset peta. Diubah dari siang cerah; ditinjau pemilik setelah jadi.
	Lighting = {
		-- Matahari ~16 derajat di atas cakrawala (lintang 0): cukup rendah untuk rona senja, cukup tinggi
		-- agar tanah dan petak masih terkena cahaya langsung dan bayangan tidak menutupi peta (audit M23).
		clockTime = 16.9,
		geographicLatitude = 0,
		brightness = 2.1,
		ambient = { 104, 96, 128 },
		outdoorAmbient = { 128, 116, 146 },
		colorShiftTop = { 255, 196, 148 },
		environmentDiffuseScale = 0.7,
		environmentSpecularScale = 0.6,
		globalShadows = true,
	},
	Sky = {
		sunAngularSize = 18,
		celestialBodiesShown = true,
	},
	Atmosphere = {
		density = 0.28,
		offset = 0.15,
		color = { 255, 196, 160 },
		decay = { 128, 92, 160 },
		glare = 0.3,
		haze = 1.1,
	},
	-- Bloom lebih peka dari siang (ambang < 1) agar Neon dan partikel aura berpendar.
	Bloom = {
		intensity = 0.6,
		size = 28,
		threshold = 0.85,
	},
	ColorCorrection = {
		brightness = 0,
		saturation = 0.15,
		contrast = 0.1,
		tintColor = { 255, 242, 234 },
	},
	Lamp = {
		postColor = { 96, 86, 78 },
		bulbColor = { 255, 214, 150 },
		lightEnabled = true, -- senja: lentera menyala
		lightBrightness = 1.4,
	},
	-- Terrain tanah: helai rumput dimatikan (tinjauan pemilik M16: petak tidak terlihat di balik rumput
	-- lebat). Sejak M23 hamparan memakai LeafyGrass (lihat WorldLayout.ground): hanya material Grass yang
	-- bisa menumbuhkan helai, jadi tanah tetap bersih walau place menyimpan Decoration = true.
	-- grassColor mewarnai material hamparan itu.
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
