--!strict
-- Penanda tutorial di dunia dan UI (M15): Highlight + bola Neon + Beam ke petak sasaran (langkah tanam/panen),
-- UIStroke berdenyut pada tombol Bag (langkah makan) dan Breakthrough (langkah terobosan).
-- Langkah dibaca dari snapshot data (tutorial.step); TutorialMath.targetKind memetakan langkah ke sasaran.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TutorialMath = require(Shared:WaitForChild("TutorialMath"))
local Hotbar = require(script.Parent.Hotbar)
local Prefs = require(script.Parent.Prefs)
local GardenState = require(script.Parent.GardenState)
local GardenUi = require(script.Parent.GardenUi)

local TutorialMarkers = {}

local localPlayer = Players.LocalPlayer

local MARKER_COLOR = Color3.fromRGB(255, 220, 120)

type WorldMarker = {
	target: BasePart,
	highlight: Highlight,
	ball: Part,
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
		m.ball:Destroy()
		m.beam:Destroy()
		m.a0:Destroy()
		m.a1:Destroy()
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
	highlight.FillColor = MARKER_COLOR
	highlight.FillTransparency = 0.6
	highlight.OutlineColor = MARKER_COLOR
	highlight.Adornee = target
	highlight.Parent = target
	local ball = Instance.new("Part")
	ball.Name = "TutorialBall"
	ball.Shape = Enum.PartType.Ball
	ball.Size = Vector3.new(1.2, 1.2, 1.2)
	ball.Material = Enum.Material.Neon
	ball.Color = MARKER_COLOR
	ball.Anchored = true
	ball.CanCollide = false
	ball.CanQuery = false
	ball.CanTouch = false
	ball.Position = target.Position + Vector3.new(0, 6, 0)
	ball.Parent = workspace
	local a0 = Instance.new("Attachment")
	a0.Name = "TutorialBeamStart"
	local a1 = Instance.new("Attachment")
	a1.Name = "TutorialBeamEnd"
	a1.Parent = ball
	local beam = Instance.new("Beam")
	beam.Name = "TutorialBeam"
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.Color = ColorSequence.new(MARKER_COLOR)
	beam.Transparency = NumberSequence.new(0.4)
	beam.Width0 = 0.3
	beam.Width1 = 0.6
	beam.LightEmission = 1
	beam.FaceCamera = true
	beam.Parent = ball
	worldMarker =
		{ target = target, highlight = highlight, ball = ball, beam = beam, a0 = a0, a1 = a1 }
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
		-- Denyut stroke dan ayunan bola tiap frame; sasaran petak dicek ulang tiap 0,5 dtk.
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
				m.ball.Position = m.target.Position
					+ Vector3.new(0, 6 + (if calm then 0 else math.sin(t * 2) * 0.4), 0)
				local root = localPlayer.Character
					and localPlayer.Character:FindFirstChild("HumanoidRootPart")
				if root and root:IsA("BasePart") and m.a0.Parent ~= root then
					-- Karakter lama dihancurkan bersama Attachment-nya (Parent terkunci): buat yang baru,
					-- jangan memindahkan yang lama.
					local a0 = Instance.new("Attachment")
					a0.Name = "TutorialBeamStart"
					a0.Parent = root
					m.beam.Attachment0 = a0
					m.a0:Destroy()
					m.a0 = a0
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
