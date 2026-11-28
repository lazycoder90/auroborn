--!strict
-- Adegan terobosan yang terlihat oleh semua pemain: langit menggelap, petir menyambar,
-- lalu ledakan cahaya (berhasil) atau asap gelap (gagal), dengan spanduk pengumuman.

local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Realms = require(Shared:WaitForChild("Data"):WaitForChild("Realms"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local BreakthroughScene = {}

local localPlayer = Players.LocalPlayer
local activeScenes = 0
local colorCorrection: ColorCorrectionEffect? = nil
local bannerGui: ScreenGui? = nil
local sceneToken = 0 -- membatalkan petir yang masih terjadwal bila adegan sudah selesai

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

-- Banner -------------------------------------------------------------------------------------

local function showBanner(text: string, color: Color3, seconds: number)
	if bannerGui == nil then
		local gui = Instance.new("ScreenGui")
		gui.Name = "BreakthroughBanner"
		gui.ResetOnSpawn = false
		gui.IgnoreGuiInset = true
		gui.DisplayOrder = 50
		gui.Parent = localPlayer:WaitForChild("PlayerGui")
		bannerGui = gui
	end
	local gui = bannerGui :: ScreenGui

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

-- Efek ---------------------------------------------------------------------------------------

local function makeBolt(from: Vector3, to: Vector3)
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
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Material = Enum.Material.Neon
		part.Color = Color3.fromRGB(190, 150, 255)
		part.Size = Vector3.new(0.7, 0.7, length)
		part.CFrame = CFrame.lookAt((a + b) / 2, b)
		part.Parent = folder
	end
	folder.Parent = workspace
	Debris:AddItem(folder, 0.18)
end

local function strikeLightning(root: BasePart)
	local origin = root.Position
	for _ = 1, 3 do
		local offset = Vector3.new(math.random(-14, 14), 0, math.random(-14, 14))
		makeBolt(origin + offset + Vector3.new(0, 90, 0), origin + offset)
	end
	-- Kilatan layar singkat.
	local effect = getColorCorrection()
	effect.Brightness = 0.35
	tween(effect, 0.25, { Brightness = -0.2 })
end

local function shockwave(position: Vector3, color: Color3, size: number)
	local ball = Instance.new("Part")
	ball.Shape = Enum.PartType.Ball
	ball.Anchored = true
	ball.CanCollide = false
	ball.CanQuery = false
	ball.CanTouch = false
	ball.CastShadow = false
	ball.Material = Enum.Material.Neon
	ball.Color = color
	ball.Transparency = 0.2
	ball.Size = Vector3.new(2, 2, 2)
	ball.Position = position
	ball.Parent = workspace
	tween(ball, 0.9, { Size = Vector3.new(size, size, size), Transparency = 1 })
	Debris:AddItem(ball, 1)
end

local function burst(position: Vector3, color: Color3, texture: string, count: number)
	local holder = Instance.new("Part")
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.new(1, 1, 1)
	holder.Position = position
	holder.Parent = workspace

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

-- Alur adegan ----------------------------------------------------------------------------------

local function onStarted(userId: number, _tierFrom: number)
	activeScenes += 1
	sceneToken += 1
	local token = sceneToken

	local effect = getColorCorrection()
	tween(effect, 1.2, {
		Brightness = -0.2,
		Contrast = 0.2,
		Saturation = -0.3,
		TintColor = Color3.fromRGB(190, 170, 230),
	})

	local player = Players:GetPlayerByUserId(userId)
	local name = if player then player.DisplayName else "Someone"
	showBanner(
		`{name} is breaking through...`,
		Color3.fromRGB(210, 190, 255),
		Config.BreakthroughSceneSeconds - 1
	)

	task.spawn(function()
		local elapsed = 0
		task.wait(1)
		while elapsed < Config.BreakthroughSceneSeconds - 1.5 and sceneToken == token do
			local root = characterRoot(userId)
			if root then
				strikeLightning(root)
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

	if info.cancelled then
		return
	end

	local root = characterRoot(info.userId)
	local position = if root then root.Position else nil

	if info.success then
		local tierName = Realms.getTier(info.tier).name
		if position then
			shockwave(position, Color3.fromRGB(255, 235, 170), 70)
			burst(
				position,
				Color3.fromRGB(255, 215, 110),
				"rbxasset://textures/particles/sparkles_main.dds",
				80
			)
		end
		showBanner(`{info.name} has reached {tierName}!`, Color3.fromRGB(255, 215, 100), 5)
	else
		if position then
			shockwave(position, Color3.fromRGB(120, 40, 60), 30)
			burst(
				position,
				Color3.fromRGB(80, 60, 80),
				"rbxasset://textures/particles/smoke_main.dds",
				40
			)
		end
		showBanner(`{info.name}'s breakthrough failed...`, Color3.fromRGB(230, 110, 130), 4)
	end
end

function BreakthroughScene.start()
	Remotes.event("BreakthroughStarted").OnClientEvent:Connect(onStarted)
	Remotes.event("BreakthroughResult").OnClientEvent:Connect(onResult)
end

return BreakthroughScene
