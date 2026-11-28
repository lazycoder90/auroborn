--!strict
-- Visual tungku di dunia, digambar LOKAL dari atribut yang diatur server: label status, cahaya mulut tungku,
-- dan prompt (E) hanya di tungku pulau sendiri. Server tetap memvalidasi kepemilikan dan jarak.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FurnaceData = require(Shared:WaitForChild("Data"):WaitForChild("Furnace"))
local NumberFormat = require(Shared:WaitForChild("Util"):WaitForChild("NumberFormat"))

local FurnaceVisuals = {}

-- Diisi FurnaceUi: dipanggil saat pemain memicu tungku miliknya.
FurnaceVisuals.handlers = {
	Open = function() end,
} :: { Open: () -> () }

local localPlayer = Players.LocalPlayer

type View = {
	part: BasePart,
	label: TextLabel,
	prompt: ProximityPrompt?,
	light: PointLight,
	lastText: string,
}

local views: { [BasePart]: View } = {}

local function isOwn(part: BasePart): boolean
	local island = part.Parent
	return island ~= nil and island:GetAttribute("OwnerUserId") == localPlayer.UserId
end

local function createView(part: BasePart): View
	local gui = Instance.new("BillboardGui")
	gui.Name = "FurnaceLabel"
	gui.Size = UDim2.fromOffset(200, 56)
	gui.StudsOffset = Vector3.new(0, 5.5, 0)
	gui.MaxDistance = 70
	gui.ResetOnSpawn = false
	gui.Adornee = part
	gui.Parent = part
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = 15
	label.TextColor3 = Color3.fromRGB(255, 214, 170)
	label.TextStrokeTransparency = 0.4
	label.TextWrapped = true
	label.Text = ""
	label.Parent = gui

	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 130, 50)
	light.Range = 14
	light.Brightness = 1.5
	light.Enabled = false
	light.Parent = part

	return { part = part, label = label, prompt = nil, light = light, lastText = "" }
end

local function describe(view: View, now: number): (string, boolean)
	local part = view.part
	local capacity = part:GetAttribute("Slots")
	if type(capacity) ~= "number" or capacity < 1 then
		return `Alchemy Furnace\nLocked until Qi Gathering`, false
	end
	local busy, ready, soonest = 0, 0, math.huge
	for slot = 1, FurnaceData.MaxSlots do
		local readyAt = part:GetAttribute(`S{slot}ReadyAt`)
		if type(readyAt) == "number" then
			if now >= readyAt then
				ready += 1
			else
				busy += 1
				soonest = math.min(soonest, readyAt - now)
			end
		end
	end
	local lines = "Alchemy Furnace"
	if ready > 0 then
		lines ..= `\n{ready} ready - press E`
	elseif busy > 0 then
		lines ..= `\nBrewing... {NumberFormat.clock(math.ceil(soonest))}`
	else
		lines ..= "\nIdle - press E"
	end
	return lines, busy > 0 or ready > 0
end

local function update(view: View)
	local text, lit = describe(view, workspace:GetServerTimeNow())
	if text ~= view.lastText then
		view.lastText = text
		view.label.Text = text
	end
	view.light.Enabled = lit
	local own = isOwn(view.part)
	local capacity = view.part:GetAttribute("Slots")
	local unlocked = type(capacity) == "number" and capacity >= 1
	if own and not view.prompt then
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Use furnace"
		prompt.ObjectText = "Alchemy Furnace"
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 14
		prompt.RequiresLineOfSight = false
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt:SetAttribute("Kind", "Furnace")
		prompt.Parent = view.part
		view.prompt = prompt
	elseif not own and view.prompt then
		view.prompt:Destroy()
		view.prompt = nil
	end
	if view.prompt then
		view.prompt.Enabled = unlocked
	end
end

local function tryAdd(instance: Instance)
	if instance.Name == "Furnace" and instance:IsA("BasePart") and views[instance] == nil then
		views[instance] = createView(instance)
		update(views[instance])
	end
end

function FurnaceVisuals.start()
	local islandFolder = workspace:WaitForChild("World"):WaitForChild("Islands")
	for _, descendant in islandFolder:GetDescendants() do
		tryAdd(descendant)
	end
	islandFolder.DescendantAdded:Connect(tryAdd)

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
	end)

	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
		if player == localPlayer and prompt:GetAttribute("Kind") == "Furnace" then
			FurnaceVisuals.handlers.Open()
		end
	end)
end

return FurnaceVisuals
