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
local Assets = require(Data:WaitForChild("Assets"))
local GardenMath = require(Shared:WaitForChild("GardenMath"))
local Herbs = require(Data:WaitForChild("Herbs"))
local Mutations = require(Data:WaitForChild("Mutations"))
local NumberFormat = require(Shared:WaitForChild("Util"):WaitForChild("NumberFormat"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Sizes = require(Data:WaitForChild("Sizes"))
local GardenState = require(script.Parent.GardenState)
local UpgradeMath = require(Shared:WaitForChild("UpgradeMath"))
local UpgradeRows = require(script.Parent.UpgradeRows)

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
	plant: Model?, -- model tanaman (M15: bagian primitif per herbal dan tahap, dari Herbs.Forms)
	label: TextLabel,
	prompt: ProximityPrompt?,
	lastPlantKey: string?, -- ringkasan tampilan tanaman terakhir; model dibangun ulang hanya bila berubah
}

local views: { View } = {}

local SHAPES: { [string]: Enum.PartType } = {
	Block = Enum.PartType.Block,
	Ball = Enum.PartType.Ball,
	Cylinder = Enum.PartType.Cylinder,
}

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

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

-- Satu-satunya label "Locked" per bedeng: pada slot terkunci berindeks terkecil (tempat bedeng akan melebar).
local function isNextLockedSlot(view: View): boolean
	local own = view.part:GetAttribute("PlotIndex")
	if type(own) ~= "number" then
		return false
	end
	for _, child in view.island:GetChildren() do
		local index = child:GetAttribute("PlotIndex")
		if
			type(index) == "number"
			and index < own
			and child:GetAttribute("Locked") == true
			and string.match(child.Name, "^Plot_%d+$") ~= nil
		then
			return false
		end
	end
	return true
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

local function destroyPlant(view: View)
	if view.plant then
		view.plant:Destroy()
		view.plant = nil
	end
end

-- Membangun model tanaman: bagian dari Herbs.Forms[form][stage] diskalakan Sizes.scale; mutasi memberi warna
-- kilau (Neon pada bagian utama + kilau partikel), siap panen memberi cahaya.
local function buildPlant(
	view: View,
	herbId: string,
	stage: number,
	sizeId: number,
	mutationId: string?,
	ready: boolean
)
	destroyPlant(view)
	local visual = Herbs.visual(herbId)
	local parts = Herbs.Forms[visual.form][stage]
	local scale = Sizes.get(sizeId).scale
	local glow: Color3? = if mutationId then rgb(Mutations.get(mutationId).glow) else nil
	local base = view.part.CFrame * CFrame.new(0, view.part.Size.Y / 2, 0)
	local model = Instance.new("Model")
	model.Name = "PlantVisual"
	local top: BasePart? = nil
	local topY = -math.huge
	for i, spec in parts do
		local part = Instance.new("Part")
		part.Name = `P{i}`
		part.Shape = SHAPES[spec.shape] or Enum.PartType.Block
		part.Size = Vector3.new(spec.size[1], spec.size[2], spec.size[3]) * scale
		local isMain = spec.color == "main"
		local color = if isMain then rgb(visual.main) else rgb(visual.leaf)
		if glow and isMain then
			color = color:Lerp(glow, 0.6)
		end
		part.Color = color
		part.Material = if (glow and isMain) or (ready and isMain)
			then Enum.Material.Neon
			else Enum.Material.SmoothPlastic
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		local offset = Vector3.new(spec.offset[1], spec.offset[2], spec.offset[3]) * scale
		-- Silinder Roblox memanjang di sumbu X: tegakkan agar menjadi batang.
		local rotation = if spec.shape == "Cylinder"
			then CFrame.Angles(0, 0, math.rad(90))
			else CFrame.new()
		part.CFrame = base * CFrame.new(offset) * rotation
		part.Parent = model
		if offset.Y > topY then
			topY = offset.Y
			top = part
		end
	end
	if top then
		model.PrimaryPart = top
		if ready then
			local light = Instance.new("PointLight")
			light.Range = 14
			light.Brightness = 1.6
			light.Shadows = false
			light.Color = glow or rgb(visual.main)
			light.Parent = top
		end
		if glow then
			-- Kilau hanya pada tanaman bermutasi (hemat partikel; 6 petak x 8 pulau).
			local sparkle = Instance.new("ParticleEmitter")
			sparkle.Name = "Sparkle"
			sparkle.Texture = Assets.texture("spark")
			sparkle.Color = ColorSequence.new(glow)
			sparkle.LightEmission = 1
			sparkle.Rate = 4
			sparkle.Lifetime = NumberRange.new(0.8, 1.4)
			sparkle.Speed = NumberRange.new(0.5, 1.2)
			sparkle.Size = NumberSequence.new(0.35 * scale, 0)
			sparkle.Transparency = NumberSequence.new(0.2, 1)
			sparkle.Parent = top
		end
	end
	model.Parent = view.part
	view.plant = model
end

local function setPromptText(prompt: ProximityPrompt, action: string, object: string)
	if prompt.ActionText ~= action then
		prompt.ActionText = action
	end
	if prompt.ObjectText ~= object then
		prompt.ObjectText = object
	end
end

local function refreshPrompt(
	view: View,
	plot: GardenMath.Plot?,
	locked: boolean,
	ready: boolean,
	now: number
)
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
		setPromptText(
			prompt,
			"Plant",
			if selected then Herbs.get(selected).name else "No seed selected"
		)
	elseif ready then
		setPromptText(prompt, "Harvest", Herbs.get(plot.herbId).name)
	else
		-- Sisa waktu sampai panen (tinjauan pemilik M16): "Growing 4m 20s", bukan "Growing...".
		setPromptText(
			prompt,
			`Growing {NumberFormat.duration(GardenMath.remainingSeconds(plot, now))}`,
			Herbs.get(plot.herbId).name
		)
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

	local gui = view.label.Parent :: BillboardGui
	if locked then
		-- M21: slot terkunci tersembunyi; hanya slot terkunci berikutnya (milik pemain ini) memberi petunjuk.
		local hint = isOwnIsland(view.island) and isNextLockedSlot(view)
		gui.Enabled = hint
		setText(view.label, if hint then "Locked\n(upgrade the garden bed)" else "")
	elseif plot == nil then
		gui.Enabled = true
		setText(view.label, "Empty")
	else
		gui.Enabled = true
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
				else `{title}\nReady in {NumberFormat.duration(
					GardenMath.remainingSeconds(plot, now)
				)}`
		)
	end

	if plot == nil or locked then
		if view.lastPlantKey ~= "hidden" then
			destroyPlant(view)
			view.lastPlantKey = "hidden"
		end
	else
		-- Model dibangun ulang hanya saat kunci tampilan berubah: herbal | tahap | ukuran | mutasi | siap.
		local stage = GardenMath.growthStage(GardenMath.progress(plot, now))
		local key = `{plot.herbId}|{stage}|{plot.sizeId}|{plot.mutationId or "-"}|{ready}`
		if key ~= view.lastPlantKey then
			view.lastPlantKey = key
			buildPlant(view, plot.herbId, stage, plot.sizeId, plot.mutationId, ready)
		end
	end

	refreshPrompt(view, plot, locked, ready, now)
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

-- Prompt upgrade bedeng (M22): satu per pulau milik pemain ini, di part "Plot" (bedeng tunggal). Tombol U.
local bedPrompts: { [Instance]: ProximityPrompt } = {}

local function refreshBedPrompts(islandFolder: Instance)
	local data = GardenState.data
	for _, island in islandFolder:GetChildren() do
		local bed = island:FindFirstChild("Plot")
		local existing: ProximityPrompt? = bedPrompts[island]
		if island:IsA("Model") and bed and bed:IsA("BasePart") and isOwnIsland(island) then
			if existing == nil then
				local created = makePrompt(bed, "Bed", "Upgrade bed", "Garden Bed")
				created.KeyboardKeyCode = Enum.KeyCode.U
				created.MaxActivationDistance = 24
				bedPrompts[island] = created
				existing = created
			end
			local prompt = existing :: ProximityPrompt
			if data ~= nil then
				local level = UpgradeMath.level(data, "garden")
				local nextIndex, nextLevel = UpgradeMath.nextLevel(data, "garden")
				prompt.ObjectText = `Garden Bed Lv {level}`
				if nextIndex == nil or nextLevel == nil then
					prompt.ActionText = "Max level"
					prompt.Enabled = false
				else
					prompt.ActionText =
						`Upgrade to {UpgradeMath.effectText("garden", nextIndex)} ({nextLevel.cost} Stones)`
					prompt.Enabled = true
				end
			end
		elseif existing then
			existing:Destroy()
			bedPrompts[island] = nil
		end
	end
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
		elseif kind == "Bed" then
			UpgradeRows.request("garden", nil)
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
		refreshBedPrompts(islandFolder)
	end)
	GardenState.onChanged(function()
		for _, view in views do
			refreshView(view)
		end
	end)
end

return PlotVisuals
