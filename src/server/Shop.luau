--!strict
-- Toko bibit: stok se-server yang berganti tiap Config.ShopRotationSeconds, dengan batas beli per pemain.
-- Stok dihitung deterministik dari slot waktu (ShopMath), jadi semua server menampilkan daftar yang sama;
-- yang berbeda per server hanya sisa jumlahnya.
--
-- Kontrak remote (klien hanya mengirim ID dan jumlah; harga dan stok SELALU dari server):
--   ShopBuy(herbId: string, quantity: number)
-- Urutan validasi: laju -> bentuk -> data -> jarak -> stok/aturan (ShopMath.checkPurchase) -> terapkan.
-- Penerapan tidak yield di antara pengecekan dan pemotongan, jadi dua permintaan tidak bisa lolos pada satu saldo.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local ShopMath = require(Shared.ShopMath)
local Limiter = require(script.Parent.Limiter)
local PlayerData = require(script.Parent.PlayerData)
local Routine = require(script.Parent.Routine)
local World = require(script.Parent.World)
local Players = game:GetService("Players")

local Shop = {}

type State = {
	slot: number,
	salt: number,
	stock: { ShopMath.StockEntry },
	remaining: { [string]: number }, -- herbId -> sisa stok se-server
	bought: { [number]: { [string]: number } }, -- UserId -> herbId -> jumlah dibeli pada rotasi ini
}

local state: State
local changedEvent = Instance.new("BindableEvent")

-- Terpicu (tanpa argumen) setiap stok berubah: dibeli, rotasi, atau isi ulang. Kebun memakainya untuk
-- menilai ulang pemain yang buntu karena bibit yang terjangkau habis.
Shop.changed = changedEvent.Event :: RBXScriptSignal

local function newState(slot: number, salt: number): State
	local stock = ShopMath.generateStock(slot, salt)
	local remaining: { [string]: number } = {}
	for _, entry in stock do
		remaining[entry.herbId] = entry.stock
	end
	return { slot = slot, salt = salt, stock = stock, remaining = remaining, bought = {} }
end

local function snapshotFor(player: Player)
	local mine = state.bought[player.UserId] or {}
	local entries = {}
	for _, entry in state.stock do
		table.insert(entries, {
			herbId = entry.herbId,
			price = entry.price,
			remaining = state.remaining[entry.herbId],
			cap = entry.perPlayerCap,
			boughtByYou = mine[entry.herbId] or 0,
		})
	end
	return {
		slot = state.slot,
		endsAt = ShopMath.slotEndsAt(state.slot, Config.ShopRotationSeconds),
		entries = entries,
	}
end

local function sendTo(player: Player)
	Remotes.event("ShopStock"):FireClient(player, snapshotFor(player))
end

local function broadcast()
	for _, player in Players:GetPlayers() do
		sendTo(player)
	end
	changedEvent:Fire()
end

-- Harga bibit termurah yang benar-benar bisa dibeli pemain ini sekarang (math.huge bila tidak ada).
function Shop.cheapestAvailablePrice(player: Player): number
	return ShopMath.cheapestAvailable(state.stock, state.remaining, state.bought[player.UserId])
end

local function onBuy(player: Player, herbId: unknown, quantity: unknown)
	if not Limiter.consume(player, 1) then
		return
	end
	local function fail(reason: string)
		Remotes.event("ActionResult")
			:FireClient(player, { action = "buy", ok = false, reason = reason })
	end

	if type(herbId) ~= "string" or type(quantity) ~= "number" then
		return fail("bad_request")
	end
	local data = PlayerData.get(player)
	if data == nil then
		return fail("no_data")
	end
	if not World.isNear(player, World.kioskPosition(), Config.ShopInteractDistance) then
		return fail("too_far")
	end

	local entry: ShopMath.StockEntry? = nil
	for _, candidate in state.stock do
		if candidate.herbId == herbId then
			entry = candidate
			break
		end
	end
	if entry == nil then
		return fail("not_in_stock")
	end

	local mine = state.bought[player.UserId] or {}
	local alreadyBought = mine[herbId] or 0
	-- Pengecekan dan pemotongan dalam satu fungsi murni tanpa yield (teruji di Lune).
	local ok, reason, cost = ShopMath.purchase(
		data,
		entry,
		state.remaining[herbId],
		alreadyBought,
		quantity,
		Config.MaxItemCount
	)
	if not ok then
		return fail(reason or "denied")
	end
	state.remaining[herbId] -= quantity
	mine[herbId] = alreadyBought + quantity
	state.bought[player.UserId] = mine

	Routine.record(player, "buy", quantity)
	PlayerData.replicate(player)
	Remotes.event("ActionResult"):FireClient(player, {
		action = "buy",
		ok = true,
		herbId = herbId,
		quantity = quantity,
		spent = cost,
	})
	broadcast() -- sisa stok berubah bagi semua pemain
end

-- Titik sambung produk Robux "isi ulang stok" (M8): stok baru langsung, dengan salt berbeda.
function Shop.forceRestock()
	state = newState(state.slot, state.salt + 1)
	broadcast()
end

-- Stok rotasi berikutnya (untuk game pass "lihat stok berikutnya", M8).
function Shop.peekNext(): { ShopMath.StockEntry }
	return ShopMath.generateStock(state.slot + 1, 0)
end

function Shop.start()
	state = newState(ShopMath.slotIndex(os.time(), Config.ShopRotationSeconds), 0)

	Remotes.event("ShopBuy").OnServerEvent:Connect(onBuy)
	-- Pratinjau stok berikutnya: hanya pemilik game pass Shop Foresight (diperiksa di server).
	Remotes.func("GetNextStock").OnServerInvoke = function(player: Player)
		if not Limiter.consume(player, 1) then
			return nil
		end
		local data = PlayerData.get(player)
		if data == nil or data.monetization.passes.SeeNextStock ~= true then
			return nil
		end
		local entries = {}
		for _, entry in Shop.peekNext() do
			table.insert(
				entries,
				{ herbId = entry.herbId, price = entry.price, stock = entry.stock }
			)
		end
		return { slot = state.slot + 1, entries = entries }
	end
	Remotes.func("GetShopStock").OnServerInvoke = function(player: Player)
		if not Limiter.consume(player, 1) then
			return nil
		end
		return snapshotFor(player)
	end
	PlayerData.Loaded:Connect(function(player: Player)
		sendTo(player)
	end)

	task.spawn(function()
		while true do
			task.wait(1)
			local slot = ShopMath.slotIndex(os.time(), Config.ShopRotationSeconds)
			if slot ~= state.slot then
				state = newState(slot, 0)
				broadcast()
			end
		end
	end)
end

return Shop
