--!strict
-- Rumus toko bibit murni: stok deterministik per slot waktu, dan aturan beli.
-- Slot waktu yang sama selalu menghasilkan stok yang sama di semua server.

local Herbs = require(script.Parent.Data.Herbs)
local Rarities = require(script.Parent.Data.Rarities)
local Shop = require(script.Parent.Data.Shop)
local SeededRandom = require(script.Parent.Util.SeededRandom)
local WeightedRandom = require(script.Parent.Util.WeightedRandom)

local ShopMath = {}

export type StockEntry = {
	herbId: string,
	stock: number, -- jumlah se-server pada awal rotasi
	price: number, -- Spirit Stone per bibit
	perPlayerCap: number,
}

function ShopMath.slotIndex(now: number, intervalSeconds: number): number
	return math.floor(now / intervalSeconds)
end

-- Waktu (os.time) saat slot ini berakhir.
function ShopMath.slotEndsAt(slot: number, intervalSeconds: number): number
	return (slot + 1) * intervalSeconds
end

-- Perkalian 32-bit tak bertanda yang eksak (hasil kali biasa bisa melewati 2^53 dan kehilangan presisi).
local function imul(a: number, b: number): number
	local high, low = bit32.rshift(a, 16), bit32.band(a, 0xFFFF)
	local cross = (high * b) % 4294967296
	return (low * b + bit32.band(cross, 0xFFFF) * 65536) % 4294967296
end

-- Pengacak bit (finalizer hash 32-bit). Tanpa ini, seed linear terhadap slot membuat undian pertama
-- slot berurutan berpola gigi gergaji (selisih tetap), dan stok masa depan terlalu mudah ditebak.
local function mix(x: number): number
	x = bit32.bxor(x, bit32.rshift(x, 16))
	x = imul(x, 0x45D9F3B)
	x = bit32.bxor(x, bit32.rshift(x, 16))
	x = imul(x, 0x45D9F3B)
	x = bit32.bxor(x, bit32.rshift(x, 16))
	return x
end

local function seedFor(slot: number, salt: number?): number
	return mix((slot + (salt or 0) * 104729) % 4294967296)
end

-- Dipakai uji untuk memastikan keluaran awal tidak berpola linear.
function ShopMath.seedForSlot(slot: number, salt: number?): number
	return seedFor(slot, salt)
end

-- Stok dari sumber acak mana pun (`rng` menghasilkan 0 < x < 1). Dipisahkan supaya uji bisa
-- membandingkan PRNG deterministik dengan acak sungguhan.
function ShopMath.generateStockWith(rng: () -> number): { StockEntry }
	local chosen: { string } = {}
	local taken: { [string]: boolean } = {}

	-- Satu bibit kelangkaan terendah selalu ada, supaya pemula tidak pernah melihat toko tanpa yang terjangkau.
	local guaranteed = Herbs.byRarity(Shop.GuaranteedRarity)
	local pick = guaranteed[math.floor(rng() * #guaranteed) + 1]
	table.insert(chosen, pick.id)
	taken[pick.id] = true

	-- Sisanya diundi berbobot tanpa pengembalian (herbal berbeda). Bobot kelangkaan dibagi rata
	-- ke herbal sekelangkaan, supaya jumlah herbal per kelangkaan tidak memengaruhi peluang kelangkaan.
	while #chosen < Shop.Slots do
		local entries: { WeightedRandom.Entry<string> } = {}
		for _, herb in Herbs.List do
			if not taken[herb.id] then
				local rarity = Rarities.get(herb.rarity)
				table.insert(entries, {
					item = herb.id,
					weight = rarity.shopWeight / #Herbs.byRarity(herb.rarity),
				})
			end
		end
		if #entries == 0 then
			break
		end
		local id = WeightedRandom.pick(entries, rng)
		table.insert(chosen, id)
		taken[id] = true
	end

	local stock: { StockEntry } = {}
	for _, id in chosen do
		local herb = Herbs.get(id)
		local rule = Shop.ByRarity[herb.rarity]
		table.insert(stock, {
			herbId = id,
			stock = rule.stock,
			price = herb.seedPrice,
			perPlayerCap = rule.perPlayerCap,
		})
	end
	table.sort(stock, function(a, b)
		return a.price < b.price
	end)
	return stock
end

-- Stok untuk satu slot. `salt` berbeda menghasilkan stok lain (dipakai isi-ulang berbayar).
function ShopMath.generateStock(slot: number, salt: number?): { StockEntry }
	return ShopMath.generateStockWith(SeededRandom.new(seedFor(slot, salt)))
end

-- Aturan beli. Mengembalikan (boleh, alasan bila tidak, jumlah yang boleh).
-- Alasan: "bad_quantity", "sold_out", "cap_reached", "not_enough_stones".
function ShopMath.checkPurchase(
	entry: StockEntry,
	remainingStock: number,
	boughtByPlayer: number,
	quantity: number,
	stones: number
): (boolean, string?)
	if
		type(quantity) ~= "number"
		or quantity ~= quantity
		or quantity ~= math.floor(quantity)
		or quantity < 1
		or quantity > Shop.MaxBuyQuantity
	then
		return false, "bad_quantity"
	end
	if remainingStock < quantity then
		return false, "sold_out"
	end
	if boughtByPlayer + quantity > entry.perPlayerCap then
		return false, "cap_reached"
	end
	if stones < entry.price * quantity then
		return false, "not_enough_stones"
	end
	return true, nil
end

-- Bibit termurah yang BENAR-BENAR bisa dibeli pemain ini sekarang (masih ada stok dan belum mencapai batas
-- pribadi). math.huge bila tidak ada. Dipakai aturan "buntu": harga termurah di seluruh herbal tidak
-- relevan bila bibit itu sudah habis di toko.
function ShopMath.cheapestAvailable(
	stock: { StockEntry },
	remaining: { [string]: number },
	boughtByPlayer: { [string]: number }?
): number
	local cheapest = math.huge
	for _, entry in stock do
		local left = remaining[entry.herbId] or 0
		local mine = if boughtByPlayer then boughtByPlayer[entry.herbId] or 0 else 0
		if left > 0 and mine < entry.perPlayerCap then
			cheapest = math.min(cheapest, entry.price)
		end
	end
	return cheapest
end

export type PurchaseData = {
	spiritStones: number,
	seeds: { [string]: number },
}

-- Memeriksa DAN menerapkan pembelian pada `data` (murni, tanpa yield). Pemanggil memperbarui sisa stok dan
-- hitungan beli pemain bila berhasil. Mengembalikan (berhasil, alasan, biaya).
function ShopMath.purchase(
	data: PurchaseData,
	entry: StockEntry,
	remainingStock: number,
	boughtByPlayer: number,
	quantity: number,
	maxItemCount: number
): (boolean, string?, number)
	local ok, reason =
		ShopMath.checkPurchase(entry, remainingStock, boughtByPlayer, quantity, data.spiritStones)
	if not ok then
		return false, reason, 0
	end
	local cost = entry.price * quantity
	data.spiritStones -= cost
	data.seeds[entry.herbId] = math.min(maxItemCount, (data.seeds[entry.herbId] or 0) + quantity)
	return true, nil, cost
end

return ShopMath
