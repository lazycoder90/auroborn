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
	x: number, -- pusat hutan liar
	z: number,
	bendSign: number, -- arah belokan pertama (+1 / -1)
	color: { number }, -- warna gundukan sarang
}

export type HubBuilding = {
	prop: string, -- kunci di Data/Props
	angleDeg: number,
	radius: number,
}

export type Shrine = {
	id: number,
	name: string,
	minTier: number, -- syarat tier untuk ritual (M22)
	x: number?, -- posisi tetap di tanah; kuil di gunung memakai trailFraction
	z: number?,
	trailFraction: number?, -- 0..1 sepanjang jejak gunung (kuil di lereng)
}

export type DecorZone = {
	kind: string, -- "tree" | "rock" | "flower"
	count: number,
	rMin: number,
	rMax: number,
	minSpacing: number,
	-- true: rMin/rMax diukur dari pusat tiap hutan sarang, dan count berlaku per sarang (bukan dari pusat hub).
	aroundGroves: boolean?,
}

local WorldLayout = {
	surfaceY = 0,
	terrainTopY = -0.5,

	-- Grass dengan `Terrain.Decoration = false` di place: tekstur rumput tanpa helai 3D (permintaan pemilik).
	-- LeafyGrass (M23) ditolak setelah dilihat di Studio: penuh bintik daun cokelat-merah.
	ground = { halfSize = 700, depth = 16, material = "Grass" },

	-- Hub (M21): inti r<35 tetap (kios, lapak, gazebo King, Vein, lintasan, gerbang Realm); cincin r35-70 = ruang event.
	hub = {
		radius = 70,
		lampRadius = 28,
		lampCount = 6,
		kiosk = { x = 0, z = -14 },
		stand = { x = 0, z = 14 },
		gazebo = { x = 0, z = 0, radius = 9, postHeight = 12 },
		spawn = { x = 0, z = 9 },
		-- Panggung event dan lahan kosong bertanda; bangunan lain di poros tengah antar-jembatan (tanpa menutup jembatan).
		eventStage = { prop = "EventStage", angleDeg = 0, radius = 54 } :: HubBuilding,
		eventLots = {
			size = 16,
			radius = 57,
			anglesDeg = { 45, 90, 135, 225, 270, 315 },
		},
		buildings = {
			{ prop = "FestivalStall", angleDeg = 45, radius = 40 },
			{ prop = "FestivalStall", angleDeg = 135, radius = 40 },
			{ prop = "FestivalStall", angleDeg = 225, radius = 40 },
			{ prop = "FestivalStall", angleDeg = 315, radius = 40 },
			{ prop = "NoticeBoard", angleDeg = 90, radius = 40 },
			{ prop = "NoticeBoard", angleDeg = 270, radius = 40 },
		} :: { HubBuilding },
	},

	-- Sungai cincin antara hub dan pulau: hanya jembatan yang menyeberang. Pemain yang jatuh berenang ke ramp.
	moat = {
		innerRadius = 76,
		outerRadius = 116,
		floorY = -14, -- harus di dalam blok tanah (terrainTopY - ground.depth)
		waterTopY = -8,
		floorMaterial = "Sand",
		rampWidth = 10,
		rampRun = 20, -- panjang radial ramp
		rampBottomY = -10, -- ujung bawah ramp di bawah permukaan air
		rampAngleOffsetDeg = 12, -- di samping jembatan, tidak di bawahnya
		rampMidRadius = 86,
	},

	-- angleOffsetDeg: cincin diputar 22,5 derajat supaya poros utara (180) kosong untuk jalan peziarah.
	islands = {
		count = 8,
		ringRadius = 150,
		size = 56,
		angleStepDeg = 45,
		angleOffsetDeg = 22.5,
		bridgeWidth = 12,
		-- Bedeng tunggal (M21): pusat bedeng 4x4 pada koordinat lokal pulau (-Z menghadap hub); tahap kecil
		-- tumbuh dari sel pertama di depan-kiri sehingga slot tidak berpindah.
		plotBedCenterZ = -2,
		spawnZ = -22,
		-- Tungku (cakram radius `radius`) dan altar (persegi setengah-sisi `half`): sisa ruang bedeng 4x4 dijaga tes.
		furnace = { x = -19, z = 19, radius = 3.5 },
		altar = { x = 21.5, z = 21.5, half = 3.5 },
	},

	-- Tori (M21): skala menurut Props torii (tiang 3,6 x skala dari pusat); agung = awal jalan peziarah.
	torii = { scale = 2.2, grandScale = 3.2, postHalfSpan = 3.6 },

	-- Hutan liar ("Jejak Binatang"): sarang berderet ke arah gunung utara di sisi barat poros, urut tingkat buka;
	-- makin tinggi tingkatnya makin jauh. Jalur berantai: trailStart -> sarang 1 -> sarang 2 -> ...
	groves = {
		padSize = 26,
		trailStart = { x = -21, z = -200 } :: Vec2, -- sisi barat Gate Shrine
		list = {
			{
				beastId = "spirit_chicken",
				x = -205,
				z = -300,
				bendSign = -1,
				color = { 110, 150, 80 },
			},
			{
				beastId = "spirit_wolf",
				x = -380,
				z = -365,
				bendSign = -1,
				color = { 110, 120, 150 },
			},
			{
				beastId = "spirit_crane",
				x = -385,
				z = -550,
				bendSign = 1,
				color = { 110, 170, 160 },
			},
			{
				beastId = "young_dragon",
				x = -565,
				z = -565,
				bendSign = -1,
				color = { 170, 80, 80 },
			},
		} :: { Grove },
	},

	paths = {
		width = 6,
		minLength = 165,
		maxLength = 230,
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
		-- startAngleDeg 0 = sisi yang menghadap hub (+Z), tempat jalan peziarah tiba (M21).
		trail = {
			turns = 2.25,
			stones = 40,
			stoneRadius = 4,
			material = "Cobblestone",
			startAngleDeg = 0,
		},
	},

	-- Jalan peziarah utara (M21): jembatan di poros 180 dari tepi hub, lalu jalan Terrain memutar sisi timur
	-- cekungan Realm ke kaki gunung dan jejak gunung. 4 kuil berdiri di tepi jalan; ritual upgrade datang di M22.
	-- Jarak kuil dari hub harus naik ketat (kuil 4 di lereng: jarak datar + tinggi).
	pilgrimRoad = {
		angleDeg = 180,
		bridgeWidth = 12,
		bridgeOvershoot = 8, -- jembatan berakhir sekian stud di luar tepi sungai
		width = 8,
		thickness = 2,
		material = "Cobblestone",
		lanternSpacing = 60,
		shrinePadRadius = 7,
		points = {
			{ x = 0, z = -124 },
			{ x = 0, z = -200 },
			{ x = 110, z = -200 },
			{ x = 110, z = -300 },
			{ x = 110, z = -385 },
			{ x = 55, z = -430 },
			{ x = 0, z = -422 },
		} :: { Vec2 },
		shrines = {
			{ id = 1, name = "Gate Shrine", minTier = 3, x = -10, z = -200 },
			{ id = 2, name = "Hollow Shrine", minTier = 4, x = 122, z = -300 },
			{ id = 3, name = "Foothill Shrine", minTier = 5, x = 30, z = -405 },
			{ id = 4, name = "Ridge Shrine", minTier = 7, trailFraction = 0.3 },
		} :: { Shrine },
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
			-- Bunga dikurangi (M23: 80 -> 36) dan dijarangkan agar tidak menutupi aset; radius mengikuti HUB 2x (M21).
			{ kind = "flower", count = 36, rMin = 118, rMax = 140, minSpacing = 4 },
			-- Hutan liar: pohon mengelilingi tiap sarang (sarang jauh di luar sabuk pohon r140-330).
			{
				kind = "tree",
				count = 16,
				rMin = 22,
				rMax = 60,
				minSpacing = 8,
				aroundGroves = true,
			},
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
