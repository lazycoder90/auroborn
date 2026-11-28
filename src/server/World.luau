--!strict
-- Dunia permainan: suasana senja, hub (kios toko + lapak jual), 8 pulau pemain di cincin, jembatan.
-- Dibangun dari kode (bisa diulang). Server hanya membuat struktur dan mengatur ATRIBUT petak;
-- gambar tanaman, label, dan prompt digambar klien (client/PlotVisuals) dari atribut itu.
--
-- Atribut penting:
--   Island_N.OwnerUserId (number, 0 = kosong), Island_N.OwnerName
--   Plot_N: HerbId, PlantedAt, ReadyAt, SizeId, MutationId (kosong bila petak kosong), Locked (bool)
--   ShopKiosk / SellStand: Kind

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
	spawn: SpawnLocation,
	plots: { BasePart },
	furnace: BasePart,
	owner: Player?,
}

local Furnace = require(ReplicatedStorage.Shared.Data.Furnace)
local FurnaceActions = require(ReplicatedStorage.Shared.FurnaceActions)

local ISLAND_COUNT = Config.MaxPlayers
local HUB_RADIUS = 35
local RING_RADIUS = 105
local ISLAND_SIZE = 46

local islands: { Island } = {}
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

-- Lampu tiang: tiang + bola neon + cahaya hangat.
local function lamp(parent: Instance, position: Vector3)
	block(
		"LampPost",
		Vector3.new(0.8, 8, 0.8),
		CFrame.new(position + Vector3.new(0, 4, 0)),
		Color3.fromRGB(40, 36, 52),
		Enum.Material.Metal,
		parent
	)
	local bulb = make("Part", {
		Name = "LampBulb",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(2, 2, 2),
		CFrame = CFrame.new(position + Vector3.new(0, 8.6, 0)),
		Color = Color3.fromRGB(255, 200, 120),
		Material = Enum.Material.Neon,
		Anchored = true,
		CanCollide = false,
	}, parent)
	make(
		"PointLight",
		{ Color = Color3.fromRGB(255, 190, 120), Brightness = 1.4, Range = 30, Shadows = false },
		bulb
	)
end

local function setupLighting()
	Lighting.ClockTime = 19.3
	Lighting.Brightness = 1.6
	Lighting.Ambient = Color3.fromRGB(70, 66, 108)
	Lighting.OutdoorAmbient = Color3.fromRGB(86, 80, 128)
	Lighting.ColorShift_Top = Color3.fromRGB(255, 176, 140)
	Lighting.EnvironmentDiffuseScale = 0.6
	Lighting.EnvironmentSpecularScale = 0.6
	Lighting.GlobalShadows = true

	for _, name in { "AuroAtmosphere", "AuroBloom", "AuroColor" } do
		local old = Lighting:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	make("Atmosphere", {
		Name = "AuroAtmosphere",
		Density = 0.32,
		Offset = 0.2,
		Color = Color3.fromRGB(150, 128, 190),
		Decay = Color3.fromRGB(92, 70, 128),
		Glare = 0.5,
		Haze = 1.6,
	}, Lighting)
	make(
		"BloomEffect",
		{ Name = "AuroBloom", Intensity = 0.45, Size = 24, Threshold = 0.95 },
		Lighting
	)
	make("ColorCorrectionEffect", {
		Name = "AuroColor",
		Saturation = 0.12,
		Contrast = 0.08,
		TintColor = Color3.fromRGB(236, 226, 255),
	}, Lighting)
end

local function buildSign(island: Model, localCFrame: CFrame): TextLabel
	local sign = block(
		"Sign",
		Vector3.new(14, 5, 0.6),
		localCFrame,
		Color3.fromRGB(36, 32, 50),
		Enum.Material.Wood,
		island
	)
	local gui = make("SurfaceGui", {
		Face = Enum.NormalId.Front,
		SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		PixelsPerStud = 40,
	}, sign)
	return make("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextScaled = true,
		TextColor3 = Color3.fromRGB(240, 232, 255),
		Text = "Empty island",
	}, gui)
end

local function buildIsland(index: number, folder: Folder): Island
	local angle = (index - 1) * (2 * math.pi / ISLAND_COUNT)
	local position = Vector3.new(math.sin(angle) * RING_RADIUS, 0, math.cos(angle) * RING_RADIUS)
	-- Sumbu -Z lokal pulau menghadap hub.
	local frame = CFrame.lookAt(position, Vector3.new(0, 0, 0))

	local model = make("Model", { Name = `Island_{index}` }, folder)
	model:SetAttribute("OwnerUserId", 0)
	model:SetAttribute("OwnerName", "")
	model:SetAttribute("IslandIndex", index)

	block(
		"Base",
		Vector3.new(ISLAND_SIZE, 2, ISLAND_SIZE),
		frame * CFrame.new(0, -1, 0),
		Color3.fromRGB(58, 54, 78),
		Enum.Material.Slate,
		model
	)
	block(
		"Rim",
		Vector3.new(ISLAND_SIZE + 2, 0.6, ISLAND_SIZE + 2),
		frame * CFrame.new(0, -0.4, 0),
		Color3.fromRGB(110, 90, 160),
		Enum.Material.Neon,
		model
	).Transparency =
		0.7

	-- Petak: 2 baris x 3 kolom. Nomor 1-3 baris depan, 4-6 baris belakang.
	local plots: { BasePart } = {}
	local rows = { -4, 10 }
	local columns = { -12, 0, 12 }
	for row = 1, 2 do
		for column = 1, 3 do
			local plotIndex = (row - 1) * 3 + column
			local plot = block(
				`Plot_{plotIndex}`,
				Vector3.new(9, 0.8, 9),
				frame * CFrame.new(columns[column], 0.4, rows[row]),
				Color3.fromRGB(74, 50, 38),
				Enum.Material.Ground,
				model
			)
			plot:SetAttribute("PlotIndex", plotIndex)
			plot:SetAttribute("Locked", plotIndex > Config.StartingPlots)
			plots[plotIndex] = plot
		end
	end

	local spawnPad: SpawnLocation = make("SpawnLocation", {
		Name = "Spawn",
		Size = Vector3.new(6, 1, 6),
		CFrame = frame * CFrame.new(0, 0.5, -16),
		Anchored = true,
		Neutral = true,
		CanCollide = false,
		Transparency = 0.6,
		Color = Color3.fromRGB(150, 130, 220),
		Material = Enum.Material.Neon,
		Duration = 0,
		TopSurface = Enum.SurfaceType.Smooth,
	}, model)

	-- Tungku pil: balok batu + cerobong; label, cahaya, dan prompt digambar klien dari atribut.
	local furnace = block(
		"Furnace",
		Vector3.new(7, 5, 7),
		frame * CFrame.new(-17, 2.5, 17),
		Color3.fromRGB(70, 64, 86),
		Enum.Material.Cobblestone,
		model
	)
	furnace:SetAttribute("Kind", "Furnace")
	furnace:SetAttribute("Slots", 0)
	block(
		"FurnaceChimney",
		Vector3.new(2, 4, 2),
		frame * CFrame.new(-17, 7, 17),
		Color3.fromRGB(50, 46, 62),
		Enum.Material.Cobblestone,
		model
	)
	block(
		"FurnaceMouth",
		Vector3.new(3, 2, 0.4),
		frame * CFrame.new(-17, 2, 13.3),
		Color3.fromRGB(255, 110, 40),
		Enum.Material.Neon,
		model
	).CanCollide =
		false

	buildSign(model, frame * CFrame.new(0, 3, 21)).Name = "SignText"
	lamp(model, (frame * CFrame.new(-19, 0, -19)).Position)
	lamp(model, (frame * CFrame.new(19, 0, -19)).Position)

	-- Jembatan dari tepi hub ke tepi pulau.
	local inner = HUB_RADIUS
	local outer = RING_RADIUS - ISLAND_SIZE / 2
	local middle = (inner + outer) / 2
	local dir = Vector3.new(math.sin(angle), 0, math.cos(angle))
	local bridgePos = Vector3.new(dir.X * middle, -0.5, dir.Z * middle)
	block(
		`Bridge_{index}`,
		Vector3.new(8, 1, outer - inner + 1),
		CFrame.lookAt(bridgePos, Vector3.new(0, -0.5, 0)),
		Color3.fromRGB(88, 70, 60),
		Enum.Material.WoodPlanks,
		folder
	)

	return {
		index = index,
		model = model,
		spawn = spawnPad,
		plots = plots,
		furnace = furnace,
		owner = nil,
	}
end

local function buildHub(folder: Folder)
	local hub = make("Part", {
		Name = "Hub",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(2, HUB_RADIUS * 2, HUB_RADIUS * 2),
		CFrame = CFrame.new(0, -1, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(64, 60, 86),
		Material = Enum.Material.Slate,
		Anchored = true,
	}, folder)
	hub.TopSurface = Enum.SurfaceType.Smooth

	-- Kios toko bibit (utara hub).
	local kiosk = block(
		"ShopKiosk",
		Vector3.new(12, 4, 4),
		CFrame.new(0, 2, -14),
		Color3.fromRGB(132, 78, 46),
		Enum.Material.Wood,
		folder
	)
	kiosk:SetAttribute("Kind", "ShopKiosk")
	block(
		"KioskRoof",
		Vector3.new(15, 0.8, 8),
		CFrame.new(0, 7.5, -14),
		Color3.fromRGB(96, 52, 120),
		Enum.Material.Fabric,
		folder
	)
	block(
		"KioskPostL",
		Vector3.new(0.8, 7, 0.8),
		CFrame.new(-6.5, 3.5, -17),
		Color3.fromRGB(60, 40, 30),
		Enum.Material.Wood,
		folder
	)
	block(
		"KioskPostR",
		Vector3.new(0.8, 7, 0.8),
		CFrame.new(6.5, 3.5, -17),
		Color3.fromRGB(60, 40, 30),
		Enum.Material.Wood,
		folder
	)
	kioskPart = kiosk

	-- Lapak jual herbal (selatan hub).
	local stand = block(
		"SellStand",
		Vector3.new(12, 4, 4),
		CFrame.new(0, 2, 14),
		Color3.fromRGB(60, 96, 96),
		Enum.Material.Wood,
		folder
	)
	stand:SetAttribute("Kind", "SellStand")
	block(
		"StandRoof",
		Vector3.new(15, 0.8, 8),
		CFrame.new(0, 7.5, 14),
		Color3.fromRGB(190, 150, 60),
		Enum.Material.Fabric,
		folder
	)
	block(
		"StandPostL",
		Vector3.new(0.8, 7, 0.8),
		CFrame.new(-6.5, 3.5, 17),
		Color3.fromRGB(60, 40, 30),
		Enum.Material.Wood,
		folder
	)
	block(
		"StandPostR",
		Vector3.new(0.8, 7, 0.8),
		CFrame.new(6.5, 3.5, 17),
		Color3.fromRGB(60, 40, 30),
		Enum.Material.Wood,
		folder
	)
	sellPart = stand

	for i = 0, 5 do
		local a = i * math.pi / 3 + math.pi / 6
		lamp(folder, Vector3.new(math.sin(a) * 28, 0, math.cos(a) * 28))
	end

	-- Hub juga menjadi titik muncul cadangan (mis. pemain tanpa pulau).
	make("SpawnLocation", {
		Name = "HubSpawn",
		Size = Vector3.new(6, 1, 6),
		CFrame = CFrame.new(0, 0.5, 0),
		Anchored = true,
		Neutral = true,
		CanCollide = false,
		Transparency = 1,
		Duration = 0,
	}, folder)

	-- Lantai gelap jauh di bawah sebagai penangkap jatuh; mencegah jatuh tanpa akhir.
	block(
		"Ground",
		Vector3.new(1400, 2, 1400),
		CFrame.new(0, -14, 0),
		Color3.fromRGB(26, 24, 40),
		Enum.Material.Slate,
		folder
	)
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
			local label = island.model:FindFirstChild("Sign")
			label = label and label:FindFirstChild("SurfaceGui")
			label = label and label:FindFirstChild("SignText")
			if label and label:IsA("TextLabel") then
				label.Text = `{player.DisplayName}'s island`
			end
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
	for _, plot in island.plots do
		for _, name in { "HerbId", "PlantedAt", "ReadyAt", "SizeId", "MutationId" } do
			plot:SetAttribute(name, nil)
		end
	end
	island.furnace:SetAttribute("Slots", 0)
	for slot = 1, Furnace.MaxSlots do
		for _, suffix in { "Kind", "ReadyAt", "Output" } do
			island.furnace:SetAttribute(`S{slot}{suffix}`, nil)
		end
	end
end

function World.start()
	-- Hapus Baseplate/SpawnLocation bawaan template; dunia dibangun dari kode.
	for _, name in { "Baseplate", "SpawnLocation" } do
		local old = Workspace:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	setupLighting()

	local root = make("Folder", { Name = "World" }, Workspace)
	local islandFolder = make("Folder", { Name = "Islands" }, root)
	buildHub(root)
	for index = 1, ISLAND_COUNT do
		table.insert(islands, buildIsland(index, islandFolder))
	end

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

-- Menyalin keadaan petak dari data ke atribut (dilihat semua klien). `capacity` = petak terbuka.
function World.syncPlots(player: Player, plots: { [string]: GardenMath.Plot }, capacity: number)
	local island = islandOf[player]
	if not island then
		return
	end
	for index, part in island.plots do
		local plot = plots[tostring(index)]
		part:SetAttribute("Locked", index > capacity)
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
