--!strict
-- Komponen UI bersama untuk panel kebun/toko/tungku: pembuat instance, panel dengan daftar gulir, baris, label, tombol.
-- UI sederhana untuk M3-M4; dirapikan di M9.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Data = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Data")
local Herbs = require(Data:WaitForChild("Herbs"))
local Rarities = require(Data:WaitForChild("Rarities"))

local UiKit = {}

UiKit.PANEL_BG = Color3.fromRGB(18, 18, 30)
UiKit.PANEL_STROKE = Color3.fromRGB(120, 110, 180)
UiKit.TEXT = Color3.fromRGB(240, 235, 255)
UiKit.MUTED = Color3.fromRGB(180, 178, 205)

function UiKit.create(className: string, props: { [string]: any }, parent: Instance?): any
	local instance = Instance.new(className)
	for key, value in props do
		(instance :: any)[key] = value
	end
	instance.Parent = parent
	return instance
end

function UiKit.panelFrame(
	gui: ScreenGui,
	name: string,
	size: Vector2,
	title: string
): (Frame, ScrollingFrame, TextLabel, TextLabel)
	local frame = UiKit.create("Frame", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundColor3 = UiKit.PANEL_BG,
		BackgroundTransparency = 0.05,
		Visible = false,
		ZIndex = 5,
	}, gui)
	UiKit.create("UICorner", { CornerRadius = UDim.new(0, 12) }, frame)
	UiKit.create("UIStroke", { Color = UiKit.PANEL_STROKE, Thickness = 1.5 }, frame)

	local titleLabel = UiKit.create("TextLabel", {
		Position = UDim2.fromOffset(16, 10),
		Size = UDim2.new(1, -90, 0, 26),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 20,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = UiKit.TEXT,
		Text = title,
		ZIndex = 6,
	}, frame)
	local subtitle = UiKit.create("TextLabel", {
		Position = UDim2.fromOffset(16, 38),
		Size = UDim2.new(1, -32, 0, 18),
		BackgroundTransparency = 1,
		Font = Enum.Font.Gotham,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = UiKit.MUTED,
		Text = "",
		ZIndex = 6,
	}, frame)
	local close = UiKit.create("TextButton", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 10),
		Size = UDim2.fromOffset(60, 26),
		BackgroundColor3 = Color3.fromRGB(70, 50, 90),
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		TextColor3 = UiKit.TEXT,
		Text = "Close",
		ZIndex = 6,
	}, frame)
	UiKit.create("UICorner", { CornerRadius = UDim.new(0, 8) }, close)
	close.Activated:Connect(function()
		frame.Visible = false
	end)

	local list = UiKit.create("ScrollingFrame", {
		Position = UDim2.fromOffset(12, 62),
		Size = UDim2.new(1, -24, 1, -74),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 5,
		CanvasSize = UDim2.fromOffset(0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ZIndex = 6,
	}, frame)
	UiKit.create(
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
	UiKit.create("TextLabel", {
		Size = UDim2.new(1, -8, 0, 22),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.fromRGB(190, 170, 255),
		Text = text,
		LayoutOrder = order,
		ZIndex = 7,
	}, list)
end

function UiKit.row(list: ScrollingFrame, order: number, accent: Color3): Frame
	local frame = UiKit.create("Frame", {
		Size = UDim2.new(1, -8, 0, 46),
		BackgroundColor3 = Color3.fromRGB(32, 30, 50),
		LayoutOrder = order,
		ZIndex = 7,
	}, list)
	UiKit.create("UICorner", { CornerRadius = UDim.new(0, 8) }, frame)
	UiKit.create(
		"Frame",
		{ Size = UDim2.new(0, 5, 1, 0), BackgroundColor3 = accent, BorderSizePixel = 0, ZIndex = 8 },
		frame
	)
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
	return UiKit.create("TextLabel", {
		Position = position,
		Size = size,
		BackgroundTransparency = 1,
		Font = if bold then Enum.Font.GothamBold else Enum.Font.Gotham,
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
	local b = UiKit.create("TextButton", {
		Position = position,
		Size = size,
		BackgroundColor3 = color,
		BackgroundTransparency = if enabled then 0 else 0.6,
		AutoButtonColor = enabled,
		Active = enabled,
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		TextColor3 = UiKit.TEXT,
		Text = text,
		ZIndex = 9,
	}, parent)
	UiKit.create("UICorner", { CornerRadius = UDim.new(0, 7) }, b)
	if enabled then
		b.Activated:Connect(onClick)
	end
	return b
end

function UiKit.rarityColor(herbId: string): Color3
	return Color3.fromHex(Rarities.get(Herbs.get(herbId).rarity).color)
end

return UiKit
