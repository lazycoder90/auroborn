--!strict
-- Tata letak peta "Lembah Sekte" (M15): semua angka geometri dunia dalam satu tabel murni.
-- Konvensi sudut: derajat, posisi = (sin a, cos a) x r (sama dengan World.luau dan SpiritVeinMath).
-- Tanpa tipe Roblox agar dapat diperiksa oleh pengujian Lune; `WorldMath` menurunkan posisi dari sini,
-- `server/World` mengubahnya menjadi Terrain dan Part.
--
-- Lapisan tinggi (Y): permukaan Terrain tanah = terrainTopY (sedikit di bawah 0); semua Part gameplay
-- (Base pulau, Hub, jembatan, petak) tetap berpuncak di surfaceY = 0, jadi tertanam ±0,5 stud tanpa celah.

export type Vec2 = { x: number, z: number }

export type Grove = {
	beastId: string,
	angleDeg: number, -- sudut pusat hutan liar
	islandIndex: number, -- pulau asal jalur
	bendSign: number, -- arah belokan pertama (+1 / -1)
	color: { number }, -- warna gundukan sarang
}

export type DecorZone = {
	kind: string, -- "tree" | "rock" | "flower"
	count: number,
	rMin: number,
	rMax: number,
	minSpacing: number,
}

local WorldLayout = {
	surfaceY = 0,
	terrainTopY = -0.5,

	-- Grass dengan `Terrain.Decoration = false` di place: tekstur rumput tanpa helai 3D (permintaan pemilik).
	-- LeafyGrass (M23) ditolak setelah dilihat di Studio: penuh bintik daun cokelat-merah.
	ground = { halfSize = 700, depth = 16, material = "Grass" },

	hub = { radius = 35 },

	-- Sungai cincin antara hub dan pulau: hanya jembatan yang menyeberang. Pemain yang jatuh berenang ke ramp.
	moat = {
		innerRadius = 40,
		outerRadius = 74,
		floorY = -14, -- harus di dalam blok tanah (terrainTopY - ground.depth)
		waterTopY = -8,
		floorMaterial = "Sand",
		rampWidth = 10,
		rampRun = 20, -- panjang radial ramp
		rampBottomY = -10, -- ujung bawah ramp di bawah permukaan air
		rampAngleOffsetDeg = 12, -- di samping jembatan, tidak di bawahnya
		rampMidRadius = 50,
	},

	islands = { count = 8, ringRadius = 105, size = 46, angleStepDeg = 45, bridgeWidth = 8 },

	-- Hutan liar: sarang dipindah keluar cincin pulau, dicapai lewat jalur berkelok dari pulau asal.
	groves = {
		radius = 155,
		padSize = 26,
		list = {
			{
				beastId = "spirit_chicken",
				angleDeg = 22.5,
				islandIndex = 1,
				bendSign = 1,
				color = { 110, 150, 80 },
			},
			{
				beastId = "spirit_crane",
				angleDeg = 112.5,
				islandIndex = 3,
				bendSign = -1,
				color = { 110, 170, 160 },
			},
			{
				beastId = "spirit_wolf",
				angleDeg = 202.5,
				islandIndex = 5,
				bendSign = 1,
				color = { 110, 120, 150 },
			},
			{
				beastId = "young_dragon",
				angleDeg = 292.5,
				islandIndex = 7,
				bendSign = -1,
				color = { 170, 80, 80 },
			},
		} :: { Grove },
	},

	paths = {
		width = 6,
		minLength = 60,
		maxLength = 90,
		bendOffset = 14, -- simpangan tegak lurus tiap belokan (2 belokan, berlawanan arah)
		startGap = 1, -- jarak titik awal dari tepi luar bingkai pulau
		material = "Cobblestone",
		thickness = 2,
		hill = { radius = 10, height = 6, material = "Rock", gap = 3 }, -- bukit di sisi luar tiap belokan
		lanterns = 3,
	},

	-- Gunung utara dengan Puncak (paviliun tingkat 8). Kerucut bertumpuk; lereng Terrain dapat didaki.
	mountain = {
		center = { x = 0, z = -520 },
		baseRadius = 100,
		height = 100,
		slabs = 20,
		material = "Rock",
		snowMaterial = "Snow",
		snowFrom = 70,
		puncak = { radius = 14, platformThickness = 4 },
		trail = { turns = 2.25, stones = 40, stoneRadius = 4, material = "Cobblestone" },
	},

	-- Lubang Realm: cincin batu tinggi mengelilingi zona Secret Realm; masuk hanya lewat teleport gerbang.
	hollow = {
		center = { x = 0, z = -300 }, -- harus sama dengan zoneCenter realm
		innerRadius = 62,
		wallOuterRadius = 78,
		wallHeight = 40,
		floorMaterial = "Snow",
		floorDepth = 4,
		wallMaterial = "Rock",
		barrierSegments = 24,
		barrierHeight = 40,
	},

	realmGate = { x = 10.7, z = -25.9 },

	decor = {
		seed = 7,
		budget = 1500,
		partsPerKind = {
			tree = 3,
			rock = 1,
			flower = 1,
			torii = 4,
			banner = 2,
			lantern = 3,
			pavilion = 9,
		},
		zones = {
			{ kind = "tree", count = 120, rMin = 140, rMax = 330, minSpacing = 7 },
			{ kind = "rock", count = 60, rMin = 130, rMax = 360, minSpacing = 5 },
			-- Bunga dikurangi (M23: 80 -> 36) dan dijarangkan agar tidak menutupi aset.
			{ kind = "flower", count = 36, rMin = 84, rMax = 100, minSpacing = 4 },
		} :: { DecorZone },
		reserveMargin = 4,
		bannersPerBridge = 2,
		pavilions = 2, -- gazebo hub + paviliun Puncak
	},

	materials = {
		"Grass",
		"LeafyGrass",
		"Rock",
		"Slate",
		"Sand",
		"Snow",
		"Cobblestone",
		"Ground",
		"Water",
		"Air",
	},
}

return WorldLayout
