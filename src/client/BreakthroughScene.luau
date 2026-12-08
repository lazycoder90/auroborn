--!strict
-- Adegan terobosan yang terlihat oleh semua pemain: langit menggelap, pemain melayang (dijangkar
-- server), cincin rune berputar di kakinya, pilar cahaya, partikel spiral, petir menyambar, lalu
-- ledakan cahaya (berhasil) atau asap gelap + layar retak (gagal), dengan spanduk pengumuman.
-- Warna efek mengikuti aura tingkat tujuan (Data/Auras). M16: lebih dramatis (keputusan pemilik).

local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Assets = require(Shared:WaitForChild("Data"):WaitForChild("Assets"))
local Auras = require(Shared:WaitForChild("Data"):WaitForChild("Auras"))
local Config = require(Shared:WaitForChild("Config"))
local Realms = require(Shared:WaitForChild("Data"):WaitForChild("Realms"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local UiScale = require(script.Parent.UiScale)

local BreakthroughScene = {}

local localPlayer = Players.LocalPlayer
local activeScenes = 0
local colorCorrection: ColorCorrectionEffect? = nil
local bannerGui: ScreenGui? = nil
local sceneToken = 0 -- membatalkan petir yang masih terjadwal bila adegan sudah selesai

local SPARKLE = Assets.texture("spark")
local SMOKE = Assets.texture("mist")
local RUNE_COUNT = 8
local RING_RADIUS = 3.6
local FOV_NORMAL = 70
local FOV_FOCUS = 58

-- Satu adegan per pemain yang sedang menerobos: rig efek yang mengikuti akar karakternya.
type Scene = {
	folder: Folder,
	holder: BasePart,
	runes: { BasePart },
	connection: RBXScriptConnection,
}
local scenes: { [number]: Scene } = {}

local function getColorCorrection(): ColorCorrectionEffect
	local existing = colorCorrection
	if existing ~= nil and existing.Parent ~= nil then
		return existing
	end
	local effect = Instance.new("ColorCorrectionEffect")
	effect.Name = "BreakthroughCC"
	effect.Parent = Lighting
	colorCorrection = effect
	return effect
end

local function tween(
	instance: Instance,
	seconds: number,
	goal: { [string]: any },
	style: Enum.EasingStyle?
)
	local info = TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local t = TweenService:Create(instance, info, goal)
	t:Play()
	return t
end

local function characterRoot(userId: number): BasePart?
	local player = Players:GetPlayerByUserId(userId)
	local root = player and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

-- Warna aura tingkat (cahaya aura); tingkat tanpa cahaya memakai ungu lembut.
local function tierColor(tier: number): Color3
	local data = Auras.Tiers[math.clamp(tier, 1, #Auras.Tiers)]
	local light = data and data.light
	if light then
		return Color3.fromRGB(light.color[1], light.color[2], light.color[3])
	end
	return Color3.fromRGB(190, 170, 230)
end

local function effectPart(props: { [string]: any }, parent: Instance): BasePart
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	for key, value in props do
		(part :: any)[key] = value
	end
	part.Parent = parent
	return part
end

-- Banner dan lapisan layar ---------------------------------------------------------------------

local function screenGui(): ScreenGui
	if bannerGui == nil then
		local gui = Instance.new("ScreenGui")
		gui.Name = "BreakthroughBanner"
		gui.ResetOnSpawn = false
		gui.IgnoreGuiInset = true
		gui.DisplayOrder = 50
		gui.Parent = localPlayer:WaitForChild("PlayerGui")
		UiScale.attach(gui) -- banner ikut skala layar (M24)
		bannerGui = gui
	end
	return bannerGui :: ScreenGui
end

local function showBanner(text: string, color: Color3, seconds: number)
	local gui = screenGui()
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = UDim2.fromScale(0.5, 0.14)
	label.Size = UDim2.new(0.8, 0, 0, 56)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextSize = 34
	label.TextScaled = false
	label.TextColor3 = color
	label.TextStrokeColor3 = Color3.new(0, 0, 0)
	label.TextStrokeTransparency = 0.3
	label.TextTransparency = 1
	label.Text = text
	label.Parent = gui

	tween(label, 0.4, { TextTransparency = 0 })
	task.delay(seconds, function()
		local fade = tween(label, 0.6, { TextTransparency = 1, TextStrokeTransparency = 1 })
		fade.Completed:Once(function()
			label:Destroy()
		end)
	end)
end

-- Kilatan layar penuh (hasil adegan sendiri).
local function flash(color: Color3, seconds: number)
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = 0.15
	frame.BorderSizePixel = 0
	frame.ZIndex = 5
	frame.Parent = screenGui()
	tween(frame, seconds, { BackgroundTransparency = 1 })
	Debris:AddItem(frame, seconds + 0.1)
end

-- Layar "retak": garis-garis tipis merah dari tengah, memudar (gagal, adegan sendiri).
local function cracks()
	local gui = screenGui()
	local holder = Instance.new("Frame")
	holder.Size = UDim2.fromScale(1, 1)
	holder.BackgroundColor3 = Color3.fromRGB(120, 20, 40)
	holder.BackgroundTransparency = 0.75
	holder.BorderSizePixel = 0
	holder.ZIndex = 4
	holder.Parent = gui
	for i = 1, 7 do
		local line = Instance.new("Frame")
		line.AnchorPoint = Vector2.new(0, 0.5)
		line.Position = UDim2.fromScale(0.5, 0.5)
		line.Size = UDim2.new(0.35 + math.random() * 0.25, 0, 0, 2)
		line.Rotation = (i - 1) * (360 / 7) + math.random(-20, 20)
		line.BackgroundColor3 = Color3.fromRGB(255, 120, 140)
		line.BorderSizePixel = 0
		line.ZIndex = 6
		line.Parent = holder
		tween(line, 1.4, { BackgroundTransparency = 1 })
	end
	tween(holder, 1.4, { BackgroundTransparency = 1 })
	Debris:AddItem(holder, 1.6)
end

-- Efek dunia -----------------------------------------------------------------------------------

local function makeBolt(from: Vector3, to: Vector3, color: Color3)
	local folder = Instance.new("Folder")
	folder.Name = "Bolt"
	local segments = 7
	local points = { from }
	for i = 1, segments - 1 do
		local alpha = i / segments
		local jitter = Vector3.new(math.random(-30, 30) / 10, 0, math.random(-30, 30) / 10)
		table.insert(points, from:Lerp(to, alpha) + jitter)
	end
	table.insert(points, to)

	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local length = (b - a).Magnitude
		effectPart({
			Color = color,
			Size = Vector3.new(0.7, 0.7, length),
			CFrame = CFrame.lookAt((a + b) / 2, b),
		}, folder)
	end
	folder.Parent = workspace
	Debris:AddItem(folder, 0.18)
end

local function strikeLightning(root: BasePart, color: Color3)
	local origin = root.Position
	for _ = 1, 3 do
		local offset = Vector3.new(math.random(-14, 14), 0, math.random(-14, 14))
		makeBolt(origin + offset + Vector3.new(0, 90, 0), origin + offset, color)
	end
	-- Kilatan layar singkat.
	local effect = getColorCorrection()
	effect.Brightness = 0.35
	tween(effect, 0.25, { Brightness = -0.2 })
end

local function shockwave(position: Vector3, color: Color3, size: number)
	local ball = effectPart({
		Shape = Enum.PartType.Ball,
		Color = color,
		Transparency = 0.2,
		Size = Vector3.new(2, 2, 2),
		Position = position,
	}, workspace)
	tween(ball, 0.9, { Size = Vector3.new(size, size, size), Transparency = 1 })
	Debris:AddItem(ball, 1)
end

local function burst(position: Vector3, color: Color3, texture: string, count: number)
	local holder = effectPart({
		Material = Enum.Material.SmoothPlastic,
		Transparency = 1,
		Size = Vector3.new(1, 1, 1),
		Position = position,
	}, workspace)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = texture
	emitter.Color = ColorSequence.new(color)
	emitter.Lifetime = NumberRange.new(1, 2)
	emitter.Speed = NumberRange.new(20, 45)
	emitter.Size = NumberSequence.new(2, 0)
	emitter.Transparency = NumberSequence.new(0, 1)
	emitter.LightEmission = 0.8
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Drag = 3
	emitter.Rate = 0
	emitter.Parent = holder
	emitter:Emit(count)
	Debris:AddItem(holder, 2.5)
end

-- Rig adegan: cincin rune + piringan, pilar cahaya, spiral partikel; mengikuti akar tiap frame.
local function buildScene(userId: number, color: Color3): Scene
	local folder = Instance.new("Folder")
	folder.Name = `Breakthrough_{userId}`

	local holder = effectPart({
		Name = "Holder",
		Material = Enum.Material.SmoothPlastic,
		Transparency = 1,
		Size = Vector3.new(1, 1, 1),
	}, folder)

	-- Piringan tipis bercahaya di kaki.
	effectPart({
		Name = "Disc",
		Shape = Enum.PartType.Cylinder,
		Color = color,
		Transparency = 0.55,
		Size = Vector3.new(0.12, RING_RADIUS * 2, RING_RADIUS * 2),
	}, folder)

	local runes: { BasePart } = {}
	for i = 1, RUNE_COUNT do
		runes[i] = effectPart({
			Name = `Rune{i}`,
			Color = color,
			Size = Vector3.new(0.5, 0.9, 0.5),
		}, folder)
	end

	-- Pilar cahaya vertikal (Beam) + cahaya titik.
	local a0 = Instance.new("Attachment")
	a0.Name = "PillarBottom"
	a0.Position = Vector3.new(0, -2.5, 0)
	a0.Parent = holder
	local a1 = Instance.new("Attachment")
	a1.Name = "PillarTop"
	a1.Position = Vector3.new(0, 60, 0)
	a1.Parent = holder
	local beam = Instance.new("Beam")
	beam.Name = "Pillar"
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.Color = ColorSequence.new(color)
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	beam.Width0 = 7
	beam.Width1 = 1.5
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.FaceCamera = true
	beam.Segments = 1
	beam.Parent = holder
	local light = Instance.new("PointLight")
	light.Color = color
	light.Brightness = 2.5
	light.Range = 22
	light.Parent = holder

	-- Partikel spiral naik.
	local spiral = Instance.new("ParticleEmitter")
	spiral.Name = "Spiral"
	spiral.Texture = SPARKLE
	spiral.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	spiral.Lifetime = NumberRange.new(1.2, 1.8)
	spiral.Speed = NumberRange.new(8, 12)
	spiral.Size = NumberSequence.new(0.8, 0)
	spiral.Transparency = NumberSequence.new(0.1, 1)
	spiral.LightEmission = 1
	spiral.SpreadAngle = Vector2.new(25, 25)
	spiral.Acceleration = Vector3.new(0, 6, 0)
	spiral.Rotation = NumberRange.new(0, 360)
	spiral.RotSpeed = NumberRange.new(90, 180)
	spiral.Rate = 45
	spiral.Parent = holder

	local start = os.clock()
	local connection = RunService.Heartbeat:Connect(function()
		local root = characterRoot(userId)
		if root == nil then
			return
		end
		local t = os.clock() - start
		local base = root.Position - Vector3.new(0, 2.6, 0)
		holder.Position = root.Position
		local disc = folder:FindFirstChild("Disc") :: BasePart?
		if disc then
			disc.CFrame = CFrame.new(base) * CFrame.Angles(0, t * 0.8, math.rad(90))
		end
		for i, rune in runes do
			local angle = t * 1.6 + (i - 1) * (2 * math.pi / RUNE_COUNT)
			local y = 0.6 + math.sin(t * 3 + i) * 0.3
			rune.CFrame = CFrame.new(
				base + Vector3.new(math.cos(angle) * RING_RADIUS, y, math.sin(angle) * RING_RADIUS)
			) * CFrame.Angles(0, -angle, 0)
		end
	end)

	folder.Parent = workspace
	return { folder = folder, holder = holder, runes = runes, connection = connection }
end

local function destroyScene(userId: number)
	local scene = scenes[userId]
	if scene == nil then
		return
	end
	scenes[userId] = nil
	scene.connection:Disconnect()
	for _, rune in scene.runes do
		tween(rune, 0.5, { Transparency = 1 })
	end
	local spiral = scene.holder:FindFirstChild("Spiral") :: ParticleEmitter?
	if spiral then
		spiral.Enabled = false
	end
	Debris:AddItem(scene.folder, 0.8)
end

-- Alur adegan ----------------------------------------------------------------------------------

local function onStarted(userId: number, tierFrom: number)
	activeScenes += 1
	sceneToken += 1
	local token = sceneToken
	local color = tierColor(tierFrom + 1)

	local effect = getColorCorrection()
	tween(effect, 1.2, {
		Brightness = -0.2,
		Contrast = 0.2,
		Saturation = -0.3,
		TintColor = Color3.fromRGB(190, 170, 230),
	})

	local player = Players:GetPlayerByUserId(userId)
	local name = if player then player.DisplayName else "Someone"
	showBanner(`{name} is breaking through...`, color, Config.BreakthroughSceneSeconds - 1)

	destroyScene(userId)
	scenes[userId] = buildScene(userId, color)

	-- Kamera pemain sendiri menyempit perlahan (fokus).
	if userId == localPlayer.UserId then
		tween(workspace.CurrentCamera, Config.BreakthroughSceneSeconds - 0.5, {
			FieldOfView = FOV_FOCUS,
		}, Enum.EasingStyle.Sine)
	end

	task.spawn(function()
		local elapsed = 0
		task.wait(1)
		while elapsed < Config.BreakthroughSceneSeconds - 1.5 and sceneToken == token do
			local root = characterRoot(userId)
			if root then
				strikeLightning(root, color)
			end
			local wait = 0.9 + math.random() * 0.7
			elapsed += wait
			task.wait(wait)
		end
	end)
end

local function onResult(info: any)
	activeScenes = math.max(0, activeScenes - 1)
	if activeScenes == 0 then
		sceneToken += 1
		local effect = getColorCorrection()
		if info.success then
			effect.Brightness = 0.8
		end
		tween(effect, 1.2, {
			Brightness = 0,
			Contrast = 0,
			Saturation = 0,
			TintColor = Color3.new(1, 1, 1),
		})
	end
	destroyScene(info.userId)

	local own = info.userId == localPlayer.UserId
	if own then
		tween(workspace.CurrentCamera, 0.6, { FieldOfView = FOV_NORMAL })
	end

	if info.cancelled then
		return
	end

	local root = characterRoot(info.userId)
	local position = if root then root.Position else nil

	if info.success then
		local tierName = Realms.getTier(info.tier).name
		local color = tierColor(info.tier)
		if position then
			shockwave(position, Color3.fromRGB(255, 235, 170), 70)
			shockwave(position, color, 40)
			burst(position, Color3.fromRGB(255, 215, 110), SPARKLE, 80)
			burst(position, color, SPARKLE, 60)
		end
		if own then
			flash(Color3.new(1, 1, 1), 0.5)
		end
		showBanner(`{info.name} has reached {tierName}!`, Color3.fromRGB(255, 215, 100), 5)
	else
		if position then
			shockwave(position, Color3.fromRGB(120, 40, 60), 30)
			burst(position, Color3.fromRGB(80, 60, 80), SMOKE, 40)
		end
		if own then
			flash(Color3.fromRGB(120, 20, 40), 0.35)
			cracks()
		end
		showBanner(`{info.name}'s breakthrough failed...`, Color3.fromRGB(230, 110, 130), 4)
	end
end

function BreakthroughScene.start()
	Remotes.event("BreakthroughStarted").OnClientEvent:Connect(onStarted)
	Remotes.event("BreakthroughResult").OnClientEvent:Connect(onResult)
	-- Rig yatim bila pemainnya keluar di tengah adegan.
	Players.PlayerRemoving:Connect(function(player)
		destroyScene(player.UserId)
	end)
end

return BreakthroughScene
