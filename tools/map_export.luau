--!nocheck
-- Ekspor peta "Lembah Sekte" untuk docs/playground/map.html: daftar item (nama, instance Workspace, sumber data,
-- bentuk tampak atas) dihitung dengan WorldMath ASLI, ditambah daftar parameter yang boleh diubah.
-- Dipanggil export_docs.luau: `require("./map_export")(shared, readSource)`. Hanya membaca; tidak mengubah apa pun.
--
-- Posisi yang di-hardcode di server (kios, lapak, isi pulau, plaza King, ...) disalin di sini sebagai konstanta
-- bersama kutipan literalnya di berkas sumber; `expect` GAGAL bila literal itu hilang dari sumber (tanda salinan usang).

return function(shared, readSource: (string) -> string)
	local L = shared("Data/WorldLayout")
	local WorldMath = shared("WorldMath")
	local SpiritVein = shared("Data/SpiritVein")
	local SpiritVeinMath = shared("SpiritVeinMath")
	local Training = shared("Data/Training")
	local TrainingMath = shared("TrainingMath")
	local Beasts = shared("Data/Beasts")
	local NestData = shared("Data/Nest")
	local GuardianMath = shared("GuardianMath")
	local SecretRealms = shared("Data/SecretRealms")
	local Config = shared("Config")

	local function expect(file: string, literal: string)
		local src = readSource(file)
		assert(
			string.find(src, literal, 1, true),
			`map_export: literal tidak ada lagi di {file}: {literal}`
		)
	end

	local FILES = {
		WorldLayout = "src/shared/Data/WorldLayout.luau",
		SpiritVein = "src/shared/Data/SpiritVein.luau",
		Training = "src/shared/Data/Training.luau",
		Nest = "src/shared/Data/Nest.luau",
	}
	local WORLD = "src/server/World.luau"
	local KING = "src/server/KingPlaza.luau"
	local REALM = "src/server/SecretRealm.luau"

	---------------------------------------------------------------- parameter
	local params, paramOrder = {}, {}
	-- P(file, key, value, label, opts): opts = { unit, step, min, lock }. Mengembalikan id parameter.
	local function P(file: string, key: string, value: number, label: string, opts)
		opts = opts or {}
		local id = `{file}.{key}`
		params[id] = {
			id = id,
			file = FILES[file],
			key = key,
			value = value,
			label = label,
			unit = opts.unit or "stud",
			step = opts.step or 1,
			min = opts.min,
			lock = opts.lock,
		}
		table.insert(paramOrder, id)
		return id
	end

	local PIN =
		"Dikunci tes (tools/test/run.luau) dan dipakai onOwnIsland, jarak panen 48, jalan peziarah, tata letak hub M21; ubah hanya lewat keputusan desain."
	local pHub = P("WorldLayout", "hub.radius", L.hub.radius, "Radius hub", { lock = PIN })
	local pDeck = P(
		"WorldLayout",
		"islands.deckY",
		L.islands.deckY,
		"Tinggi dek pulau gabungan (Y)",
		{ lock = "Harus = -(tinggi total Tangga Agung); dijaga tes." }
	)
	local pSize = P("WorldLayout", "islands.size", L.islands.size, "Sisi halaman", { lock = PIN })
	P(
		"WorldLayout",
		"islands.count",
		L.islands.count,
		"Jumlah halaman",
		{ unit = "buah", lock = "Harus sama dengan Config.MaxPlayers (tes)." }
	)
	local pMoatIn = P(
		"WorldLayout",
		"moat.innerRadius",
		L.moat.innerRadius,
		"Sungai: radius dalam",
		{ min = L.hub.radius + 2 }
	)
	local pMoatOut = P("WorldLayout", "moat.outerRadius", L.moat.outerRadius, "Sungai: radius luar")
	local pTrailX =
		P("WorldLayout", "groves.trailStart.x", L.groves.trailStart.x, "Awal Jejak Binatang X")
	local pTrailZ =
		P("WorldLayout", "groves.trailStart.z", L.groves.trailStart.z, "Awal Jejak Binatang Z")
	local pPad = P("WorldLayout", "groves.padSize", L.groves.padSize, "Sisi alas sarang")
	local pBend =
		P("WorldLayout", "paths.bendOffset", L.paths.bendOffset, "Simpangan belokan jalur")
	local pPathW = P("WorldLayout", "paths.width", L.paths.width, "Lebar jalur")
	local pMx = P("WorldLayout", "mountain.center.x", L.mountain.center.x, "Pusat gunung X")
	local pMz = P("WorldLayout", "mountain.center.z", L.mountain.center.z, "Pusat gunung Z")
	local pMr = P("WorldLayout", "mountain.baseRadius", L.mountain.baseRadius, "Radius alas gunung")
	local pMh =
		P("WorldLayout", "mountain.height", L.mountain.height, "Tinggi gunung (Puncak di atasnya)")
	local pHx = P("WorldLayout", "hollow.center.x", L.hollow.center.x, "Pusat lubang Realm X")
	local pHz = P("WorldLayout", "hollow.center.z", L.hollow.center.z, "Pusat lubang Realm Z")
	local pHin = P(
		"WorldLayout",
		"hollow.innerRadius",
		L.hollow.innerRadius,
		"Lubang Realm: radius dalam",
		{ min = 60 }
	)
	local pHout = P(
		"WorldLayout",
		"hollow.wallOuterRadius",
		L.hollow.wallOuterRadius,
		"Lubang Realm: radius luar dinding"
	)
	local pGx = P("WorldLayout", "realmGate.x", L.realmGate.x, "Gerbang Realm X", { step = 0.1 })
	local pGz = P("WorldLayout", "realmGate.z", L.realmGate.z, "Gerbang Realm Z", { step = 0.1 })
	local pSeed = P(
		"WorldLayout",
		"decor.seed",
		L.decor.seed,
		"Seed dekor (acak ulang semua pohon/batu/bunga)",
		{ unit = "angka" }
	)
	local pVein =
		P("SpiritVein", "HubRadius", SpiritVein.HubRadius, "Radius titik Urat Roh dari pusat hub")
	local pTrR = P("Training", "Radius", Training.Radius, "Radius lintasan latihan")
	local pTrA = P(
		"Training",
		"StartAngleDegrees",
		Training.StartAngleDegrees,
		"Sudut start lintasan",
		{ unit = "derajat" }
	)
	-- Sarang: posisi bebas (x, z) per sarang + jarak kejar penjaganya (umum atau override per sarang).
	local groveX, groveZ, groveChase = {}, {}, {}
	for i, g in L.groves.list do
		groveX[i] = P("WorldLayout", `groves.list[{i}].x`, g.x, `Hutan {g.beastId} X`)
		groveZ[i] = P("WorldLayout", `groves.list[{i}].z`, g.z, `Hutan {g.beastId} Z`)
		local key = if NestData.GuardianOverrides[g.beastId]
			then `GuardianOverrides.{g.beastId}.GiveUpDistance`
			else "Guardian.GiveUpDistance"
		groveChase[i] = P(
			"Nest",
			key,
			GuardianMath.giveUpDistance(g.beastId),
			if NestData.GuardianOverrides[g.beastId]
				then `Jarak kejar penjaga {g.beastId}`
				else `Jarak kejar penjaga umum (dipakai {g.beastId})`,
			{ min = 20 }
		)
	end
	local zoneParam = {}
	for i, z in L.decor.zones do
		zoneParam[i] = P(
			"WorldLayout",
			`decor.zones[{i}].count`,
			z.count,
			if z.aroundGroves
				then `Jumlah dekor {z.kind} per hutan sarang`
				else `Jumlah dekor {z.kind}`,
			{ unit = "buah" }
		)
	end

	---------------------------------------------------------------- item
	local items = {}
	local function add(item)
		table.insert(items, item)
		return item
	end
	local function rectPts(cx: number, cz: number, w: number, d: number, aDeg: number)
		local a = math.rad(aDeg)
		local ux, uz, vx, vz = math.cos(a), -math.sin(a), math.sin(a), math.cos(a)
		local out = {}
		for _, c in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
			table.insert(out, {
				cx + c[1] * w / 2 * ux + c[2] * d / 2 * vx,
				cz + c[1] * w / 2 * uz + c[2] * d / 2 * vz,
			})
		end
		return out
	end
	local function pts(list)
		local out = {}
		for _, p in list do
			table.insert(out, { p.x, p.z })
		end
		return out
	end
	local HARD = "Posisi di-hardcode di server; belum jadi data, jadi belum bisa diseret."

	-- Tanah dan sungai
	add({
		id = "ground",
		layer = "dasar",
		name = "Tanah Lembah",
		desc = "Dataran rumput Terrain seluas peta; semua hal lain berdiri di atasnya.",
		instance = "Workspace.Terrain (blok "
			.. L.ground.material
			.. ", kedalaman "
			.. L.ground.depth
			.. ")",
		source = "WorldLayout.ground",
		lock = "Ukuran tanah: ubah di WorldLayout.ground.halfSize (belum disediakan di playground).",
		shape = { t = "poly", pts = rectPts(0, 0, L.ground.halfSize * 2, L.ground.halfSize * 2, 0) },
	})
	add({
		id = "moat",
		layer = "dasar",
		name = "Sungai Cincin",
		desc = "Air mengelilingi hub; hanya jembatan utara dan Tangga Agung yang menyeberang. Pemain yang jatuh berenang ke ramp.",
		instance = "Workspace.Terrain (Water, dasar Sand)",
		source = "WorldLayout.moat",
		params = { pMoatIn, pMoatOut },
		shape = { t = "ring", x = 0, z = 0, r0 = L.moat.innerRadius, r1 = L.moat.outerRadius },
		rb = { r0 = { p = pMoatIn }, r1 = { p = pMoatOut } },
	})

	-- Hub
	add({
		id = "hub",
		layer = "hub",
		name = "Hub",
		desc = "Pulau tengah: toko, lapak jual, gazebo King, gerbang Realm, lintasan latihan, titik Urat Roh.",
		instance = "Workspace.World.Hub",
		source = "WorldLayout.hub",
		params = { pHub },
		lock = PIN,
		shape = { t = "circle", x = 0, z = 0, r = L.hub.radius },
	})
	local function hubItem(id, name, desc, instance, x, z, w, d, src, expectFile, expectLit)
		expect(expectFile, expectLit)
		add({
			id = id,
			layer = "hub",
			name = name,
			desc = desc,
			instance = instance,
			source = src,
			lock = HARD,
			shape = { t = "poly", pts = rectPts(x, z, w, d, 0) },
			at = { x, z },
		})
	end
	hubItem(
		"kiosk",
		"Kios Bibit",
		"Toko bibit (membeli benih); menghadap selatan.",
		"Workspace.World.ShopKiosk (Kind=ShopKiosk)",
		L.hub.kiosk.x,
		L.hub.kiosk.z,
		12,
		4,
		"server/World.luau buildHub + WorldLayout.hub.kiosk",
		WORLD,
		"CFrame.new(H.kiosk.x, 0, H.kiosk.z)"
	)
	hubItem(
		"stand",
		"Lapak Jual",
		"Menjual herbal dan hasil panen.",
		"Workspace.World.SellStand (Kind=SellStand)",
		L.hub.stand.x,
		L.hub.stand.z,
		12,
		4,
		"server/World.luau buildHub + WorldLayout.hub.stand",
		WORLD,
		"CFrame.new(H.stand.x, 0, H.stand.z)"
	)
	hubItem(
		"spawn_hub",
		"Titik Muncul Hub",
		"Muncul cadangan untuk pemain tanpa pulau; tak terlihat.",
		"Workspace.World.HubSpawn",
		L.hub.spawn.x,
		L.hub.spawn.z,
		6,
		6,
		"server/World.luau buildHub + WorldLayout.hub.spawn",
		WORLD,
		"CFrame.new(H.spawn.x, 0.5, H.spawn.z)"
	)
	expect(WORLD, "math.sin(a) * H.lampRadius")
	for i = 0, L.hub.lampCount - 1 do
		local a = (i + 0.5) * 2 * math.pi / L.hub.lampCount + math.rad(L.hub.lampOffsetDeg)
		add({
			id = `hublamp_{i + 1}`,
			layer = "hub",
			name = `Lampu Hub {i + 1}`,
			desc = `Lampu penerang hub ({L.hub.lampCount} buah, radius {L.hub.lampRadius}).`,
			instance = "Workspace.World (lampu, Part tanpa nama khusus)",
			source = "server/World.luau buildHub + WorldLayout.hub.lampRadius",
			lock = HARD,
			shape = {
				t = "circle",
				x = math.sin(a) * L.hub.lampRadius,
				z = math.cos(a) * L.hub.lampRadius,
				r = 1.2,
			},
		})
	end
	expect(WORLD, "H.gazebo.radius")
	add({
		id = "gazebo",
		layer = "hub",
		name = "Gazebo King",
		desc = "Paviliun di atas alas King; atapnya melindungi patung Cultivation King.",
		instance = "Workspace.World.KingGazebo (Model)",
		source = "server/World.luau buildHub + WorldLayout.hub.gazebo",
		lock = HARD,
		shape = { t = "circle", x = L.hub.gazebo.x, z = L.hub.gazebo.z, r = L.hub.gazebo.radius },
	})
	expect(KING, "Vector3.new(-6, 0, 0), 2.2, 0.8")
	for i, e in { { 0, 0, 3.6 }, { -6, 0, 2.2 }, { 6, 0, 2.2 } } do
		add({
			id = `pedestal_{i}`,
			layer = "hub",
			name = `Alas King #{i}`,
			desc = "Alas patung peringkat Cultivation King bulan ini (tengah = juara 1).",
			instance = `Workspace.World.KingPlaza.KingPedestal{i}`,
			source = "server/KingPlaza.luau build",
			lock = HARD,
			shape = { t = "circle", x = e[1], z = e[2], r = e[3] },
		})
	end
	expect(KING, 'makeSign("KingBoard", Vector3.new(11, 6, 0)')
	expect(KING, 'makeSign("HallOfKings", Vector3.new(-11, 6, 0)')
	add({
		id = "kingboard",
		layer = "hub",
		name = "Papan King (10 besar)",
		desc = "Papan teks peringkat 10 besar, di timur alas King; menghadap alas.",
		instance = "Workspace.World.KingPlaza.KingBoard",
		source = "server/KingPlaza.luau build",
		lock = HARD,
		shape = { t = "circle", x = 11, z = 0, r = 1.5 },
	})
	add({
		id = "hallofkings",
		layer = "hub",
		name = "Hall of Kings",
		desc = "Papan teks daftar juara bulan lalu, di barat alas King.",
		instance = "Workspace.World.KingPlaza.HallOfKings",
		source = "server/KingPlaza.luau build",
		lock = HARD,
		shape = { t = "circle", x = -11, z = 0, r = 1.5 },
	})
	expect(REALM, "WorldLayout.realmGate.x")
	add({
		id = "realmgate",
		layer = "realm",
		name = "Gerbang Secret Realm",
		desc = "Pintu teleport ke zona Realm aktif (berganti tiap 14 hari). Posisi dibaca dari WorldLayout.realmGate; harus di dalam hub dan tidak di jembatan (tes).",
		instance = "Workspace.World.RealmGate",
		source = "WorldLayout.realmGate -> server/SecretRealm.luau GATE_POSITION",
		params = { pGx, pGz },
		shape = { t = "circle", x = L.realmGate.x, z = L.realmGate.z, r = 3 },
		anchor = { xy = { x = { p = pGx }, z = { p = pGz } } },
		drag = { xy = { x = pGx, z = pGz } },
	})

	-- Ruang event hub (M21): panggung, bangunan, 5 lahan kosong.
	expect(WORLD, "WorldMath.eventLotPoints")
	local function hubBuilding(id, name, desc, inst, b, w, d)
		local p = WorldMath.hubBuildingPoint(b)
		add({
			id = id,
			layer = "hub",
			name = name,
			desc = desc,
			instance = inst,
			source = "WorldLayout.hub.buildings / eventStage -> server/World.luau buildHub",
			deps = { "WorldLayout.hub" },
			lock = "Data hub: ubah sudut/radius di WorldLayout.hub (dijaga tes), belum bisa diseret.",
			shape = { t = "poly", pts = rectPts(p.x, p.z, w, d, b.angleDeg + 180) },
		})
	end
	hubBuilding(
		"event_stage",
		"Panggung Event",
		"Panggung kayu untuk acara; sistem event belum ada (hanya bangunan).",
		"Workspace.World.EventSpace.EventStage (Kind=EventStage)",
		L.hub.eventStage,
		24,
		12
	)
	for i, b in L.hub.buildings do
		hubBuilding(
			`event_building_{i}`,
			`{b.prop} {i}`,
			"Bangunan ruang event (primitif dari Data/Props).",
			`Workspace.World.EventSpace.{b.prop} (Kind={b.prop})`,
			b,
			if b.prop == "FestivalStall" then 7.6 else 9.6,
			if b.prop == "FestivalStall" then 4.2 else 2.4
		)
	end
	for i, p in WorldMath.eventLotPoints(L) do
		add({
			id = `event_lot_{i}`,
			layer = "hub",
			name = `Lahan Event {i}`,
			desc = "Lahan kosong bertanda untuk bangunan event masa depan.",
			instance = `Workspace.World.EventSpace.EventLot_{i}`,
			source = "WorldLayout.hub.eventLots",
			deps = { "WorldLayout.hub" },
			lock = "Data hub: ubah di WorldLayout.hub.eventLots (dijaga tes).",
			shape = {
				t = "poly",
				pts = rectPts(
					p.x,
					p.z,
					L.hub.eventLots.size,
					L.hub.eventLots.size,
					L.hub.eventLots.anglesDeg[i] + 180
				),
			},
		})
	end

	-- Titik Urat Roh dan lintasan latihan (dalam hub)
	for spot = 1, #SpiritVein.AnglesDegrees do
		local x, z = SpiritVeinMath.position(spot)
		add({
			id = `vein_{spot}`,
			layer = "sistem",
			name = `Titik Urat Roh {spot}`,
			desc = `Satu dari {#SpiritVein.AnglesDegrees} titik meditasi ber-Qi {SpiritVein.QiMultiplier}x; aktif satu titik bergilir tiap {SpiritVein.SlotSeconds // 60} menit, kapasitas {SpiritVein.Capacity} pemain.`,
			instance = "Workspace.World.SpiritVein (satu aktif, pindah tiap slot)",
			source = "Data/SpiritVein.luau AnglesDegrees + HubRadius",
			params = { pVein },
			shape = { t = "circle", x = x, z = z, r = SpiritVein.Radius },
			anchor = { polar = { r = { p = pVein }, a = SpiritVein.AnglesDegrees[spot] } },
			drag = { polar = { r = pVein } },
		})
	end
	local step = 360 / Training.Checkpoints
	for i = 1, Training.Checkpoints do
		local x, z = TrainingMath.position(i)
		add({
			id = `train_{i}`,
			layer = "sistem",
			name = i == 1 and "Garis Start/Finish Latihan" or `Checkpoint Latihan {i}`,
			desc = `Lintasan lari melingkar {Training.Checkpoints} checkpoint; melatih Agility (peringkat 1-{Training.MaxRank}, +{Training.AgilityPerRank * 100}% kecepatan tiap peringkat).`,
			instance = i == 1 and "Workspace.World.TrainingTrack.TrainingStart"
				or `Workspace.World.TrainingTrack.TrainingCheckpoint{i}`,
			source = "Data/Training.luau Radius + StartAngleDegrees",
			params = { pTrR, pTrA },
			shape = { t = "circle", x = x, z = z, r = Training.PassRadius },
			anchor = { polar = { r = { p = pTrR }, a = { p = pTrA, add = (i - 1) * step } } },
			drag = { polar = { r = pTrR, a = pTrA, addDeg = (i - 1) * step } },
		})
	end

	-- Pulau gabungan: dek, danau, Tangga Agung, ramp danau.
	expect(WORLD, "buildCommons(root)")
	expect(WORLD, "buildGrandStair(root)")
	do
		local K, C, S = L.lake, L.islands.commons, L.grandStair
		local foot = WorldMath.stairEnd(L)
		local function box(minX, maxX, minZ, maxZ)
			return rectPts((minX + maxX) / 2, (minZ + maxZ) / 2, maxX - minX, maxZ - minZ, 0)
		end
		add({
			id = "lake",
			layer = "dasar",
			name = "Danau Pulau",
			desc = `Cekungan air di selatan hub (air Y {K.waterTopY}, dasar Y {K.floorY}), lebih rendah dari sungai cincin; tanah di antaranya menjadi tanggul.`,
			instance = "Workspace.Terrain (air)",
			source = "WorldLayout.lake -> WorldMath.terrainOps",
			lock = PIN,
			shape = { t = "poly", pts = box(K.minX, K.maxX, K.minZ, K.maxZ) },
		})
		add({
			id = "commons",
			layer = "pulau",
			name = "Pulau Gabungan (dek)",
			desc = `Satu pulau untuk semua pemain, {-L.islands.deckY} stud di bawah hub. Berisi {L.islands.count} halaman, jalan tengah timur-barat, dan jalan dari kaki tangga.`,
			instance = "Workspace.World.Commons.Commons",
			source = "WorldLayout.islands.commons -> server/World.luau buildCommons",
			params = { pDeck },
			lock = PIN,
			shape = { t = "poly", pts = box(C.minX, C.maxX, C.minZ, C.maxZ) },
		})
		local halfW = S.width / 2 + S.wallThickness
		add({
			id = "grand_stair",
			layer = "pulau",
			name = "Tangga Agung",
			desc = `Satu-satunya jalan hub <-> pulau: {#WorldMath.stairSteps(L)} anak tangga batu selebar {S.width} stud, paifang di bordes atas, paviliun di bordes tengah, lentera merah, singa batu dan pembakar dupa di kaki.`,
			instance = "Workspace.World.GrandStair (Model; Step, Landing, Wall, Paifang, StairPavilion)",
			source = "WorldLayout.grandStair -> WorldMath.stairSteps -> server/World.luau buildGrandStair",
			params = { pHub, pDeck },
			lock = PIN,
			shape = { t = "poly", pts = box(-halfW, halfW, S.topLandingZ, foot.z) },
		})
		for i, landing in WorldMath.stairLandings(L) do
			add({
				id = `stair_landing_{i}`,
				layer = "pulau",
				name = if i == 1
					then "Bordes Atas (Paifang)"
					else `Bordes Tengah {i - 1} (Paviliun)`,
				desc = `Bordes tangga di Y {landing.y}.`,
				instance = "Workspace.World.GrandStair",
				source = "WorldMath.stairLandings",
				lock = PIN,
				shape = { t = "poly", pts = box(-S.width / 2, S.width / 2, landing.z0, landing.z1) },
			})
		end
		for i, ramp in K.ramps do
			local x0 = ramp.x
			local x1 = ramp.x + ramp.dirX * K.rampRun
			add({
				id = `lake_ramp_{i}`,
				layer = "pulau",
				name = `Ramp Danau {i}`,
				desc = "Tanjakan batu dari air danau ke dek, di ujung jalan tengah.",
				instance = `Workspace.World.Commons.LakeRamp_{i}`,
				source = "WorldLayout.lake.ramps -> server/World.luau buildCommons",
				lock = PIN,
				shape = {
					t = "poly",
					pts = box(
						math.min(x0, x1),
						math.max(x0, x1),
						ramp.z - K.rampWidth / 2,
						ramp.z + K.rampWidth / 2
					),
				},
			})
		end
	end

	-- Halaman pemain (8): isi dalam kerangka lokal halaman, sumbu lokal x = u, z = v (v menjauh dari jalan tengah).
	expect(WORLD, "WorldMath.plotAnchor(WorldLayout)")
	expect(WORLD, "WorldLayout.islands.spawnZ")
	expect(WORLD, "WorldLayout.islands.furnace.x")
	expect(WORLD, "WorldLayout.islands.altar.x")
	expect(WORLD, "CFrame.new(0, 3, 21)")
	expect(WORLD, "CFrame.new(-19, 0, -19)")
	local function local2world(c, aDeg, lx, lz)
		local a = math.rad(aDeg)
		return c.x + lx * math.cos(a) + lz * math.sin(a), c.z - lx * math.sin(a) + lz * math.cos(a)
	end
	for i = 1, L.islands.count do
		local c = WorldMath.islandCenter(L, i)
		-- Sudut +Z lokal (menjauhi jalan tengah) dalam konvensi (sin a, cos a).
		local a = if WorldMath.islandForward(L, i).z > 0 then 180 else 0
		add({
			id = `island_{i}`,
			layer = "pulau",
			name = `Halaman {i}`,
			desc = `Halaman pemain ke-{i} di pulau gabungan. Isi: bedeng tunggal (slot tumbuh dari {Config.StartingPlots} sampai {WorldMath.MaxPlots}), titik muncul, tungku pil, altar tetas, papan nama, 2 lampu. Sumbu -Z lokal menghadap jalan tengah.`,
			instance = `Workspace.World.Islands.Island_{i} (Model; Base, Rim)`,
			source = "WorldLayout.islands + WorldMath.islandCenter",
			params = { pSize },
			lock = PIN,
			shape = { t = "poly", pts = rectPts(c.x, c.z, L.islands.size, L.islands.size, a) },
		})
		local function inIsland(id, name, desc, inst, lx, lz, w, d)
			local x, z = local2world(c, a, lx, lz)
			add({
				id = `{id}_{i}`,
				layer = "pulau",
				name = `{name} (halaman {i})`,
				desc = desc,
				instance = `Workspace.World.Islands.Island_{i}.{inst}`,
				source = "server/World.luau buildIsland (offset lokal dari pusat halaman)",
				lock = HARD,
				shape = { t = "poly", pts = rectPts(x, z, w, d, a) },
			})
		end
		local anchor = WorldMath.plotAnchor(L)
		local big = WorldMath.plotGrid(WorldMath.MaxPlots)
		inIsland(
			"bed",
			"Bedeng Kebun",
			"Bedeng tunggal; melebar menurut kapasitas petak (WorldMath.plotGrid).",
			"Plot",
			anchor.x + big.bedCenterX,
			anchor.z + big.bedCenterZ,
			big.bedWidth,
			big.bedDepth
		)
		for n, slot in big.slots do
			inIsland(
				`plot{n}`,
				`Petak {n}`,
				n <= Config.StartingPlots and "Slot tanam terbuka sejak awal."
					or "Slot tanam tersembunyi sampai kapasitas bertambah.",
				`Plot_{n}`,
				anchor.x + slot.x,
				anchor.z + slot.z,
				WorldMath.PlotCell - 1,
				WorldMath.PlotCell - 1
			)
		end
		inIsland(
			"spawn",
			"Titik Muncul",
			"Tempat pemilik halaman muncul.",
			"Spawn",
			0,
			L.islands.spawnZ,
			6,
			6
		)
		inIsland(
			"furnace",
			"Tungku Pil",
			"Meracik pil dari herbal.",
			"Furnace (Kind=Furnace)",
			L.islands.furnace.x,
			L.islands.furnace.z,
			6,
			6
		)
		inIsland(
			"altar",
			"Altar Tetas",
			"Menetaskan telur binatang roh.",
			"Altar (Kind=Altar)",
			L.islands.altar.x,
			L.islands.altar.z,
			6,
			6
		)
		inIsland(
			"sign",
			"Papan Nama",
			"Papan nama pemilik halaman (SignText).",
			"SignText",
			0,
			21,
			8,
			1
		)
		inIsland("lampA", "Lampu A", "Lampu sudut halaman.", "(lampu)", -19, -19, 2, 2)
		inIsland("lampB", "Lampu B", "Lampu sudut halaman.", "(lampu)", 19, -19, 2, 2)
	end
	for i, r in WorldMath.moatRamps(L) do
		add({
			id = `ramp_{i}`,
			layer = "dasar",
			name = `Ramp Sungai {i}`,
			desc = "Tanjakan Terrain agar pemain yang jatuh ke sungai cincin bisa naik lagi ke hub.",
			instance = "Workspace.Terrain (wedge)",
			source = "WorldMath.moatRamps",
			deps = { "WorldLayout.moat", "WorldLayout.hub", "WorldLayout.islands" },
			shape = {
				t = "poly",
				pts = rectPts(r.x, r.z, L.moat.rampWidth, L.moat.rampRun, r.angleDeg),
			},
		})
	end

	-- Jalan peziarah utara dan kuil (M21).
	local road = L.pilgrimRoad
	local pb = WorldMath.pilgrimBridge(L)
	local pbLen = math.sqrt((pb.to.x - pb.from.x) ^ 2 + (pb.to.z - pb.from.z) ^ 2)
	add({
		id = "bridge_north",
		layer = "jalan",
		name = "Jembatan Utara",
		desc = "Jembatan di poros utara dari tepi hub melewati sungai; awal jalan peziarah, dengan gerbang agung (pailou). Batu lengkung berlangkan.",
		instance = "Workspace.World.PilgrimRoad.Bridge_North_Model (Bridge_North, BridgeRail_North, BridgePost, BridgePier)",
		source = "WorldMath.pilgrimBridge",
		deps = { "WorldLayout.pilgrimRoad", "WorldLayout.moat", "WorldLayout.hub" },
		lock = "Data jalan peziarah: ubah di WorldLayout.pilgrimRoad (dijaga tes).",
		shape = {
			t = "poly",
			pts = rectPts(
				(pb.from.x + pb.to.x) / 2,
				(pb.from.z + pb.to.z) / 2,
				pb.width,
				pbLen,
				pb.angleDeg
			),
		},
	})
	local roadPts = {}
	for _, q in road.points do
		table.insert(roadPts, { q.x, q.z })
	end
	add({
		id = "pilgrim_road",
		layer = "jalan",
		name = "Jalan Peziarah",
		desc = "Jalan batu Terrain dari jembatan utara memutar sisi timur cekungan Realm ke kaki gunung dan jejak gunung.",
		instance = "Workspace.Terrain (Cobblestone)",
		source = "WorldLayout.pilgrimRoad.points + WorldMath.roadSegments",
		deps = { "WorldLayout.pilgrimRoad", "WorldLayout.hollow", "WorldLayout.mountain" },
		lock = "Data jalan peziarah: ubah di WorldLayout.pilgrimRoad (dijaga tes).",
		shape = { t = "line", pts = roadPts, w = road.width },
	})
	for _, sh in WorldMath.shrines(L) do
		add({
			id = `shrine_{sh.id}`,
			layer = "jalan",
			name = `{sh.name} (tier {sh.minTier})`,
			desc = "Kuil di jalan peziarah; makin tinggi levelnya makin jauh dari hub. Ritual upgrade altar datang di M22.",
			instance = `Workspace.World.PilgrimRoad.Shrine_{sh.id} (Kind=Shrine)`,
			source = "WorldLayout.pilgrimRoad.shrines + WorldMath.shrines",
			deps = { "WorldLayout.pilgrimRoad" },
			lock = "Data kuil: ubah di WorldLayout.pilgrimRoad.shrines (dijaga tes).",
			shape = { t = "circle", x = sh.x, z = sh.z, r = road.shrinePadRadius },
		})
	end

	-- Hutan sarang (4)
	local nestDeps = { "WorldLayout.groves", "WorldLayout.paths" }
	local groveAnchor = function(i)
		return { xy = { x = { p = groveX[i] }, z = { p = groveZ[i] } } }
	end
	local trailAnchor = { xy = { x = { p = pTrailX }, z = { p = pTrailZ } } }
	add({
		id = "trail_start",
		layer = "hutan",
		name = "Awal Jejak Binatang",
		desc = "Titik berangkat jalur ke sarang pertama (di sisi Gate Shrine). Sarang berikutnya disambung dari sarang sebelumnya.",
		instance = "Workspace.Terrain (awal jalur Cobblestone)",
		source = "WorldLayout.groves.trailStart",
		params = { pTrailX, pTrailZ },
		shape = { t = "circle", x = L.groves.trailStart.x, z = L.groves.trailStart.z, r = 4 },
		anchor = trailAnchor,
		drag = { xy = { x = pTrailX, z = pTrailZ } },
	})
	local function beastName(id)
		for _, b in Beasts.List do
			if b.id == id then
				return b.name
			end
		end
		return id
	end
	expect(WORLD, "WorldMath.nestProps(WorldLayout, grove)")
	for i, g in L.groves.list do
		local c = WorldMath.groveCenter(L, g)
		local home = WorldMath.nestHome(L, g)
		local props = WorldMath.nestProps(L, g)
		local bn = beastName(g.beastId)
		local gid = g.beastId
		add({
			id = `grove_{gid}`,
			layer = "hutan",
			name = `Hutan {bn}`,
			desc = `Alas hutan liar tempat sarang {bn} (buka di tingkat {Beasts.ById[gid].unlockTier}). Pemain mencuri telur di sini; penjaga berpatroli.`,
			instance = `Workspace.World.Nest_{gid}.NestBase`,
			source = `WorldLayout.groves.list[{i}]`,
			params = { groveX[i], groveZ[i], groveChase[i], pPad },
			shape = { t = "poly", pts = rectPts(c.x, c.z, L.groves.padSize, L.groves.padSize, 0) },
			anchor = groveAnchor(i),
			drag = { xy = { x = groveX[i], z = groveZ[i] } },
			deps = { "WorldLayout.groves.padSize" },
		})
		add({
			id = `mound_{gid}`,
			layer = "hutan",
			name = `Gundukan Sarang {bn}`,
			desc = "Gundukan berisi telur (sumber Qi kedua). Prompt curi telur ada di sini.",
			instance = `Workspace.World.Nest_{gid}.NestMound_{gid} (Kind=Nest)`,
			source = "server/World.luau buildNest",
			shape = { t = "poly", pts = rectPts(c.x, c.z, 7, 7, 0) },
			anchor = groveAnchor(i),
			lock = "Mengikuti hutan: seret alas hutan.",
		})
		add({
			id = `guardian_{gid}`,
			layer = "hutan",
			name = `Rumah Penjaga {bn}`,
			desc = "Titik tinggal induk penjaga (rig binatang skala besar); menyerang pencuri, bergantian terjaga dan tidur.",
			instance = `Workspace.World.Nest_{gid}.GuardianRig / Guardian_{gid}`,
			source = "WorldMath.nestHome (8 stud dari gundukan, 55 derajat di samping arah datang jalur)",
			shape = { t = "circle", x = home.x, z = home.z, r = 2.5 },
			anchor = groveAnchor(i),
			deps = nestDeps,
			lock = "Mengikuti hutan: seret alas hutan.",
		})
		add({
			id = `totem_{gid}`,
			layer = "hutan",
			name = `Totem {bn}`,
			desc = "Tiang penanda hutan liar, berwarna sesuai binatang.",
			instance = `Workspace.World.Nest_{gid}.Totem`,
			source = "WorldMath.nestProps (sudut alas terlega dari jalur dan patroli)",
			lock = "Mengikuti hutan: seret alas hutan.",
			shape = { t = "circle", x = props.totem.x, z = props.totem.z, r = 1 },
			anchor = groveAnchor(i),
			deps = nestDeps,
		})
		add({
			id = `path_{gid}`,
			layer = "hutan",
			name = `Jalur ke Sarang {bn}`,
			desc = `Jalur berkelok dari {if i == 1 then "awal jejak" else "sarang sebelumnya"} ke hutan; panjang {math.floor(
				WorldMath.polylineLength(WorldMath.nestPath(L, g)) + 0.5
			)} stud. Penjaga menyerah bila pencuri terlalu jauh dari sarang.`,
			instance = "Workspace.Terrain (Cobblestone) + bukit Rock + lentera",
			source = "WorldMath.nestPath / pathSegments",
			params = { pBend, pPathW },
			link = {
				from = if i == 1 then trailAnchor else groveAnchor(i - 1),
				to = groveAnchor(i),
				sub = L.groves.padSize / 2 * (if i == 1 then 1 else 2),
			},
			shape = { t = "line", pts = pts(WorldMath.nestPath(L, g)), w = L.paths.width },
			wb = { p = pPathW },
			deps = nestDeps,
			lock = "Turunan: dihitung ulang saat posisi sarang diterapkan; tidak diseret langsung.",
		})
		local chase = GuardianMath.giveUpDistance(gid)
		add({
			id = `chase_{gid}`,
			layer = "hutan",
			name = `Jarak Kejar Penjaga {bn}`,
			desc = "Penjaga berhenti mengejar pencuri di luar lingkaran ini (diukur dari gundukan). Uji meminta 0,35 sampai 0,8 x panjang jalur masuk dan naik per tingkat.",
			instance = "(tak terlihat di permainan)",
			source = "Data/Nest Guardian.GiveUpDistance / GuardianOverrides",
			params = { groveChase[i] },
			shape = { t = "ring", x = c.x, z = c.z, r0 = chase - 1.5, r1 = chase },
			rb = { r1 = { p = groveChase[i] }, r0 = { p = groveChase[i], add = -1.5 } },
			anchor = groveAnchor(i),
			lock = "Mengikuti hutan: seret alas hutan. Ubah jarak lewat angkanya.",
		})
		local hills = {}
		for _, h in WorldMath.hillsAlongPath(L, g) do
			table.insert(hills, { h.x, h.z })
		end
		add({
			id = `hills_{gid}`,
			layer = "hutan",
			name = `Bukit Jalur {bn}`,
			desc = "Bukit batu di sisi luar tiap belokan; dinding alami agar pengejaran penjaga mengikuti jalur.",
			instance = "Workspace.Terrain (Rock)",
			source = "WorldMath.hillsAlongPath",
			shape = { t = "dots", pts = hills, r = L.paths.hill.radius },
			deps = nestDeps,
			lock = "Turunan dari jalur.",
		})
		local lan = {}
		for _, p in WorldMath.pathLanterns(L, g) do
			table.insert(lan, { p.x, p.z })
		end
		add({
			id = `lanterns_{gid}`,
			layer = "hutan",
			name = `Lentera Jalur {bn}`,
			desc = "Lentera penerang di sepanjang jalur.",
			instance = "Workspace.World.Decor (lentera)",
			source = "WorldMath.pathLanterns",
			shape = { t = "dots", pts = lan, r = 1.2 },
			deps = nestDeps,
			lock = "Turunan dari jalur.",
		})
	end

	-- Gunung dan Puncak
	local m = L.mountain
	local mAnchor = { xy = { x = { p = pMx }, z = { p = pMz } } }
	add({
		id = "mountain",
		layer = "gunung",
		name = "Gunung Utara",
		desc = `Kerucut Terrain setinggi {m.height} stud, bisa didaki lewat lereng dan jalur spiral. Puncak di atasnya (paviliun tingkat 8).`,
		instance = "Workspace.Terrain (Rock, puncak Snow)",
		source = "WorldLayout.mountain",
		params = { pMx, pMz, pMr, pMh },
		shape = { t = "circle", x = m.center.x, z = m.center.z, r = m.baseRadius },
		rb = { r = { p = pMr } },
		anchor = mAnchor,
		drag = { xy = { x = pMx, z = pMz } },
		deps = { "WorldLayout.mountain.height" },
	})
	add({
		id = "snow",
		layer = "gunung",
		name = "Zona Salju",
		desc = `Lapisan salju mulai ketinggian {m.snowFrom} stud.`,
		instance = "Workspace.Terrain (Snow)",
		source = "WorldLayout.mountain.snowFrom",
		params = { pMx, pMz },
		shape = {
			t = "circle",
			x = m.center.x,
			z = m.center.z,
			r = m.baseRadius * (1 - m.snowFrom / m.height),
		},
		anchor = mAnchor,
		deps = { "WorldLayout.mountain.baseRadius", "WorldLayout.mountain.height" },
		lock = "Mengikuti gunung: seret gunung.",
	})
	local trail = {}
	for _, t in WorldMath.mountainTrail(L) do
		table.insert(trail, { t.x, t.z })
	end
	add({
		id = "trail",
		layer = "gunung",
		name = "Jalur Spiral Gunung",
		desc = `{m.trail.stones} batu pijakan melingkari gunung {m.trail.turns} putaran menuju Puncak (dekorasi Terrain, 0 Instance).`,
		instance = "Workspace.Terrain (Cobblestone)",
		source = "WorldMath.mountainTrail",
		params = { pMx, pMz },
		shape = { t = "dots", pts = trail, r = m.trail.stoneRadius },
		anchor = mAnchor,
		deps = { "WorldLayout.mountain.baseRadius", "WorldLayout.mountain.height" },
		lock = "Mengikuti gunung: seret gunung.",
	})
	local pk = WorldMath.puncakCenter(L)
	add({
		id = "puncak",
		layer = "gunung",
		name = "Puncak (Paviliun Tingkat 8)",
		desc = "Paviliun di puncak gunung: meditasi di sini dikali 1.5 untuk tingkat 8 (Data/Peak).",
		instance = "Workspace.World.Peak (Model, Kind=Peak)",
		source = "WorldMath.puncakCenter",
		params = { pMx, pMz },
		shape = { t = "circle", x = pk.x, z = pk.z, r = m.puncak.radius },
		anchor = mAnchor,
		lock = "Mengikuti gunung: seret gunung.",
	})

	-- Lubang Realm
	local h = L.hollow
	local hAnchor = { xy = { x = { p = pHx }, z = { p = pHz } } }
	add({
		id = "hollow_floor",
		layer = "realm",
		name = "Lantai Lubang Realm",
		desc = "Dataran salju tempat zona Secret Realm dibangun (simpul herbal, penjaga, portal kembali). Pusatnya wajib sama dengan zoneCenter semua realm.",
		instance = "Workspace.Terrain (Snow) + Workspace.World.SecretRealm (ZoneGround, ZoneRim)",
		source = "WorldLayout.hollow + Data/SecretRealms/*.zoneCenter",
		params = { pHx, pHz, pHin },
		shape = { t = "circle", x = h.center.x, z = h.center.z, r = h.innerRadius },
		rb = { r = { p = pHin } },
		anchor = hAnchor,
		drag = { xy = { x = pHx, z = pHz } },
		extra = "hollow",
	})
	add({
		id = "hollow_wall",
		layer = "realm",
		name = "Dinding Lubang Realm",
		desc = `Cincin batu setinggi {h.wallHeight} stud yang mengurung zona; masuk hanya lewat teleport gerbang.`,
		instance = "Workspace.Terrain (Rock)",
		source = "WorldLayout.hollow",
		params = { pHx, pHz, pHin, pHout },
		shape = {
			t = "ring",
			x = h.center.x,
			z = h.center.z,
			r0 = h.innerRadius,
			r1 = h.wallOuterRadius,
		},
		rb = { r0 = { p = pHin }, r1 = { p = pHout } },
		anchor = hAnchor,
		lock = "Mengikuti lantai: seret lantai Lubang Realm.",
	})
	local bar = {}
	for _, s in WorldMath.barrierSegments(L) do
		table.insert(bar, { s.x, s.z })
	end
	table.insert(bar, bar[1])
	add({
		id = "barrier",
		layer = "realm",
		name = "Penghalang Tak Terlihat",
		desc = `{h.barrierSegments} dinding transparan di tepi dalam lubang agar tak ada yang berjalan masuk atau terbang masuk.`,
		instance = "Workspace.World.Barriers.HollowWall (x" .. h.barrierSegments .. ")",
		source = "WorldMath.barrierSegments",
		params = { pHx, pHz },
		shape = { t = "line", pts = bar, w = 1 },
		anchor = hAnchor,
		deps = { "WorldLayout.hollow.innerRadius" },
		lock = "Mengikuti lantai: seret lantai Lubang Realm.",
	})

	-- Dekor
	local decos = WorldMath.decorations(L)
	local fixed = WorldMath.fixedDecorations(L)
	local KIND = {
		tree = { "Pohon", "Pohon acak (batang + tajuk), 3 part tiap pohon.", 3 },
		rock = { "Batu", "Batu acak Slate.", 1.4 },
		flower = { "Bunga", "Bunga kecil Neon di tepi sungai, tanpa kolisi.", 0.8 },
		torii = {
			"Gerbang Agung",
			"Pailou 4 tiang 3 atap di ujung hub jembatan utara.",
			6,
		},
		lantern = { "Lentera Jalur", "Lentera dekor sepanjang jalur sarang dan jalan peziarah.", 1 },
	}
	local function decorGroup(kind, list, zoneIdx)
		local ps = {}
		for _, d in list do
			if d.kind == kind then
				table.insert(ps, { d.x, d.z })
			end
		end
		if #ps == 0 then
			return
		end
		local k = KIND[kind]
		add({
			id = `decor_{kind}{zoneIdx and "" or "_fixed"}`,
			layer = "dekor",
			name = `{k[1]} ({#ps})`,
			desc = k[2]
				.. (
					zoneIdx
						and " Posisi diundi dengan seed; ubah seed atau jumlah = semua berubah."
					or " Posisi tetap dari tata letak."
				),
			instance = "Workspace.World.Decor",
			source = zoneIdx and `WorldMath.decorations (zona {kind}) + decor.seed`
				or "WorldMath.fixedDecorations",
			params = if zoneIdx
				then (function()
					local ps2 = { pSeed }
					for _, zi in zoneIdx do
						table.insert(ps2, zoneParam[zi])
					end
					return ps2
				end)()
				else nil,
			shape = { t = "dots", pts = ps, r = k[3] },
			deps = {
				"WorldLayout.decor",
				"WorldLayout.groves",
				"WorldLayout.islands",
				"WorldLayout.mountain",
				"WorldLayout.hollow",
				"WorldLayout.moat",
				"WorldLayout.paths",
				"WorldLayout.realmGate",
			},
			lock = zoneIdx and "Posisi acak (seed): ubah parameter, bukan titik."
				or "Turunan: ikut jembatan/jalur.",
		})
	end
	-- Satu item per jenis; zona sejenis (sabuk pohon + pohon sekitar sarang) berbagi item, angkanya digabung.
	local kindZones, kindOrder = {}, {}
	for i, z in L.decor.zones do
		if not kindZones[z.kind] then
			kindZones[z.kind] = {}
			table.insert(kindOrder, z.kind)
		end
		table.insert(kindZones[z.kind], i)
	end
	for _, kind in kindOrder do
		decorGroup(kind, decos, kindZones[kind])
	end
	for _, kind in { "torii", "lantern" } do
		decorGroup(kind, fixed, nil)
	end

	local realmFiles = {}
	for _, r in SecretRealms.List do
		table.insert(realmFiles, {
			id = r.id,
			name = r.name,
			file = `src/shared/Data/SecretRealms/{r.id}.luau`,
			zoneCenter = r.zoneCenter,
		})
	end

	local ordered = {}
	for _, id in paramOrder do
		table.insert(ordered, params[id])
	end
	return {
		items = items,
		params = ordered,
		realmFiles = realmFiles,
		decorEstimate = WorldMath.instanceEstimate(L, decos, fixed),
		decorBudget = L.decor.budget,
		groundHalf = L.ground.halfSize,
		layers = {
			{ id = "dasar", name = "Tanah, sungai, ramp" },
			{ id = "hub", name = "Hub (toko, King)" },
			{ id = "sistem", name = "Urat Roh dan Latihan" },
			{ id = "pulau", name = "Pulau gabungan, halaman, Tangga Agung" },
			{ id = "jalan", name = "Jalan peziarah dan kuil" },
			{ id = "hutan", name = "Hutan sarang dan jalur" },
			{ id = "gunung", name = "Gunung dan Puncak" },
			{ id = "realm", name = "Lubang Realm dan gerbang" },
			{ id = "dekor", name = "Dekorasi" },
		},
	}
end
