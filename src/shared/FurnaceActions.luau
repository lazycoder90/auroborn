--!strict
-- Aksi tungku murni pada tabel data pemain: seduh pil Qi, seduh Pil Terobosan, ambil hasil, pakai pil,
-- makan herbal mentah. Tanpa layanan Roblox dan tanpa yield (teruji di Lune). Server membungkusnya
-- dengan validasi input, jarak, laju, dan pemberian Qi lewat Cultivation.grantQi.

local Config = require(script.Parent.Config)
local CultivationMath = require(script.Parent.CultivationMath)
local Furnace = require(script.Parent.Data.Furnace)
local FurnaceMath = require(script.Parent.FurnaceMath)
local Herbs = require(script.Parent.Data.Herbs)
local ItemKey = require(script.Parent.ItemKey)
local ProductMath = require(script.Parent.ProductMath)
local Realms = require(script.Parent.Data.Realms)
local UpgradeMath = require(script.Parent.UpgradeMath)

local FurnaceActions = {}

export type Brew = {
	kind: string, -- "qi" | "breakthrough"
	startedAt: number,
	readyAt: number,
	output: string, -- kunci pil yang dihasilkan
	count: number?, -- jumlah pil (borongan M22); nil = 1
}

export type Data = {
	tier: number,
	upgrades: { [string]: number }?,
	monetization: ProductMath.State?,
	level: number,
	qi: number,
	herbs: { [string]: number },
	pills: { [string]: number },
	furnace: { [string]: Brew },
}

local function takeHerb(data: Data, key: string, count: number)
	local left = (data.herbs[key] or 0) - count
	if left <= 0 then
		data.herbs[key] = nil
	else
		data.herbs[key] = left
	end
end

local function addPill(data: Data, key: string, count: number)
	local info = FurnaceMath.parsePillKey(key)
	if info == nil then
		return
	end
	local limit = if info.kind == "breakthrough" then 1 else Config.MaxItemCount
	data.pills[key] = math.min(limit, (data.pills[key] or 0) + count)
end

local function slotKey(slot: number): string
	return tostring(slot)
end

-- Ada Pil Terobosan sedang diseduh di slot mana pun?
local function brewingBreakthrough(data: Data): boolean
	for _, brew in data.furnace do
		if brew.kind == "breakthrough" then
			return true
		end
	end
	return false
end

-- Menyeduh `count` herbal SEJENIS (default 1; > 1 = borongan, dibuka upgrade tungku) menjadi `count` pil Qi sekaligus.
-- Waktu seduh x count, jadi tidak ada Qi baru. Mengembalikan (berhasil, alasan).
-- Alasan: "locked", "bad_slot", "occupied", "no_herb", "bad_count".
function FurnaceActions.brewQi(
	data: Data,
	slot: number,
	itemKey: string,
	now: number,
	speed: number?,
	count: number?
): (boolean, string?)
	local capacity = FurnaceMath.slotCapacity(
		data.tier,
		UpgradeMath.level(data, "furnace"),
		ProductMath.hasPass(data.monetization, "ExtraSlots")
	)
	if capacity == 0 then
		return false, "locked"
	end
	if slot < 1 or slot > capacity or slot ~= math.floor(slot) then
		return false, "bad_slot"
	end
	if data.furnace[slotKey(slot)] ~= nil then
		return false, "occupied"
	end
	local batch = count or 1
	if
		type(batch) ~= "number"
		or batch ~= batch
		or batch ~= math.floor(batch)
		or batch < 1
		or batch > UpgradeMath.furnaceBatch(data)
	then
		return false, "bad_count"
	end
	local parsed = ItemKey.parse(itemKey)
	if parsed == nil or (data.herbs[itemKey] or 0) < batch then
		return false, "no_herb"
	end
	takeHerb(data, itemKey, batch)
	data.furnace[slotKey(slot)] = {
		kind = "qi",
		startedAt = now,
		readyAt = now + FurnaceMath.brewSeconds(parsed.herbId, parsed.sizeId, speed, batch),
		output = FurnaceMath.qiPillKey(
			FurnaceMath.qiPillValue(parsed.herbId, parsed.sizeId, parsed.mutationId)
		),
		count = if batch > 1 then batch else nil,
	}
	return true, nil
end

-- Herbal di inventori yang memenuhi `rarity`, diurutkan dari nilai terendah (yang termurah dipakai dulu).
local function herbsOfRarity(
	data: Data,
	rarity: number
): { { key: string, count: number, value: number } }
	local list = {}
	for key, count in data.herbs do
		local parsed = ItemKey.parse(key)
		if parsed and count > 0 and Herbs.get(parsed.herbId).rarity == rarity then
			table.insert(list, {
				key = key,
				count = count,
				value = FurnaceMath.qiPillValue(parsed.herbId, parsed.sizeId, parsed.mutationId),
			})
		end
	end
	table.sort(list, function(a, b)
		if a.value ~= b.value then
			return a.value < b.value
		end
		return a.key < b.key
	end)
	return list
end

-- Jumlah herbal sekelangkaan yang dimiliki (untuk tampilan "punya 2 dari 3").
function FurnaceActions.countHerbsOfRarity(data: Data, rarity: number): number
	local total = 0
	for _, entry in herbsOfRarity(data, rarity) do
		total += entry.count
	end
	return total
end

-- Menyeduh Pil Terobosan sesuai resep tingkat saat ini. Semua syarat diperiksa SEBELUM herbal dikonsumsi.
-- Alasan: "locked", "bad_slot", "occupied", "no_recipe", "already_have", "already_brewing", "not_enough_herbs".
function FurnaceActions.brewBreakthrough(data: Data, slot: number, now: number): (boolean, string?)
	local capacity = FurnaceMath.slotCapacity(
		data.tier,
		UpgradeMath.level(data, "furnace"),
		ProductMath.hasPass(data.monetization, "ExtraSlots")
	)
	if capacity == 0 then
		return false, "locked"
	end
	if slot < 1 or slot > capacity or slot ~= math.floor(slot) then
		return false, "bad_slot"
	end
	if data.furnace[slotKey(slot)] ~= nil then
		return false, "occupied"
	end
	local recipe = FurnaceMath.breakthroughRecipe(data.tier)
	if recipe == nil then
		return false, "no_recipe"
	end
	if (data.pills[FurnaceMath.BREAKTHROUGH_KEY] or 0) >= 1 then
		return false, "already_have"
	end
	if brewingBreakthrough(data) then
		return false, "already_brewing"
	end

	local available = herbsOfRarity(data, recipe.rarity)
	local have = 0
	for _, entry in available do
		have += entry.count
	end
	if have < recipe.count then
		return false, "not_enough_herbs"
	end

	local need = recipe.count
	for _, entry in available do
		if need <= 0 then
			break
		end
		local take = math.min(entry.count, need)
		takeHerb(data, entry.key, take)
		need -= take
	end
	data.furnace[slotKey(slot)] = {
		kind = "breakthrough",
		startedAt = now,
		readyAt = now + recipe.brewSeconds,
		output = FurnaceMath.BREAKTHROUGH_KEY,
	}
	return true, nil
end

-- Mengambil hasil seduhan yang sudah siap. Mengembalikan kunci pil atau nil (kosong / belum siap).
function FurnaceActions.collect(data: Data, slot: number, now: number): string?
	local key = slotKey(slot)
	local brew = data.furnace[key]
	if brew == nil or now < brew.readyAt then
		return nil
	end
	addPill(data, brew.output, brew.count or 1)
	data.furnace[key] = nil
	return brew.output
end

-- Mengambil semua hasil yang siap dari slot 1..MaxSlots. Mengembalikan jumlah yang diambil.
function FurnaceActions.collectAll(data: Data, now: number): number
	local collected = 0
	for slot = 1, Furnace.MaxSlots do
		if FurnaceActions.collect(data, slot, now) then
			collected += 1
		end
	end
	return collected
end

-- Banyaknya unit bernilai `unitQi` yang masih muat sebelum Qi level 10 penuh (>= 1 bila belum penuh).
-- Mencegah "Use all"/"Eat all" membuang kelebihan Qi.
local function unitsThatFit(data: Data, unitQi: number): number
	local sim = { tier = data.tier, level = data.level, qi = data.qi }
	local room = 0
	while true do
		room += CultivationMath.cost(sim) - sim.qi
		if sim.level >= Realms.LevelsPerTier then
			break
		end
		sim.level += 1
		sim.qi = 0
	end
	return math.max(1, math.ceil(room / unitQi))
end

-- Memakai pil Qi. Mengembalikan (total Qi untuk diberikan, jumlah pil terpakai).
-- Pil Terobosan tidak bisa dipakai di sini (dipakai oleh terobosan).
function FurnaceActions.usePill(data: Data, key: string, count: number): (number, number)
	if type(count) ~= "number" or count ~= count or count < 1 then
		return 0, 0
	end
	local info = FurnaceMath.parsePillKey(key)
	if info == nil or info.kind ~= "qi" or info.qi == nil then
		return 0, 0
	end
	local owned = data.pills[key] or 0
	local n = math.min(owned, math.floor(count), unitsThatFit(data, info.qi))
	if n <= 0 then
		return 0, 0
	end
	local left = owned - n
	if left <= 0 then
		data.pills[key] = nil
	else
		data.pills[key] = left
	end
	return info.qi * n, n
end

-- Makan herbal mentah (hanya tingkat awal). Mengembalikan (total Qi, jumlah dimakan, alasan bila gagal).
function FurnaceActions.eatRaw(
	data: Data,
	itemKey: string,
	count: number
): (number, number, string?)
	if not FurnaceMath.canEatRaw(data.tier) then
		return 0, 0, "not_allowed"
	end
	if type(count) ~= "number" or count ~= count or count < 1 then
		return 0, 0, "bad_count"
	end
	local parsed = ItemKey.parse(itemKey)
	if parsed == nil then
		return 0, 0, "bad_item"
	end
	local owned = data.herbs[itemKey] or 0
	local unit = FurnaceMath.rawQiValue(parsed.herbId, parsed.sizeId, parsed.mutationId)
	local n = math.min(owned, math.floor(count), unitsThatFit(data, math.max(1, unit)))
	if n <= 0 then
		return 0, 0, "no_herb"
	end
	takeHerb(data, itemKey, n)
	return unit * n, n, nil
end

return FurnaceActions
