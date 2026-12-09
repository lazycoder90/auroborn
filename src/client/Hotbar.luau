--!strict
-- Hotbar 10 slot di bawah tengah (M16, tinjauan pemilik): bibit (pilih untuk ditanam), Pil Terobosan
-- (memakainya = terobosan), Pil Qi, herbal mentah (hanya Mortal). Tombol 1-9,0 atau klik.
-- Isi dari HotbarMath (murni); 10 tombol dibuat sekali dan hanya diperbarui saat tanda tangan berubah.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HotbarMath = require(Shared:WaitForChild("HotbarMath"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local GardenState = require(script.Parent.GardenState)
local Toast = require(script.Parent.Toast)
local UiKit = require(script.Parent.UiKit)
local UiScaleMath =
	require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("UiScaleMath"))
local Theme = UiKit.Theme
local UiScale = require(script.Parent.UiScale)

local Hotbar = {}

-- Slot Pil Terobosan (untuk penanda tutorial langkah 5); nil bila pemain tidak punya pil.
Hotbar.breakSlot = nil :: TextButton?

local localPlayer = Players.LocalPlayer
local create = UiKit.create

local SLOT = UiScaleMath.Hud.slot
local GAP = UiScaleMath.Hud.slotGap

local REASONS: { [string]: string } = {
	not_ready = "Fill your Qi at level 10 first.",
	no_pill = "You need a Breakthrough Pill.",
	max_tier = "You have reached the peak.",
	busy = "A breakthrough is already underway.",
	no_data = "Data is still loading.",
	stunned = "You are stunned.",
	flying = "Land first.",
	cooldown = "Your body is still recovering from the last attempt.",
	too_soon = "Your body needs rest before the next breakthrough.",
}

type SlotView = {
	button: TextButton,
	stroke: UIStroke,
	name: TextLabel,
	count: TextLabel,
	slot: HotbarMath.Slot?,
}

type Snapshot = { ready: boolean, maxTier: boolean, readyAt: number, restUntil: number }

local views: { SlotView } = {}
local cultivation: Snapshot? = nil
local lastSignature = ""

local function hex(color: string): Color3
	return Color3.fromHex(color)
end

local function breakthroughReady(): boolean
	local s = cultivation
	return s ~= nil and s.ready and not s.maxTier
end

local function activate(index: number)
	local view = views[index]
	local slot = view and view.slot
	if slot == nil then
		return
	end
	if slot.kind == "seed" then
		GardenState.selectSeed(slot.key)
	elseif slot.kind == "pill_qi" then
		Remotes.event("UsePill"):FireServer(slot.key, 1)
	elseif slot.kind == "herb" then
		Remotes.event("EatHerb"):FireServer(slot.key, 1)
	elseif slot.kind == "pill_break" then
		local s = cultivation
		local now = workspace:GetServerTimeNow()
		if s and s.ready then
			if now < s.readyAt then
				Toast.show(REASONS.cooldown, "bad")
				return
			elseif now < s.restUntil then
				Toast.show(REASONS.too_soon, "bad")
				return
			end
		end
		local started, reason = Remotes.func("AttemptBreakthrough"):InvokeServer()
		if not started and reason then
			Toast.show(REASONS[reason] or "You cannot break through right now.", "bad")
		end
	end
end

local function applySlot(view: SlotView, slot: HotbarMath.Slot?)
	view.slot = slot
	local button = view.button
	if slot == nil then
		button.BackgroundColor3 = Theme.slot
		button.BackgroundTransparency = 0.45
		view.name.Text = ""
		view.count.Text = ""
		view.stroke.Color = UiKit.PANEL_STROKE
		view.stroke.Transparency = 0.7
		return
	end
	button.BackgroundColor3 = hex(slot.color):Lerp(Theme.bg, 0.55)
	button.BackgroundTransparency = 0.1
	view.name.Text = slot.label
	view.count.Text = if slot.count > 1 then `x{slot.count}` else ""
	view.stroke.Color = if slot.selected then Theme.gold else hex(slot.color)
	view.stroke.Transparency = if slot.selected then 0 else 0.5
	view.stroke.Thickness = if slot.selected then 2.5 else 1.5
end

local function rebuild()
	local data = GardenState.data
	if data == nil then
		return
	end
	local slots = HotbarMath.build(
		data.seeds or {},
		data.herbs or {},
		data.pills or {},
		data.tier,
		GardenState.selectedSeed
	)
	local parts = {}
	for _, slot in slots do
		table.insert(parts, `{slot.kind}:{slot.key}:{slot.count}:{slot.selected}`)
	end
	local signature = table.concat(parts, "|")
	if signature == lastSignature then
		return
	end
	lastSignature = signature
	Hotbar.breakSlot = nil
	for index, view in views do
		local slot = slots[index]
		applySlot(view, slot)
		if slot and slot.kind == "pill_break" then
			Hotbar.breakSlot = view.button
		end
	end
end

function Hotbar.start()
	local gui = create("ScreenGui", {
		Name = "HotbarGui",
		ResetOnSpawn = false,
		DisplayOrder = 10,
	}, localPlayer:WaitForChild("PlayerGui"))
	UiScale.attach(gui)

	local width = HotbarMath.MaxSlots * SLOT + (HotbarMath.MaxSlots - 1) * GAP
	local bar = create("Frame", {
		Name = "Hotbar",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -UiScaleMath.Hud.bottom),
		Size = UDim2.fromOffset(width, SLOT),
		BackgroundTransparency = 1,
	}, gui)
	create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, GAP),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, bar)

	for index = 1, HotbarMath.MaxSlots do
		local button = create("TextButton", {
			Name = `Slot{index}`,
			LayoutOrder = index,
			Size = UDim2.fromOffset(SLOT, SLOT),
			BackgroundColor3 = Theme.slot,
			BackgroundTransparency = 0.45,
			Text = "",
			AutoButtonColor = true,
		}, bar)
		create("UICorner", { CornerRadius = UDim.new(0, 10) }, button)
		local stroke = create("UIStroke", {
			Color = UiKit.PANEL_STROKE,
			Thickness = 1.5,
			Transparency = 0.7,
		}, button)
		create("TextLabel", {
			Name = "Key",
			Position = UDim2.fromOffset(4, 2),
			Size = UDim2.fromOffset(14, 12),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBold,
			TextSize = 10,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = UiKit.MUTED,
			Text = if index == 10 then "0" else tostring(index),
		}, button)
		local name = create("TextLabel", {
			Name = "Label",
			Position = UDim2.fromOffset(3, 14),
			Size = UDim2.new(1, -6, 1, -26),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamMedium,
			TextScaled = true,
			TextWrapped = true,
			TextColor3 = UiKit.TEXT,
			Text = "",
		}, button)
		create("UITextSizeConstraint", { MaxTextSize = 11, MinTextSize = 7 }, name)
		local count = create("TextLabel", {
			Name = "Count",
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -3, 1, -2),
			Size = UDim2.fromOffset(40, 12),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBold,
			TextSize = 11,
			TextXAlignment = Enum.TextXAlignment.Right,
			TextColor3 = Theme.gold,
			Text = "",
		}, button)
		local view: SlotView =
			{ button = button, stroke = stroke, name = name, count = count, slot = nil }
		views[index] = view
		button.Activated:Connect(function()
			activate(index)
		end)
	end

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		local index = HotbarMath.keyToIndex(input.KeyCode.Name)
		if index then
			activate(index)
		end
	end)

	GardenState.onChanged(rebuild)
	rebuild()

	Remotes.event("CultivationUpdated").OnClientEvent:Connect(function(snapshot: Snapshot)
		cultivation = snapshot
	end)
	task.spawn(function()
		local initial = Remotes.func("GetCultivation"):InvokeServer()
		if initial and cultivation == nil then
			cultivation = initial
		end
	end)

	-- Slot Pil Terobosan berdenyut dan berteks "Breakthrough!" saat Qi penuh di level 10.
	local wasReady = false
	RunService.Heartbeat:Connect(function()
		local view: SlotView? = nil
		for _, candidate in views do
			if candidate.button == Hotbar.breakSlot then
				view = candidate
			end
		end
		if view == nil or view.slot == nil then
			return
		end
		local ready = breakthroughReady()
		if wasReady and not ready then
			applySlot(view, view.slot) -- kembalikan garis tepi dari denyut emas
		end
		wasReady = ready
		local wantText = if ready then "Breakthrough!" else (view.slot :: HotbarMath.Slot).label
		if view.name.Text ~= wantText then
			view.name.Text = wantText
		end
		if ready then
			local alpha = 0.5 + 0.5 * math.sin(os.clock() * 6)
			view.stroke.Color = Theme.gold
			view.stroke.Transparency = 0.5 * (1 - alpha)
			view.stroke.Thickness = 2 + 2 * alpha
		end
	end)
end

return Hotbar
