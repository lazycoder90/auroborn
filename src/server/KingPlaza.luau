--!strict
-- Dunia fisik King di hub: alas patung King (emas, dari avatar pemenang), dua alas kecil peringkat 2-3, papan 10 besar bulan ini,
-- dan dinding Hall of Kings. Hanya tampilan; keputusan ada di King.luau. Dibangun sekali; isi diperbarui lewat set*.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Assets = require(ReplicatedStorage.Shared.Data.Assets)
local Props = require(ReplicatedStorage.Shared.Data.Props)
local WorldTheme = require(ReplicatedStorage.Shared.Data.WorldTheme)
local World = require(script.Parent.World)

local KingPlaza = {}

local GOLD = Color3.fromRGB(235, 185, 60)
local PEDESTAL_COLOR = Color3.fromRGB(
	WorldTheme.Palette.kingPedestal[1],
	WorldTheme.Palette.kingPedestal[2],
	WorldTheme.Palette.kingPedestal[3]
)

local root: Folder? = nil
local boardLabel: TextLabel? = nil
local hallLabel: TextLabel? = nil
local pedestals: { [number]: Part } = {}
local plaques: { [number]: TextLabel } = {}
local statueUserId: { [number]: number? } = {}
local statueModels: { [number]: Model? } = {}
local statueToken: { [number]: number } = {}
local placeholder: Model? = nil -- patung pengganti (Data/Props.KingPlaceholder) selama belum ada King (M16)

-- Alas King kosong -> kultivator emas bersila dari primitif; dihapus saat avatar pemenang terpasang.
local function setPlaceholder(visible: boolean)
	local pedestalPart: Part? = pedestals[1]
	if root == nil or pedestalPart == nil then
		return
	end
	if visible and not placeholder then
		local model = Instance.new("Model")
		model.Name = "KingPlaceholder"
		local top = pedestalPart.Position.Y * 2
		World.buildProp(
			Props.KingPlaceholder,
			CFrame.new(pedestalPart.Position.X, top, pedestalPart.Position.Z)
				* CFrame.Angles(0, math.rad(180), 0),
			model
		)
		model.Parent = root
		placeholder = model
	elseif not visible and placeholder then
		placeholder:Destroy()
		placeholder = nil
	end
end

local function make(className: string, props: { [string]: any }, parent: Instance?): any
	local instance = Instance.new(className)
	for key, value in props do
		(instance :: any)[key] = value
	end
	instance.Parent = parent
	return instance
end

local function makeSign(name: string, position: Vector3, faceTo: Vector3, title: string): TextLabel
	local part = make("Part", {
		Name = name,
		Size = Vector3.new(15, 10, 0.6),
		CFrame = CFrame.lookAt(position, Vector3.new(faceTo.X, position.Y, faceTo.Z)),
		Anchored = true,
		CanCollide = false, -- papan tidak boleh menghalangi jembatan/lalu lintas hub
		Color = Color3.fromRGB(28, 24, 44),
		Material = Enum.Material.SmoothPlastic,
	}, root)
	make("Part", {
		Name = name .. "Frame",
		Size = Vector3.new(15.8, 10.8, 0.4),
		CFrame = part.CFrame * CFrame.new(0, 0, 0.3),
		Anchored = true,
		CanCollide = false,
		Color = GOLD,
		Material = Enum.Material.Metal,
	}, root)
	local gui = make("SurfaceGui", {
		Face = Enum.NormalId.Front,
		SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		PixelsPerStud = 40,
		LightInfluence = 0,
		AlwaysOnTop = false,
	}, part)
	local label = make("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		TextSize = 26,
		TextColor3 = Color3.fromRGB(245, 235, 210),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextWrapped = true,
		Text = title,
	}, gui)
	make("UIPadding", {
		PaddingLeft = UDim.new(0, 18),
		PaddingTop = UDim.new(0, 12),
		PaddingRight = UDim.new(0, 12),
	}, label)
	return label
end

local function pedestal(slot: number, position: Vector3, radius: number, height: number): Part
	local base = make("Part", {
		Name = `KingPedestal{slot}`,
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(height, radius * 2, radius * 2),
		CFrame = CFrame.new(position.X, height / 2, position.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Anchored = true,
		Color = PEDESTAL_COLOR,
		Material = Enum.Material.Marble,
	}, root)
	make("Part", {
		Name = `KingPedestalRing{slot}`,
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.3, radius * 2 + 0.6, radius * 2 + 0.6),
		CFrame = CFrame.new(position.X, height + 0.15, position.Z)
			* CFrame.Angles(0, 0, math.rad(90)),
		Anchored = true,
		CanCollide = false,
		Color = GOLD,
		Material = Enum.Material.Metal,
	}, root)
	local gui = make("BillboardGui", {
		Name = "Plaque",
		Size = UDim2.fromOffset(240, 60),
		StudsOffset = Vector3.new(0, if slot == 1 then 9.5 else 6.5, 0),
		MaxDistance = 90,
		ResetOnSpawn = false,
		Adornee = base,
	}, base)
	local label = make("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 15,
		TextColor3 = Color3.fromRGB(255, 232, 160),
		TextStrokeTransparency = 0.15,
		TextWrapped = true,
		Text = "",
	}, gui)
	plaques[slot] = label
	return base
end

function KingPlaza.build()
	local world = Workspace:WaitForChild("World")
	root = make("Folder", { Name = "KingPlaza" }, world)
	pedestals[1] = pedestal(1, Vector3.new(0, 0, 0), 3.6, 1.2)
	pedestals[2] = pedestal(2, Vector3.new(-6, 0, 0), 2.2, 0.8)
	pedestals[3] = pedestal(3, Vector3.new(6, 0, 0), 2.2, 0.8)
	-- Papan 10 besar di timur, Hall of Kings di barat; menghadap ke alas.
	boardLabel =
		makeSign("KingBoard", Vector3.new(11, 6, 0), Vector3.new(0, 6, 0), "Top cultivators")
	hallLabel =
		makeSign("HallOfKings", Vector3.new(-11, 6, 0), Vector3.new(0, 6, 0), "Hall of Kings")
	setPlaceholder(true)
end

function KingPlaza.setBoard(text: string)
	if boardLabel then
		boardLabel.Text = text
	end
end

function KingPlaza.setHall(text: string)
	if hallLabel then
		hallLabel.Text = text
	end
end

local function goldify(model: Model)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.Material = Enum.Material.Metal
			d.Color = GOLD
			d.Reflectance = 0.15
			if d:IsA("MeshPart") then
				d.TextureID = ""
			end
		elseif d:IsA("SpecialMesh") then
			d.TextureId = ""
		elseif
			d:IsA("Shirt")
			or d:IsA("Pants")
			or d:IsA("ShirtGraphic")
			or d:IsA("BodyColors")
			or d:IsA("Decal")
			or d:IsA("Script")
			or d:IsA("LocalScript")
			or d:IsA("SurfaceAppearance")
		then
			d:Destroy()
		end
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
end

-- Mengganti patung pada alas `slot` (1 = King, 2-3 = peringkat 2 dan 3). `userId` nil = kosong. `caption` = tulisan di plakat.
-- Pembuatan model dari avatar bisa yield dan bisa gagal (tanpa jaringan): gagal -> hanya plakat.
function KingPlaza.setStatue(slot: number, userId: number?, caption: string)
	local label = plaques[slot]
	if label then
		label.Text = caption
	end
	if statueUserId[slot] == userId and (userId == nil or statueModels[slot] ~= nil) then
		if slot == 1 and userId == nil then
			setPlaceholder(true)
		end
		return
	end
	statueUserId[slot] = userId
	statueToken[slot] = (statueToken[slot] or 0) + 1
	local token = statueToken[slot]
	local old = statueModels[slot]
	if old then
		old:Destroy()
		statueModels[slot] = nil
	end
	if userId == nil then
		if slot == 1 then
			setPlaceholder(true)
		end
		return
	end
	task.spawn(function()
		local ok, model = pcall(function()
			return Players:CreateHumanoidModelFromUserId(userId)
		end)
		if not ok or model == nil or statueToken[slot] ~= token or root == nil then
			if ok and model then
				(model :: Model):Destroy()
			end
			if statueToken[slot] == token then
				statueUserId[slot] = nil -- gagal (mis. tanpa jaringan): panggilan berikutnya mencoba lagi
			end
			return
		end
		local statue = model :: Model
		statue.Name = `KingStatue{slot}`
		goldify(statue)
		local scale = if slot == 1 then 1.7 else 1.1
		statue:ScaleTo(scale)
		local pedestalPart = pedestals[slot]
		local top = pedestalPart.Position.Y * 2 + 0.3
		statue.Parent = root
		-- Berdiri di atas alas, menghadap pusat hub (tempat pemain datang).
		local _, size = statue:GetBoundingBox()
		statue:PivotTo(
			CFrame.new(pedestalPart.Position.X, top + size.Y / 2, pedestalPart.Position.Z)
				* CFrame.Angles(0, math.rad(if slot == 1 then 180 else 180), 0)
		)
		statueModels[slot] = statue
		if slot == 1 then
			setPlaceholder(false)
		end
	end)
end

-- Upacara: ledakan percikan emas dan kilatan cahaya di alas King.
function KingPlaza.celebrate()
	local base: Part? = pedestals[1]
	if not base then
		return
	end
	local attachment = make("Attachment", { Position = Vector3.new(0, 4, 0) }, base)
	local emitter = make("ParticleEmitter", {
		Texture = Assets.texture("spark"),
		Color = ColorSequence.new(Color3.fromRGB(255, 220, 110), Color3.fromRGB(255, 250, 210)),
		Rate = 0,
		Lifetime = NumberRange.new(1.5, 3),
		Speed = NumberRange.new(14, 30),
		SpreadAngle = Vector2.new(180, 180),
		Size = NumberSequence.new(2.2, 0.2),
		Transparency = NumberSequence.new(0, 1),
		LightEmission = 0.8,
		Acceleration = Vector3.new(0, -8, 0),
	}, attachment)
	make(
		"PointLight",
		{ Color = Color3.fromRGB(255, 225, 140), Brightness = 1.5, Range = 40 },
		attachment
	)
	emitter:Emit(160)
	task.delay(3, function()
		attachment:Destroy()
	end)
end

return KingPlaza
