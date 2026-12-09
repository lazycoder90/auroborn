--!strict
-- Dunia permainan "Lembah Sekte" (M15): Terrain (tanah, sungai cincin, bukit, gunung, lubang Realm) dibangun saat
-- server mulai dari daftar operasi murni `WorldMath.terrainOps`; hub (kios + lapak + gazebo King), satu pulau
-- gabungan di selatan (lebih rendah dari hub) berisi 8 halaman pemain (model Island_N) dan terhubung ke hub hanya
-- lewat Tangga Agung, 4 hutan liar (sarang) dengan jalur berkelok, dan dekorasi primitif deterministik.
-- Semua angka tata letak ada di `Data/WorldLayout`; warna di `Data/WorldTheme`. Server hanya membuat struktur dan
-- mengatur ATRIBUT petak; gambar tanaman, label, dan prompt digambar klien (client/PlotVisuals) dari atribut itu.
--
-- Atribut penting:
--   Island_N.OwnerUserId (number, 0 = kosong), Island_N.OwnerName
--   Island_N.Plot (bedeng tunggal, ukuran mengikuti kapasitas) berisi slot Plot_N (M21):
--   Plot_N: HerbId, PlantedAt, ReadyAt, SizeId, MutationId (kosong bila petak kosong), Locked (bool; slot di luar kapasitas
--   tak terlihat), PlotIndex
--   World/PilgrimRoad/Shrine_N: Kind=Shrine, ShrineId, ShrineName, MinTier; World/EventSpace: EventStage, EventLot_N, ...
--   ShopKiosk / SellStand: Kind; NestMound_<beastId>: Kind=Nest; World/Peak: Kind=Peak

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local GardenMath = require(ReplicatedStorage.Shared.GardenMath)

local World = {}

export type Island = {
	index: number,
	model: Model,
	frame: CFrame, -- kerangka lokal halaman (pusat, permukaan dek, -Z menghadap jalan tengah pulau)
	spawn: SpawnLocation,
	bed: BasePart, -- bedeng tunggal "Plot"; ukurannya mengikuti kapasitas (WorldMath.plotGrid)
	plots: { BasePart },
	furnace: BasePart,
	altar: BasePart,
	owner: Player?,
}

local Beasts = require(ReplicatedStorage.Shared.Data.Beasts)
local BeastRig = require(ReplicatedStorage.Shared.BeastRig)
local BeastRigMath = require(ReplicatedStorage.Shared.BeastRigMath)
local Props = require(ReplicatedStorage.Shared.Data.Props)
local Furnace = require(ReplicatedStorage.Shared.Data.Furnace)
local EggActions = require(ReplicatedStorage.Shared.EggActions)
local FurnaceActions = require(ReplicatedStorage.Shared.FurnaceActions)
local NestData = require(ReplicatedStorage.Shared.Data.Nest)
local Realms = require(ReplicatedStorage.Shared.Data.Realms)
local WorldLayout = require(ReplicatedStorage.Shared.Data.WorldLayout)
local WorldMath = require(ReplicatedStorage.Shared.WorldMath)
local WorldTheme = require(ReplicatedStorage.Shared.Data.WorldTheme)

local function rgb(c: WorldTheme.Rgb): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

local ISLAND_COUNT = Config.MaxPlayers
local ISLAND_SIZE = WorldLayout.islands.size
local SURFACE_Y = WorldLayout.surfaceY
local DECK_Y = WorldLayout.islands.deckY
local GROUND_Y = WorldLayout.terrainTopY

-- Nama material Terrain dari data -> enum (dipetakan eksplisit agar --!strict dan agar typo terdeteksi saat mulai).
local MATERIALS: { [string]: Enum.Material } = {
	Grass = Enum.Material.Grass,
	LeafyGrass = Enum.Material.LeafyGrass,
	Rock = Enum.Material.Rock,
	Slate = Enum.Material.Slate,
	Sand = Enum.Material.Sand,
	Snow = Enum.Material.Snow,
	Cobblestone = Enum.Material.Cobblestone,
	Ground = Enum.Material.Ground,
	Water = Enum.Material.Water,
	Air = Enum.Material.Air,
}

local islands: { Island } = {}
local shrineParts: { [number]: BasePart } = {}
local islandOf: { [Player]: Island } = {}
local kioskPart: BasePart? = nil
local sellPart: BasePart? = nil

local function make(className: string, props: { [string]: any }, parent: Instance?): any
	local instance = Instance.new(className)
	for key, value in props do
		(instance :: any)[key] = value
	end
	instance.Parent = parent
	return instance
end

local function block(
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material,
	parent: Instance
): Part
	return make("Part", {
		Name = name,
		Size = size,
		CFrame = cframe,
		Color = color,
		Material = material,
		Anchored = true,
		TopSurface = Enum.SurfaceType.Smooth,
		BottomSurface = Enum.SurfaceType.Smooth,
	}, parent)
end

-- Part hias: tidak menghalangi, tidak kena raycast/prompt.
local function ornament(
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material,
	parent: Instance,
	shape: Enum.PartType?
): Part
	local part = block(name, size, cframe, color, material, parent)
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	if shape then
		part.Shape = shape
	end
	return part
end

local function v3(p: WorldMath.Vec2, y: number): Vector3
	return Vector3.new(p.x, y, p.z)
end

local PROP_SHAPES: { [string]: Enum.PartType } = {
	Block = Enum.PartType.Block,
	Ball = Enum.PartType.Ball,
	Cylinder = Enum.PartType.Cylinder,
	Wedge = Enum.PartType.Wedge,
}

-- Merakit properti dari Data/Props (M16): `cframe` = titik tanah properti. Mengembalikan bagian utama
-- (parts[1]; nama dan atribut Kind diisi pemanggil seperti sebelumnya). Bagian lain hias, non-kolisi
-- kecuali `collide = true`.
function World.buildProp(prop: Props.Prop, cframe: CFrame, parent: Instance): Part
	local main: Part? = nil
	for index, spec in prop.parts do
		local rot = spec.rot
		local local_ = CFrame.new(spec.offset[1], spec.offset[2], spec.offset[3])
		if rot then
			local_ = local_ * CFrame.Angles(math.rad(rot[1]), math.rad(rot[2]), math.rad(rot[3]))
		end
		local part = block(
			spec.name,
			Vector3.new(spec.size[1], spec.size[2], spec.size[3]),
			cframe * local_,
			rgb(spec.color),
			(Enum.Material :: any):FromName(spec.material) or Enum.Material.SmoothPlastic,
			parent
		)
		part.Shape = PROP_SHAPES[spec.shape or "Block"] or Enum.PartType.Block
		part.CanCollide = spec.collide == true
		part.CanQuery = spec.collide == true
		part.CanTouch = false
		if spec.transparency then
			part.Transparency = spec.transparency
		end
		if index == 1 then
			main = part
		end
	end
	return main :: Part
end

-- Lentera tiang (bentuk dari Props.lantern): rumah lentera menyala (Neon + PointLight) bila tema mengaktifkan lampu.
local LANTERN: Props.Prop = { main = "LampBulb", parts = Props.lantern() }
local function lamp(parent: Instance, position: Vector3)
	local bulb = World.buildProp(LANTERN, CFrame.new(position), parent)
	if not WorldTheme.Lamp.lightEnabled then
		bulb.Material = Enum.Material.SmoothPlastic
	end
	make("PointLight", {
		Color = rgb(WorldTheme.Lamp.bulbColor),
		Brightness = WorldTheme.Lamp.lightBrightness,
		Enabled = WorldTheme.Lamp.lightEnabled,
		Range = 30,
		Shadows = false,
	}, bulb)
end

local function setupLighting()
	local lightCfg = WorldTheme.Lighting
	Lighting.GeographicLatitude = lightCfg.geographicLatitude
	Lighting.ClockTime = lightCfg.clockTime
	Lighting.Brightness = lightCfg.brightness
	Lighting.Ambient = rgb(lightCfg.ambient)
	Lighting.OutdoorAmbient = rgb(lightCfg.outdoorAmbient)
	Lighting.ColorShift_Top = rgb(lightCfg.colorShiftTop)
	Lighting.EnvironmentDiffuseScale = lightCfg.environmentDiffuseScale
	Lighting.EnvironmentSpecularScale = lightCfg.environmentSpecularScale
	Lighting.GlobalShadows = lightCfg.globalShadows

	-- Bersihkan Sky, Atmosphere, dan PostEffect bawaan template Studio agar Auro* menjadi efek aktif tunggal.
	for _, child in Lighting:GetChildren() do
		if
			(child:IsA("Sky") or child:IsA("Atmosphere") or child:IsA("PostEffect"))
			and child.Name ~= "PhenomenonTint"
			and child.Name ~= "BreakthroughCC"
		then
			child:Destroy()
		end
	end
	make("Sky", {
		Name = "AuroSky",
		SunAngularSize = WorldTheme.Sky.sunAngularSize,
		CelestialBodiesShown = WorldTheme.Sky.celestialBodiesShown,
	}, Lighting)
	local atmCfg = WorldTheme.Atmosphere
	make("Atmosphere", {
		Name = "AuroAtmosphere",
		Density = atmCfg.density,
		Offset = atmCfg.offset,
		Color = rgb(atmCfg.color),
		Decay = rgb(atmCfg.decay),
		Glare = atmCfg.glare,
		Haze = atmCfg.haze,
	}, Lighting)
	local bloomCfg = WorldTheme.Bloom
	make("BloomEffect", {
		Name = "AuroBloom",
		Intensity = bloomCfg.intensity,
		Size = bloomCfg.size,
		Threshold = bloomCfg.threshold,
	}, Lighting)
	local ccCfg = WorldTheme.ColorCorrection
	make("ColorCorrectionEffect", {
		Name = "AuroColor",
		Brightness = ccCfg.brightness,
		Saturation = ccCfg.saturation,
		Contrast = ccCfg.contrast,
		TintColor = rgb(ccCfg.tintColor),
	}, Lighting)
end

-- Terrain dibangun dari daftar operasi murni (urutan penting: tanah -> sungai -> jalur -> gunung -> lubang).
local function buildTerrain()
	local terrain = Workspace.Terrain
	terrain:Clear()
	local water = WorldTheme.Water
	terrain.WaterColor = rgb(water.color)
	terrain.WaterTransparency = water.transparency
	terrain.WaterWaveSize = water.waveSize
	terrain.WaterWaveSpeed = water.waveSpeed
	terrain.WaterReflectance = water.reflectance
	-- Lantai hijau rata: warna Grass dari tema (tinjauan pemilik M16). `Terrain.Decoration` (helai rumput)
	-- TIDAK bisa ditulis Script saat runtime (butuh kapabilitas plugin; terbukti di Studio): nilainya disetel
	-- di place lewat default.project.json (Rojo) dan di sini hanya dicoba agar place lama ikut, tanpa menghentikan
	-- pembangunan dunia bila ditolak.
	local okDeco = pcall(function()
		terrain.Decoration = WorldTheme.Terrain.decoration
	end)
	if not okDeco and terrain.Decoration ~= WorldTheme.Terrain.decoration then
		warn(
			"[World] Terrain.Decoration tidak bisa diubah dari Script: setel di Studio / Rojo project"
		)
	end
	-- Warna hijau rata untuk material hamparan (LeafyGrass sejak M23) dan Grass (dipakai bila tata letak
	-- suatu saat menaruh Grass lagi).
	terrain:SetMaterialColor(Enum.Material.Grass, rgb(WorldTheme.Terrain.grassColor))
	local groundMaterial = MATERIALS[WorldLayout.ground.material]
	if
		groundMaterial
		and groundMaterial ~= Enum.Material.Air
		and groundMaterial ~= Enum.Material.Water
	then
		terrain:SetMaterialColor(groundMaterial, rgb(WorldTheme.Terrain.grassColor))
	end

	for _, op in WorldMath.terrainOps(WorldLayout) do
		local material = MATERIALS[op.material]
		assert(material, `[World] material Terrain '{op.material}' tidak dikenal`)
		local cframe = CFrame.new(op.x, op.y, op.z) * CFrame.Angles(0, math.rad(op.rotDeg or 0), 0)
		if op.kind == "block" then
			terrain:FillBlock(cframe, Vector3.new(op.sx, op.sy, op.sz), material)
		elseif op.kind == "cylinder" then
			terrain:FillCylinder(cframe, op.height :: number, op.radius :: number, material)
		elseif op.kind == "ball" then
			terrain:FillBall(cframe.Position, op.radius :: number, material)
		elseif op.kind == "wedge" then
			terrain:FillWedge(cframe, Vector3.new(op.sx, op.sy, op.sz), material)
		end
	end
end

local function buildSign(island: Model, localCFrame: CFrame): TextLabel
	local sign = block(
		"Sign",
		Vector3.new(14, 5, 0.6),
		localCFrame,
		rgb(WorldTheme.Palette.signWood),
		Enum.Material.Wood,
		island
	)
	local gui = make("SurfaceGui", {
		Face = Enum.NormalId.Front,
		SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		PixelsPerStud = 40,
		LightInfluence = 0,
	}, sign)
	return make("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextScaled = true,
		TextColor3 = rgb(WorldTheme.Palette.signText),
		Text = "Empty island",
	}, gui)
end

local function setSignText(island: Island, text: string)
	local label = island.model:FindFirstChild("Sign")
	label = label and label:FindFirstChild("SurfaceGui")
	label = label and label:FindFirstChild("SignText")
	if label and label:IsA("TextLabel") then
		label.Text = text
	end
end

-- Jembatan batu lengkung dari tepi hub melewati sungai cincin: dek marmer per potong lurus mengikuti
-- WorldMath.bridgeArc, langkan pejal (menahan pemain) dengan tiang berkepala di tiap sambungan, dua pilar ke dasar
-- sungai.
local function buildBridge(
	name: string,
	railName: string,
	span: {
		from: WorldMath.Vec2,
		to: WorldMath.Vec2,
		width: number,
		angleDeg: number,
	},
	folder: Folder
)
	local road = WorldLayout.pilgrimRoad
	local deckH = WorldTheme.Foundations.bridgeHeight
	local wallH, wallT = road.bridgeWallHeight, road.bridgeWallThickness
	local wallX = span.width / 2 - wallT / 2
	local stone = rgb(WorldTheme.Palette.bridge)
	local railColor = rgb(WorldTheme.Palette.bridgeRail)
	local model = make("Model", { Name = name .. "_Model" }, folder)
	local upright = CFrame.lookAt(v3(span.from, 0), v3(span.to, 0)).Rotation

	local joints: { Vector3 } = {}
	for _, j in WorldMath.bridgeArc(WorldLayout) do
		table.insert(joints, Vector3.new(j.x, j.y, j.z))
	end
	for i = 1, #joints - 1 do
		local a, b = joints[i], joints[i + 1]
		local top = CFrame.lookAt((a + b) / 2, b) -- permukaan dek potong ini; -Z = arah menjauhi hub
		local length = (b - a).Magnitude
		block(
			name,
			Vector3.new(span.width, deckH, length),
			top * CFrame.new(0, -deckH / 2, 0),
			stone,
			Enum.Material.Marble,
			model
		)
		for _, side in { -1, 1 } do
			block(
				railName,
				Vector3.new(wallT, wallH, length),
				top * CFrame.new(side * wallX, wallH / 2, 0),
				railColor,
				Enum.Material.Marble,
				model
			)
		end
	end
	-- Tiang langkan tegak di tiap sambungan (menutup celah antar-potong langkan yang miring).
	local postH = wallH + 1.1
	for _, joint in joints do
		for _, side in { -1, 1 } do
			local base = CFrame.new(joint) * upright * CFrame.new(side * wallX, 0, 0)
			block(
				"BridgePost",
				Vector3.new(wallT + 0.4, postH, wallT + 0.4),
				base * CFrame.new(0, postH / 2 - 0.5, 0),
				railColor,
				Enum.Material.Marble,
				model
			)
			ornament(
				"BridgePostCap",
				Vector3.new(1.3, 1.3, 1.3),
				base * CFrame.new(0, postH - 0.1, 0),
				railColor,
				Enum.Material.Marble,
				model,
				Enum.PartType.Ball
			)
		end
	end
	local floorY = WorldLayout.moat.floorY
	for _, fraction in road.bridgePierFractions do
		local at = joints[1]:Lerp(joints[#joints], fraction)
		local topY = SURFACE_Y + road.bridgeRise * 4 * fraction * (1 - fraction) - deckH / 2
		block(
			"BridgePier",
			Vector3.new(span.width - 2, topY - floorY, 4),
			CFrame.new(at.X, (topY + floorY) / 2, at.Z) * upright,
			rgb(WorldTheme.Palette.islandRim),
			Enum.Material.Cobblestone,
			model
		)
	end
end

local BED_HEIGHT = 0.4
local SLOT_HEIGHT = 0.8
local SLOT_SIZE = WorldMath.PlotCell - 1

-- Slot di luar kapasitas: atribut Locked (klien menyembunyikan label dan tanaman), tak terlihat, tak padat.
local function setSlotLocked(plot: BasePart, locked: boolean)
	plot:SetAttribute("Locked", locked)
	plot.Transparency = if locked then 1 else 0
	plot.CanCollide = not locked
	plot.CanQuery = not locked
end

local function buildIsland(index: number, folder: Folder): Island
	local position = v3(WorldMath.islandCenter(WorldLayout, index), DECK_Y)
	-- Sumbu -Z lokal halaman menghadap jalan tengah pulau gabungan.
	local forward = WorldMath.islandForward(WorldLayout, index)
	local frame = CFrame.lookAt(position, position + Vector3.new(forward.x, 0, forward.z))

	local model = make("Model", { Name = `Island_{index}` }, folder)
	model:SetAttribute("OwnerUserId", 0)
	model:SetAttribute("OwnerName", "")
	model:SetAttribute("IslandIndex", index)

	local floorH = WorldTheme.Foundations.floorHeight
	local rimH = WorldTheme.Foundations.rimHeight
	block(
		"Base",
		Vector3.new(ISLAND_SIZE, floorH, ISLAND_SIZE),
		frame * CFrame.new(0, -floorH / 2, 0),
		rgb(WorldTheme.Palette.islandBase),
		Enum.Material.Grass,
		model
	)
	block(
		"Rim",
		Vector3.new(ISLAND_SIZE + 2, rimH, ISLAND_SIZE + 2),
		frame * CFrame.new(0, WorldTheme.Foundations.rimCenterY, 0),
		rgb(WorldTheme.Palette.islandRim),
		Enum.Material.Cobblestone,
		model
	)

	-- Bedeng tunggal (M21): satu part "Plot" + slot tanam tipis "Plot_n" di dalamnya (atribut sama seperti dulu).
	-- Posisi slot tetap untuk semua kapasitas (WorldMath.plotGrid); syncPlots mengubah ukuran bedeng dan
	-- menyembunyikan slot di luar kapasitas.
	local anchor = WorldMath.plotAnchor(WorldLayout)
	local startGrid = WorldMath.plotGrid(Config.StartingPlots)
	local bed = block(
		"Plot",
		Vector3.new(startGrid.bedWidth, BED_HEIGHT, startGrid.bedDepth),
		frame
			* CFrame.new(
				anchor.x + startGrid.bedCenterX,
				BED_HEIGHT / 2,
				anchor.z + startGrid.bedCenterZ
			),
		rgb(WorldTheme.Palette.plotBed),
		Enum.Material.WoodPlanks,
		model
	)
	local plots: { BasePart } = {}
	for plotIndex, slot in WorldMath.plotGrid(WorldMath.MaxPlots).slots do
		local plot = block(
			`Plot_{plotIndex}`,
			Vector3.new(SLOT_SIZE, SLOT_HEIGHT, SLOT_SIZE),
			frame * CFrame.new(anchor.x + slot.x, SLOT_HEIGHT / 2, anchor.z + slot.z),
			rgb(WorldTheme.Palette.plotSoil),
			Enum.Material.Ground,
			model
		)
		plot:SetAttribute("PlotIndex", plotIndex)
		setSlotLocked(plot, plotIndex > Config.StartingPlots)
		plots[plotIndex] = plot
	end

	local spawnPad: SpawnLocation = make("SpawnLocation", {
		Name = "Spawn",
		Size = Vector3.new(6, 1, 6),
		CFrame = frame * CFrame.new(0, 0.5, WorldLayout.islands.spawnZ),
		Anchored = true,
		Neutral = true,
		CanCollide = false,
		Transparency = 0.35,
		Color = rgb(WorldTheme.Palette.spawnPad),
		Material = Enum.Material.SmoothPlastic,
		Duration = 0,
		TopSurface = Enum.SurfaceType.Smooth,
	}, model)

	-- Tungku pil (Data/Props, M16): kuali besi di tripod batu; label, cahaya, dan prompt digambar klien dari atribut.
	local furnace = World.buildProp(
		Props.Furnace,
		frame * CFrame.new(WorldLayout.islands.furnace.x, 0, WorldLayout.islands.furnace.z),
		model
	)
	furnace:SetAttribute("Kind", "Furnace")
	furnace:SetAttribute("Slots", 0)

	-- Altar tetas (Data/Props, M16): alas bertingkat, pedupaan, prasasti, cawan, permata; label, cahaya, dan prompt dari klien.
	local altar = World.buildProp(
		Props.Altar,
		frame * CFrame.new(WorldLayout.islands.altar.x, 0, WorldLayout.islands.altar.z),
		model
	)
	altar:SetAttribute("Kind", "Altar")
	altar:SetAttribute("Slots", 0)

	buildSign(model, frame * CFrame.new(0, 3, 21)).Name = "SignText"
	lamp(model, (frame * CFrame.new(-19, 0, -19)).Position)
	lamp(model, (frame * CFrame.new(19, 0, -19)).Position)

	return {
		index = index,
		model = model,
		frame = frame,
		spawn = spawnPad,
		bed = bed,
		plots = plots,
		furnace = furnace,
		altar = altar,
		owner = nil,
	}
end

-- Paviliun bergaya Tiongkok (bentuk dari Props.pavilion): tiang merah, balok keliling, atap genteng dua tingkat.
local function pavilion(
	parent: Instance,
	name: string,
	center: Vector3,
	radius: number,
	postHeight: number
)
	local model = make("Model", { Name = name }, parent)
	World.buildProp(
		{ main = name, parts = Props.pavilion(radius, postHeight) },
		CFrame.new(center),
		model
	)
	return model
end

-- Papan teks dari Part + SurfaceGui. `face` = sisi yang dibaca pemain.
local function textSign(
	parent: Instance,
	name: string,
	size: Vector3,
	cframe: CFrame,
	text: string,
	face: Enum.NormalId
): Part
	local sign =
		block(name, size, cframe, rgb(WorldTheme.Palette.signWood), Enum.Material.Wood, parent)
	sign.CanCollide = false
	local gui = make("SurfaceGui", {
		Face = face,
		SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		PixelsPerStud = 40,
		LightInfluence = 0,
	}, sign)
	make("TextLabel", {
		Name = "SignText",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextScaled = true,
		TextColor3 = rgb(WorldTheme.Palette.signText),
		Text = text,
	}, gui)
	return sign
end

-- Titik tanah (x, z) di atas permukaan hub / Terrain `y`; +Z lokal menghadap `faceToward` (pusat hub bila nil).
local function frameAt(point: WorldMath.Vec2, y: number, faceToward: Vector3?): CFrame
	local pos = Vector3.new(point.x, y, point.z)
	local target = faceToward or Vector3.new(0, y, 0)
	-- lookAt membuat -Z menuju target; arahkan ke sisi berlawanan agar +Z yang menghadap target.
	return CFrame.lookAt(pos, pos + (pos - target) * Vector3.new(1, 0, 1))
end

local function buildHub(folder: Folder)
	local floorH = WorldTheme.Foundations.floorHeight
	local H = WorldLayout.hub
	local hubRadius = H.radius
	local hub = make("Part", {
		Name = "Hub",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(floorH, hubRadius * 2, hubRadius * 2),
		CFrame = CFrame.new(0, -floorH / 2, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = rgb(WorldTheme.Palette.hub),
		Material = Enum.Material.Slate,
		Anchored = true,
	}, folder)
	hub.TopSurface = Enum.SurfaceType.Smooth

	-- Kios toko bibit (utara hub) dan lapak jual herbal (selatan hub) dari Data/Props (M16); nama bagian utama
	-- dan atribut Kind tetap (dicari klien dan harness tools/studio). Posisi dari WorldLayout.hub (M21).
	local kiosk = World.buildProp(Props.ShopKiosk, CFrame.new(H.kiosk.x, 0, H.kiosk.z), folder)
	kiosk:SetAttribute("Kind", "ShopKiosk")
	kioskPart = kiosk

	local stand = World.buildProp(Props.SellStand, CFrame.new(H.stand.x, 0, H.stand.z), folder)
	stand:SetAttribute("Kind", "SellStand")
	sellPart = stand

	for i = 0, H.lampCount - 1 do
		local a = (i + 0.5) * 2 * math.pi / H.lampCount + math.rad(H.lampOffsetDeg)
		lamp(folder, Vector3.new(math.sin(a) * H.lampRadius, 0, math.cos(a) * H.lampRadius))
	end

	-- Gazebo di atas alas King (tiang di diagonal r9: bebas papan KingPlaza di (+-11, 6, 0) dan alas r3,6).
	pavilion(
		folder,
		"KingGazebo",
		Vector3.new(H.gazebo.x, SURFACE_Y, H.gazebo.z),
		H.gazebo.radius,
		H.gazebo.postHeight
	)

	-- Ruang event (M21, cincin r35-70): panggung, papan pengumuman, lapak festival, dan lahan kosong bertanda.
	-- Hanya bangunan dan lahan; belum ada sistem event.
	local events = make("Folder", { Name = "EventSpace" }, folder)
	local stage = H.eventStage
	local stageFrame = frameAt(WorldMath.hubBuildingPoint(stage), SURFACE_Y, nil)
	local stageMain = World.buildProp(Props.get(stage.prop), stageFrame, events)
	stageMain:SetAttribute("Kind", "EventStage")
	textSign(
		events,
		"EventStageSign",
		Vector3.new(14, 2.2, 0.3),
		stageFrame * CFrame.new(0, 10.1, -4.7), -- di bawah balok dan atap rangka panggung
		"EVENT STAGE",
		Enum.NormalId.Back
	)
	for _, b in H.buildings do
		local main = World.buildProp(
			Props.get(b.prop),
			frameAt(WorldMath.hubBuildingPoint(b), SURFACE_Y, nil),
			events
		)
		main:SetAttribute("Kind", b.prop)
	end
	for i, point in WorldMath.eventLotPoints(WorldLayout) do
		local lot = block(
			`EventLot_{i}`,
			Vector3.new(H.eventLots.size, 0.2, H.eventLots.size),
			frameAt(point, SURFACE_Y + 0.1, nil),
			rgb(WorldTheme.Palette.eventLot),
			Enum.Material.Sand,
			events
		)
		lot.CanCollide = false
		lot:SetAttribute("Kind", "EventLot")
		lot:SetAttribute("LotIndex", i)
		local gui = make("SurfaceGui", {
			Face = Enum.NormalId.Top,
			SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
			PixelsPerStud = 20,
			LightInfluence = 0,
		}, lot)
		make("TextLabel", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBold,
			TextScaled = true,
			TextTransparency = 0.35,
			TextColor3 = rgb(WorldTheme.Palette.signWood),
			Text = `EVENT LOT {i}`,
		}, gui)
	end

	-- Hub juga menjadi titik muncul cadangan (mis. pemain tanpa pulau).
	make("SpawnLocation", {
		Name = "HubSpawn",
		Size = Vector3.new(6, 1, 6),
		CFrame = CFrame.new(H.spawn.x, 0.5, H.spawn.z), -- di luar alas King (0,0,0, radius 3,6)
		Anchored = true,
		Neutral = true,
		CanCollide = false,
		Transparency = 1,
		Duration = 0,
	}, folder)
end

-- Jalan peziarah (M21): jembatan utara + 4 kuil. Jalannya Terrain (WorldMath.terrainOps). Ritual upgrade di M22.
local function buildPilgrim(folder: Folder)
	local road = make("Folder", { Name = "PilgrimRoad" }, folder)
	buildBridge("Bridge_North", "BridgeRail_North", WorldMath.pilgrimBridge(WorldLayout), road)
	for _, shrine in WorldMath.shrines(WorldLayout) do
		local model = make("Model", { Name = `Shrine_{shrine.id}` }, road)
		local frame = frameAt({ x = shrine.x, z = shrine.z }, shrine.y + 0.1, nil)
		local main = World.buildProp(Props.Shrine, frame, model)
		main:SetAttribute("Kind", "Shrine")
		main:SetAttribute("ShrineId", shrine.id)
		main:SetAttribute("ShrineName", shrine.name)
		main:SetAttribute("MinTier", shrine.minTier)
		model.PrimaryPart = main
		shrineParts[shrine.id] = main
		textSign(
			model,
			"ShrineSign",
			-- Papan nama di bawah tepi atap depan: permata di dalam rumah kuil terlihat di bawahnya.
			Vector3.new(7, 1.6, 0.3),
			frame * CFrame.new(0, 4.9, 3.5),
			`{shrine.name}\nRequires {Realms.getTier(shrine.minTier).name}`,
			Enum.NormalId.Back
		)
	end
end

-- Paviliun Puncak di atas gunung (tingkat 8); logika pengali meditasi ada di server/Peak.
local function buildPeak(folder: Folder)
	local c = WorldMath.puncakCenter(WorldLayout)
	local model = pavilion(folder, "Peak", Vector3.new(c.x, c.y, c.z), 7, 9)
	model:SetAttribute("Kind", "Peak")
end

-- Penghalang tak terlihat di tepi dalam lubang Realm: masuk hanya lewat teleport gerbang.
local function buildBarrier(folder: Folder)
	local barriers = make("Folder", { Name = "Barriers" }, folder)
	local h = WorldLayout.hollow
	local center = Vector3.new(h.center.x, 0, h.center.z)
	for _, seg in WorldMath.barrierSegments(WorldLayout) do
		local pos = Vector3.new(seg.x, GROUND_Y + h.barrierHeight / 2, seg.z)
		local part = block(
			"HollowWall",
			Vector3.new(seg.length, h.barrierHeight, 1),
			CFrame.lookAt(pos, Vector3.new(center.X, pos.Y, center.Z)),
			Color3.new(1, 1, 1),
			Enum.Material.SmoothPlastic,
			barriers
		)
		part.Transparency = 1
		part.CanQuery = false
		part.CanTouch = false
	end
end

-- Pohon: batang silinder + 2 bola tajuk. Batu: bola/balok Slate. Bunga: bola kecil Neon tanpa kolisi.
local function tree(parent: Instance, deco: WorldMath.Deco)
	local s = deco.scale
	local trunkH = 7 * s
	local pos = Vector3.new(deco.x, GROUND_Y, deco.z)
	local rot = CFrame.Angles(0, math.rad(deco.rotDeg), 0)
	local trunk = block(
		"Trunk",
		Vector3.new(trunkH, 1.4 * s, 1.4 * s),
		CFrame.new(pos + Vector3.new(0, trunkH / 2, 0)) * rot * CFrame.Angles(0, 0, math.rad(90)),
		rgb(WorldTheme.Palette.treeTrunk),
		Enum.Material.Wood,
		parent
	)
	trunk.Shape = Enum.PartType.Cylinder
	local canopy = rgb(WorldTheme.Palette.treeCanopy)
	ornament(
		"Canopy",
		Vector3.new(7 * s, 6 * s, 7 * s),
		CFrame.new(pos + Vector3.new(0, trunkH + 1.5 * s, 0)),
		canopy,
		Enum.Material.Grass,
		parent,
		Enum.PartType.Ball
	)
	ornament(
		"CanopyTop",
		Vector3.new(4.5 * s, 4 * s, 4.5 * s),
		CFrame.new(pos + Vector3.new(0, trunkH + 5 * s, 0)) * rot * CFrame.new(1.2 * s, 0, 0),
		canopy:Lerp(Color3.new(1, 1, 1), 0.12),
		Enum.Material.Grass,
		parent,
		Enum.PartType.Ball
	)
end

local function rock(parent: Instance, deco: WorldMath.Deco)
	local s = deco.scale
	local part = block(
		"Rock",
		Vector3.new(4 * s, 2.6 * s, 3.2 * s),
		CFrame.new(deco.x, GROUND_Y + 1 * s, deco.z)
			* CFrame.Angles(math.rad(10), math.rad(deco.rotDeg), 0),
		rgb(WorldTheme.Palette.rock),
		Enum.Material.Slate,
		parent
	)
	part.Shape = if deco.rotDeg < 180 then Enum.PartType.Ball else Enum.PartType.Block
end

local function flower(parent: Instance, deco: WorldMath.Deco)
	local colors = WorldTheme.Flowers
	local pick = colors[1 + math.floor(deco.rotDeg / 360 * #colors) % #colors]
	ornament(
		"Flower",
		Vector3.new(0.7, 0.7, 0.7),
		CFrame.new(deco.x, GROUND_Y + 0.6, deco.z),
		rgb(pick),
		Enum.Material.Neon,
		parent,
		Enum.PartType.Ball
	)
end

-- Gerbang agung (pailou 4 tiang 3 atap, bentuk dari Props.gate) di awal jalan peziarah; lintasan = sumbu Z lokal.
-- Kunci data lama tetap "torii".
local function torii(parent: Instance, deco: WorldMath.Deco)
	local T = WorldLayout.torii
	local frame = CFrame.new(deco.x, GROUND_Y, deco.z) * CFrame.Angles(0, math.rad(deco.rotDeg), 0)
	local model = make("Model", { Name = "GrandGate" }, parent)
	World.buildProp({
		main = "Paifang",
		parts = Props.gate(T.postHeight * deco.scale, T.postHalfSpan * deco.scale),
	}, frame, model)
end

local function buildDecor(root: Folder)
	local folder = make("Folder", { Name = "Decor" }, root)
	for _, deco in WorldMath.decorations(WorldLayout) do
		if deco.kind == "tree" then
			tree(folder, deco)
		elseif deco.kind == "rock" then
			rock(folder, deco)
		elseif deco.kind == "flower" then
			flower(folder, deco)
		end
	end
	for _, deco in WorldMath.fixedDecorations(WorldLayout) do
		if deco.kind == "torii" then
			torii(folder, deco)
		elseif deco.kind == "lantern" then
			lamp(folder, Vector3.new(deco.x, GROUND_Y, deco.z))
		end
	end
end

-- Dek pulau gabungan: satu lempeng batu di bawah semua halaman (puncak sedikit di bawah Base halaman supaya
-- tidak z-fight), lampu jalan, dan ramp keluar air danau.
local function buildCommons(root: Folder)
	local I = WorldLayout.islands
	local c = I.commons
	local top = DECK_Y - c.drop
	local folder = make("Folder", { Name = "Commons" }, root)
	block(
		"Commons",
		Vector3.new(c.maxX - c.minX, c.thickness, c.maxZ - c.minZ),
		CFrame.new((c.minX + c.maxX) / 2, top - c.thickness / 2, (c.minZ + c.maxZ) / 2),
		rgb(WorldTheme.Palette.islandRim),
		Enum.Material.Cobblestone,
		folder
	)
	for _, p in I.streetLamps do
		lamp(folder, v3(p, top))
	end
	local k = WorldLayout.lake
	-- Penghalang tak terlihat di tepi danau: dari daratan tidak bisa melompat ke danau (pulau hanya lewat tangga).
	local barrierY = SURFACE_Y + (k.barrierHeight - k.barrierDepth) / 2
	for _, wall in WorldMath.lakeBarriers(WorldLayout) do
		local part = block(
			"LakeBarrier",
			Vector3.new(wall.sx, k.barrierHeight + k.barrierDepth, wall.sz),
			CFrame.new(wall.x, barrierY, wall.z),
			Color3.new(1, 1, 1),
			Enum.Material.SmoothPlastic,
			folder
		)
		part.Transparency = 1
		part.CanQuery = false
		part.CanTouch = false
	end
	for index, ramp in k.ramps do
		local center =
			Vector3.new(ramp.x + ramp.dirX * k.rampRun / 2, top - k.rampDepth / 2, ramp.z)
		-- WedgePart: sisi tinggi di +Z lokal; lookAt mengarahkan -Z ke luar (air), jadi sisi tinggi menempel dek.
		make("WedgePart", {
			Name = `LakeRamp_{index}`,
			Size = Vector3.new(k.rampWidth, k.rampDepth, k.rampRun),
			CFrame = CFrame.lookAt(center, center + Vector3.new(ramp.dirX, 0, 0)),
			Color = rgb(WorldTheme.Palette.islandRim),
			Material = Enum.Material.Cobblestone,
			Anchored = true,
		}, folder)
	end
end

-- Tangga Agung (gaya Tiongkok): badan batu pejal dari tepi hub turun ke dek pulau, dinding samping berundak,
-- tiang lentera merah, paifang di bordes atas, sepasang paviliun di bordes tengah, sepasang singa batu dan pembakar dupa di
-- kaki tangga. Geometri dari WorldMath.stairSteps / stairLandings; hiasan dari Data/Props.
local function buildGrandStair(root: Folder)
	local S = WorldLayout.grandStair
	local model = make("Model", { Name = "GrandStair" }, root)
	local stone = rgb(WorldTheme.Palette.pavilionFloor)
	local wallColor = rgb(WorldTheme.Palette.islandRim)
	local red = rgb(WorldTheme.Palette.torii)
	local half = S.width / 2
	local wallX = half + S.wallThickness / 2

	-- Balok pejal dari `y` turun ke baseY pada rentang z0..z1, lebar `width`, berpusat di x.
	local function solid(
		name: string,
		x: number,
		width: number,
		z0: number,
		z1: number,
		y: number
	): Part
		return block(
			name,
			Vector3.new(width, y - S.baseY, z1 - z0),
			CFrame.new(x, (y + S.baseY) / 2, (z0 + z1) / 2),
			if name == "Wall" then wallColor else stone,
			if name == "Wall" then Enum.Material.Cobblestone else Enum.Material.Marble,
			model
		)
	end
	-- Tiap potong dinding diberi kepala tiang marmer di ujung atasnya (langkan berundak).
	local postSize = S.wallThickness + 0.4
	local function walls(z0: number, z1: number, y: number)
		for _, side in { -1, 1 } do
			solid("Wall", side * wallX, S.wallThickness, z0, z1, y + S.wallHeight)
			ornament(
				"WallPost",
				Vector3.new(postSize, 1, postSize),
				CFrame.new(side * wallX, y + S.wallHeight + 0.5, z0 + postSize / 2),
				stone,
				Enum.Material.Marble,
				model
			)
		end
	end
	local function lantern(z: number, y: number)
		for _, side in { -1, 1 } do
			local base = Vector3.new(side * wallX, y + S.wallHeight, z)
			ornament(
				"LanternPost",
				Vector3.new(0.6, 3, 0.6),
				CFrame.new(base + Vector3.new(0, 1.5, 0)),
				red,
				Enum.Material.Wood,
				model
			)
			local glow = ornament(
				"Lantern",
				Vector3.new(1.3, 1.5, 1.3),
				CFrame.new(base + Vector3.new(0, 3.75, 0)),
				rgb(WorldTheme.Lamp.bulbColor),
				if WorldTheme.Lamp.lightEnabled
					then Enum.Material.Neon
					else Enum.Material.SmoothPlastic,
				model
			)
			make("PointLight", {
				Color = rgb(WorldTheme.Lamp.bulbColor),
				Brightness = WorldTheme.Lamp.lightBrightness,
				Enabled = WorldTheme.Lamp.lightEnabled,
				Range = 18,
				Shadows = false,
			}, glow)
		end
	end

	local steps = WorldMath.stairSteps(WorldLayout)
	for i, step in steps do
		solid("Step", 0, S.width, step.z - step.run / 2, step.z + step.run / 2, step.y)
		-- Dinding berundak: satu potong per dua anak tangga, setinggi anak tangga yang lebih atas.
		if i % 2 == 1 then
			walls(step.z - step.run / 2, step.z + step.run * 1.5, step.y)
		end
		if i % S.lanternEvery == 0 then
			lantern(step.z, step.y)
		end
	end

	-- Ruas di tanggul: dinding penahan sampai di atas tanah + penghalang tak terlihat (tanggul bukan jalan pintas).
	local damZ0, damZ1 = WorldLayout.moat.outerRadius - 2, WorldLayout.lake.minZ + 2
	for _, side in { -1, 1 } do
		solid("Wall", side * wallX, S.wallThickness, damZ0, damZ1, S.damWallTopY)
		local barrier = block(
			"DamBarrier",
			Vector3.new(S.wallThickness, S.damBarrierHeight, damZ1 - damZ0),
			CFrame.new(side * wallX, S.damWallTopY + S.damBarrierHeight / 2, (damZ0 + damZ1) / 2),
			Color3.new(1, 1, 1),
			Enum.Material.SmoothPlastic,
			model
		)
		barrier.Transparency = 1
		barrier.CanQuery = false
		barrier.CanTouch = false
	end

	local landings = WorldMath.stairLandings(WorldLayout)
	for i, landing in landings do
		if i == 1 then
			-- Bordes atas: sebagian di atas lantai hub (lempeng tipis), sisanya pejal menutup galian.
			block(
				"TopLanding",
				-- Selebar tangga saja: sisi lempeng tidak sebidang dengan muka luar dinding (tanpa Z-fight).
				Vector3.new(S.width, 0.3, landing.z1 - landing.z0),
				CFrame.new(0, landing.y, (landing.z0 + landing.z1) / 2),
				stone,
				Enum.Material.Marble,
				model
			)
			solid("Landing", 0, S.width, WorldLayout.hub.radius, landing.z1, landing.y)
			walls(WorldLayout.hub.radius, landing.z1, landing.y)
		else
			solid("Landing", 0, S.width, landing.z0, landing.z1, landing.y)
			walls(landing.z0, landing.z1, landing.y)
			-- Sepasang paviliun kecil mengapit lajur tengah (tiang tidak menghalangi jalan lurus).
			for _, side in { -1, 1 } do
				pavilion(
					model,
					"StairPavilion",
					Vector3.new(side * S.width / 3, landing.y, (landing.z0 + landing.z1) / 2),
					3,
					7
				)
			end
		end
	end

	-- Lajur tengah merah (hias, tanpa kolisi): satu lembar miring per rangkaian yang sengaja menembus anak tangga,
	-- sehingga tampak sebagai garis merah di bagian belakang tiap pijakan.
	local flightRun = S.stepsPerFlight * S.stepRun
	local flightRise = S.stepsPerFlight * S.stepRise
	local slope = math.sqrt(flightRun * flightRun + flightRise * flightRise)
	for flight = 1, S.flights do
		local first = steps[(flight - 1) * S.stepsPerFlight + 1]
		local z0 = first.z - first.run / 2
		local yTop = first.y + S.stepRise
		ornament(
			"Carpet",
			Vector3.new(S.width / 4, 0.1, slope),
			CFrame.new(0, yTop - flightRise / 2 - S.stepRise + 0.12, z0 + flightRun / 2)
				* CFrame.Angles(math.atan2(flightRise, flightRun), 0, 0),
			red,
			Enum.Material.Fabric,
			model
		)
	end

	local top = landings[1]
	local gate = World.buildProp(
		Props.Paifang,
		-- Di bagian bordes yang bebas Terrain (antara tepi hub dan anak tangga pertama).
		CFrame.new(0, top.y + 0.15, (WorldLayout.hub.radius + top.z1) / 2),
		model
	)
	gate:SetAttribute("Kind", "Paifang")
	local foot = WorldMath.stairEnd(WorldLayout)
	local deckTop = DECK_Y - WorldLayout.islands.commons.drop
	for _, side in { -1, 1 } do
		-- +Z lokal properti menghadap pulau (menjauhi tangga).
		World.buildProp(Props.StoneLion, CFrame.new(side * (half + 5), deckTop, foot.z + 4), model)
		World.buildProp(
			Props.IncenseBurner,
			CFrame.new(side * (half - 3), deckTop, foot.z + 12),
			model
		)
	end
end

local function assign(player: Player)
	if islandOf[player] then
		return
	end
	for _, island in islands do
		if island.owner == nil then
			island.owner = player
			islandOf[player] = island
			island.model:SetAttribute("OwnerUserId", player.UserId)
			island.model:SetAttribute("OwnerName", player.DisplayName)
			setSignText(island, `{player.DisplayName}'s island`)
			player.RespawnLocation = island.spawn
			local character = player.Character
			if character then
				character:PivotTo(island.spawn.CFrame + Vector3.new(0, 4, 0))
			end
			return
		end
	end
	warn(`[World] tidak ada pulau kosong untuk {player.Name}`)
end

local function release(player: Player)
	local island = islandOf[player]
	if not island then
		return
	end
	islandOf[player] = nil
	island.owner = nil
	island.model:SetAttribute("OwnerUserId", 0)
	island.model:SetAttribute("OwnerName", "")
	setSignText(island, "Empty island")
	for index, plot in island.plots do
		for _, name in { "HerbId", "PlantedAt", "ReadyAt", "SizeId", "MutationId" } do
			plot:SetAttribute(name, nil)
		end
		setSlotLocked(plot, index > Config.StartingPlots)
	end
	World.resizeBed(island, Config.StartingPlots)
	island.furnace:SetAttribute("Slots", 0)
	for slot = 1, Furnace.MaxSlots do
		for _, suffix in { "Kind", "ReadyAt", "Output" } do
			island.furnace:SetAttribute(`S{slot}{suffix}`, nil)
		end
	end
	island.altar:SetAttribute("Slots", 0)
	for slot = 1, NestData.HatchSlotsMax do
		for _, suffix in { "ReadyAt", "BeastId", "Rarity", "SizeId" } do
			island.altar:SetAttribute(`S{slot}{suffix}`, nil)
		end
	end
end

-- Didefinisikan di bawah (butuh tabel nestParts); dideklarasikan di sini karena World.start memakainya.
local buildNest: (folder: Folder, grove: WorldLayout.Grove) -> ()

function World.start()
	-- Hapus Baseplate/SpawnLocation bawaan template; dunia dibangun dari kode.
	for _, name in { "Baseplate", "SpawnLocation" } do
		local old = Workspace:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	setupLighting()
	buildTerrain()

	local root = make("Folder", { Name = "World" }, Workspace)
	local islandFolder = make("Folder", { Name = "Islands" }, root)
	buildHub(root)
	buildPilgrim(root)
	buildCommons(root)
	buildGrandStair(root)
	for index = 1, ISLAND_COUNT do
		table.insert(islands, buildIsland(index, islandFolder))
	end
	for _, grove in WorldLayout.groves.list do
		buildNest(root, grove)
	end
	buildBarrier(root)
	buildPeak(root)
	buildDecor(root)

	Players.PlayerAdded:Connect(assign)
	Players.PlayerRemoving:Connect(release)
	for _, player in Players:GetPlayers() do
		assign(player)
	end
end

function World.islandOf(player: Player): Island?
	return islandOf[player]
end

function World.plotPart(player: Player, plotIndex: number): BasePart?
	local island = islandOf[player]
	return island and island.plots[plotIndex]
end

function World.kioskPosition(): Vector3?
	return kioskPart and kioskPart.Position
end

function World.sellPosition(): Vector3?
	return sellPart and sellPart.Position
end

-- Apakah karakter pemain berada dalam `maxDistance` dari `position`? (diperiksa di server)
function World.isNear(player: Player, position: Vector3?, maxDistance: number): boolean
	if position == nil then
		return false
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return false
	end
	return (root.Position - position).Magnitude <= maxDistance
end

function World.altarPosition(player: Player): Vector3?
	local island = islandOf[player]
	return island and island.altar.Position
end

-- Apakah karakter pemain berada di atas pulau MILIKNYA? (tempat aman: telur curian masuk tas)
function World.onOwnIsland(player: Player): boolean
	local island = islandOf[player]
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local base = island and island.model:FindFirstChild("Base")
	if
		island == nil
		or root == nil
		or base == nil
		or not root:IsA("BasePart")
		or not base:IsA("BasePart")
	then
		return false
	end
	local rel = base.CFrame:PointToObjectSpace(root.Position)
	return math.abs(rel.X) <= ISLAND_SIZE / 2
		and math.abs(rel.Z) <= ISLAND_SIZE / 2
		and rel.Y >= -2
		and rel.Y <= 14
end

-- Menyalin keadaan altar tetas ke atribut (dilihat semua klien).
function World.syncAltar(
	player: Player,
	hatchery: { [string]: EggActions.Incubation },
	capacity: number
)
	local island = islandOf[player]
	if not island then
		return
	end
	island.altar:SetAttribute("Slots", capacity)
	for slot = 1, NestData.HatchSlotsMax do
		local inc = hatchery[tostring(slot)]
		island.altar:SetAttribute(`S{slot}ReadyAt`, if inc then inc.readyAt else nil)
		island.altar:SetAttribute(`S{slot}BeastId`, if inc then inc.egg.beastId else nil)
		island.altar:SetAttribute(`S{slot}Rarity`, if inc then inc.egg.rarity else nil)
		island.altar:SetAttribute(`S{slot}SizeId`, if inc then inc.egg.sizeId else nil)
	end
end

-- Bagian dunia tiap sarang (dipakai server/Nest untuk penjaga dan pengambilan telur).
export type NestParts = {
	beastId: string,
	mound: BasePart,
	guardian: BasePart,
	home: Vector3,
}
local nestParts: { [string]: NestParts } = {}

function World.nests(): { [string]: NestParts }
	return nestParts
end

-- Sarang di hutan liar barat laut (Jejak Binatang); dicapai lewat jalur berkelok dari jalan peziarah (Terrain).
function buildNest(folder: Folder, grove: WorldLayout.Grove)
	local beastId = grove.beastId
	local color = rgb(grove.color)
	local center = v3(WorldMath.groveCenter(WorldLayout, grove), SURFACE_Y)
	local model = make("Model", { Name = `Nest_{beastId}` }, folder)
	local floorH = WorldTheme.Foundations.floorHeight
	local pad = WorldLayout.groves.padSize
	block(
		"NestBase",
		Vector3.new(pad, floorH, pad),
		CFrame.new(center.X, -floorH / 2, center.Z),
		rgb(WorldTheme.Palette.nestBase),
		Enum.Material.Grass,
		model
	)
	local mound = block(
		`NestMound_{beastId}`,
		Vector3.new(7, 2.4, 7),
		CFrame.new(center.X, 1.2, center.Z),
		color,
		Enum.Material.Grass,
		model
	)
	mound:SetAttribute("Kind", "Nest")
	mound:SetAttribute("BeastId", beastId)
	mound:SetAttribute("Eggs", 0)
	mound:SetAttribute("RefillAt", 0)
	local props = WorldMath.nestProps(WorldLayout, grove)
	for _, p in props.lamps do
		lamp(model, Vector3.new(p.x, center.Y, p.z))
	end
	-- Tiang totem penanda hutan liar.
	block(
		"Totem",
		Vector3.new(1.6, 9, 1.6),
		CFrame.new(props.totem.x, 4.5, props.totem.z),
		color:Lerp(Color3.fromRGB(60, 40, 30), 0.5),
		Enum.Material.Wood,
		model
	)

	-- Penjaga = rig binatang induk (BeastRig, skala GuardianScale, M16). Akar `Guardian_<id>` digerakkan
	-- server/Nest; bagian lain ditata klien (BeastAnimator). Kaki menapak tanah: home.y dari groundOffset.
	local visual = Beasts.get(beastId).visual
	local scale = Beasts.GuardianScale
	local home =
		v3(WorldMath.nestHome(WorldLayout, grove), BeastRigMath.groundOffset(visual, scale) + 0.1)
	local rig, guardian = BeastRig.build(visual, scale, {
		name = "GuardianRig",
		rootName = `Guardian_{beastId}`,
		glow = true,
	})
	guardian.CFrame = CFrame.new(home)
	BeastRig.applyPose(rig, visual, scale, 0, 0, 0, 0)
	guardian:SetAttribute("Kind", "Guardian")
	guardian:SetAttribute("BeastId", beastId)
	guardian:SetAttribute("State", "patrol")
	rig.Parent = model

	nestParts[beastId] = { beastId = beastId, mound = mound, guardian = guardian, home = home }
end

function World.shrinePosition(id: number): Vector3?
	local part = shrineParts[id]
	return part and part.Position
end

function World.furnacePosition(player: Player): Vector3?
	local island = islandOf[player]
	return island and island.furnace.Position
end

-- Menyalin keadaan tungku ke atribut (dilihat semua klien): jumlah slot terbuka dan seduhan tiap slot.
function World.syncFurnace(
	player: Player,
	brews: { [string]: FurnaceActions.Brew },
	capacity: number
)
	local island = islandOf[player]
	if not island then
		return
	end
	island.furnace:SetAttribute("Slots", capacity)
	for slot = 1, Furnace.MaxSlots do
		local brew = brews[tostring(slot)]
		island.furnace:SetAttribute(`S{slot}Kind`, if brew then brew.kind else nil)
		island.furnace:SetAttribute(`S{slot}ReadyAt`, if brew then brew.readyAt else nil)
		island.furnace:SetAttribute(`S{slot}Output`, if brew then brew.output else nil)
	end
end

-- Bedeng membesar/mengecil menurut kapasitas; slot yang sudah ada tidak berpindah (WorldMath.plotGrid).
function World.resizeBed(island: Island, capacity: number)
	local grid = WorldMath.plotGrid(capacity)
	local anchor = WorldMath.plotAnchor(WorldLayout)
	island.bed.Size = Vector3.new(grid.bedWidth, BED_HEIGHT, grid.bedDepth)
	island.bed.CFrame = island.frame
		* CFrame.new(anchor.x + grid.bedCenterX, BED_HEIGHT / 2, anchor.z + grid.bedCenterZ)
end

-- Menyalin keadaan petak dari data ke atribut (dilihat semua klien). `capacity` = petak terbuka.
function World.syncPlots(player: Player, plots: { [string]: GardenMath.Plot }, capacity: number)
	local island = islandOf[player]
	if not island then
		return
	end
	World.resizeBed(island, capacity)
	for index, part in island.plots do
		local plot = plots[tostring(index)]
		setSlotLocked(part, index > capacity)
		if plot then
			part:SetAttribute("HerbId", plot.herbId)
			part:SetAttribute("PlantedAt", plot.plantedAt)
			part:SetAttribute("ReadyAt", plot.readyAt)
			part:SetAttribute("SizeId", plot.sizeId)
			part:SetAttribute("MutationId", plot.mutationId)
		else
			for _, name in { "HerbId", "PlantedAt", "ReadyAt", "SizeId", "MutationId" } do
				part:SetAttribute(name, nil)
			end
		end
	end
end

return World
