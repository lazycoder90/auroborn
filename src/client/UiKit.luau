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
local Assets = require(Data:WaitForChild("Assets"))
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
-- Jarak baku (M24): pakai ini, bukan angka tulis tangan, untuk padding dan sela antar-elemen.
UiKit.Space = { xs = 4, sm = 8, md = 12, lg = 16 }

-- Layar sentuh tanpa papan ketik (ponsel/tablet): petunjuk tombol keyboard disembunyikan.
function UiKit.isTouch(): boolean
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

-- Petunjuk tombol keyboard, mis. keyHint("Meditate", "M") = "Meditate (M)"; di layar sentuh hanya namanya.
function UiKit.keyHint(text: string, key: string): string
	return if UiKit.isTouch() then text else `{text} ({key})`
end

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

-- Komponen M24 ---------------------------------------------------------------------------------

-- Dialog konfirmasi yang sedang terbuka (paling banyak satu). Ditutup oleh hide/show/closeAll.
local activeDialog: Instance? = nil
local function closeDialog()
	local dialog = activeDialog
	if dialog == nil then
		return
	end
	activeDialog = nil
	local selected = GuiService.SelectedObject
	if selected and selected:IsDescendantOf(dialog) then
		GuiService.SelectedObject = nil
	end
	dialog:Destroy()
end

-- Ikon dari Data/Assets. Bila gambar belum diunggah (id kosong) memakai teks pengganti, sehingga tata
-- letak sama sebelum dan sesudah unggah. Mengembalikan ImageLabel atau TextLabel berukuran `size`.
function UiKit.icon(
	parent: Instance,
	name: string,
	fallback: string,
	size: number,
	color: Color3,
	props: { [string]: any }?
): GuiObject
	local image = Assets.icon(name)
	local base: { [string]: any } = {
		Name = "Icon",
		Size = UDim2.fromOffset(size, size),
		BackgroundTransparency = 1,
	}
	if props then
		for key, value in props do
			base[key] = value
		end
	end
	if image ~= "" then
		base.Image = image
		base.ImageColor3 = color
		base.ScaleType = Enum.ScaleType.Fit
		return create("ImageLabel", base, parent)
	end
	base.Font = UiKit.Font.black
	base.TextScaled = true
	base.TextColor3 = color
	base.Text = fallback
	local label = create("TextLabel", base, parent)
	create("UITextSizeConstraint", { MaxTextSize = math.max(8, math.floor(size * 0.6)) }, label)
	return label
end

export type ProgressBar = {
	frame: Frame,
	fill: Frame,
	set: (fraction: number, animate: boolean?) -> (),
}

-- Bar progres: jalur + isi. set(f) naik dengan tween, turun langsung (ganti level tidak terlihat "mundur").
function UiKit.progressBar(parent: Instance, props: { [string]: any }, color: Color3): ProgressBar
	local base: { [string]: any } = { BackgroundColor3 = Theme.track, BorderSizePixel = 0 }
	for key, value in props do
		base[key] = value
	end
	local frame = create("Frame", base, parent)
	corner(frame, UiKit.Radius.chip)
	local fill = create("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = color,
		BorderSizePixel = 0,
	}, frame)
	corner(fill, UiKit.Radius.chip)
	sheen(fill, 0.25)
	local function set(fraction: number, animate: boolean?)
		local target = UDim2.fromScale(math.clamp(fraction, 0, 1), 1)
		if animate == false or target.X.Scale < fill.Size.X.Scale then
			fill.Size = target
		else
			TweenService:Create(fill, TweenInfo.new(0.3, Enum.EasingStyle.Quad), { Size = target })
				:Play()
		end
	end
	return { frame = frame, fill = fill, set = set }
end

-- Denyut singkat (membesar lalu kembali): angka mata uang berubah, hadiah siap, dsb.
function UiKit.pop(target: GuiObject)
	local scale = target:FindFirstChild("PopPulse")
	if not (scale and scale:IsA("UIScale")) then
		scale = create("UIScale", { Name = "PopPulse", Scale = 1 }, target)
	end
	local pulse = scale :: UIScale
	pulse.Scale = 1.18
	TweenService:Create(
		pulse,
		TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Scale = 1 }
	):Play()
end

-- Lencana angka di pojok kanan atas (hadiah siap klaim, dsb.). count <= 0 menyembunyikannya.
function UiKit.setBadge(target: GuiObject, count: number)
	local badge = target:FindFirstChild("Badge")
	if count <= 0 then
		if badge and badge:IsA("GuiObject") then
			badge.Visible = false
		end
		return
	end
	if not (badge and badge:IsA("TextLabel")) then
		badge = create("TextLabel", {
			Name = "Badge",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, 5, 0, -5),
			Size = UDim2.fromOffset(20, 20),
			BackgroundColor3 = Theme.danger,
			Font = UiKit.Font.title,
			TextSize = 11,
			TextColor3 = Theme.text,
			ZIndex = target.ZIndex + 3,
		}, target)
		corner(badge :: Instance, UiKit.Radius.chip)
		stroke(badge :: Instance, Theme.bg, 0, 2)
	end
	local label = badge :: TextLabel
	local text = if count > 9 then "9+" else tostring(count)
	if not label.Visible or label.Text ~= text then
		label.Text = text
		label.Visible = true
		UiKit.pop(label)
	end
end

-- Tombol aksi HUD (Meditate, Harvest, Fly): ikon + teks, lebar mengikuti isi, umpan balik tekan + suara.
function UiKit.actionButton(
	parent: Instance,
	name: string,
	iconName: string,
	text: string,
	color: Color3,
	order: number,
	height: number
): (TextButton, TextLabel)
	local b = create("TextButton", {
		Name = name,
		LayoutOrder = order,
		Size = UDim2.fromOffset(0, height),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = color,
		Text = "",
	}, parent)
	corner(b, UiKit.Radius.card)
	sheen(b, 0.2)
	stroke(b, Theme.stroke, 0.7, 1.5)
	create("UIPadding", {
		PaddingLeft = UDim.new(0, UiKit.Space.md),
		PaddingRight = UDim.new(0, UiKit.Space.md),
	}, b)
	create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, UiKit.Space.sm),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, b)
	if Assets.icon(iconName) ~= "" then
		UiKit.icon(b, iconName, "", height - 22, Theme.text, { LayoutOrder = 1 })
	end
	local label = create("TextLabel", {
		Name = "Label",
		LayoutOrder = 2,
		Size = UDim2.fromOffset(0, height),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		Font = UiKit.Font.title,
		TextSize = 14,
		TextColor3 = Theme.text,
		Text = text,
	}, b)
	pressFeedback(b)
	return b, label
end

-- Dialog konfirmasi modal untuk aksi yang tidak bisa dibatalkan (jual semua, makan semua).
function UiKit.confirm(
	gui: ScreenGui,
	title: string,
	message: string,
	confirmText: string,
	onConfirm: () -> ()
)
	closeDialog()
	local shade = create("TextButton", {
		Selectable = false,
		Name = "ConfirmDialog",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.45,
		AutoButtonColor = false,
		Text = "",
		ZIndex = 40,
	}, gui)
	local box = create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.fromOffset(360, 170),
		BackgroundColor3 = Theme.bg,
		BorderSizePixel = 0,
		ZIndex = 41,
	}, shade)
	corner(box, UiKit.Radius.card)
	stroke(box, Theme.stroke, 0.7, 1)
	create("TextLabel", {
		Position = UDim2.fromOffset(UiKit.Space.lg, UiKit.Space.md),
		Size = UDim2.new(1, -2 * UiKit.Space.lg, 0, 26),
		BackgroundTransparency = 1,
		Font = UiKit.Font.title,
		TextSize = 18,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Theme.text,
		Text = title,
		ZIndex = 42,
	}, box)
	create("TextLabel", {
		Position = UDim2.fromOffset(UiKit.Space.lg, 44),
		Size = UDim2.new(1, -2 * UiKit.Space.lg, 0, 60),
		BackgroundTransparency = 1,
		Font = UiKit.Font.body,
		TextSize = 14,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextColor3 = Theme.muted,
		Text = message,
		ZIndex = 42,
	}, box)
	activeDialog = shade
	local close = closeDialog
	local cancel = UiKit.button(
		box,
		"Cancel",
		UDim2.new(0, UiKit.Space.lg, 1, -52),
		UDim2.new(0.5, -UiKit.Space.lg - UiKit.Space.xs, 0, 38),
		Theme.card,
		true,
		close
	)
	cancel.ZIndex = 42
	local ok = UiKit.button(
		box,
		confirmText,
		UDim2.new(0.5, UiKit.Space.xs, 1, -52),
		UDim2.new(0.5, -UiKit.Space.lg - UiKit.Space.xs, 0, 38),
		Theme.danger,
		true,
		function()
			close()
			onConfirm()
		end
	)
	ok.ZIndex = 42
	if UserInputService:GetLastInputType().Name:sub(1, 7) == "Gamepad" then
		GuiService.SelectedObject = cancel
	end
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
	closeDialog() -- dialog konfirmasi tidak boleh tertinggal tanpa panelnya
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
	closeDialog()
	GuiService.SelectedObject = nil
end

-- Menampilkan satu panel (menutup panel lain) dengan animasi muncul singkat.
function UiKit.show(frame: Frame)
	closeDialog()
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
function UiKit.chip(
	parent: Instance,
	icon: string,
	color: Color3,
	position: UDim2,
	iconName: string?
): TextLabel
	local chip = create("Frame", {
		Position = position,
		Size = UDim2.fromOffset(170, 34),
		BackgroundColor3 = Theme.bg,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
	}, parent)
	corner(chip, UiKit.Radius.chip)
	stroke(chip)
	UiKit.icon(chip, iconName or "stone", icon, 22, color, {
		Position = UDim2.fromOffset(9, 6),
		ZIndex = 2,
	})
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

-- Kisi menu di tepi kanan (dibuat sekali per ScreenGui, M24): dua kolom tombol berikon, tanpa celah
-- bila ada yang disembunyikan (UIGridLayout melewati tombol tak tampak).
local MENU_ICONS: { [string]: string } = {
	Bag = "bag",
	Quests = "quests",
	Store = "store",
	Ranking = "ranking",
	Realm = "realm",
	Season = "season",
	Elder = "elder",
	Train = "train",
	Album = "album",
	Settings = "settings",
}

local function menuColumn(gui: ScreenGui): Frame
	local existing = gui:FindFirstChild("MenuColumn")
	if existing and existing:IsA("Frame") then
		return existing
	end
	menuGui = gui
	local cell = UiScaleMath.MenuButtonSize
	local column = create("Frame", {
		Name = "MenuColumn",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -UiScaleMath.Hud.margin, 0.5, 0),
		Size = UDim2.fromOffset(UiScaleMath.menuWidth(), 0),
		BackgroundTransparency = 1,
		ZIndex = 4,
	}, gui)
	create("UIGridLayout", {
		CellSize = UDim2.fromOffset(cell, cell),
		CellPadding = UDim2.fromOffset(UiScaleMath.MenuGap, UiScaleMath.MenuGap),
		FillDirectionMaxCells = UiScaleMath.MenuColumns,
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
	}, column)
	-- Layar pendek (ponsel landscape): kisi mengecil agar semua tombol menu tetap terlihat.
	local fit = create("UIScale", { Name = "FitScale" }, column)
	local function refit()
		local responsive = gui:FindFirstChild("ResponsiveScale")
		local outer = if responsive and responsive:IsA("UIScale") then responsive.Scale else 1
		local count = 0
		for _, child in column:GetChildren() do
			if child:IsA("GuiButton") and child.Visible then
				count += 1
			end
		end
		column.Size = UDim2.fromOffset(UiScaleMath.menuWidth(), UiScaleMath.menuHeight(count))
		fit.Scale =
			UiScaleMath.menuFit(UiScaleMath.menuAvailable(gui.AbsoluteSize.Y / outer), count)
	end
	column.ChildAdded:Connect(function(child)
		if child:IsA("GuiButton") then
			child:GetPropertyChangedSignal("Visible"):Connect(refit)
		end
		refit()
	end)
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

-- Tombol menu: ikon (atau nama panel bila ikon belum diunggah), nama kecil, petunjuk tombol (bukan di
-- layar sentuh), pita warna. Pemanggil menyambung Activated; lencana lewat UiKit.setBadge.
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
		BackgroundColor3 = Theme.card,
		BackgroundTransparency = 0.1,
		Text = "",
		ZIndex = 4,
	}, menuColumn(gui))
	corner(b, 16)
	stroke(b)
	sheen(b, 0.12)
	local band = create("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -4),
		Size = UDim2.new(1, -20, 0, 3),
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		ZIndex = 5,
	}, b)
	corner(band, UiKit.Radius.chip)
	local iconName = MENU_ICONS[name]
	local hasIcon = iconName ~= nil and Assets.icon(iconName) ~= ""
	if hasIcon then
		UiKit.icon(b, iconName, "", 28, color, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 6),
			ZIndex = 5,
		})
	end
	create("TextLabel", {
		Position = if hasIcon then UDim2.fromOffset(2, 35) else UDim2.fromOffset(2, 12),
		Size = if hasIcon then UDim2.new(1, -4, 0, 14) else UDim2.new(1, -4, 0, 30),
		BackgroundTransparency = 1,
		Font = UiKit.Font.title,
		TextSize = if hasIcon then 10 else 12,
		TextWrapped = true,
		TextColor3 = Theme.text,
		Text = name,
		ZIndex = 5,
	}, b)
	if not UiKit.isTouch() then
		create("TextLabel", {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -5, 0, 3),
			Size = UDim2.fromOffset(14, 12),
			BackgroundTransparency = 1,
			Font = UiKit.Font.small,
			TextSize = 10,
			TextXAlignment = Enum.TextXAlignment.Right,
			TextColor3 = Theme.muted,
			Text = key,
			ZIndex = 5,
		}, b)
	end
	pressFeedback(b)
	return b
end

function UiKit.rarityColor(herbId: string): Color3
	return Color3.fromHex(Rarities.get(Herbs.get(herbId).rarity).color)
end

return UiKit
