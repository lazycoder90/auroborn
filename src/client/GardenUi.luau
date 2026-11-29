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
local CultivationMath = require(Shared:WaitForChild("CultivationMath"))
local FurnaceMath = require(Shared:WaitForChild("FurnaceMath"))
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
	locked = "That is locked.",
	not_ready = "Not ready yet.",
	nothing_ready = "Nothing is ready yet.",
	no_seed_selected = "Select a seed in your Bag (B) first.",
	no_seed = "You do not have that seed.",
	unknown_herb = "Unknown seed.",
	nothing_to_sell = "Nothing to sell.",
	bad_item = "Invalid item.",
	-- Tungku dan pil
	locked_furnace = "Your furnace is not unlocked yet.",
	bad_slot = "That slot is not available.",
	occupied = "That slot is busy.",
	no_herb = "You do not have that herb.",
	no_recipe = "No recipe at your current tier.",
	already_have = "You already hold a Breakthrough Pill.",
	already_brewing = "A Breakthrough Pill is already brewing.",
	not_enough_herbs = "Not enough herbs of the required rarity.",
	no_pill = "You do not have that pill.",
	not_usable = "That pill cannot be used this way.",
	qi_full = "Your Qi is full. Break through first.",
	-- Sarang, telur, altar
	already_carrying = "You are already carrying an egg.",
	stunned = "You are stunned!",
	eggs_full = "Your egg bag is full.",
	nest_empty = "This nest is empty. Wait for the bell.",
	beasts_full = "You cannot keep more beasts.",
	empty = "Nothing in that slot.",
	bad_egg = "That egg is not available.",
	restricted = "This item is not available for your account.",
	not_available = "Not available yet.",
	deferred = "Coming soon.",
	already_owned = "You already own this.",
	no_timer = "There is no running timer to finish.",
	no_cooldown = "There is no cooldown to skip.",
	cooldown = "That was used very recently. Try again in a moment.",
	unknown_product = "Unknown product.",
	bad_param = "Invalid choice.",
	not_owned = "You do not own that.",
	no_target = "Select a player first.",
	store_failed = "The ranking store did not respond. Try again.",
	nothing_pending = "There is no pending winner.",
	not_pending = "That period is already confirmed.",
	not_listed = "That player is not in the ranking.",
	protected = "That player is protected.",
	filter_failed = "The message could not be sent.",
	unknown_action = "Unknown action.",
	unknown_id = "Unknown style.",
	bad_kind = "Invalid style type.",
	bad_scope = "Invalid mission list.",
	bad_mission = "That mission is not active.",
	not_complete = "Mission not complete yet.",
	already_claimed = "Already claimed.",
	not_allowed = "You can only eat raw herbs at the Mortal tier.",
	bad_count = "Invalid amount.",
}

local UiKit = require(script.Parent.UiKit)
local UiScale = require(script.Parent.UiScale)
local PANEL_BG, PANEL_STROKE, TEXT, MUTED =
	UiKit.PANEL_BG, UiKit.PANEL_STROKE, UiKit.TEXT, UiKit.MUTED
local create, panelFrame, clearList, sectionHeader =
	UiKit.create, UiKit.panelFrame, UiKit.clearList, UiKit.sectionHeader
local row, label, button, rarityColor = UiKit.row, UiKit.label, UiKit.button, UiKit.rarityColor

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
	UiScale.attach(gui) -- ponsel: perkecil seluruh antarmuka agar panel muat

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
	local nextStock: { slot: number, entries: { { herbId: string, price: number, stock: number } } }? =
		nil

	local function rebuildBag()
		local data = GardenState.data
		if data == nil then
			return
		end
		local qiFull = CultivationMath.isReady(data)
		local signature = {}
		for k, v in data.seeds do
			table.insert(signature, `s:{k}={v}`)
		end
		for k, v in data.herbs do
			table.insert(signature, `h:{k}={v}`)
		end
		for k, v in data.pills do
			table.insert(signature, `p:{k}={v}`)
		end
		table.insert(signature, `t:{data.tier}`)
		table.insert(signature, `f:{CultivationMath.isReady(data)}`)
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
				local canEat = FurnaceMath.canEatRaw(data.tier)
				local textWidth = if canEat then -350 else -190
				local r = row(bagList, order, rarityColor(parsed.herbId))
				label(
					r,
					`{title}  x{count}`,
					UDim2.fromOffset(16, 4),
					UDim2.new(1, textWidth, 0, 20),
					14,
					TEXT,
					true
				)
				label(
					r,
					`{NumberFormat.compact(value)} each`,
					UDim2.fromOffset(16, 24),
					UDim2.new(1, textWidth, 0, 18),
					12,
					MUTED,
					false
				)
				if canEat then
					-- Hanya di tingkat awal: makan herbal mentah untuk Qi (50% nilai pil).
					local raw =
						FurnaceMath.rawQiValue(parsed.herbId, parsed.sizeId, parsed.mutationId)
					button(
						r,
						`Eat 1 (+{raw})`,
						UDim2.new(1, -348, 0.5, -14),
						UDim2.fromOffset(94, 28),
						Color3.fromRGB(70, 130, 110),
						not qiFull,
						function()
							Remotes.event("EatHerb"):FireServer(key, 1)
						end
					)
					button(
						r,
						"Eat all",
						UDim2.new(1, -250, 0.5, -14),
						UDim2.fromOffset(70, 28),
						Color3.fromRGB(60, 110, 100),
						not qiFull,
						function()
							Remotes.event("EatHerb"):FireServer(key, count)
						end
					)
				end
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

		-- Pil: Pil Qi dipakai manual; Pil Terobosan dipakai otomatis saat terobosan.
		sectionHeader(bagList, "Pills", order)
		order += 1
		local pillKeys: { string } = {}
		for key, n in data.pills do
			if n > 0 and FurnaceMath.parsePillKey(key) then
				table.insert(pillKeys, key)
			end
		end
		table.sort(pillKeys, function(a, b)
			local ia, ib = FurnaceMath.parsePillKey(a), FurnaceMath.parsePillKey(b)
			local qa = if ia and ia.qi then ia.qi else math.huge
			local qb = if ib and ib.qi then ib.qi else math.huge
			if qa ~= qb then
				return qa > qb
			end
			return a < b
		end)
		for _, key in pillKeys do
			local n = data.pills[key]
			local info = FurnaceMath.parsePillKey(key)
			if info and info.kind == "qi" and info.qi then
				local qi = info.qi
				local r = row(bagList, order, Color3.fromRGB(150, 100, 230))
				label(
					r,
					`Qi Pill (+{NumberFormat.compact(qi)} Qi)  x{n}`,
					UDim2.fromOffset(16, 0),
					UDim2.new(1, -190, 1, 0),
					14,
					TEXT,
					true
				)
				button(
					r,
					"Use 1",
					UDim2.new(1, -170, 0.5, -14),
					UDim2.fromOffset(70, 28),
					Color3.fromRGB(110, 80, 170),
					not qiFull,
					function()
						Remotes.event("UsePill"):FireServer(key, 1)
					end
				)
				button(
					r,
					"Use all",
					UDim2.new(1, -92, 0.5, -14),
					UDim2.fromOffset(80, 28),
					Color3.fromRGB(95, 65, 150),
					not qiFull,
					function()
						Remotes.event("UsePill"):FireServer(key, n)
					end
				)
				order += 1
			elseif info and info.kind == "breakthrough" then
				local r = row(bagList, order, Color3.fromRGB(255, 190, 80))
				label(
					r,
					`Breakthrough Pill  x{n}`,
					UDim2.fromOffset(16, 4),
					UDim2.new(1, -24, 0, 20),
					14,
					TEXT,
					true
				)
				label(
					r,
					"Used automatically when you break through.",
					UDim2.fromOffset(16, 24),
					UDim2.new(1, -24, 0, 18),
					12,
					MUTED,
					false
				)
				order += 1
			end
		end
		if #pillKeys == 0 then
			label(
				bagList,
				"No pills. Brew them at your Alchemy Furnace (unlocks at Qi Gathering).",
				UDim2.new(),
				UDim2.new(1, -8, 0, 22),
				13,
				MUTED,
				false
			).LayoutOrder =
				order
			order += 1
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
		local foresight = data.monetization ~= nil and data.monetization.passes.SeeNextStock == true
		local parts = { tostring(stock.slot), tostring(data.spiritStones), tostring(foresight) }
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

		-- Game pass Shop Foresight: pratinjau stok rotasi berikutnya.
		if data.monetization and data.monetization.passes.SeeNextStock == true then
			if nextStock == nil or nextStock.slot ~= stock.slot + 1 then
				task.spawn(function()
					local result = Remotes.func("GetNextStock"):InvokeServer()
					if result then
						nextStock = result
						lastShopSignature = ""
					end
				end)
			end
			if nextStock and nextStock.slot == stock.slot + 1 then
				sectionHeader(shopList, "Next rotation (Shop Foresight)", #stock.entries + 1)
				for i, entry in nextStock.entries do
					local herb = Herbs.get(entry.herbId)
					local nr = row(shopList, #stock.entries + 1 + i, rarityColor(entry.herbId))
					label(
						nr,
						`{herb.name}  -  {Rarities.get(herb.rarity).name}  -  {NumberFormat.compact(
							entry.price
						)} stones  -  stock {entry.stock}`,
						UDim2.fromOffset(16, 0),
						UDim2.new(1, -24, 1, 0),
						13,
						TEXT,
						false
					)
				end
			end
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

	local function hideFurnacePanel()
		for _, name in
			{
				"Furnace",
				"Hatchery",
				"Quests",
				"Store",
				"Ranking",
				"Realm",
				"Season",
				"Training",
				"Album",
				"Elder",
			}
		do
			local panel = gui:FindFirstChild(name)
			if panel and panel:IsA("Frame") then
				panel.Visible = false
			end
		end
	end

	local function togglePanel(frame: Frame, other: Frame, rebuild: () -> ())
		other.Visible = false
		hideFurnacePanel()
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
		hideFurnacePanel()
		rebuildShop()
	end
	PlotVisuals.handlers.Sell = function()
		bagFrame.Visible = true
		shopFrame.Visible = false
		hideFurnacePanel()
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
				local suffix = if result.mutationId then " - MUTATED by the sky!" else ""
				say(
					`Planted {Herbs.get(result.herbId).name} ({Sizes.get(result.sizeId).name}){suffix}`
				)
			elseif result.action == "harvest" then
				say(`Harvested {result.count}`)
			elseif result.action == "sell" then
				say(`Sold {result.count} for {NumberFormat.compact(result.earned)} Spirit Stones`)
			elseif result.action == "relief" then
				say("A kind elder gifts you a seed.")
			elseif result.action == "purchase" then
				say(
					if result.simulated
						then "Purchase complete (Studio simulation)"
						else "Purchase complete - thank you!"
				)
			elseif result.action == "king_reward" then
				if result.rank == 1 then
					say(`You are the Cultivation King of {result.label}!`)
				else
					say(
						`Top {result.rank} of {result.label}: +{NumberFormat.compact(result.stones)} Spirit Stones`
					)
				end
			elseif result.action == "elder" then
				say(tostring(result.text))
			elseif result.action == "equip" then
				say("Style updated.")
			elseif result.action == "talisman" then
				say("Your Protection Talisman saved you from the guardian!")
			elseif result.action == "announce" then
				say(result.text)
			elseif result.action == "login" then
				say(
					`Day {result.cycleDay or result.streak} login reward ({result.streak}-day streak): +{result.stones} Spirit Stones{if result.egg
						then " and a rare egg!"
						else ""}`
				)
			elseif result.action == "offline" then
				say(
					`Welcome back! Your cultivation continued while you were away: +{NumberFormat.compact(
						result.qi
					)} Qi`
				)
			elseif result.action == "claim" then
				say(
					`Mission reward: +{result.stones} Spirit Stones{if result.qi > 0
						then ` and +{NumberFormat.compact(result.qi)} Qi`
						else ""}`
				)
			elseif result.action == "tutorial" then
				if result.step >= 6 then
					say("Well done! You have broken through - the path of cultivation lies ahead.")
				end
			elseif result.action == "mutation" then
				say(`The sky mutated {result.count} of your growing herb(s)!`)
			elseif result.action == "nest_take" then
				say("Egg stolen! Run to your island before the guardian catches you!")
			elseif result.action == "egg_deliver" then
				say("Egg secured in your bag!")
			elseif result.action == "egg_lost" then
				if result.reason == "caught" then
					say("Caught by the guardian! The egg returned to the nest.", false)
				elseif result.reason == "teleport" then
					say("The egg slipped away - you moved too fast to carry it.", false)
				elseif result.returned == false then
					say("You lost the egg (the nest was refilled).", false)
				else
					say("You lost the egg. It returned to the nest.", false)
				end
			elseif result.action == "hatch_place" then
				say(`Incubating ({NumberFormat.clock(result.seconds)})`)
			elseif result.action == "hatch_collect" then
				say(`{result.count} beast(s) hatched!`)
			elseif result.action == "brew" then
				say(`Brewing started ({NumberFormat.clock(result.seconds)})`)
			elseif result.action == "collect" then
				say(`Collected {result.count} from the furnace`)
			elseif result.action == "usepill" then
				say(`Used {result.count} pill(s): +{NumberFormat.compact(result.qi)} Qi`)
			elseif result.action == "eat" then
				say(`Ate {result.count} herb(s): +{NumberFormat.compact(result.qi)} Qi`)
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
