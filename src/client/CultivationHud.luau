--!strict
-- HUD kultivasi (M24): kartu atas tengah (medali tier, level, bar Qi, status, bonus meditasi) dan baris
-- aksi Harvest all (R) + Meditate (M) di atas hotbar. Terobosan dipicu lewat Pil Terobosan di hotbar
-- (keputusan pemilik), bukan tombol tersendiri. Angka tata letak dari UiScaleMath.Hud.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local NumberFormat = require(Shared:WaitForChild("Util"):WaitForChild("NumberFormat"))
local Auras = require(Shared:WaitForChild("Data"):WaitForChild("Auras"))
local PeakData = require(Shared:WaitForChild("Data"):WaitForChild("Peak"))
local Realms = require(Shared:WaitForChild("Data"):WaitForChild("Realms"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local UiKit = require(script.Parent.UiKit)
local Theme = UiKit.Theme
local UiScale = require(script.Parent.UiScale)
local UiScaleMath = require(Shared:WaitForChild("UiScaleMath"))
local Space = UiKit.Space

local CultivationHud = {}

-- Diisi start(); dipakai Juice (kilat bar), M15.
CultivationHud.barFill = nil :: Frame?

-- Baris aksi di atas hotbar (M24): diisi start(); FlightController menaruh tombol terbangnya di sini.
CultivationHud.actionRow = nil :: Frame?

local localPlayer = Players.LocalPlayer
local create = UiKit.create

type Snapshot = {
	tier: number,
	level: number,
	qi: number,
	cost: number,
	ready: boolean,
	maxTier: boolean,
	readyAt: number,
	restUntil: number,
	pills: number,
}

local duration = NumberFormat.duration

function CultivationHud.start()
	local gui = create("ScreenGui", {
		Name = "CultivationHud",
		ResetOnSpawn = false,
		DisplayOrder = 10,
	}, localPlayer:WaitForChild("PlayerGui"))
	UiScale.attach(gui)

	-- Kartu kultivasi di puncak kolom kiri (M24, dipindah dari tengah setelah review): medali tier + nama tier, level, bar Qi, status, bonus.
	local H = UiScaleMath.Hud
	local card = UiKit.card(gui, {
		Name = "CultivationCard",
		Position = UDim2.new(0, H.margin, H.leftTopScale, UiScaleMath.leftY("card")),
		Size = UDim2.fromOffset(H.cardWidth, H.cardHeight),
	})
	local medal = create("Frame", {
		Name = "Medal",
		Position = UDim2.fromOffset(Space.sm, Space.sm),
		Size = UDim2.fromOffset(56, 56),
		BackgroundColor3 = Theme.card,
		BorderSizePixel = 0,
	}, card)
	create("UICorner", { CornerRadius = UDim.new(1, 0) }, medal)
	local medalStroke = create("UIStroke", { Color = Theme.accent, Thickness = 2 }, medal)
	local medalIcon: GuiObject? = nil
	local medalTier = 0
	local levelChip = create("TextLabel", {
		Name = "Level",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromOffset(Space.sm + 28, 68),
		Size = UDim2.fromOffset(60, 18),
		BackgroundColor3 = Theme.slot,
		Font = UiKit.Font.title,
		TextSize = 11,
		TextColor3 = Theme.text,
		Text = "",
	}, card)
	create("UICorner", { CornerRadius = UDim.new(1, 0) }, levelChip)

	local textX = Space.sm + 56 + Space.md
	local title = create("TextLabel", {
		Position = UDim2.fromOffset(textX, 6),
		Size = UDim2.new(1, -textX - Space.sm, 0, 22),
		BackgroundTransparency = 1,
		Font = UiKit.Font.title,
		TextSize = 17,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextColor3 = Theme.text,
		Text = "Loading...",
	}, card)
	local bar = UiKit.progressBar(card, {
		Position = UDim2.fromOffset(textX, 32),
		Size = UDim2.new(1, -textX - Space.md, 0, 14),
	}, Theme.primaryActive)
	CultivationHud.barFill = bar.fill
	local qiText = create("TextLabel", {
		Position = UDim2.fromOffset(textX, 32),
		Size = UDim2.new(1, -textX - Space.md, 0, 14),
		BackgroundTransparency = 1,
		Font = UiKit.Font.title,
		TextSize = 10,
		TextColor3 = Theme.text,
		TextStrokeTransparency = 0.6,
		Text = "",
		ZIndex = 3,
	}, card)
	local statusText = create("TextLabel", {
		Position = UDim2.fromOffset(textX, 50),
		Size = UDim2.new(1, -textX - Space.sm, 0, 16),
		BackgroundTransparency = 1,
		Font = UiKit.Font.body,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextColor3 = Theme.muted,
		Text = "",
	}, card)

	-- Baris bonus/peringatan meditasi (resonansi, Puncak, berkah, batas harian) di dalam kartu.
	local bonusLabel = create("TextLabel", {
		Position = UDim2.fromOffset(textX, 70),
		Size = UDim2.new(1, -textX - Space.sm, 0, 18),
		BackgroundTransparency = 1,
		Font = UiKit.Font.title,
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextColor3 = Theme.infoText,
		Text = "",
	}, card)
	local function refreshBonus()
		local parts = {}
		local resonating = localPlayer:GetAttribute("Resonating")
		if type(resonating) == "number" then
			table.insert(parts, `Resonance x{Config.ResonanceMultiplier} ({resonating})`)
		end
		if localPlayer:GetAttribute("OnPeak") == true then
			table.insert(parts, `Peak x{PeakData.QiMultiplier}`)
		end
		if localPlayer:GetAttribute("Blessed") == true then
			table.insert(parts, "Blessed +25%")
		elseif localPlayer:GetAttribute("Blessing") == true then
			table.insert(parts, "Blessing a novice: +Merit")
		end
		if localPlayer:GetAttribute("MeditateReduced") == true then
			table.insert(parts, 1, "Tired until 00:00 UTC") -- peringatan di depan: tidak terpotong
			bonusLabel.TextColor3 = Theme.warnText
		else
			bonusLabel.TextColor3 = Theme.infoText
		end
		bonusLabel.Text = if #parts > 0
			then table.concat(parts, "  ")
			else UiKit.keyHint("Meditate", "M") .. " for Qi"
	end
	for _, attribute in { "Resonating", "OnPeak", "MeditateReduced", "Blessed", "Blessing" } do
		localPlayer:GetAttributeChangedSignal(attribute):Connect(refreshBonus)
	end
	refreshBonus()

	-- Tumpukan aksi di kanan bawah, di bawah kisi menu; di layar sentuh digeser ke kiri tombol lompat.
	local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local actionRow = create("Frame", {
		Name = "ActionRow",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -H.margin, 1, -UiScaleMath.actionBottom(touch)),
		Size = UDim2.fromOffset(0, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundTransparency = 1,
	}, gui)
	create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		VerticalAlignment = Enum.VerticalAlignment.Bottom,
		Padding = UDim.new(0, H.gap),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, actionRow)
	CultivationHud.actionRow = actionRow
	-- Ruang tombol lompat dihitung dari skala UI saat ini (berubah saat layar diputar / pengaturan skala).
	local responsive = gui:FindFirstChild("ResponsiveScale")
	local function placeActions()
		local scale = if responsive and responsive:IsA("UIScale") then responsive.Scale else 1
		actionRow.Position = UDim2.new(
			1,
			-UiScaleMath.actionRight(touch, scale),
			1,
			-UiScaleMath.actionBottom(touch)
		)
	end
	if responsive and responsive:IsA("UIScale") then
		responsive:GetPropertyChangedSignal("Scale"):Connect(placeActions)
	end
	placeActions()
	local meditateButton, meditateLabel = UiKit.actionButton(
		actionRow,
		"Meditate",
		"meditate",
		UiKit.keyHint("Meditate", "M"),
		Theme.primary,
		2,
		H.actionHeight
	)
	local harvestButton = UiKit.actionButton(
		actionRow,
		"HarvestAll",
		"harvest",
		UiKit.keyHint("Harvest all", "R"),
		Theme.success,
		1,
		H.actionHeight
	)

	local current: Snapshot? = nil

	local function refresh()
		local s = current
		if s == nil then
			return
		end
		title.Text = Realms.getTier(s.tier).name
		levelChip.Text = `Lv {s.level}/{Realms.LevelsPerTier}`
		if s.tier ~= medalTier then
			-- Medali berganti saat naik tier: lambang tier berwarna cahaya aura tier itu.
			medalTier = s.tier
			if medalIcon then
				medalIcon:Destroy()
			end
			local aura = Auras.Tiers[s.tier]
			local light = aura and aura.light
			local color = if light
				then Color3.fromRGB(light.color[1], light.color[2], light.color[3])
				else Theme.muted
			medalStroke.Color = color
			medalIcon = UiKit.icon(medal, `tier_{s.tier}`, tostring(s.tier), 44, color, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
			})
			UiKit.pop(medal)
		end
		bar.set(s.qi / s.cost)

		local now = workspace:GetServerTimeNow()
		local status = `Breakthrough Pills: {s.pills}`
		local urgent = false
		if s.maxTier then
			status = "Peak reached"
		elseif s.ready then
			if now < s.readyAt then
				status = `Recovering {duration(s.readyAt - now)}`
			elseif now < s.restUntil then
				status = `Resting {duration(s.restUntil - now)}`
			elseif s.pills > 0 then
				status = "Use your Breakthrough Pill!"
				urgent = true
			else
				status = "Qi full: brew a Breakthrough Pill"
				urgent = true
			end
		end
		qiText.Text = `{NumberFormat.compact(s.qi, 2)} / {NumberFormat.compact(s.cost, 2)}`
		statusText.Text = status
		statusText.TextColor3 = if urgent then Theme.gold else Theme.muted

		local meditating = localPlayer:GetAttribute("Meditating") == true
		meditateLabel.Text = UiKit.keyHint(if meditating then "Stop" else "Meditate", "M")
		meditateButton.BackgroundColor3 = if meditating then Theme.primaryActive else Theme.primary
	end

	local function toggleMeditation()
		local meditating = localPlayer:GetAttribute("Meditating") == true
		Remotes.event("SetMeditating"):FireServer(not meditating)
	end
	local function harvestAll()
		Remotes.event("PlotAction"):FireServer(0, nil)
	end

	meditateButton.Activated:Connect(toggleMeditation)
	harvestButton.Activated:Connect(harvestAll)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.M then
			toggleMeditation()
		elseif input.KeyCode == Enum.KeyCode.R then
			harvestAll()
		end
	end)

	Remotes.event("CultivationUpdated").OnClientEvent:Connect(function(snapshot: Snapshot)
		current = snapshot
		refresh()
	end)
	localPlayer:GetAttributeChangedSignal("Meditating"):Connect(refresh)

	task.spawn(function()
		local initial = Remotes.func("GetCultivation"):InvokeServer()
		if initial and current == nil then
			current = initial
			refresh()
		end
	end)

	-- Menyegarkan hitung mundur jeda/istirahat tiap detik.
	task.spawn(function()
		while true do
			task.wait(1)
			refresh()
		end
	end)
end

return CultivationHud
