--!strict
-- Kebun: tanam, panen, dan jual herbal. Server memegang semua keadaan (petak, bibit, herbal, uang);
-- klien hanya mengirim niat (nomor petak, ID bibit, kunci item). Perubahan data dilakukan oleh fungsi murni
-- di shared/GardenActions (teruji di Lune); modul ini hanya membungkusnya dengan validasi, jarak, dan laju.
--
-- Kontrak remote:
--   PlotAction(plotIndex: number, herbId: string?)   0 = panen semua petak yang siap
--       petak kosong + herbId  -> tanam (memakai 1 bibit)
--       petak berisi + siap    -> panen (masuk inventori sebagai "herbId|sizeId|mutasi")
--   SellItems(key: string, count: number?)           key "all" = jual semua herbal
-- Urutan validasi: laju -> bentuk -> data -> kepemilikan/jarak -> aturan -> terapkan (tanpa yield).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local GardenActions = require(Shared.GardenActions)
local UpgradeMath = require(Shared.UpgradeMath)
local GardenMath = require(Shared.GardenMath)
local Herbs = require(Shared.Data.Herbs)
local ItemKey = require(Shared.ItemKey)
local Remotes = require(Shared.Remotes)
local Limiter = require(script.Parent.Limiter)
local PlayerData = require(script.Parent.PlayerData)
local Phenomenon = require(script.Parent.Phenomenon)
local Policy = require(script.Parent.Policy)
local ProductMath = require(Shared.ProductMath)
local Routine = require(script.Parent.Routine)
local TutorialMath = require(Shared.TutorialMath)
local Shop = require(script.Parent.Shop)
local World = require(script.Parent.World)

local Garden = {}

type Data = PlayerData.Data

local function notify(player: Player, payload: { [string]: any })
	Remotes.event("ActionResult"):FireClient(player, payload)
end

local function capacityOf(data: Data): number
	return GardenMath.plotCapacity(
		UpgradeMath.level(data, "garden"),
		ProductMath.hasPass(data.monetization, "ExtraSlots")
	)
end

local function sync(player: Player, data: Data)
	World.syncPlots(player, data.plots, capacityOf(data))
end

-- Bantuan darurat: pemain yang tidak mampu membeli bibit TERMURAH YANG TERSEDIA SEKARANG (stok bisa
-- habis dibeli pemain lain) dan tidak punya apa pun yang bisa menghasilkan uang (bibit, herbal, tanaman)
-- diberi 1 bibit dasar. Mencegah jebakan di mana panen kecil dijual di bawah harga bibit, dan mencegah
-- pemain baru menganggur karena semua bibit terjangkau sudah habis.
-- Mengembalikan true bila bantuan diberikan (pemanggil wajib mereplikasi data).
local function ensureRelief(player: Player, data: Data): boolean
	if GardenMath.isStuck(data :: any, Shop.cheapestAvailablePrice(player)) then
		local herbId = Config.ReliefSeedHerbId
		data.seeds[herbId] = (data.seeds[herbId] or 0) + 1
		notify(player, { action = "relief", ok = true, herbId = herbId })
		return true
	end
	return false
end

local function isInteger(value: unknown): boolean
	return type(value) == "number" and value == value and value == math.floor(value)
end

local function onPlotAction(player: Player, plotIndex: unknown, herbId: unknown)
	if not Limiter.consume(player, 1) then
		return
	end
	local function fail(reason: string, extra: { [string]: any }?)
		local payload: { [string]: any } = { action = "plot", ok = false, reason = reason }
		if extra then
			for k, v in extra do
				payload[k] = v
			end
		end
		notify(player, payload)
	end

	if
		not isInteger(plotIndex)
		or (plotIndex :: number) < 0
		or (plotIndex :: number) > Config.PlotsPerIsland
	then
		return fail("bad_request")
	end
	if herbId ~= nil and type(herbId) ~= "string" then
		return fail("bad_request")
	end
	local data = PlayerData.get(player)
	if data == nil then
		return fail("no_data")
	end
	local island = World.islandOf(player)
	if island == nil then
		return fail("no_island")
	end

	local index = plotIndex :: number
	local now = os.time()

	-- Panen semua
	if index == 0 then
		if
			not World.isNear(
				player,
				island.model:GetPivot().Position,
				Config.PlotInteractDistance * 3
			)
		then
			return fail("too_far")
		end
		local harvested = GardenActions.harvestAll(data, capacityOf(data), now)
		if harvested == 0 then
			return fail("nothing_ready")
		end
		sync(player, data)
		ensureRelief(player, data)
		PlayerData.replicate(player)
		Routine.record(player, "harvest", harvested)
		Routine.tutorialEvent(player, "harvest")
		notify(player, { action = "harvest", ok = true, count = harvested })
		return
	end

	-- Satu petak
	if index > capacityOf(data) then
		return fail("locked")
	end
	local part = World.plotPart(player, index)
	if not World.isNear(player, part and part.Position, Config.PlotInteractDistance) then
		return fail("too_far")
	end

	local plot = data.plots[tostring(index)]
	if plot ~= nil then
		-- Berisi: panen bila siap.
		if not GardenMath.isReady(plot, now) then
			return fail("not_ready", { remaining = GardenMath.remainingSeconds(plot, now) })
		end
		local key = GardenActions.harvest(data, index, now)
		sync(player, data)
		ensureRelief(player, data)
		PlayerData.replicate(player)
		Routine.record(player, "harvest", 1)
		Routine.tutorialEvent(player, "harvest")
		notify(player, { action = "harvest", ok = true, count = 1, key = key })
		return
	end

	-- Kosong: tanam.
	if herbId == nil then
		return fail("no_seed_selected")
	end
	if Herbs.ById[herbId :: string] == nil then
		return fail("unknown_herb")
	end
	local id = herbId :: string
	-- Kebijakan: pemain yang dibatasi tidak mendapat bonus hoki walau memilikinya.
	local restricted = Policy.isRestricted(player)
	local luck = if restricted then 1 else ProductMath.luckBoost(data.monetization, now)
	local sizeId = GardenMath.rollSize(nil, luck)
	-- Tanam pertama pemain baru matang cepat (tutorial: tidak menunggu lama di menit pertama).
	local speed = TutorialMath.growSpeed(data.tutorial.step, id, sizeId)
		* ProductMath.timerSpeed(data.monetization)
	local ok, reason = GardenActions.plant(data, index, id, sizeId, now, speed)
	if not ok then
		return fail(reason or "denied")
	end
	-- Fenomena aktif: satu undian mutasi untuk tanaman baru ini.
	Routine.record(player, "plant", 1)
	Routine.tutorialEvent(player, "plant")
	local planted = data.plots[tostring(index)]
	local mutated = Phenomenon.rollNewPlot(
		planted,
		now,
		(if restricted then 1 else ProductMath.mutationLuck(data.monetization, now))
	)
	sync(player, data)
	PlayerData.replicate(player)
	notify(player, {
		action = "plant",
		ok = true,
		herbId = id,
		sizeId = sizeId,
		mutationId = if mutated then planted.mutationId else nil,
	})
end

local function onSell(player: Player, key: unknown, count: unknown)
	if not Limiter.consume(player, 1) then
		return
	end
	local function fail(reason: string)
		notify(player, { action = "sell", ok = false, reason = reason })
	end

	if type(key) ~= "string" or (count ~= nil and not isInteger(count)) then
		return fail("bad_request")
	end
	if count ~= nil and (count :: number) < 1 then
		return fail("bad_request")
	end
	local data = PlayerData.get(player)
	if data == nil then
		return fail("no_data")
	end
	if not World.isNear(player, World.sellPosition(), Config.ShopInteractDistance) then
		return fail("too_far")
	end

	local earned, sold
	if key == "all" then
		earned, sold = GardenActions.sellAll(data)
	else
		if ItemKey.parse(key) == nil then
			return fail("bad_item")
		end
		earned, sold = GardenActions.sell(data, key, if count then count :: number else math.huge)
	end
	if sold == 0 then
		return fail("nothing_to_sell")
	end

	Routine.record(player, "earn", earned)
	ensureRelief(player, data)
	PlayerData.replicate(player)
	notify(player, { action = "sell", ok = true, count = sold, earned = earned })
end

local function onLoaded(player: Player)
	local data = PlayerData.get(player)
	if data == nil then
		return
	end
	sync(player, data)
	ensureRelief(player, data)
	-- Tingkat naik membuka petak baru.
	player:GetAttributeChangedSignal("Tier"):Connect(function()
		local current = PlayerData.get(player)
		if current then
			sync(player, current)
		end
	end)
end

-- Dipakai DebugCommands setelah data diubah langsung.
function Garden.refresh(player: Player)
	local data = PlayerData.get(player)
	if data then
		sync(player, data)
		ensureRelief(player, data)
		PlayerData.replicate(player)
	end
end

function Garden.start()
	Remotes.event("PlotAction").OnServerEvent:Connect(onPlotAction)
	Remotes.event("SellItems").OnServerEvent:Connect(onSell)
	PlayerData.Loaded:Connect(onLoaded)
	for _, player in Players:GetPlayers() do
		onLoaded(player)
	end

	-- Stok berubah (dibeli pemain lain / rotasi): nilai ulang pemain yang mungkin jadi buntu.
	Shop.changed:Connect(function()
		for _, player in Players:GetPlayers() do
			local data = PlayerData.get(player)
			if data and ensureRelief(player, data) then
				PlayerData.replicate(player)
			end
		end
	end)
end

return Garden
