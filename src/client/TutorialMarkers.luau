--!strict
-- Penanda tutorial di dunia dan UI (M15): garis tepi tipis pada petak sasaran + panah putus-putus yang berjalan
-- di tanah dari kaki pemain ke petak (langkah tanam/panen; review pemilik: netral, bukan kuning menyala),
-- UIStroke berdenyut pada tombol Bag (langkah makan) dan Breakthrough (langkah terobosan).
-- Langkah dibaca dari snapshot data (tutorial.step); TutorialMath.targetKind memetakan langkah ke sasaran.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Assets = require(Shared:WaitForChild("Data"):WaitForChild("Assets"))
local TutorialMath = require(Shared:WaitForChild("TutorialMath"))
local Hotbar = require(script.Parent.Hotbar)
local Prefs = require(script.Parent.Prefs)
local GardenState = require(script.Parent.GardenState)
local GardenUi = require(script.Parent.GardenUi)

local TutorialMarkers = {}

local localPlayer = Players.LocalPlayer

local MARKER_COLOR = Color3.fromRGB(255, 220, 120) -- denyut tombol UI
local PATH_COLOR = Color3.fromRGB(235, 235, 240) -- panah dunia: putih lembut
local PATH_WIDTH = 1.8 -- stud
local PATH_TILE = 2.6 -- stud per chevron (termasuk celahnya)
local PATH_SPEED = 0.6 -- ubin per detik menuju sasaran
local PATH_LIFT = 0.25 -- stud di atas tanah, supaya tidak berkedip dengan permukaan

type WorldMarker = {
	target: BasePart,
	highlight: Highlight,
	holder: Part, -- jangkar tak terlihat pemegang kedua Attachment (posisi dunia diperbarui tiap frame)
	beam: Beam,
	a0: Attachment,
	a1: Attachment,
}
local worldMarker: WorldMarker? = nil
local strokes: { [GuiButton]: UIStroke } = {}

local function clearWorld()
	local m = worldMarker
	if m then
		worldMarker = nil
		m.highlight:Destroy()
		m.holder:Destroy()
	end
end

local function clearStrokes()
	for _, stroke in strokes do
		stroke:Destroy()
	end
	table.clear(strokes)
end

local function pulse(button: GuiButton?)
	if button == nil or strokes[button] then
		return
	end
	local stroke = Instance.new("UIStroke")
	stroke.Name = "TutorialPulse"
	stroke.Color = MARKER_COLOR
	stroke.Thickness = 3
	stroke.Parent = button
	strokes[button] = stroke
end

-- Petak sasaran di pulau sendiri: langkah 1 petak kosong, langkah 2 petak berisi (lebih dulu yang siap).
local function findPlot(step: number): BasePart?
	local world = workspace:FindFirstChild("World")
	local islands = world and world:FindFirstChild("Islands")
	if islands == nil then
		return nil
	end
	local best: BasePart? = nil
	local bestScore = -1
	for _, island in islands:GetChildren() do
		if island:GetAttribute("OwnerUserId") ~= localPlayer.UserId then
			continue
		end
		for _, part in island:GetChildren() do
			if not part:IsA("BasePart") or not string.match(part.Name, "^Plot_%d+$") then
				continue
			end
			if part:GetAttribute("Locked") == true then
				continue
			end
			local planted = part:GetAttribute("HerbId") ~= nil
			local score = -1
			if step == 1 and not planted then
				score = 1
			elseif step == 2 and planted then
				local readyAt = part:GetAttribute("ReadyAt")
				score = if type(readyAt) == "number"
						and workspace:GetServerTimeNow() >= readyAt
					then 2
					else 1
			end
			if score > bestScore then
				bestScore = score
				best = part
			end
		end
	end
	return best
end

local function markWorld(target: BasePart)
	local m = worldMarker
	if m and m.target == target and m.highlight.Parent ~= nil then
		return
	end
	clearWorld()
	local highlight = Instance.new("Highlight")
	highlight.Name = "TutorialHighlight"
	highlight.FillTransparency = 1
	highlight.OutlineColor = PATH_COLOR
	highlight.OutlineTransparency = 0.35
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Adornee = target
	highlight.Parent = target
	local holder = Instance.new("Part")
	holder.Name = "TutorialPath"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.new(1, 1, 1)
	holder.CFrame = CFrame.new(target.Position)
	local a0 = Instance.new("Attachment")
	a0.Name = "TutorialBeamStart"
	a0.Parent = holder
	local a1 = Instance.new("Attachment")
	a1.Name = "TutorialBeamEnd"
	a1.Parent = holder
	local beam = Instance.new("Beam")
	beam.Name = "TutorialBeam"
	-- Uji Studio: ujung chevron menghadap Attachment0 dan kecepatan positif menggeser tekstur menjauhinya,
	-- jadi Attachment0 = sasaran dan kecepatannya negatif.
	beam.Attachment0 = a1
	beam.Attachment1 = a0
	beam.Color = ColorSequence.new(PATH_COLOR)
	beam.Width0 = PATH_WIDTH
	beam.Width1 = PATH_WIDTH
	beam.LightEmission = 0.2
	beam.LightInfluence = 0
	beam.FaceCamera = false
	beam.Segments = 1
	local texture = Assets.texture("chevron")
	if texture ~= "" then
		beam.Texture = texture
		beam.TextureMode = Enum.TextureMode.Static
		beam.TextureLength = PATH_TILE
		beam.Transparency = NumberSequence.new(0.3)
	else
		-- Tekstur belum diunggah: garis polos tipis yang lebih pudar.
		beam.Width0 = 0.25
		beam.Width1 = 0.25
		beam.Transparency = NumberSequence.new(0.55)
	end
	beam.Parent = holder
	holder.Parent = workspace
	worldMarker =
		{ target = target, highlight = highlight, holder = holder, beam = beam, a0 = a0, a1 = a1 }
end

-- Tinggi tanah di bawah kaki pemain (akar - HipHeight - setengah akar); nil bila karakter belum ada.
local function feetPosition(): Vector3?
	local character = localPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root == nil or not root:IsA("BasePart") or humanoid == nil then
		return nil
	end
	return root.Position - Vector3.new(0, humanoid.HipHeight + root.Size.Y / 2, 0)
end

local function refresh()
	local data = GardenState.data
	local step = if data and data.tutorial then data.tutorial.step else nil
	local kind = if type(step) == "number" and Prefs.flag("markers")
		then TutorialMath.targetKind(step)
		else nil
	if kind ~= "plot" then
		clearWorld()
	end
	if kind ~= "bag" and kind ~= "breakthrough" then
		clearStrokes()
	end
	if kind == "plot" then
		local target = findPlot(step :: number)
		if target then
			markWorld(target)
		else
			clearWorld()
		end
	elseif kind == "bag" then
		pulse(GardenUi.bagButton)
	elseif kind == "breakthrough" then
		-- Slot Pil Terobosan di hotbar (M16); nil bila pil belum ada. Slotnya bisa berpindah indeks:
		-- buang denyut di tombol lain dulu.
		local target = Hotbar.breakSlot
		for button in strokes do
			if button ~= target then
				clearStrokes()
				break
			end
		end
		pulse(target)
	end
end

function TutorialMarkers.start()
	GardenState.onChanged(refresh)
	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt)
		accumulator += dt
		local t = os.clock()
		-- Denyut stroke dan posisi panah tiap frame; sasaran petak dicek ulang tiap 0,5 dtk.
		local calm = Prefs.flag("reduceMotion") -- M19: tanpa denyut dan ayunan
		local alpha = if calm then 1 else 0.5 + 0.5 * math.sin(t * 5)
		for _, stroke in strokes do
			stroke.Transparency = 0.6 * alpha
			stroke.Thickness = 2 + 2 * (1 - alpha)
		end
		local m = worldMarker
		if m then
			if m.target.Parent == nil then
				clearWorld()
			else
				-- Panah rata di tanah dari kaki pemain ke petak; ujung sasaran tidak lebih rendah dari kaki
				-- (permukaan Terrain bisa menutupi puncak Part petak).
				local feet = feetPosition()
				m.beam.Enabled = feet ~= nil
				if feet then
					local top = m.target.Position + Vector3.new(0, m.target.Size.Y / 2, 0)
					local from = feet + Vector3.new(0, PATH_LIFT, 0)
					local to = Vector3.new(top.X, math.max(top.Y, feet.Y) + PATH_LIFT, top.Z)
					local far = (to - from).Magnitude > 0.5
					m.beam.Enabled = far -- sudah di atas petak: panah disembunyikan, bukan dibekukan
					if far then
						-- Lebar Beam mengikuti sumbu Y Attachment (uji Studio): sumbu X searah jalur, sumbu Y
						-- mendatar melintang jalur, supaya bidang Beam rebah di tanah.
						local along = CFrame.lookAt(from, to)
							* CFrame.Angles(0, math.rad(90), 0)
							* CFrame.Angles(math.rad(90), 0, 0)
						m.a0.WorldCFrame = along
						m.a1.WorldCFrame = along + (to - from)
					end
					m.beam.TextureSpeed = if calm then 0 else -PATH_SPEED
				end
			end
		end
		if accumulator >= 0.5 then
			accumulator = 0
			refresh()
		end
	end)
	refresh()
end

return TutorialMarkers
