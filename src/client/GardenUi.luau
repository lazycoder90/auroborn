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
	-- Meditasi (M15)
	moving = "Stand still on the ground to meditate.",
	busy = "Wait for the breakthrough to finish.",
	flying = "Land first.",
}

local Sfx = require(script.Parent.Sfx)
local Toast = require(script.Parent.Toast)
local UiKit = require(script.Parent.UiKit)
local UiScaleMath =
	require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("UiScaleMath"))
local UiScale = require(script.Parent.UiScale)
local Theme = UiKit.Theme
local TEXT, MUTED = UiKit.TEXT, UiKit.MUTED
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

GardenUi.bagButton = nil :: TextButton? -- diisi start()

function GardenUi.start()
	local gui = create(
		"ScreenGui",
		{ Name = "GardenUi", ResetOnSpawn = false, DisplayOrder = 11 },
		localPlayer:WaitForChild("PlayerGui")
	)
	UiScale.attach(gui) -- ponsel: perkecil seluruh antarmuka agar panel muat

	-- Di bawah kartu kultivasi, kolom kiri: chip Spirit Stone + petunjuk bibit di bawahnya. Bibit terpilih terlihat di hotbar;
	-- Harvest all di baris aksi (CultivationHud); Bag di kisi menu kanan.
	local H = UiScaleMath.Hud
	local stats = UiKit.create("Frame", {
		Name = "Stats",
		Position = UDim2.new(0, H.margin, H.leftTopScale, UiScaleMath.leftY("chip")),
		Size = UDim2.fromOffset(H.chipWidth, H.chipBlockHeight),
		BackgroundTransparency = 1,
	}, gui)
	local stonesLabel = UiKit.chip(stats, "◆", Theme.gold, UDim2.fromOffset(0, 0))
	stonesLabel.Text = "..."
	local seedLabel = label(
		stats,
		"",
		UDim2.fromOffset(0, H.chipHeight + 4),
		UDim2.new(1, 0, 0, 16),
		11,
		MUTED,
		false
	)
	seedLabel.TextStrokeTransparency = 0.6
	local lastStones: number? = nil
	local bagButton = UiKit.menuButton(gui, "Bag", "B", 1, Theme.primary)
	GardenUi.bagButton = bagButton -- dipakai TutorialMarkers (M15)

	-- Notifikasi lewat antrean Toast terpadu (M15).
	local say = Toast.say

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
					if selected then Theme.success else Theme.primary,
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
						Theme.success,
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
						Theme.success,
						not qiFull,
						function()
							UiKit.confirm(
								gui,
								"Eat all?",
								`Eat all {count} of this herb for Qi. This cannot be undone.`,
								"Eat all",
								function()
									Remotes.event("EatHerb"):FireServer(key, count)
								end
							)
						end
					)
				end
				button(
					r,
					"Sell 1",
					UDim2.new(1, -170, 0.5, -14),
					UDim2.fromOffset(70, 28),
					Theme.warn,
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
					Theme.warn,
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
				Theme.warn,
				true,
				function()
					UiKit.confirm(
						gui,
						"Sell everything?",
						"Sell every herb in your bag for Spirit Stones. This cannot be undone.",
						"Sell everything",
						function()
							Remotes.event("SellItems"):FireServer("all", nil)
						end
					)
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
				local r = row(bagList, order, Theme.accent)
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
					Theme.accent,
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
					Theme.accent,
					not qiFull,
					function()
						Remotes.event("UsePill"):FireServer(key, n)
					end
				)
				order += 1
			elseif info and info.kind == "breakthrough" then
				local r = row(bagList, order, Theme.gold)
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
				Theme.success,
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
				Theme.primary,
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
		stonesLabel.Text = NumberFormat.compact(data.spiritStones)
		if lastStones ~= nil and lastStones ~= data.spiritStones then
			UiKit.pop(stonesLabel) -- angka mata uang berdenyut saat berubah
		end
		lastStones = data.spiritStones
		local selected = GardenState.selectedSeed
		if selected then
			seedLabel.Text = `Planting: {Herbs.get(selected).name}`
		else
			seedLabel.Text = if GardenState.seedCount() > 0
				then "Pick a seed in the hotbar"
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

	local function togglePanel(frame: Frame, rebuild: () -> ())
		if UiKit.toggle(frame) then
			rebuild()
		end
	end

	bagButton.Activated:Connect(function()
		togglePanel(bagFrame, rebuildBag)
	end)
	-- Harvest all (R) kini di CultivationHud, di samping hotbar (M16).
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.B then
			togglePanel(bagFrame, rebuildBag)
		end
	end)

	PlotVisuals.handlers.Shop = function()
		UiKit.show(shopFrame)
		rebuildShop()
	end
	PlotVisuals.handlers.Sell = function()
		UiKit.show(bagFrame)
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
					Sfx.play("crown")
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
			elseif result.action == "companion" then
				say(if result.active then "Your companion follows you." else "Companion dismissed.")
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
