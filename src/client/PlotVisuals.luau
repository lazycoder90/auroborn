--!strict
-- Visual dunia kebun, digambar LOKAL di tiap klien dari atribut yang diatur server:
-- tanaman yang tumbuh, label (nama + hitung mundur), dan prompt interaksi (E).
-- Prompt hanya dibuat di pulau milik pemain ini; server tetap memvalidasi kepemilikan dan jarak.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Data = Shared:WaitForChild("Data")
local Config = require(Shared:WaitForChild("Config"))
local GardenMath = require(Shared:WaitForChild("GardenMath"))
local Herbs = require(Data:WaitForChild("Herbs"))
local Mutations = require(Data:WaitForChild("Mutations"))
local NumberFormat = require(Shared:WaitForChild("Util"):WaitForChild("NumberFormat"))
local Rarities = require(Data:WaitForChild("Rarities"))
local Realms = require(Data:WaitForChild("Realms"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Sizes = require(Data:WaitForChild("Sizes"))
local GardenState = require(script.Parent.GardenState)

local PlotVisuals = {}

-- Diisi GardenUi: dipanggil saat pemain memicu kios toko / lapak jual.
PlotVisuals.handlers = {
	Shop = function() end,
	Sell = function() end,
} :: { Shop: () -> (), Sell: () -> () }

local localPlayer = Players.LocalPlayer

type View = {
	part: BasePart,
	island: Model,
	plant: Part?,
	light: PointLight?,
	label: TextLabel,
	prompt: ProximityPrompt?,
	lastPlantKey: string?, -- ringkasan tampilan tanaman terakhir; properti tidak ditulis ulang bila sama
}

local views: { View } = {}

-- Warna tint mutasi (tampilan saja; nilai ada di Data/Mutations).
local MUTATION_COLORS: { [string]: Color3 } = {
	dewy = Color3.fromRGB(120, 190, 255),
	crimson = Color3.fromRGB(220, 60, 70),
	prismatic = Color3.fromRGB(200, 120, 255),
	stormcharged = Color3.fromRGB(120, 140, 255),
	umbral = Color3.fromRGB(100, 60, 150),
}

local function readPlot(part: BasePart): GardenMath.Plot?
	local herbId = part:GetAttribute("HerbId")
	local plantedAt = part:GetAttribute("PlantedAt")
	local readyAt = part:GetAttribute("ReadyAt")
	local sizeId = part:GetAttribute("SizeId")
	if
		type(herbId) ~= "string"
		or type(plantedAt) ~= "number"
		or type(readyAt) ~= "number"
		or type(sizeId) ~= "number"
	then
		return nil
	end
	local mutation = part:GetAttribute("MutationId")
	return {
		herbId = herbId,
		plantedAt = plantedAt,
		readyAt = readyAt,
		sizeId = sizeId,
		mutationId = if type(mutation) == "string" then mutation else nil,
	}
end

local function isOwnIsland(island: Model): boolean
	return island:GetAttribute("OwnerUserId") == localPlayer.UserId
end

local function createLabel(part: BasePart): TextLabel
	local gui = Instance.new("BillboardGui")
	gui.Name = "PlotLabel"
	gui.Size = UDim2.fromOffset(190, 52)
	gui.StudsOffset = Vector3.new(0, 4.2, 0)
	gui.MaxDistance = 70
	gui.AlwaysOnTop = false
	gui.ResetOnSpawn = false
	gui.Adornee = part
	gui.Parent = part

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = 15
	label.TextColor3 = Color3.fromRGB(240, 232, 255)
	label.TextStrokeTransparency = 0.15
	label.TextWrapped = true
	label.Text = ""
	label.Parent = gui
	return label
end

local function ensurePlant(view: View): Part
	if view.plant then
		return view.plant
	end
	local plant = Instance.new("Part")
	plant.Name = "PlantVisual"
	plant.Shape = Enum.PartType.Ball
	plant.Anchored = true
	plant.CanCollide = false
	plant.CanQuery = false
	plant.CanTouch = false
	plant.CastShadow = false
	plant.Parent = view.part
	view.plant = plant
	return plant
end

local function ensureLight(view: View, plant: Part): PointLight
	if view.light then
		return view.light
	end
	local light = Instance.new("PointLight")
	light.Range = 14
	light.Brightness = 1.6
	light.Shadows = false
	light.Enabled = false
	light.Parent = plant
	view.light = light
	return light
end

local function refreshPrompt(view: View, plot: GardenMath.Plot?, locked: boolean, ready: boolean)
	local prompt = view.prompt
	if prompt == nil then
		return
	end
	if locked then
		prompt.Enabled = false
		return
	end
	prompt.Enabled = true
	if plot == nil then
		local selected = GardenState.selectedSeed
		prompt.ActionText = "Plant"
		prompt.ObjectText = if selected then Herbs.get(selected).name else "No seed selected"
	elseif ready then
		prompt.ActionText = "Harvest"
		prompt.ObjectText = Herbs.get(plot.herbId).name
	else
		prompt.ActionText = "Growing..."
		prompt.ObjectText = Herbs.get(plot.herbId).name
	end
end

local function setText(label: TextLabel, text: string)
	if label.Text ~= text then
		label.Text = text
	end
end

local function refreshView(view: View)
	local part = view.part
	local plot = readPlot(part)
	local locked = part:GetAttribute("Locked") == true
	local now = workspace:GetServerTimeNow()
	local ready = plot ~= nil and GardenMath.isReady(plot, now)

	if locked then
		setText(view.label, `Locked\n(unlocks at {Realms.getTier(Config.ExtraPlotsTier).name})`)
	elseif plot == nil then
		setText(view.label, "Empty")
	else
		local herb = Herbs.get(plot.herbId)
		local size = Sizes.get(plot.sizeId)
		local title = `{herb.name} ({size.name})`
		if plot.mutationId then
			title = `{Mutations.get(plot.mutationId).name} {title}`
		end
		setText(
			view.label,
			if ready
				then `{title}\nREADY!`
				else `{title}\n{NumberFormat.clock(GardenMath.remainingSeconds(plot, now))}`
		)
	end

	if plot == nil or locked then
		if view.plant and view.lastPlantKey ~= "hidden" then
			view.plant.Transparency = 1
			view.lastPlantKey = "hidden"
		end
		if view.light then
			view.light.Enabled = false
		end
	else
		local herb = Herbs.get(plot.herbId)
		local size = Sizes.get(plot.sizeId)
		local progress = GardenMath.progress(plot, now)
		local diameter = 1.4 * size.scale * (0.25 + 0.75 * progress)
		local mutationColor = if plot.mutationId then MUTATION_COLORS[plot.mutationId] else nil
		local color = mutationColor or Color3.fromHex(Rarities.get(herb.rarity).color)
		-- Tulis properti hanya bila tampilan benar-benar berubah (selisih ukuran >= 0,01 stud, warna, atau status siap).
		local key = string.format("%.2f|%s|%s", diameter, color:ToHex(), tostring(ready))
		if key ~= view.lastPlantKey then
			view.lastPlantKey = key
			local plant = ensurePlant(view)
			local light = ensureLight(view, plant)
			plant.Size = Vector3.new(diameter, diameter, diameter)
			plant.CFrame = part.CFrame * CFrame.new(0, part.Size.Y / 2 + diameter / 2, 0)
			plant.Transparency = 0
			plant.Color = color
			plant.Material = if mutationColor or ready
				then Enum.Material.Neon
				else Enum.Material.SmoothPlastic
			light.Color = color
			light.Enabled = ready
		end
	end

	refreshPrompt(view, plot, locked, ready)
end

local function makePrompt(
	part: BasePart,
	kind: string,
	actionText: string,
	objectText: string
): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt:SetAttribute("Kind", kind)
	prompt.Parent = part
	return prompt
end

local registered: { [Instance]: boolean } = {}
local watchedIslands: { [Instance]: boolean } = {}

-- Forward declaration: refreshOwnership didefinisikan di bawah tetapi dipakai oleh tryAddPlot.
local refreshOwnership: () -> ()

-- Mendaftarkan satu petak (bila belum). Dipanggil untuk petak yang sudah ada DAN yang baru terreplikasi,
-- sehingga tidak bergantung pada urutan/waktu replikasi.
local function tryAddPlot(instance: Instance)
	if
		registered[instance]
		or not instance:IsA("BasePart")
		or not string.match(instance.Name, "^Plot_%d+$")
	then
		return
	end
	local island = instance.Parent
	if island == nil or not island:IsA("Model") then
		return
	end
	registered[instance] = true
	local view: View = {
		part = instance,
		island = island,
		plant = nil,
		light = nil,
		label = createLabel(instance),
		prompt = nil,
		lastPlantKey = nil,
	}
	table.insert(views, view)
	if not watchedIslands[island] then
		watchedIslands[island] = true
		island:GetAttributeChangedSignal("OwnerUserId"):Connect(function()
			refreshOwnership()
		end)
	end
	refreshOwnership()
	refreshView(view)
end

-- Prompt hanya ada di pulau milik pemain ini; dibangun ulang saat kepemilikan berubah.
function refreshOwnership()
	for _, view in views do
		local own = isOwnIsland(view.island)
		local existing = view.prompt
		if own and not existing then
			view.prompt = makePrompt(view.part, "Plot", "Plant", "")
		elseif not own and existing then
			existing:Destroy()
			view.prompt = nil
		end
	end
end

function PlotVisuals.start()
	local world = workspace:WaitForChild("World")
	local islandFolder = world:WaitForChild("Islands")
	-- Replikasi anak pulau bisa datang bertahap: proses yang sudah ada, lalu yang datang belakangan.
	for _, descendant in islandFolder:GetDescendants() do
		tryAddPlot(descendant)
	end
	islandFolder.DescendantAdded:Connect(tryAddPlot)

	-- Prompt kios toko dan lapak jual (semua pemain). Reaktif: tidak bergantung pada kapan replikasi selesai.
	local hubPrompts: { [string]: { kind: string, action: string, object: string } } = {
		ShopKiosk = { kind = "Shop", action = "Browse", object = "Seed Shop" },
		SellStand = { kind = "Sell", action = "Sell herbs", object = "Sell Stand" },
	}
	local hubDone: { [Instance]: boolean } = {}
	local function tryAddHub(instance: Instance)
		local info = hubPrompts[instance.Name]
		if info and instance:IsA("BasePart") and not hubDone[instance] then
			hubDone[instance] = true
			makePrompt(instance, info.kind, info.action, info.object)
		end
	end
	for _, child in world:GetChildren() do
		tryAddHub(child)
	end
	world.ChildAdded:Connect(tryAddHub)

	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
		if player ~= localPlayer then
			return
		end
		local kind = prompt:GetAttribute("Kind")
		if kind == "Shop" then
			PlotVisuals.handlers.Shop()
		elseif kind == "Sell" then
			PlotVisuals.handlers.Sell()
		elseif kind == "Plot" then
			local part = prompt.Parent
			local index = part and part:GetAttribute("PlotIndex")
			if type(index) == "number" then
				-- Petak kosong: kirim bibit terpilih; petak berisi: server memutuskan panen atau menolak.
				Remotes.event("PlotAction"):FireServer(index, GardenState.selectedSeed)
			end
		end
	end)

	-- Menyegarkan visual sekitar 4x per detik (cukup untuk hitung mundur dan pertumbuhan halus).
	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt)
		accumulator += dt
		if accumulator < 0.25 then
			return
		end
		accumulator = 0
		for _, view in views do
			refreshView(view)
		end
	end)
	GardenState.onChanged(function()
		for _, view in views do
			refreshView(view)
		end
	end)
end

return PlotVisuals
