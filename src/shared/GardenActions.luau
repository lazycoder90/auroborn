--!strict
-- Aksi kebun murni pada tabel data pemain: tanam, panen, jual. Tanpa layanan Roblox dan tanpa yield,
-- sehingga seluruh logika perubahan data bisa diuji di Lune. Server hanya membungkusnya dengan validasi
-- input, jarak, laju, dan pengiriman hasil. Pemanggil bertanggung jawab memvalidasi tipe argumen.

local AlbumMath = require(script.Parent.AlbumMath)
local Config = require(script.Parent.Config)
local GardenMath = require(script.Parent.GardenMath)
local ItemKey = require(script.Parent.ItemKey)

local GardenActions = {}

export type Data = {
	album: AlbumMath.State?, -- album koleksi (M15); nil pada data uji lama
	spiritStones: number,
	seeds: { [string]: number },
	herbs: { [string]: number },
	plots: { [string]: GardenMath.Plot },
}

-- Menanam 1 bibit di petak kosong. Mengembalikan (berhasil, alasan). Alasan: "occupied", "no_seed".
function GardenActions.plant(
	data: Data,
	index: number,
	herbId: string,
	sizeId: number,
	now: number,
	speedMultiplier: number?
): (boolean, string?)
	local key = tostring(index)
	if data.plots[key] ~= nil then
		return false, "occupied"
	end
	if (data.seeds[herbId] or 0) < 1 then
		return false, "no_seed"
	end
	data.seeds[herbId] -= 1
	if data.seeds[herbId] <= 0 then
		data.seeds[herbId] = nil
	end
	data.plots[key] = GardenMath.makePlot(herbId, sizeId, now, speedMultiplier)
	return true, nil
end

-- Memanen satu petak bila siap. Mengembalikan kunci item atau nil (kosong / belum siap).
function GardenActions.harvest(data: Data, index: number, now: number): string?
	local key = tostring(index)
	local plot = data.plots[key]
	if plot == nil or not GardenMath.isReady(plot, now) then
		return nil
	end
	local itemKey = ItemKey.make(plot.herbId, plot.sizeId, plot.mutationId)
	data.herbs[itemKey] = math.min(Config.MaxItemCount, (data.herbs[itemKey] or 0) + 1)
	data.plots[key] = nil
	AlbumMath.noteHerb(data, plot.herbId, plot.mutationId)
	return itemKey
end

-- Memanen semua petak siap dari 1..capacity. Mengembalikan jumlah yang dipanen.
function GardenActions.harvestAll(data: Data, capacity: number, now: number): number
	local harvested = 0
	for i = 1, capacity do
		if GardenActions.harvest(data, i, now) then
			harvested += 1
		end
	end
	return harvested
end

-- Menjual `count` item berkunci `key` (dijepit ke jumlah yang dimiliki). Mengembalikan (uang didapat, jumlah terjual).
function GardenActions.sell(data: Data, key: string, count: number): (number, number)
	-- Validasi eksplisit: math.min(owned, NaN) mengembalikan `owned` sehingga NaN akan menjual SEMUA.
	if type(count) ~= "number" or count ~= count or count < 1 then
		return 0, 0
	end
	local parsed = ItemKey.parse(key)
	if parsed == nil then
		return 0, 0
	end
	local owned = data.herbs[key] or 0
	local n = math.min(owned, math.floor(count))
	if n <= 0 then
		return 0, 0
	end
	local earned = GardenMath.sellValue(parsed.herbId, parsed.sizeId, parsed.mutationId) * n
	data.herbs[key] = owned - n
	if data.herbs[key] <= 0 then
		data.herbs[key] = nil
	end
	data.spiritStones = math.min(Config.MaxStones, data.spiritStones + earned)
	return earned, n
end

-- Menjual semua herbal. Mengembalikan (uang didapat, jumlah item terjual).
function GardenActions.sellAll(data: Data): (number, number)
	local keys: { string } = {}
	for k in data.herbs do
		table.insert(keys, k)
	end
	local earned, sold = 0, 0
	for _, k in keys do
		local gain, n = GardenActions.sell(data, k, data.herbs[k] or 0)
		earned += gain
		sold += n
	end
	return earned, sold
end

return GardenActions
