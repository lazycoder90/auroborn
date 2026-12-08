--!strict
-- Toast terpadu (M15): satu antrean notifikasi di tengah atas untuk semua sistem (kebun, HUD, Realm, Season).
-- Menggantikan empat label terpisah yang saling menimpa. Maks 3 toast tampak; pesan yang sama dalam 1 detik
-- digabung menjadi "xN"; tween masuk/keluar singkat.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local UiKit = require(script.Parent.UiKit)
local UiScaleMath =
	require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("UiScaleMath"))
local Theme = UiKit.Theme
local UiScale = require(script.Parent.UiScale)

local Toast = {}

export type Kind = "info" | "good" | "bad"

-- Dibaca saat toast dibuat (bukan saat modul dimuat) agar palet buta warna dari UiKit.applyPalette berlaku.
local function colorOf(kind: string?): Color3
	if kind == "good" then
		return Theme.successText
	elseif kind == "bad" then
		return Theme.dangerText
	end
	return Theme.gold
end

local HOLD_SECONDS = 3.2
local MERGE_SECONDS = 1
local MAX_VISIBLE = 3

type Entry = { label: TextLabel, text: string, count: number, shownAt: number, token: number }

local container: Frame? = nil
local entries: { Entry } = {}
local tokenCounter = 0

local function fadeOut(entry: Entry)
	local tween = TweenService:Create(
		entry.label,
		TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ TextTransparency = 1, TextStrokeTransparency = 1 }
	)
	tween.Completed:Once(function()
		entry.label:Destroy()
	end)
	tween:Play()
end

local function remove(entry: Entry)
	local index = table.find(entries, entry)
	if index then
		table.remove(entries, index)
	end
	fadeOut(entry)
end

local function schedule(entry: Entry)
	tokenCounter += 1
	local token = tokenCounter
	entry.token = token
	task.delay(HOLD_SECONDS, function()
		if entry.token == token and table.find(entries, entry) then
			remove(entry)
		end
	end)
end

-- Menampilkan pesan. kind: "info" (default), "good", "bad".
function Toast.show(text: string, kind: Kind?)
	local parent = container
	if parent == nil then
		return
	end
	local now = os.clock()
	local last = entries[#entries]
	if last and last.text == text and now - last.shownAt <= MERGE_SECONDS then
		last.count += 1
		last.label.Text = `{text}  x{last.count}`
		last.shownAt = now
		schedule(last)
		return
	end
	while #entries >= MAX_VISIBLE do
		remove(entries[1])
	end
	local label = UiKit.create("TextLabel", {
		Size = UDim2.new(1, 0, 0, 26),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		TextSize = 17,
		TextColor3 = colorOf(kind),
		TextStrokeTransparency = 1,
		TextTransparency = 1,
		Text = text,
		LayoutOrder = tokenCounter,
		ZIndex = 20,
	}, parent)
	TweenService:Create(
		label,
		TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ TextTransparency = 0, TextStrokeTransparency = 0.4 }
	):Play()
	local entry: Entry = { label = label, text = text, count = 1, shownAt = now, token = 0 }
	table.insert(entries, entry)
	schedule(entry)
end

-- Pembungkus kompatibel dengan `say(message, good)` lama: good == false -> merah.
function Toast.say(text: string, good: boolean?)
	Toast.show(text, if good == false then "bad" else "info")
end

function Toast.start()
	if container then
		return
	end
	local gui = UiKit.create(
		"ScreenGui",
		{ Name = "ToastGui", ResetOnSpawn = false, DisplayOrder = 30 },
		Players.LocalPlayer:WaitForChild("PlayerGui")
	)
	UiScale.attach(gui)
	local frame = UiKit.create("Frame", {
		Name = "Toasts",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, UiScaleMath.toastY()), -- atas tengah, di bawah garis kartu (M24)
		Size = UDim2.fromOffset(UiScaleMath.Hud.toastWidth, UiScaleMath.Hud.toastHeight),
		BackgroundTransparency = 1,
	}, gui)
	UiKit.create("UIListLayout", {
		Padding = UDim.new(0, 2),
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
	}, frame)
	container = frame
end

return Toast
