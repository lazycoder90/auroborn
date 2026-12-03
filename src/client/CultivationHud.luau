--!strict
-- HUD kultivasi (M16): kartu atas tengah (tingkat, level, bar Qi, pil, bonus meditasi) dan tombol
-- Meditate (M) + Harvest all (R) di kiri hotbar. Terobosan dipicu lewat Pil Terobosan di hotbar
-- (keputusan pemilik), bukan tombol tersendiri.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local NumberFormat = require(Shared:WaitForChild("Util"):WaitForChild("NumberFormat"))
local PeakData = require(Shared:WaitForChild("Data"):WaitForChild("Peak"))
local Realms = require(Shared:WaitForChild("Data"):WaitForChild("Realms"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local UiKit = require(script.Parent.UiKit)
local Theme = UiKit.Theme
local UiScale = require(script.Parent.UiScale)

local CultivationHud = {}

-- Diisi start(); dipakai Juice (kilat bar), M15.
CultivationHud.barFill = nil :: Frame?

-- Tata letak bawah tengah: hotbar 10 x 52 + 9 x 6 = 574 lebar; tombol di kiri/kanannya.
CultivationHud.BottomMargin = 16
CultivationHud.SideGap = 258 -- setengah lebar hotbar (10 x 46 + 9 x 4 = 496) + 10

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

	-- Kartu kultivasi di atas tengah.
	local card = create("Frame", {
		Name = "CultivationCard",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 8),
		Size = UDim2.fromOffset(380, 96),
		BackgroundColor3 = UiKit.PANEL_BG,
		BackgroundTransparency = 0.2,
	}, gui)
	create("UICorner", { CornerRadius = UDim.new(0, 12) }, card)
	create("UIStroke", { Color = UiKit.PANEL_STROKE, Thickness = 1.5 }, card)

	local title = create("TextLabel", {
		Position = UDim2.fromOffset(14, 8),
		Size = UDim2.new(1, -28, 0, 22),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 18,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = UiKit.TEXT,
		Text = "Loading...",
	}, card)

	local barBack = create("Frame", {
		Position = UDim2.fromOffset(14, 34),
		Size = UDim2.new(1, -28, 0, 14),
		BackgroundColor3 = Theme.track,
	}, card)
	create("UICorner", { CornerRadius = UDim.new(0, 7) }, barBack)
	local barFill = create("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Theme.primaryActive,
	}, barBack)
	create("UICorner", { CornerRadius = UDim.new(0, 7) }, barFill)
	CultivationHud.barFill = barFill

	local qiText = create("TextLabel", {
		Position = UDim2.fromOffset(14, 50),
		Size = UDim2.new(1, -28, 0, 18),
		BackgroundTransparency = 1,
		Font = Enum.Font.Gotham,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = UiKit.MUTED,
		Text = "",
	}, card)

	-- Baris bonus/peringatan meditasi (resonansi, Puncak, batas harian) di dalam kartu.
	local bonusLabel = create("TextLabel", {
		Position = UDim2.fromOffset(14, 70),
		Size = UDim2.new(1, -28, 0, 18),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Theme.infoText,
		Text = "",
	}, card)
	local function refreshBonus()
		local parts = {}
		local resonating = localPlayer:GetAttribute("Resonating")
		if type(resonating) == "number" then
			table.insert(parts, `Resonance x{Config.ResonanceMultiplier} ({resonating} nearby)`)
		end
		if localPlayer:GetAttribute("OnPeak") == true then
			table.insert(parts, `Mountain Peak x{PeakData.QiMultiplier}`)
		end
		if localPlayer:GetAttribute("MeditateReduced") == true then
			table.insert(parts, "Tired: reduced Qi until 00:00 UTC")
			bonusLabel.TextColor3 = Theme.warnText
		else
			bonusLabel.TextColor3 = Theme.infoText
		end
		bonusLabel.Text = if #parts > 0 then table.concat(parts, "   ") else "Meditate (M) for Qi"
	end
	localPlayer:GetAttributeChangedSignal("Resonating"):Connect(refreshBonus)
	localPlayer:GetAttributeChangedSignal("OnPeak"):Connect(refreshBonus)
	localPlayer:GetAttributeChangedSignal("MeditateReduced"):Connect(refreshBonus)
	refreshBonus()

	-- Tombol di kiri hotbar: Meditate dan Harvest all (bertumpuk).
	local meditateButton = create("TextButton", {
		Name = "Meditate",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(0.5, -CultivationHud.SideGap, 1, -CultivationHud.BottomMargin),
		Size = UDim2.fromOffset(124, 52),
		BackgroundColor3 = Theme.primary,
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		TextColor3 = Color3.new(1, 1, 1),
		Text = "Meditate (M)",
	}, gui)
	create("UICorner", { CornerRadius = UDim.new(0, 10) }, meditateButton)
	local harvestButton = create("TextButton", {
		Name = "HarvestAll",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(0.5, -CultivationHud.SideGap, 1, -CultivationHud.BottomMargin - 60),
		Size = UDim2.fromOffset(110, 52),
		BackgroundColor3 = Theme.success,
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		TextColor3 = Color3.new(1, 1, 1),
		Text = "Harvest all (R)",
	}, gui)
	create("UICorner", { CornerRadius = UDim.new(0, 10) }, harvestButton)

	local blessedLabel = create("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -190),
		Size = UDim2.fromOffset(380, 20),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		TextSize = 13,
		TextColor3 = Theme.warnText,
		TextStrokeTransparency = 0.6,
		Text = "",
		Visible = false,
	}, gui)
	local function updateBlessing()
		local blessed = localPlayer:GetAttribute("Blessed") == true
		local blessing = localPlayer:GetAttribute("Blessing") == true
		blessedLabel.Visible = blessed or blessing
		blessedLabel.Text = if blessed
			then "Blessed by a senior: +25% meditation Qi"
			else "Blessing a nearby novice: earning Merit"
	end
	localPlayer:GetAttributeChangedSignal("Blessed"):Connect(updateBlessing)
	localPlayer:GetAttributeChangedSignal("Blessing"):Connect(updateBlessing)

	local current: Snapshot? = nil

	local function refresh()
		local s = current
		if s == nil then
			return
		end
		local tierName = Realms.getTier(s.tier).name
		title.Text = `{tierName}  -  Level {s.level}/{Realms.LevelsPerTier}`
		-- Bar Qi bergerak halus (M15); turun (ganti level/tingkat) langsung tanpa tween agar tidak "mundur".
		local target = UDim2.fromScale(math.clamp(s.qi / s.cost, 0, 1), 1)
		if target.X.Scale < barFill.Size.X.Scale then
			barFill.Size = target
		else
			TweenService
				:Create(barFill, TweenInfo.new(0.3, Enum.EasingStyle.Quad), { Size = target })
				:Play()
		end

		local now = workspace:GetServerTimeNow()
		local status = `Breakthrough Pills: {s.pills}`
		if s.maxTier then
			status = "Peak reached"
		elseif s.ready then
			if now < s.readyAt then
				status = `Recovering {duration(s.readyAt - now)}`
			elseif now < s.restUntil then
				status = `Resting {duration(s.restUntil - now)}`
			elseif s.pills > 0 then
				status = "Use your Breakthrough Pill (hotbar)!"
			else
				status = "Qi full: brew a Breakthrough Pill"
			end
		end
		qiText.Text =
			`Qi {NumberFormat.compact(s.qi, 2)} / {NumberFormat.compact(s.cost, 2)}    {status}`

		local meditating = localPlayer:GetAttribute("Meditating") == true
		meditateButton.Text = if meditating then "Stop (M)" else "Meditate (M)"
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
