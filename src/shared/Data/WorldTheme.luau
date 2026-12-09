--!strict
-- Konfigurasi pencahayaan senja abadi, air, dan palet warna permukaan dunia utama.
-- Disimpan sebagai angka/tabel murni (tanpa tipe Roblox) agar dapat diperiksa oleh pengujian Lune.

export type Rgb = { number }

local WorldTheme = {
	-- Senja abadi (M23): matahari rendah keemasan dengan langit ungu, supaya aura dan lentera menonjol
	-- tanpa menggelapkan aset peta. Diubah dari siang cerah; ditinjau pemilik setelah jadi.
	Lighting = {
		-- Matahari ~7 derajat di atas cakrawala (lintang 0). Disetel di Studio 2026-12-08: pada 16.9 langit
		-- masih biru siang; baru di sekitar 17.5 dengan kabut merah muda langit menjadi ungu senja.
		clockTime = 17.5,
		geographicLatitude = 0,
		brightness = 1.8,
		ambient = { 92, 80, 132 },
		outdoorAmbient = { 116, 96, 146 },
		colorShiftTop = { 255, 180, 130 },
		environmentDiffuseScale = 0.7,
		environmentSpecularScale = 0.6,
		globalShadows = true,
	},
	Sky = {
		sunAngularSize = 18,
		celestialBodiesShown = true,
	},
	Atmosphere = {
		-- Kabut merah muda (bukan jingga): jingga bercampur biru kotak langit bawaan menjadi abu-abu kusam.
		density = 0.38,
		offset = 0,
		color = { 240, 140, 190 },
		decay = { 110, 70, 170 },
		glare = 0.4,
		haze = 1.9,
	},
	-- Ambang di atas 1: hanya Neon/partikel yang berpendar. Pada 0.85 avatar berbaju putih ikut memutih
	-- (uji Studio 2026-12-08).
	Bloom = {
		intensity = 0.45,
		size = 24,
		threshold = 1.15,
	},
	ColorCorrection = {
		brightness = -0.03,
		saturation = 0.22,
		contrast = 0.14,
		tintColor = { 255, 222, 214 },
	},
	Lamp = {
		postColor = { 150, 50, 38 }, -- tiang lentera merah
		bulbColor = { 255, 214, 150 },
		lightEnabled = true, -- senja: lentera menyala
		lightBrightness = 1.4,
	},
	-- Terrain tanah: helai rumput dimatikan (tinjauan pemilik M16: petak tidak terlihat di balik rumput
	-- lebat). Hamparan memakai Grass (LeafyGrass dicoba di M23: bintik daun cokelat, ditolak di Studio),
	-- jadi place HARUS menyimpan Decoration = false; World memberi peringatan di konsol bila tidak.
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
		reflectance = 0.2, -- 0.6 memantulkan langit senja sampai sungai tampak ungu rata (uji Studio)
	},
	Foundations = {
		floorHeight = 2, -- tebal Base pulau, Hub, dan NestBase (puncak Y=0 -> dasar Y=-2)
		bridgeHeight = 2, -- tebal dek jembatan batu lengkung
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
		bridge = { 204, 198, 186 }, -- dek batu
		bridgeRail = { 228, 222, 210 }, -- langkan marmer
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
