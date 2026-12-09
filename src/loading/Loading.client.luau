--!strict
-- Layar muat (M19): berjalan di ReplicatedFirst, menutup layar sampai Main.client menandai siap
-- (atribut "AuroReady" pada ReplicatedFirst) atau waktu habis.

local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

ReplicatedFirst:RemoveDefaultLoadingScreen()
if not game:IsLoaded() then
	game.Loaded:Wait()
end

local Data =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Data"):WaitForChild("Loading"))
local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end
local C = {
	bg = rgb(Data.Colors.bg),
	text = rgb(Data.Colors.text),
	muted = rgb(Data.Colors.muted),
	bar = rgb(Data.Colors.bar),
	track = rgb(Data.Colors.track),
}

local gui = Instance.new("ScreenGui")
gui.Name = "LoadingScreen"
gui.IgnoreGuiInset = true
gui.DisplayOrder = 1000
gui.ResetOnSpawn = false
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

local function make<T>(class: string, props: { [string]: any }, parent: Instance): T
	local inst = Instance.new(class)
	for k, v in props do
		(inst :: any)[k] = v
	end
	inst.Parent = parent
	return inst :: any
end

local bg: Frame = make(
	"Frame",
	{ Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.bg, BorderSizePixel = 0 },
	gui
)
make("TextLabel", {
	Position = UDim2.fromScale(0.5, 0.38),
	AnchorPoint = Vector2.new(0.5, 0.5),
	Size = UDim2.new(1, -32, 0, 80), -- lebar ikut layar: muat di ponsel (M24)
	TextScaled = true,
	BackgroundTransparency = 1,
	Text = Data.Title,
	TextColor3 = C.text,
	TextSize = 64,
	Font = Enum.Font.GothamBold,
}, bg)
make("TextLabel", {
	Position = UDim2.fromScale(0.5, 0.48),
	AnchorPoint = Vector2.new(0.5, 0.5),
	Size = UDim2.new(1, -32, 0, 30), -- lebar ikut layar: muat di ponsel (M24)
	TextScaled = true,
	BackgroundTransparency = 1,
	Text = Data.Subtitle,
	TextColor3 = C.muted,
	TextSize = 22,
	Font = Enum.Font.Gotham,
}, bg)
local track: Frame = make("Frame", {
	Position = UDim2.fromScale(0.5, 0.58),
	AnchorPoint = Vector2.new(0.5, 0.5),
	Size = UDim2.fromOffset(320, 8),
	BackgroundColor3 = C.track,
	BorderSizePixel = 0,
}, bg)
local bar: Frame = make(
	"Frame",
	{ Size = UDim2.fromScale(0.3, 1), BackgroundColor3 = C.bar, BorderSizePixel = 0 },
	track
)
local tip: TextLabel = make("TextLabel", {
	Position = UDim2.fromScale(0.5, 0.88),
	AnchorPoint = Vector2.new(0.5, 0.5),
	Size = UDim2.new(1, -32, 0, 30), -- lebar ikut layar: muat di ponsel (M24)
	TextScaled = true,
	BackgroundTransparency = 1,
	Text = Data.Tips[1] or "",
	TextColor3 = C.muted,
	TextSize = 20,
	Font = Enum.Font.Gotham,
}, bg)

-- Teks berskala dibatasi ukuran rancangannya (M24): mengecil di layar sempit, tidak membesar melebihi itu.
for _, child in bg:GetChildren() do
	if child:IsA("TextLabel") and child.TextScaled then
		make("UITextSizeConstraint", { MaxTextSize = child.TextSize, MinTextSize = 10 }, child)
	end
end

-- Bilah bergerak bolak-balik (tidak tahu persen sebenarnya).
local sweep = TweenService:Create(
	bar,
	TweenInfo.new(1.1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
	{ Position = UDim2.fromScale(0.7, 0) }
)
sweep:Play()

local startedAt = os.clock()
local tipIndex = 1
task.spawn(function()
	while gui.Parent and #Data.Tips > 1 do
		task.wait(Data.TipSeconds)
		tipIndex = tipIndex % #Data.Tips + 1
		tip.Text = Data.Tips[tipIndex]
	end
end)

while
	not ReplicatedFirst:GetAttribute("AuroReady")
	and os.clock() - startedAt < Data.TimeoutSeconds
do
	task.wait(0.1)
end
local remaining = Data.MinSeconds - (os.clock() - startedAt)
if remaining > 0 then
	task.wait(remaining)
end

sweep:Cancel()
local fade = TweenInfo.new(Data.FadeSeconds)
TweenService:Create(bg, fade, { BackgroundTransparency = 1 }):Play()
for _, d in bg:GetDescendants() do
	if d:IsA("TextLabel") then
		TweenService:Create(d, fade, { TextTransparency = 1 }):Play()
	elseif d:IsA("Frame") then
		TweenService:Create(d, fade, { BackgroundTransparency = 1 }):Play()
	end
end
task.wait(Data.FadeSeconds + 0.1)
gui:Destroy()
