--!strict
-- Umpan balik ("juice", M15), semuanya lokal: teks "+N Qi" melayang di atas bar HUD, kilat naik level,
-- semburan partikel saat panen / tetas / pil / beli, guncangan kamera saat terobosan sendiri dan saat disambar
-- penjaga, dan suara dari slot Data/Sounds. Tidak mengubah data apa pun.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Assets = require(Shared:WaitForChild("Data"):WaitForChild("Assets"))
local JuiceMath = require(Shared:WaitForChild("JuiceMath"))
local NumberFormat = require(Shared:WaitForChild("Util"):WaitForChild("NumberFormat"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local CultivationHud = require(script.Parent.CultivationHud)
local Prefs = require(script.Parent.Prefs)
local Sfx = require(script.Parent.Sfx)
local UiScale = require(script.Parent.UiScale)
local UiScaleMath = require(Shared:WaitForChild("UiScaleMath"))

local Juice = {}

local localPlayer = Players.LocalPlayer

local FLOAT_INTERVAL = 0.8 -- detik: selisih Qi ditumpuk lalu ditampilkan sekali
local SHAKE_DECAY = 0.6 -- trauma per detik
local SHAKE_ANGLE = 2.5 -- derajat maksimum

local trauma = 0

local function rootPosition(): Vector3?
	local root = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else nil
end

-- Semburan partikel sekali pakai di posisi (pola sama dengan BreakthroughScene, lebih kecil).
local function burst(position: Vector3, color: Color3, count: number)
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
	emitter.Texture = Assets.texture("spark")
	emitter.Color = ColorSequence.new(color)
	emitter.Lifetime = NumberRange.new(0.5, 1)
	emitter.Speed = NumberRange.new(6, 14)
	emitter.Size = NumberSequence.new(0.8, 0)
	emitter.Transparency = NumberSequence.new(0, 1)
	emitter.LightEmission = 0.8
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Drag = 4
	emitter.Rate = 0
	emitter.Parent = holder
	emitter:Emit(count)
	Debris:AddItem(holder, 1.5)
end

local function burstAtSelf(color: Color3, count: number)
	local p = rootPosition()
	if p then
		burst(p, color, count)
	end
end

function Juice.shake(amount: number)
	if Prefs.flag("reduceMotion") then
		return -- pengaturan "Reduce motion" (M19)
	end
	trauma = math.clamp(trauma + amount, 0, 1)
end

function Juice.start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "JuiceGui"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 12
	gui.Parent = localPlayer:WaitForChild("PlayerGui")
	UiScale.attach(gui)

	-- Teks melayang di atas baris aksi HUD (bawah tengah layar).
	local floatFrom = UiScaleMath.floatBottom()
	local function float(text: string, color: Color3)
		local label = Instance.new("TextLabel")
		label.AnchorPoint = Vector2.new(0.5, 1)
		label.Position = UDim2.new(0.5, 0, 1, -floatFrom)
		label.Size = UDim2.fromOffset(200, 24)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBold
		label.TextSize = 18
		label.TextColor3 = color
		label.TextStrokeTransparency = 0.5
		label.Text = text
		label.Parent = gui
		TweenService
			:Create(label, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Position = UDim2.new(0.5, 0, 1, -floatFrom - 60),
				TextTransparency = 1,
				TextStrokeTransparency = 1,
			})
			:Play()
		Debris:AddItem(label, 1.2)
	end

	-- Selisih Qi dari snapshot HUD.
	local prev: JuiceMath.Snapshot? = nil
	local acc: JuiceMath.Accumulator = { total = 0, since = nil }
	Remotes.event("CultivationUpdated").OnClientEvent:Connect(function(snapshot: JuiceMath.Snapshot)
		local delta = JuiceMath.qiDelta(prev, snapshot)
		if prev and snapshot.tier == prev.tier and snapshot.level > prev.level then
			-- Naik level: kilat pada bar + teks.
			float(`Level {snapshot.level}!`, Color3.fromRGB(255, 230, 140))
			local bar = CultivationHud.barFill
			if bar then
				local flash = Instance.new("Frame")
				flash.Size = UDim2.fromScale(1, 1)
				flash.BackgroundColor3 = Color3.new(1, 1, 1)
				flash.BorderSizePixel = 0
				flash.ZIndex = 5
				flash.Parent = bar.Parent
				local corner = Instance.new("UICorner")
				corner.CornerRadius = UDim.new(0, 8)
				corner.Parent = flash
				TweenService:Create(flash, TweenInfo.new(0.45), { BackgroundTransparency = 1 })
					:Play()
				Debris:AddItem(flash, 0.5)
			end
			Sfx.play("levelup")
		end
		prev = snapshot
		JuiceMath.accumulate(acc, delta, os.clock(), FLOAT_INTERVAL)
	end)
	task.spawn(function()
		while true do
			task.wait(0.2)
			local shown = JuiceMath.accumulate(acc, 0, os.clock(), FLOAT_INTERVAL)
			if shown then
				float(`+{NumberFormat.compact(shown)} Qi`, Color3.fromRGB(150, 210, 255))
			end
		end
	end)

	-- Hasil aksi: partikel + suara.
	Remotes.event("ActionResult").OnClientEvent:Connect(function(result)
		if type(result) ~= "table" then
			return
		end
		local action = result.action
		if result.ok == false then
			return
		end
		if action == "harvest" then
			burstAtSelf(Color3.fromRGB(150, 230, 140), 18)
			Sfx.play("harvest")
		elseif action == "hatch_collect" then
			burstAtSelf(Color3.fromRGB(255, 220, 150), 30)
			Sfx.play("hatch")
		elseif action == "usepill" or action == "eat" then
			burstAtSelf(Color3.fromRGB(170, 200, 255), 14)
		elseif action == "buy" or action == "sell" or action == "purchase" then
			burstAtSelf(Color3.fromRGB(255, 240, 160), 10)
			Sfx.play("buy")
		elseif action == "egg_lost" and result.reason == "caught" then
			Juice.shake(0.5)
			Sfx.play("caught")
		elseif action == "flight" and result.flying == true then
			Sfx.play("flight")
		end
	end)

	-- Terobosan: guncangan untuk pemain yang mengalaminya sendiri.
	Remotes.event("BreakthroughStarted").OnClientEvent:Connect(function(userId: number)
		if userId == localPlayer.UserId then
			Juice.shake(0.35)
		end
	end)
	Remotes.event("BreakthroughResult").OnClientEvent:Connect(function(info)
		if type(info) == "table" and info.userId == localPlayer.UserId and not info.cancelled then
			Juice.shake(if info.success then 0.8 else 0.4)
			if info.success then
				Sfx.play("breakthrough")
			end
		end
	end)

	-- Lonceng isi ulang sarang: atribut RefillAt gundukan berubah.
	local world = workspace:WaitForChild("World")
	local function watchMound(instance: Instance)
		if instance:IsA("BasePart") and instance:GetAttribute("Kind") == "Nest" then
			instance:GetAttributeChangedSignal("RefillAt"):Connect(function()
				Sfx.play("bell")
			end)
		end
	end
	for _, d in world:GetDescendants() do
		watchMound(d)
	end
	world.DescendantAdded:Connect(watchMound)

	-- Guncangan kamera (trauma meluruh), dijalankan SETELAH skrip kamera bawaan (prioritas Camera + 1)
	-- supaya CFrame-nya tidak ditimpa pada frame yang sama.
	RunService:BindToRenderStep("JuiceShake", Enum.RenderPriority.Camera.Value + 1, function(dt)
		if trauma <= 0 then
			return
		end
		local camera = workspace.CurrentCamera
		local magnitude = JuiceMath.shakeMagnitude(trauma) * math.rad(SHAKE_ANGLE)
		local t = os.clock() * 30
		camera.CFrame = camera.CFrame
			* CFrame.Angles(
				math.noise(t, 0.3) * magnitude,
				math.noise(0.7, t) * magnitude,
				math.noise(t, t) * magnitude * 0.5
			)
		trauma = JuiceMath.decayTrauma(trauma, dt, SHAKE_DECAY)
	end)
end

return Juice
