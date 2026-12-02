--!strict
-- Visual sarang di dunia, digambar LOKAL dari atribut yang diatur server: label (telur tersisa + hitung mundur
-- isi ulang + penjaga terjaga/terlelap), gelembung "Zzz" di atas penjaga yang terlelap (M15), prompt "Take egg" (E),
-- dan penanda telur di atas pemain yang sedang membawa telur curian.
-- Server tetap memvalidasi tingkat, jarak, dan kepemilikan.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Beasts = require(Shared:WaitForChild("Data"):WaitForChild("Beasts"))
local EggMath = require(Shared:WaitForChild("EggMath"))
local NumberFormat = require(Shared:WaitForChild("Util"):WaitForChild("NumberFormat"))
local GardenState = require(script.Parent.GardenState)
local NestData = require(Shared:WaitForChild("Data"):WaitForChild("Nest"))
local Realms = require(Shared:WaitForChild("Data"):WaitForChild("Realms"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local NestVisuals = {}

local localPlayer = Players.LocalPlayer

type View = { mound: BasePart, label: TextLabel, prompt: ProximityPrompt, lastText: string }
local views: { [BasePart]: View } = {}
local guardians: { [string]: BasePart } = {} -- beastId -> bagian penjaga (untuk "Zzz" saat terlelap, M15)

-- Gelembung "Zzz" di atas penjaga: dibuat sekali, hanya Enabled yang dibalik.
local function dozeBubble(guardian: BasePart): BillboardGui
	local existing = guardian:FindFirstChild("DozeBubble")
	if existing and existing:IsA("BillboardGui") then
		return existing
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "DozeBubble"
	gui.Size = UDim2.fromOffset(80, 36)
	gui.StudsOffset = Vector3.new(0, 4.5, 0)
	gui.MaxDistance = 90
	gui.ResetOnSpawn = false
	gui.Enabled = false
	gui.Adornee = guardian
	gui.Parent = guardian
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.GothamBold
	text.TextSize = 24
	text.TextColor3 = Color3.fromRGB(200, 215, 255)
	text.TextStrokeTransparency = 0.2
	text.Text = "Zzz"
	text.Parent = gui
	return gui
end

local function localTier(): number
	local tier = localPlayer:GetAttribute("Tier")
	return if type(tier) == "number" then tier else 1
end

local function createView(mound: BasePart, beastId: string): View
	local gui = Instance.new("BillboardGui")
	gui.Name = "NestLabel"
	gui.Size = UDim2.fromOffset(220, 72)
	gui.StudsOffset = Vector3.new(0, 5, 0)
	gui.MaxDistance = 90
	gui.ResetOnSpawn = false
	gui.Adornee = mound
	gui.Parent = mound
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = 15
	label.TextColor3 = Color3.fromRGB(255, 240, 200)
	label.TextStrokeTransparency = 0.15
	label.TextWrapped = true
	label.Parent = gui

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Take egg"
	prompt.ObjectText = `{Beasts.get(beastId).name} Nest`
	prompt.HoldDuration = 0.4
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt:SetAttribute("Kind", "Nest")
	prompt:SetAttribute("BeastId", beastId)
	prompt.Parent = mound
	return { mound = mound, label = label, prompt = prompt, lastText = "" }
end

local function update(view: View)
	local mound = view.mound
	local beastId = mound:GetAttribute("BeastId")
	if type(beastId) ~= "string" then
		return
	end
	local beast = Beasts.get(beastId)
	local unlocked = EggMath.nestUnlocked(beastId, localTier())
	local dozing = mound:GetAttribute("Dozing") == true
	local guardian = guardians[beastId]
	if guardian then
		dozeBubble(guardian).Enabled = dozing and guardian:GetAttribute("State") ~= "chase"
	end
	local text
	if not unlocked then
		text = `{beast.name} Nest\nUnlocks at {Realms.getTier(beast.unlockTier).name}`
	else
		local eggs = mound:GetAttribute("Eggs")
		local refillAt = mound:GetAttribute("RefillAt")
		local now = workspace:GetServerTimeNow()
		local left = if type(refillAt) == "number" then math.max(0, refillAt - now) else 0
		local phaseEndsAt = mound:GetAttribute("PhaseEndsAt")
		local phaseLeft = if type(phaseEndsAt) == "number"
			then math.max(0, phaseEndsAt - now)
			else 0
		local guardLine = if dozing
			then `Guardian dozing - {math.ceil(phaseLeft)}s`
			else "Guardian awake"
		text =
			`{beast.name} Nest\n{if type(eggs) == "number" then eggs else 0} eggs - refills in {NumberFormat.clock(
				math.ceil(left)
			)}\n{guardLine}`
	end
	if text ~= view.lastText then
		view.lastText = text
		view.label.Text = text
	end
	local data = GardenState.data
	local bagFull = data ~= nil and #data.eggs >= NestData.MaxEggs
	view.prompt.Enabled = unlocked
		and localPlayer:GetAttribute("CarryingEgg") == nil
		and localPlayer:GetAttribute("Stunned") ~= true
		and not bagFull
end

local function tryAdd(instance: Instance)
	if not instance:IsA("BasePart") then
		return
	end
	local kind = instance:GetAttribute("Kind")
	local beastId = instance:GetAttribute("BeastId")
	if type(beastId) ~= "string" then
		return
	end
	if kind == "Guardian" then
		guardians[beastId] = instance
	elseif kind == "Nest" and views[instance] == nil then
		views[instance] = createView(instance, beastId)
		update(views[instance])
	end
end

-- Penanda telur di atas kepala pemain yang membawa telur curian (terlihat semua pemain: bisa dikejar... oleh penjaga).
local function updateCarryMarker(player: Player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return
	end
	local marker = root:FindFirstChild("EggMarker")
	local carrying = player:GetAttribute("CarryingEgg")
	if type(carrying) == "string" and marker == nil then
		local gui = Instance.new("BillboardGui")
		gui.Name = "EggMarker"
		gui.Size = UDim2.fromOffset(110, 28)
		gui.StudsOffset = Vector3.new(0, 4.2, 0)
		gui.AlwaysOnTop = true
		gui.ResetOnSpawn = false
		gui.Adornee = root
		gui.Parent = root
		local text = Instance.new("TextLabel")
		text.Size = UDim2.fromScale(1, 1)
		text.BackgroundTransparency = 1
		text.Font = Enum.Font.GothamBold
		text.TextSize = 16
		text.TextColor3 = Color3.fromRGB(255, 232, 150)
		text.TextStrokeTransparency = 0.15
		text.Text = "Carrying an egg"
		text.Parent = gui
	elseif type(carrying) ~= "string" and marker then
		marker:Destroy()
	end
end

function NestVisuals.start()
	local world = workspace:WaitForChild("World")
	for _, descendant in world:GetDescendants() do
		tryAdd(descendant)
	end
	world.DescendantAdded:Connect(tryAdd)

	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt)
		accumulator += dt
		if accumulator < 0.5 then
			return
		end
		accumulator = 0
		for part, view in views do
			if part.Parent == nil then
				views[part] = nil
			else
				update(view)
			end
		end
		for _, player in Players:GetPlayers() do
			updateCarryMarker(player)
		end
	end)

	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
		if player ~= localPlayer or prompt:GetAttribute("Kind") ~= "Nest" then
			return
		end
		local beastId = prompt:GetAttribute("BeastId")
		if type(beastId) == "string" then
			Remotes.event("NestTake"):FireServer(beastId)
		end
	end)
end

return NestVisuals
