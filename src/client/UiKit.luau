--!strict
-- Sistem desain UI bersama (M16): tema (palet gelap kaca, radius, font), pembuat instance, panel
-- dengan kepala + daftar gulir, baris, label, tombol (gradien, tekan mengecil, suara klik), kolom
-- menu ikon di kanan layar, chip. Semua warna UI diambil dari UiKit.Theme: modul panel tidak
-- menulis Color3.fromRGB sendiri (dijaga tes). Warna semantik data (kelangkaan, tingkat) tetap dari data.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Data = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Data")
local Herbs = require(Data:WaitForChild("Herbs"))
local Rarities = require(Data:WaitForChild("Rarities"))
local UiScaleMath = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UiScaleMath"))
local Sfx = require(script.Parent.Sfx)

local UiKit = {}

-- Tema ---------------------------------------------------------------------------------------
UiKit.Theme = {
	bg = Color3.fromRGB(14, 16, 26), -- latar panel/kartu (kaca gelap)
	card = Color3.fromRGB(24, 27, 42), -- kartu di dalam panel, tombol menu
	slot = Color3.fromRGB(30, 33, 50), -- baris daftar, slot hotbar kosong
	track = Color3.fromRGB(40, 44, 64), -- jalur bar progres
	stroke = Color3.fromRGB(255, 255, 255), -- garis tepi (dipakai dengan transparansi 0,85)
	text = Color3.fromRGB(244, 241, 255),
	muted = Color3.fromRGB(170, 172, 196),
	primary = Color3.fromRGB(86, 124, 230), -- aksi utama (Bag, Meditate, Select)
	primaryActive = Color3.fromRGB(110, 160, 255), -- keadaan aktif (sedang meditasi, bar Qi)
	success = Color3.fromRGB(72, 170, 110), -- panen, klaim, makan
	successText = Color3.fromRGB(170, 240, 190),
	warn = Color3.fromRGB(214, 150, 54), -- jual, beli, toko
	warnText = Color3.fromRGB(255, 190, 110),
	gold = Color3.fromRGB(255, 208, 110), -- Spirit Stone, King, hadiah
	danger = Color3.fromRGB(200, 70, 90), -- kick, batal, Elder
	dangerText = Color3.fromRGB(255, 140, 150),
	accent = Color3.fromRGB(132, 96, 220), -- kultivasi, terobosan, misi
	accentText = Color3.fromRGB(200, 180, 255),
	info = Color3.fromRGB(70, 160, 200), -- Realm, fenomena
	infoText = Color3.fromRGB(160, 225, 255),
}
-- Palet buta warna (M19, Okabe-Ito): hijau/merah/oranye dipisah lewat tingkat biru-hijau, vermilion, dan kuning. Mengubah Theme di
-- tempat; berlaku untuk elemen yang dibuat sesudahnya (karena itu dipanggil sebelum UI dibangun, lihat Main.client).
local COLORBLIND_PALETTE: { [string]: Color3 } = {
	success = Color3.fromRGB(0, 140, 110),
	successText = Color3.fromRGB(120, 230, 200),
	warn = Color3.fromRGB(215, 190, 50),
	warnText = Color3.fromRGB(245, 230, 120),
	danger = Color3.fromRGB(213, 94, 0),
	dangerText = Color3.fromRGB(255, 170, 100),
}
local STANDARD_PALETTE: { [string]: Color3 } = {}
for key in COLORBLIND_PALETTE do
	STANDARD_PALETTE[key] = (UiKit.Theme :: any)[key]
end

function UiKit.applyPalette(colorblind: boolean)
	local palette: { [string]: Color3 } = if colorblind
		then COLORBLIND_PALETTE
		else STANDARD_PALETTE
	for key, color in pairs(palette) do
		(UiKit.Theme :: any)[key] = color
	end
end

UiKit.Radius = { card = 14, button = 10, row = 10, chip = 999 }
UiKit.Font = {
	title = Enum.Font.GothamBold,
	body = Enum.Font.GothamMedium,
	small = Enum.Font.Gotham,
	black = Enum.Font.GothamBlack,
}
UiKit.StrokeTransparency = 0.85

-- Alias lama (M3-M15) agar modul yang belum dirombak tetap jalan.
UiKit.PANEL_BG = UiKit.Theme.bg
UiKit.PANEL_STROKE = UiKit.Theme.accent
UiKit.TEXT = UiKit.Theme.text
UiKit.MUTED = UiKit.Theme.muted

local Theme = UiKit.Theme

-- Semua panel yang dibuat lewat panelFrame: hanya satu yang tampak pada satu waktu; Escape menutup semua (M15).
local panels: { Frame } = {}
local menuGui: ScreenGui? = nil -- ScreenGui pemilik kolom menu (untuk fokus gamepad)

function UiKit.create(className: string, props: { [string]: any }, parent: Instance?): any
	local instance = Instance.new(className)
	for key, value in props do
		(instance :: any)[key] = value
	end
	instance.Parent = parent
	return instance
end

local create = UiKit.create

local function corner(parent: Instance, radius: number)
	create("UICorner", { CornerRadius = UDim.new(0, radius) }, parent)
end

local function stroke(parent: Instance, color: Color3?, transparency: number?, thickness: number?)
	return create("UIStroke", {
		Color = color or Theme.stroke,
		Transparency = transparency or UiKit.StrokeTransparency,
		Thickness = thickness or 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, parent)
end

-- Gradien vertikal halus (atas sedikit lebih terang) untuk tombol dan kepala panel.
local function sheen(parent: Instance, strength: number)
	create("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(
			Color3.new(1, 1, 1),
			Color3.new(1 - strength, 1 - strength, 1 - strength)
		),
	}, parent)
end

-- Tekan: mengecil singkat; lepas: kembali. Dipakai tombol dan tombol menu.
local function pressFeedback(button: GuiButton)
	local scale = create("UIScale", { Name = "PressScale", Scale = 1 }, button)
	local function to(value: number)
		TweenService:Create(scale, TweenInfo.new(0.08, Enum.EasingStyle.Quad), { Scale = value })
			:Play()
	end
	button.MouseButton1Down:Connect(function()
		to(0.95)
	end)
	button.MouseButton1Up:Connect(function()
		to(1)
	end)
	button.MouseLeave:Connect(function()
		to(1)
	end)
	button.Activated:Connect(function()
		Sfx.play("click")
	end)
end

-- Panel ----------------------------------------------------------------------------------------

local function usingGamepad(): boolean
	local last = UserInputService:GetLastInputType()
	return last.Name:sub(1, 7) == "Gamepad"
end

-- Fokus gamepad (M19): pilih tombol pertama yang bisa ditekan di dalam kontainer agar D-pad/stik langsung bekerja.
local function focusFirst(container: Instance)
	if not usingGamepad() then
		return
	end
	for _, d in container:GetDescendants() do
		if d:IsA("TextButton") and d.Active and d.Visible and d.Selectable then
			GuiService.SelectedObject = d
			return
		end
	end
end

function UiKit.hide(frame: Frame)
	frame.Visible = false
	local selected = GuiService.SelectedObject
	if selected and selected:IsDescendantOf(frame) then
		GuiService.SelectedObject = nil
	end
end

function UiKit.closeAll()
	for _, panel in panels do
		panel.Visible = false
	end
	GuiService.SelectedObject = nil
end

-- Menampilkan satu panel (menutup panel lain) dengan animasi muncul singkat.
function UiKit.show(frame: Frame)
	for _, panel in panels do
		if panel ~= frame then
			panel.Visible = false
		end
	end
	local pop = frame:FindFirstChild("PopScale")
	if pop and pop:IsA("UIScale") then
		pop.Scale = 0.92
		TweenService:Create(
			pop,
			TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Scale = 1 }
		):Play()
	end
	frame.Visible = true
	task.defer(focusFirst, frame) -- sesudah pemanggil selesai membangun isi panel
end

-- Membalik keadaan panel; mengembalikan true bila panel kini tampak (pemanggil membangun isinya).
function UiKit.toggle(frame: Frame): boolean
	if frame.Visible then
		UiKit.hide(frame)
		return false
	end
	UiKit.show(frame)
	return true
end

-- Escape / tombol B gamepad / menu Roblox menutup semua panel. Panggil sekali setelah semua UI dibuat.
function UiKit.start()
	UserInputService.InputBegan:Connect(function(input, _processed)
		if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB then
			UiKit.closeAll()
		elseif input.KeyCode == Enum.KeyCode.ButtonY and usingGamepad() then
			-- Y: pindahkan fokus ke kolom menu kanan (membuka panel lewat A).
			local gui = menuGui
			local column = gui and gui:FindFirstChild("MenuColumn")
			if column then
				focusFirst(column)
			end
		end
	end)
	GuiService.MenuOpened:Connect(UiKit.closeAll)
end

-- Kartu kaca gelap (HUD, pelacak, statistik): latar + sudut + garis tepi.
function UiKit.card(parent: Instance, props: { [string]: any }): Frame
	local base = {
		BackgroundColor3 = Theme.bg,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
	}
	for key, value in props do
		base[key] = value
	end
	local frame = create("Frame", base, parent)
	corner(frame, UiKit.Radius.card)
	stroke(frame)
	return frame
end

function UiKit.panelFrame(
	gui: ScreenGui,
	name: string,
	size: Vector2,
	title: string
): (Frame, ScrollingFrame, TextLabel, TextLabel)
	local frame = create("Frame", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundColor3 = Theme.bg,
		BackgroundTransparency = 0.04,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 5,
	}, gui)
	corner(frame, UiKit.Radius.card)
	stroke(frame, Theme.stroke, 0.8, 1)
	create("UIScale", { Name = "PopScale", Scale = 1 }, frame)
	-- Bayangan: kotak gelap bergeser di belakang panel.
	local shadow = create("Frame", {
		Name = "Shadow",
		Position = UDim2.fromOffset(0, 6),
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.55,
		BorderSizePixel = 0,
		ZIndex = 4,
	}, frame)
	corner(shadow, UiKit.Radius.card)
	table.insert(panels, frame)

	-- Kepala panel: pita gradien aksen.
	local header = create("Frame", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, 58),
		BackgroundColor3 = Theme.accent,
		BackgroundTransparency = 0.75,
		BorderSizePixel = 0,
		ZIndex = 6,
	}, frame)
	corner(header, UiKit.Radius.card)
	create("UIGradient", {
		Rotation = 0,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(1, 0.9),
		}),
	}, header)

	local titleLabel = create("TextLabel", {
		Position = UDim2.fromOffset(18, 10),
		Size = UDim2.new(1, -90, 0, 26),
		BackgroundTransparency = 1,
		Font = UiKit.Font.title,
		TextSize = 20,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Theme.text,
		Text = title,
		ZIndex = 7,
	}, frame)
	local subtitle = create("TextLabel", {
		Position = UDim2.fromOffset(18, 36),
		Size = UDim2.new(1, -90, 0, 18),
		BackgroundTransparency = 1,
		Font = UiKit.Font.small,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Theme.muted,
		Text = "",
		ZIndex = 7,
	}, frame)
	local close = create("TextButton", {
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 12),
		Size = UDim2.fromOffset(32, 32),
		BackgroundColor3 = Theme.card,
		Font = UiKit.Font.title,
		TextSize = 16,
		TextColor3 = Theme.text,
		Text = "✕",
		ZIndex = 7,
	}, frame)
	corner(close, UiKit.Radius.chip)
	stroke(close)
	pressFeedback(close)
	close.Activated:Connect(function()
		UiKit.hide(frame)
	end)

	local list = create("ScrollingFrame", {
		Position = UDim2.fromOffset(12, 64),
		Size = UDim2.new(1, -24, 1, -76),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = Theme.muted,
		CanvasSize = UDim2.fromOffset(0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ZIndex = 6,
	}, frame)
	create(
		"UIListLayout",
		{ Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder },
		list
	)
	return frame, list, titleLabel, subtitle
end

function UiKit.clearList(list: ScrollingFrame)
	for _, child in list:GetChildren() do
		if not child:IsA("UIListLayout") then
			child:Destroy()
		end
	end
end

function UiKit.sectionHeader(list: ScrollingFrame, text: string, order: number)
	create("TextLabel", {
		Size = UDim2.new(1, -8, 0, 24),
		BackgroundTransparency = 1,
		Font = UiKit.Font.title,
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Theme.accentText,
		Text = string.upper(text),
		LayoutOrder = order,
		ZIndex = 7,
	}, list)
end

function UiKit.row(list: ScrollingFrame, order: number, accent: Color3): Frame
	local frame = create("Frame", {
		Size = UDim2.new(1, -8, 0, 46),
		BackgroundColor3 = Theme.slot,
		BorderSizePixel = 0,
		LayoutOrder = order,
		ZIndex = 7,
	}, list)
	corner(frame, UiKit.Radius.row)
	stroke(frame)
	local bar = create("Frame", {
		Size = UDim2.new(0, 4, 1, -12),
		Position = UDim2.fromOffset(6, 6),
		BackgroundColor3 = accent,
		BorderSizePixel = 0,
		ZIndex = 8,
	}, frame)
	corner(bar, UiKit.Radius.chip)
	-- Sorot saat kursor di atasnya.
	frame.MouseEnter:Connect(function()
		frame.BackgroundColor3 = Theme.track
	end)
	frame.MouseLeave:Connect(function()
		frame.BackgroundColor3 = Theme.slot
	end)
	return frame
end

function UiKit.label(
	parent: Instance,
	text: string,
	position: UDim2,
	size: UDim2,
	textSize: number,
	color: Color3,
	bold: boolean?
): TextLabel
	return create("TextLabel", {
		Position = position,
		Size = size,
		BackgroundTransparency = 1,
		Font = if bold then UiKit.Font.title else UiKit.Font.body,
		TextSize = textSize,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = color,
		Text = text,
		ZIndex = 8,
	}, parent)
end

function UiKit.button(
	parent: Instance,
	text: string,
	position: UDim2,
	size: UDim2,
	color: Color3,
	enabled: boolean,
	onClick: () -> ()
): TextButton
	local b = create("TextButton", {
		Position = position,
		Size = size,
		BackgroundColor3 = color,
		BackgroundTransparency = if enabled then 0 else 0.6,
		AutoButtonColor = enabled,
		Active = enabled,
		Font = UiKit.Font.title,
		TextSize = 13,
		TextColor3 = Theme.text,
		Text = text,
		ZIndex = 9,
	}, parent)
	corner(b, UiKit.Radius.button)
	sheen(b, 0.18)
	stroke(b, Theme.stroke, 0.75)
	if enabled then
		pressFeedback(b)
		b.Activated:Connect(onClick)
	end
	return b
end

-- Chip bulat (ikon teks + nilai), mis. Spirit Stone di kiri atas.
function UiKit.chip(parent: Instance, icon: string, color: Color3, position: UDim2): TextLabel
	local chip = create("Frame", {
		Position = position,
		Size = UDim2.fromOffset(170, 34),
		BackgroundColor3 = Theme.bg,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
	}, parent)
	corner(chip, UiKit.Radius.chip)
	stroke(chip)
	create("TextLabel", {
		Position = UDim2.fromOffset(10, 0),
		Size = UDim2.fromOffset(22, 34),
		BackgroundTransparency = 1,
		Font = UiKit.Font.black,
		TextSize = 16,
		TextColor3 = color,
		Text = icon,
		ZIndex = 2,
	}, chip)
	return create("TextLabel", {
		Position = UDim2.fromOffset(36, 0),
		Size = UDim2.new(1, -46, 1, 0),
		BackgroundTransparency = 1,
		Font = UiKit.Font.title,
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Theme.text,
		Text = "",
		ZIndex = 2,
	}, chip)
end

-- Kolom menu di tepi kanan (dibuat sekali per ScreenGui): tombol panel bertumpuk, tanpa celah
-- bila ada yang disembunyikan (UIListLayout).
local function menuColumn(gui: ScreenGui): Frame
	local existing = gui:FindFirstChild("MenuColumn")
	if existing and existing:IsA("Frame") then
		return existing
	end
	menuGui = gui
	local column = create("Frame", {
		Name = "MenuColumn",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(64, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		ZIndex = 4,
	}, gui)
	create("UIListLayout", {
		Padding = UDim.new(0, UiScaleMath.MenuGap),
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
	}, column)
	-- Layar pendek (ponsel landscape): kolom mengecil agar semua tombol menu tetap terlihat.
	local fit = create("UIScale", { Name = "FitScale" }, column)
	local function refit()
		local responsive = gui:FindFirstChild("ResponsiveScale")
		local outer = if responsive and responsive:IsA("UIScale") then responsive.Scale else 1
		local count = 0
		for _, child in column:GetChildren() do
			if child:IsA("GuiButton") then
				count += 1
			end
		end
		fit.Scale = UiScaleMath.menuFit(gui.AbsoluteSize.Y / outer, count)
	end
	column.ChildAdded:Connect(refit)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(refit)
	local function watchScale(child: Instance)
		if child.Name == "ResponsiveScale" and child:IsA("UIScale") then
			child:GetPropertyChangedSignal("Scale"):Connect(refit)
			refit()
		end
	end
	gui.ChildAdded:Connect(watchScale)
	for _, child in gui:GetChildren() do
		watchScale(child)
	end
	return column
end

-- Tombol menu 60x60: nama panel, petunjuk tombol, pita warna. Pemanggil menyambung Activated.
function UiKit.menuButton(
	gui: ScreenGui,
	name: string,
	key: string,
	order: number,
	color: Color3
): TextButton
	local b = create("TextButton", {
		Name = name,
		LayoutOrder = order,
		Size = UDim2.fromOffset(60, 60),
		BackgroundColor3 = Theme.card,
		BackgroundTransparency = 0.1,
		Text = "",
		ZIndex = 4,
	}, menuColumn(gui))
	corner(b, 16)
	stroke(b)
	sheen(b, 0.12)
	local band = create("Frame", {
		Position = UDim2.fromOffset(8, 7),
		Size = UDim2.new(1, -16, 0, 4),
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		ZIndex = 5,
	}, b)
	corner(band, UiKit.Radius.chip)
	create("TextLabel", {
		Position = UDim2.fromOffset(2, 14),
		Size = UDim2.new(1, -4, 0, 30),
		BackgroundTransparency = 1,
		Font = UiKit.Font.title,
		TextSize = 12,
		TextWrapped = true,
		TextColor3 = Theme.text,
		Text = name,
		ZIndex = 5,
	}, b)
	create("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -5),
		Size = UDim2.fromOffset(40, 12),
		BackgroundTransparency = 1,
		Font = UiKit.Font.small,
		TextSize = 10,
		TextColor3 = Theme.muted,
		Text = key,
		ZIndex = 5,
	}, b)
	pressFeedback(b)
	return b
end

function UiKit.rarityColor(herbId: string): Color3
	return Color3.fromHex(Rarities.get(Herbs.get(herbId).rarity).color)
end

return UiKit
