--!strict
-- UI kebun dan toko: statistik (Spirit Stone, bibit), tas (pilih bibit, jual herbal), toko bibit, notifikasi.
-- Tombol hanya meminta; keputusan akhir selalu di server. Aturan "boleh beli" memakai ShopMath yang sama
-- dengan server supaya tombol tidak menyesatkan, tetapi server tetap memeriksa ulang semuanya.
-- UI sederhana untuk M3; dirapikan di M9.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Data = Shared:WaitForChild("Data")
local GardenMath = require(Shared:WaitForChild("GardenMath"))
local Herbs = require(Data:WaitForChild("Herbs"))
local ItemKey = require(Shared:WaitForChild("ItemKey"))
local Mutations = require(Data:WaitForChild("Mutations"))
local NumberFormat = require(Shared:WaitForChild("Util"):WaitForChild("NumberFormat"))
local Rarities = require(Data:WaitForChild("Rarities"))
local ShopData = require(Data:WaitForChild("Shop"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local ShopMath = require(Shared:WaitForChild("ShopMath"))
local Sizes = require(Data:WaitForChild("Sizes"))
local GardenState = require(script.Parent.GardenState)
local PlotVisuals = require(script.Parent.PlotVisuals)

local GardenUi = {}

local localPlayer = Players.LocalPlayer

local PANEL_BG = Color3.fromRGB(18, 18, 30)
local PANEL_STROKE = Color3.fromRGB(120, 110, 180)
local TEXT = Color3.fromRGB(240, 235, 255)
local MUTED = Color3.fromRGB(180, 178, 205)

local REASONS: { [string]: string } = {
	too_far = "Move closer.",
	not_enough_stones = "Not enough Spirit Stones.",
	sold_out = "Sold out.",
	cap_reached = "You hit your limit for this seed this rotation.",
	bad_quantity = "Invalid amount.",
	bad_request = "Invalid request.",
	not_in_stock = "That seed is no longer in stock.",
	no_data = "Data is still loading.",
	no_island = "You have no island.",
	locked = "That plot is locked.",
	not_ready = "Not ready yet.",
	nothing_ready = "Nothing is ready to harvest.",
	no_seed_selected = "Select a seed in your Bag (B) first.",
	no_seed = "You do not have that seed.",
	unknown_herb = "Unknown seed.",
	nothing_to_sell = "Nothing to sell.",
	bad_item = "Invalid item.",
}

local function create(className: string, props: { [string]: any }, parent: Instance?): any
	local instance = Instance.new(className)
	for key, value in props do
		(instance :: any)[key] = value
	end
	instance.Parent = parent
	return instance
end

local function panelFrame(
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
		BackgroundColor3 = PANEL_BG,
		BackgroundTransparency = 0.05,
		Visible = false,
		ZIndex = 5,
	}, gui)
	create("UICorner", { CornerRadius = UDim.new(0, 12) }, frame)
	create("UIStroke", { Color = PANEL_STROKE, Thickness = 1.5 }, frame)

	local titleLabel = create("TextLabel", {
		Position = UDim2.fromOffset(16, 10),
		Size = UDim2.new(1, -90, 0, 26),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 20,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = TEXT,
		Text = title,
		ZIndex = 6,
	}, frame)
	local subtitle = create("TextLabel", {
		Position = UDim2.fromOffset(16, 38),
		Size = UDim2.new(1, -32, 0, 18),
		BackgroundTransparency = 1,
		Font = Enum.Font.Gotham,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = MUTED,
		Text = "",
		ZIndex = 6,
	}, frame)
	local close = create("TextButton", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 10),
		Size = UDim2.fromOffset(60, 26),
		BackgroundColor3 = Color3.fromRGB(70, 50, 90),
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		TextColor3 = TEXT,
		Text = "Close",
		ZIndex = 6,
	}, frame)
	create("UICorner", { CornerRadius = UDim.new(0, 8) }, close)
	close.Activated:Connect(function()
		frame.Visible = false
	end)

	local list = create("ScrollingFrame", {
		Position = UDim2.fromOffset(12, 62),
		Size = UDim2.new(1, -24, 1, -74),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 5,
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

local function clearList(list: ScrollingFrame)
	for _, child in list:GetChildren() do
		if not child:IsA("UIListLayout") then
			child:Destroy()
		end
	end
end

local function sectionHeader(list: ScrollingFrame, text: string, order: number)
	create("TextLabel", {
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

local function row(list: ScrollingFrame, order: number, accent: Color3): Frame
	local frame = create("Frame", {
		Size = UDim2.new(1, -8, 0, 46),
		BackgroundColor3 = Color3.fromRGB(32, 30, 50),
		LayoutOrder = order,
		ZIndex = 7,
	}, list)
	create("UICorner", { CornerRadius = UDim.new(0, 8) }, frame)
	create(
		"Frame",
		{ Size = UDim2.new(0, 5, 1, 0), BackgroundColor3 = accent, BorderSizePixel = 0, ZIndex = 8 },
		frame
	)
	return frame
end

local function label(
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
		Font = if bold then Enum.Font.GothamBold else Enum.Font.Gotham,
		TextSize = textSize,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = color,
		Text = text,
		ZIndex = 8,
	}, parent)
end

local function button(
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
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		TextColor3 = TEXT,
		Text = text,
		ZIndex = 9,
	}, parent)
	create("UICorner", { CornerRadius = UDim.new(0, 7) }, b)
	if enabled then
		b.Activated:Connect(onClick)
	end
	return b
end

local function rarityColor(herbId: string): Color3
	return Color3.fromHex(Rarities.get(Herbs.get(herbId).rarity).color)
end

local function describeItem(key: string): (string, number)
	local parsed = ItemKey.parse(key)
	if parsed == nil then
		return key, 0
	end
	local name = Herbs.get(parsed.herbId).name
	local size = Sizes.get(parsed.sizeId).name
	local title = `{name} ({size})`
	if parsed.mutationId then
		title = `{Mutations.get(parsed.mutationId).name} {title}`
	end
	return title, GardenMath.sellValue(parsed.herbId, parsed.sizeId, parsed.mutationId)
end

function GardenUi.start()
	local gui = create(
		"ScreenGui",
		{ Name = "GardenUi", ResetOnSpawn = false, DisplayOrder = 11 },
		localPlayer:WaitForChild("PlayerGui")
	)

	-- Panel statistik (kiri atas)
	local stats = create("Frame", {
		Position = UDim2.fromOffset(16, 16),
		Size = UDim2.fromOffset(250, 104),
		BackgroundColor3 = PANEL_BG,
		BackgroundTransparency = 0.15,
	}, gui)
	create("UICorner", { CornerRadius = UDim.new(0, 12) }, stats)
	create("UIStroke", { Color = PANEL_STROKE, Thickness = 1.5 }, stats)
	local stonesLabel = label(
		stats,
		"Spirit Stones: ...",
		UDim2.fromOffset(14, 8),
		UDim2.new(1, -28, 0, 24),
		18,
		Color3.fromRGB(255, 220, 130),
		true
	)
	local seedLabel = label(
		stats,
		"Seed: none",
		UDim2.fromOffset(14, 34),
		UDim2.new(1, -28, 0, 18),
		13,
		MUTED,
		false
	)
	local bagButton = button(
		stats,
		"Bag (B)",
		UDim2.fromOffset(14, 62),
		UDim2.fromOffset(108, 30),
		Color3.fromRGB(60, 80, 140),
		true,
		function() end
	)
	local harvestButton = button(
		stats,
		"Harvest all (R)",
		UDim2.fromOffset(130, 62),
		UDim2.fromOffset(106, 30),
		Color3.fromRGB(100, 120, 60),
		true,
		function() end
	)

	-- Notifikasi
	local toast = create("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 90),
		Size = UDim2.fromOffset(520, 26),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		TextSize = 17,
		TextColor3 = Color3.fromRGB(255, 232, 170),
		TextStrokeTransparency = 0.4,
		Text = "",
		ZIndex = 20,
	}, gui)
	local toastToken = 0
	local function say(message: string, good: boolean?)
		toastToken += 1
		local token = toastToken
		toast.TextColor3 = if good == false
			then Color3.fromRGB(255, 140, 150)
			else Color3.fromRGB(255, 232, 170)
		toast.Text = message
		task.delay(3.2, function()
			if toastToken == token then
				toast.Text = ""
			end
		end)
	end

	local bagFrame, bagList, _, bagSub = panelFrame(gui, "Bag", Vector2.new(500, 440), "Bag")
	local shopFrame, shopList, _, shopSub =
		panelFrame(gui, "Shop", Vector2.new(520, 440), "Seed Shop")

	-- Daftar hanya dibangun ulang bila isi yang ditampilkan berubah: menghancurkan tombol saat pemain sedang
	-- menekannya membuat klik hilang. Tanda tangan = ringkasan semua yang tampil.
	local lastBagSignature = ""
	local lastShopSignature = ""

	local function rebuildBag()
		local data = GardenState.data
		if data == nil then
			return
		end
		local signature = {}
		for k, v in data.seeds do
			table.insert(signature, `s:{k}={v}`)
		end
		for k, v in data.herbs do
			table.insert(signature, `h:{k}={v}`)
		end
		table.sort(signature)
		local bagSignature = `{GardenState.selectedSeed}|{table.concat(signature, ",")}`
		if bagSignature == lastBagSignature then
			return
		end
		lastBagSignature = bagSignature
		clearList(bagList)
		bagSub.Text = "Sell herbs at the Sell Stand (hub, south). Plant with E at your plots."

		sectionHeader(bagList, "Seeds", 1)
		local order = 2
		local anySeed = false
		for _, herb in Herbs.List do
			local count = data.seeds[herb.id] or 0
			if count > 0 then
				anySeed = true
				local selected = GardenState.selectedSeed == herb.id
				local r = row(bagList, order, rarityColor(herb.id))
				label(
					r,
					`{herb.name}  x{count}`,
					UDim2.fromOffset(16, 0),
					UDim2.new(1, -150, 1, 0),
					15,
					TEXT,
					true
				)
				button(
					r,
					if selected then "Selected" else "Select",
					UDim2.new(1, -92, 0.5, -14),
					UDim2.fromOffset(80, 28),
					if selected then Color3.fromRGB(80, 130, 90) else Color3.fromRGB(60, 80, 140),
					not selected,
					function()
						GardenState.selectSeed(herb.id)
					end
				)
				order += 1
			end
		end
		if not anySeed then
			label(
				bagList,
				"No seeds. Buy some at the Seed Shop in the hub (north).",
				UDim2.new(),
				UDim2.new(1, -8, 0, 22),
				13,
				MUTED,
				false
			).LayoutOrder =
				order
			order += 1
		end

		sectionHeader(bagList, "Herbs", order)
		order += 1
		local keys: { string } = {}
		for key in data.herbs do
			table.insert(keys, key)
		end
		table.sort(keys, function(a, b)
			local _, va = describeItem(a)
			local _, vb = describeItem(b)
			if va ~= vb then
				return va > vb
			end
			return a < b
		end)
		local anyHerb = false
		for _, key in keys do
			local count = data.herbs[key]
			local parsed = ItemKey.parse(key)
			if parsed and count > 0 then
				anyHerb = true
				local title, value = describeItem(key)
				local r = row(bagList, order, rarityColor(parsed.herbId))
				label(
					r,
					`{title}  x{count}`,
					UDim2.fromOffset(16, 4),
					UDim2.new(1, -190, 0, 20),
					14,
					TEXT,
					true
				)
				label(
					r,
					`{NumberFormat.compact(value)} each`,
					UDim2.fromOffset(16, 24),
					UDim2.new(1, -190, 0, 18),
					12,
					MUTED,
					false
				)
				button(
					r,
					"Sell 1",
					UDim2.new(1, -170, 0.5, -14),
					UDim2.fromOffset(70, 28),
					Color3.fromRGB(150, 110, 50),
					true,
					function()
						Remotes.event("SellItems"):FireServer(key, 1)
					end
				)
				button(
					r,
					"Sell all",
					UDim2.new(1, -92, 0.5, -14),
					UDim2.fromOffset(80, 28),
					Color3.fromRGB(150, 90, 50),
					true,
					function()
						Remotes.event("SellItems"):FireServer(key, count)
					end
				)
				order += 1
			end
		end
		if not anyHerb then
			label(
				bagList,
				"No herbs yet. Plant a seed and harvest it.",
				UDim2.new(),
				UDim2.new(1, -8, 0, 22),
				13,
				MUTED,
				false
			).LayoutOrder =
				order
			order += 1
		else
			local r = create("Frame", {
				Size = UDim2.new(1, -8, 0, 40),
				BackgroundTransparency = 1,
				LayoutOrder = order,
				ZIndex = 7,
			}, bagList)
			button(
				r,
				"Sell everything",
				UDim2.fromOffset(0, 4),
				UDim2.fromOffset(180, 32),
				Color3.fromRGB(170, 100, 40),
				true,
				function()
					Remotes.event("SellItems"):FireServer("all", nil)
				end
			)
		end
	end

	local function rebuildShop()
		local stock = GardenState.stock
		local data = GardenState.data
		if stock == nil or data == nil then
			shopSub.Text = "Loading..."
			return
		end
		-- Hitung mundur selalu diperbarui (hanya satu label); baris dan tombol hanya bila stok/uang berubah.
		local left = stock.endsAt - workspace:GetServerTimeNow()
		shopSub.Text =
			`New stock in {NumberFormat.clock(left)}  -  stock is shared by everyone on this server`
		local parts = { tostring(stock.slot), tostring(data.spiritStones) }
		for _, e in stock.entries do
			table.insert(parts, `{e.herbId}:{e.remaining}:{e.boughtByYou}`)
		end
		local shopSignature = table.concat(parts, "|")
		if shopSignature == lastShopSignature then
			return
		end
		lastShopSignature = shopSignature
		clearList(shopList)
		for i, entry in stock.entries do
			local herb = Herbs.get(entry.herbId)
			local rarity = Rarities.get(herb.rarity)
			local r = row(shopList, i, rarityColor(entry.herbId))
			label(
				r,
				`{herb.name}`,
				UDim2.fromOffset(16, 3),
				UDim2.new(1, -230, 0, 20),
				15,
				TEXT,
				true
			)
			label(
				r,
				`{rarity.name}  -  {NumberFormat.compact(entry.price)} stones  -  stock {entry.remaining}  -  you {entry.boughtByYou}/{entry.cap}`,
				UDim2.fromOffset(16, 24),
				UDim2.new(1, -230, 0, 18),
				12,
				MUTED,
				false
			)
			local rule = {
				herbId = entry.herbId,
				stock = entry.remaining,
				price = entry.price,
				perPlayerCap = entry.cap,
			}
			local canBuy = ShopMath.checkPurchase(
				rule,
				entry.remaining,
				entry.boughtByYou,
				1,
				data.spiritStones
			)
			button(
				r,
				"Buy 1",
				UDim2.new(1, -148, 0.5, -14),
				UDim2.fromOffset(64, 28),
				Color3.fromRGB(70, 130, 90),
				canBuy,
				function()
					Remotes.event("ShopBuy"):FireServer(entry.herbId, 1)
				end
			)
			-- Beli sebanyak mungkin yang diizinkan (sisa batas pemain, stok, dan uang)
			local maxQty = 0
			for q = 1, ShopData.MaxBuyQuantity do
				if
					ShopMath.checkPurchase(
						rule,
						entry.remaining,
						entry.boughtByYou,
						q,
						data.spiritStones
					)
				then
					maxQty = q
				end
			end
			button(
				r,
				`Max ({maxQty})`,
				UDim2.new(1, -78, 0.5, -14),
				UDim2.fromOffset(66, 28),
				Color3.fromRGB(60, 100, 140),
				maxQty > 1,
				function()
					Remotes.event("ShopBuy"):FireServer(entry.herbId, maxQty)
				end
			)
		end
	end

	local function refreshStats()
		local data = GardenState.data
		if data == nil then
			return
		end
		stonesLabel.Text = `Spirit Stones: {NumberFormat.compact(data.spiritStones)}`
		local selected = GardenState.selectedSeed
		if selected then
			seedLabel.Text = `Planting: {Herbs.get(selected).name} (x{data.seeds[selected] or 0})`
		else
			seedLabel.Text = if GardenState.seedCount() > 0
				then "Seed: none selected"
				else "No seeds - visit the Seed Shop"
		end
	end

	local function refreshAll()
		refreshStats()
		if bagFrame.Visible then
			rebuildBag()
		end
		if shopFrame.Visible then
			rebuildShop()
		end
	end

	local function togglePanel(frame: Frame, other: Frame, rebuild: () -> ())
		other.Visible = false
		frame.Visible = not frame.Visible
		if frame.Visible then
			rebuild()
		end
	end

	local function harvestAll()
		Remotes.event("PlotAction"):FireServer(0, nil)
	end

	bagButton.Activated:Connect(function()
		togglePanel(bagFrame, shopFrame, rebuildBag)
	end)
	harvestButton.Activated:Connect(harvestAll)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.B then
			togglePanel(bagFrame, shopFrame, rebuildBag)
		elseif input.KeyCode == Enum.KeyCode.R then
			harvestAll()
		end
	end)

	PlotVisuals.handlers.Shop = function()
		shopFrame.Visible = true
		bagFrame.Visible = false
		rebuildShop()
	end
	PlotVisuals.handlers.Sell = function()
		bagFrame.Visible = true
		shopFrame.Visible = false
		rebuildBag()
	end

	Remotes.event("ActionResult").OnClientEvent:Connect(function(result: any)
		if type(result) ~= "table" then
			return
		end
		if result.ok then
			if result.action == "buy" then
				say(
					`Bought {result.quantity} x {Herbs.get(result.herbId).name} (-{NumberFormat.compact(
						result.spent
					)})`
				)
			elseif result.action == "plant" then
				say(`Planted {Herbs.get(result.herbId).name} ({Sizes.get(result.sizeId).name})`)
			elseif result.action == "harvest" then
				say(`Harvested {result.count}`)
			elseif result.action == "sell" then
				say(`Sold {result.count} for {NumberFormat.compact(result.earned)} Spirit Stones`)
			elseif result.action == "relief" then
				say("A kind elder gifts you a seed.")
			end
		else
			local text = REASONS[result.reason] or "That did not work."
			if result.reason == "not_ready" and type(result.remaining) == "number" then
				text = `Not ready yet ({NumberFormat.clock(result.remaining)}).`
			end
			say(text, false)
		end
	end)

	GardenState.onChanged(refreshAll)
	-- Hitung mundur rotasi toko.
	task.spawn(function()
		while true do
			task.wait(1)
			if shopFrame.Visible then
				rebuildShop()
			end
		end
	end)
	refreshAll()
end

return GardenUi
