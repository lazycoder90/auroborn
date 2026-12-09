--!strict
-- Tampilan peristiwa dunia, digambar LOKAL dari atribut yang diatur server:
--  * fenomena langit: warna suasana (ColorCorrection, halus) + spanduk di atas layar dengan sisa waktu;
--  * Urat Roh: label di titik aktif (jumlah penghuni, sisa waktu pindah);
--  * Paviliun Puncak (M15): label statis di atas paviliun.
-- Hanya tampilan; undian mutasi dan bonus Qi diputuskan server.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Phenomena = require(Shared:WaitForChild("Data"):WaitForChild("Phenomena"))
local Mutations = require(Shared:WaitForChild("Data"):WaitForChild("Mutations"))
local NumberFormat = require(Shared:WaitForChild("Util"):WaitForChild("NumberFormat"))
local PeakData = require(Shared:WaitForChild("Data"):WaitForChild("Peak"))
local Realms = require(Shared:WaitForChild("Data"):WaitForChild("Realms"))
local SpiritVein = require(Shared:WaitForChild("Data"):WaitForChild("SpiritVein"))

local UiKit = require(script.Parent.UiKit)
local UiScaleMath =
	require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("UiScaleMath"))
local UiScale = require(script.Parent.UiScale)
local Theme = UiKit.Theme
local WorldEvents = {}

local localPlayer = Players.LocalPlayer

function WorldEvents.start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "WorldEventsGui"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 10
	gui.Parent = localPlayer:WaitForChild("PlayerGui")
	UiScale.attach(gui)

	local banner = Instance.new("TextLabel")
	-- Dasar kolom kiri (review pemilik: tengah layar hanya untuk notifikasi sekilas).
	local H = UiScaleMath.Hud
	banner.Position = UDim2.new(0, H.margin, H.leftTopScale, UiScaleMath.leftY("banner"))
	banner.Size = UDim2.fromOffset(H.cardWidth, H.bannerHeight)
	banner.AutomaticSize = Enum.AutomaticSize.Y -- teks fenomena terpanjang butuh 4-5 baris di lebar kolom
	banner.BackgroundColor3 = Theme.bg
	banner.BackgroundTransparency = 0.25
	banner.Font = Enum.Font.GothamBold
	banner.TextSize = 13
	banner.TextColor3 = Theme.text
	banner.TextWrapped = true
	banner.Visible = false
	banner.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = banner

	local tint = Lighting:FindFirstChild("PhenomenonTint") :: ColorCorrectionEffect?
	if tint == nil then
		local created = Instance.new("ColorCorrectionEffect")
		created.Name = "PhenomenonTint"
		created.Parent = Lighting
		tint = created
	end
	local tintEffect = tint :: ColorCorrectionEffect
	local appliedId = ""

	local function applyTint(id: string)
		local data = Phenomena.ById[id] or Phenomena.get("clear")
		local target = Color3.new(1, 1, 1):Lerp(Color3.fromHex(data.tint), data.tintAmount)
		TweenService:Create(tintEffect, TweenInfo.new(2.5), { TintColor = target }):Play()
	end

	-- Label Urat Roh
	local veinLabel: TextLabel? = nil
	local veinPart: BasePart? = nil
	local function ensureVein()
		local world = workspace:FindFirstChild("World")
		local found = world and world:FindFirstChild("SpiritVein")
		if found and found:IsA("BasePart") and found ~= veinPart then
			veinPart = found
			local board = Instance.new("BillboardGui")
			board.Name = "VeinLabel"
			board.Size = UDim2.fromOffset(240, 56)
			board.StudsOffset = Vector3.new(0, 7, 0)
			board.MaxDistance = 140
			board.AlwaysOnTop = false
			board.Adornee = found
			board.Parent = found
			local text = Instance.new("TextLabel")
			text.Size = UDim2.fromScale(1, 1)
			text.BackgroundTransparency = 1
			text.Font = Enum.Font.GothamBold
			text.TextSize = 15
			text.TextColor3 = Theme.infoText
			text.TextStrokeTransparency = 0.15
			text.TextWrapped = true
			text.Parent = board
			veinLabel = text
		end
	end

	-- Label Paviliun Puncak (M15): statis, dibuat sekali saat model World/Peak ada.
	local function ensurePeak()
		local world = workspace:FindFirstChild("World")
		local peak = world and world:FindFirstChild("Peak")
		local anchor = peak and peak:FindFirstChildWhichIsA("BasePart")
		if peak == nil or anchor == nil or peak:FindFirstChild("PeakLabel") then
			return
		end
		local board = Instance.new("BillboardGui")
		board.Name = "PeakLabel"
		board.Size = UDim2.fromOffset(260, 56)
		board.StudsOffset = Vector3.new(0, 12, 0)
		board.MaxDistance = 160
		board.Adornee = anchor
		board.Parent = peak
		local text = Instance.new("TextLabel")
		text.Size = UDim2.fromScale(1, 1)
		text.BackgroundTransparency = 1
		text.Font = Enum.Font.GothamBold
		text.TextSize = 15
		text.TextColor3 = Theme.gold
		text.TextStrokeTransparency = 0.15
		text.TextWrapped = true
		text.Text =
			`Mountain Peak - {Realms.getTier(PeakData.MinTier).name} cultivators meditate here for {PeakData.QiMultiplier}x Qi`
		text.Parent = board
	end

	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt)
		accumulator += dt
		if accumulator < 0.5 then
			return
		end
		accumulator = 0
		local now = workspace:GetServerTimeNow()

		local id = workspace:GetAttribute("Phenomenon")
		local endsAt = workspace:GetAttribute("PhenomenonEndsAt")
		if type(id) == "string" and Phenomena.ById[id] ~= nil then
			if id ~= appliedId then
				appliedId = id
				applyTint(id)
			end
			local data = Phenomena.get(id)
			if data.mutationId ~= nil and type(endsAt) == "number" and endsAt > now then
				banner.Visible = true
				local chance = math.round(data.mutationChance * 100)
				banner.Text =
					`{data.name} - {Mutations.get(data.mutationId).name} herbs may appear ({chance}% chance for each growing or newly planted herb)\n{NumberFormat.clock(
						math.ceil(endsAt - now)
					)} left`
			else
				banner.Visible = false
			end
		end

		ensureVein()
		ensurePeak()
		local vein, label = veinPart, veinLabel
		if vein and label and vein.Parent then
			local occupied = vein:GetAttribute("Occupied")
			local veinEnds = vein:GetAttribute("EndsAt")
			local left = if type(veinEnds) == "number" then math.max(0, veinEnds - now) else 0
			label.Text =
				`Spirit Vein - sit still and meditate here for {SpiritVein.QiMultiplier}x Qi\n{if type(
						occupied
					) == "number"
					then occupied
					else 0}/{SpiritVein.Capacity} taken - moves in {NumberFormat.clock(
					math.ceil(left)
				)}`
		end
	end)
end

return WorldEvents
