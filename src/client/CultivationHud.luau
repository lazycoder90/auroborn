--!strict
-- HUD kultivasi: tingkat, level, bar Qi, tombol meditasi (tombol M) dan terobosan.
-- UI sederhana untuk M2; dirapikan di M9.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local PeakData = require(Shared:WaitForChild("Data"):WaitForChild("Peak"))
local Realms = require(Shared:WaitForChild("Data"):WaitForChild("Realms"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Toast = require(script.Parent.Toast)
local UiScale = require(script.Parent.UiScale)

local CultivationHud = {}

-- Diisi start(); dipakai Juice (kilat bar) dan TutorialMarkers (denyut tombol), M15.
CultivationHud.barFill = nil :: Frame?
CultivationHud.breakButton = nil :: TextButton?

local localPlayer = Players.LocalPlayer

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

local REASONS: { [string]: string } = {
	not_ready = "Fill your Qi at level 10 first.",
	no_pill = "You need a Breakthrough Pill.",
	max_tier = "You have reached the peak.",
	busy = "A breakthrough is already underway.",
	no_data = "Data is still loading.",
	stunned = "You are stunned.",
	flying = "Land first.",
}

local function format(n: number): string
	if n >= 1e9 then
		return string.format("%.2fB", n / 1e9)
	elseif n >= 1e6 then
		return string.format("%.2fM", n / 1e6)
	elseif n >= 1e4 then
		return string.format("%.1fK", n / 1e3)
	end
	return string.format("%d", math.floor(n))
end

local function duration(seconds: number): string
	seconds = math.max(0, math.ceil(seconds))
	if seconds >= 86400 then
		return string.format("%dd %dh", seconds // 86400, (seconds % 86400) // 3600)
	elseif seconds >= 3600 then
		return string.format("%dh %dm", seconds // 3600, (seconds % 3600) // 60)
	elseif seconds >= 60 then
		return string.format("%dm %ds", seconds // 60, seconds % 60)
	end
	return `{seconds}s`
end

local function create(className: string, props: { [string]: any }, parent: Instance?): any
	local instance = Instance.new(className)
	for key, value in props do
		(instance :: any)[key] = value
	end
	instance.Parent = parent
	return instance
end

function CultivationHud.start()
	local gui = create("ScreenGui", {
		Name = "CultivationHud",
		ResetOnSpawn = false,
		DisplayOrder = 10,
	}, localPlayer:WaitForChild("PlayerGui"))
	UiScale.attach(gui)

	local panel = create("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -16),
		Size = UDim2.fromOffset(380, 118),
		BackgroundColor3 = Color3.fromRGB(18, 18, 28),
		BackgroundTransparency = 0.2,
	}, gui)
	create("UICorner", { CornerRadius = UDim.new(0, 12) }, panel)
	create("UIStroke", { Color = Color3.fromRGB(120, 110, 180), Thickness = 1.5 }, panel)

	local title = create("TextLabel", {
		Position = UDim2.fromOffset(14, 8),
		Size = UDim2.new(1, -28, 0, 24),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 20,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.fromRGB(240, 235, 255),
		Text = "Loading...",
	}, panel)

	local barBack = create("Frame", {
		Position = UDim2.fromOffset(14, 38),
		Size = UDim2.new(1, -28, 0, 16),
		BackgroundColor3 = Color3.fromRGB(40, 40, 60),
	}, panel)
	create("UICorner", { CornerRadius = UDim.new(0, 8) }, barBack)
	local barFill = create("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Color3.fromRGB(110, 170, 255),
	}, barBack)
	create("UICorner", { CornerRadius = UDim.new(0, 8) }, barFill)

	local qiText = create("TextLabel", {
		Position = UDim2.fromOffset(14, 56),
		Size = UDim2.new(1, -28, 0, 18),
		BackgroundTransparency = 1,
		Font = Enum.Font.Gotham,
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.fromRGB(190, 190, 215),
		Text = "",
	}, panel)

	local meditateButton = create("TextButton", {
		Position = UDim2.fromOffset(14, 80),
		Size = UDim2.fromOffset(170, 28),
		BackgroundColor3 = Color3.fromRGB(60, 80, 140),
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		TextColor3 = Color3.new(1, 1, 1),
		Text = "Meditate (M)",
	}, panel)
	create("UICorner", { CornerRadius = UDim.new(0, 8) }, meditateButton)

	local breakButton = create("TextButton", {
		Position = UDim2.fromOffset(196, 80),
		Size = UDim2.fromOffset(170, 28),
		BackgroundColor3 = Color3.fromRGB(110, 70, 150),
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		TextColor3 = Color3.new(1, 1, 1),
		Text = "Breakthrough",
	}, panel)
	create("UICorner", { CornerRadius = UDim.new(0, 8) }, breakButton)
	CultivationHud.barFill = barFill
	CultivationHud.breakButton = breakButton

	local reducedLabel = create("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -168),
		Size = UDim2.fromOffset(380, 20),
		BackgroundTransparency = 1,
		Font = Enum.Font.Gotham,
		TextSize = 13,
		TextColor3 = Color3.fromRGB(255, 170, 120),
		TextStrokeTransparency = 0.6,
		Text = "Meditation is tiring today: reduced Qi until 00:00 UTC",
		Visible = false,
	}, gui)
	localPlayer:GetAttributeChangedSignal("MeditateReduced"):Connect(function()
		reducedLabel.Visible = localPlayer:GetAttribute("MeditateReduced") == true
	end)

	-- M15: bonus meditasi aktif (resonansi dengan meditator lain, Paviliun Puncak), dari atribut server.
	local bonusLabel = create("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -146),
		Size = UDim2.fromOffset(380, 20),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		TextColor3 = Color3.fromRGB(170, 235, 255),
		TextStrokeTransparency = 0.6,
		Text = "",
		Visible = false,
	}, gui)
	local function refreshBonus()
		local parts = {}
		local resonating = localPlayer:GetAttribute("Resonating")
		if type(resonating) == "number" then
			table.insert(
				parts,
				`Resonance with {resonating} cultivators: x{Config.ResonanceMultiplier} Qi`
			)
		end
		if localPlayer:GetAttribute("OnPeak") == true then
			table.insert(parts, `Mountain Peak: x{PeakData.QiMultiplier} Qi`)
		end
		bonusLabel.Text = table.concat(parts, "   ")
		bonusLabel.Visible = #parts > 0
	end
	localPlayer:GetAttributeChangedSignal("Resonating"):Connect(refreshBonus)
	localPlayer:GetAttributeChangedSignal("OnPeak"):Connect(refreshBonus)

	local current: Snapshot? = nil

	local function say(message: string)
		Toast.show(message, "bad")
	end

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
		qiText.Text = `Qi {format(s.qi)} / {format(s.cost)}    Breakthrough Pills: {s.pills}`

		local now = os.time()
		if s.maxTier then
			breakButton.Text = "Peak reached"
			breakButton.Active = false
			breakButton.AutoButtonColor = false
		elseif s.ready then
			if now < s.readyAt then
				breakButton.Text = `Recovering {duration(s.readyAt - now)}`
			elseif now < s.restUntil then
				breakButton.Text = `Resting {duration(s.restUntil - now)}`
			else
				breakButton.Text = "Breakthrough!"
			end
			breakButton.Active = true
			breakButton.AutoButtonColor = true
		else
			breakButton.Text = "Breakthrough"
			breakButton.Active = true
			breakButton.AutoButtonColor = true
		end
		breakButton.BackgroundTransparency = if s.ready and not s.maxTier then 0 else 0.5

		local meditating = localPlayer:GetAttribute("Meditating") == true
		meditateButton.Text = if meditating then "Stop meditating (M)" else "Meditate (M)"
		meditateButton.BackgroundColor3 = if meditating
			then Color3.fromRGB(70, 130, 200)
			else Color3.fromRGB(60, 80, 140)
	end

	local function toggleMeditation()
		local meditating = localPlayer:GetAttribute("Meditating") == true
		Remotes.event("SetMeditating"):FireServer(not meditating)
	end

	meditateButton.Activated:Connect(toggleMeditation)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.M then
			toggleMeditation()
		end
	end)

	breakButton.Activated:Connect(function()
		local s = current
		if s and s.ready then
			local now = os.time()
			if now < s.readyAt then
				say(`Your body is still recovering ({duration(s.readyAt - now)}).`)
				return
			elseif now < s.restUntil then
				say(
					`Your body needs rest before the next breakthrough ({duration(s.restUntil - now)}).`
				)
				return
			end
		end
		local started, reason = Remotes.func("AttemptBreakthrough"):InvokeServer()
		if not started and reason then
			say(REASONS[reason] or "You cannot break through right now.")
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
