--!strict
-- Rumus kebun murni (tanpa layanan Roblox): waktu tumbuh, kesiapan panen, ukuran acak, nilai jual.
-- Server memakainya untuk menentukan hasil; klien hanya untuk tampilan (hitung mundur, peluang).

local Config = require(script.Parent.Config)
local Herbs = require(script.Parent.Data.Herbs)
local Mutations = require(script.Parent.Data.Mutations)
local Sizes = require(script.Parent.Data.Sizes)
local Upgrades = require(script.Parent.Data.Upgrades)
local WeightedRandom = require(script.Parent.Util.WeightedRandom)

local GardenMath = {}

export type Plot = {
	herbId: string,
	plantedAt: number, -- os.time() saat ditanam
	readyAt: number, -- os.time() saat siap dipanen
	sizeId: number,
	mutationId: string?,
}

-- Jumlah petak terbuka menurut level upgrade petak (M22, Data/Upgrades) + bonus game pass Extra Slots.
function GardenMath.plotCapacity(gardenLevel: number, extraSlots: boolean?): number
	local levels = Upgrades.get("garden").levels
	local capacity = levels[math.clamp(math.floor(gardenLevel), 1, #levels)].capacity
	if extraSlots == true then
		capacity += Upgrades.PassBonus.garden
	end
	return math.min(capacity, Config.PlotsPerIsland)
end

-- Lama tumbuh (detik, bulat >= 1). `speedMultiplier` > 1 mempercepat (mis. game pass 25% = 1,25).
function GardenMath.growSeconds(herbId: string, sizeId: number, speedMultiplier: number?): number
	local herb = Herbs.get(herbId)
	local size = Sizes.get(sizeId)
	local speed = speedMultiplier or 1
	if speed ~= speed or speed <= 0 then
		speed = 1
	end
	return math.max(1, math.floor(herb.growSeconds * size.timeMult / speed))
end

function GardenMath.makePlot(
	herbId: string,
	sizeId: number,
	now: number,
	speedMultiplier: number?
): Plot
	return {
		herbId = herbId,
		plantedAt = now,
		readyAt = now + GardenMath.growSeconds(herbId, sizeId, speedMultiplier),
		sizeId = sizeId,
		mutationId = nil,
	}
end

function GardenMath.isReady(plot: Plot, now: number): boolean
	return now >= plot.readyAt
end

function GardenMath.remainingSeconds(plot: Plot, now: number): number
	return math.max(0, plot.readyAt - now)
end

-- Kemajuan tumbuh 0..1 (untuk skala model tanaman).
function GardenMath.progress(plot: Plot, now: number): number
	local total = plot.readyAt - plot.plantedAt
	if total <= 0 then
		return 1
	end
	return math.clamp((now - plot.plantedAt) / total, 0, 1)
end

-- Tahap tumbuh 1..3 dari kemajuan 0..1 (M15, visual tanaman): batas Herbs.StageThresholds inklusif
-- (progress >= ambang = tahap berikutnya); NaN / di luar rentang dijepit ke tahap 1 atau 3.
function GardenMath.growthStage(progress: number): number
	if progress ~= progress then
		return 1
	end
	local stage = 1
	for _, threshold in Herbs.StageThresholds do
		if progress >= threshold then
			stage += 1
		end
	end
	return stage
end

-- Daftar peluang ukuran. SATU daftar dipakai untuk panel peluang dan untuk undian,
-- agar peluang yang ditampilkan tidak bisa berbeda dari yang sebenarnya.
function GardenMath.sizeEntries(luckBoost: number?): { WeightedRandom.Entry<number> }
	return Sizes.weightedEntries(luckBoost)
end

function GardenMath.rollSize(rng: (() -> number)?, luckBoost: number?): number
	return WeightedRandom.pick(GardenMath.sizeEntries(luckBoost), rng)
end

-- Peluang tiap ukuran dalam persen (jumlah 100), dari daftar yang sama dengan undian.
function GardenMath.sizeOddsPercent(luckBoost: number?): { { sizeId: number, percent: number } }
	local entries = GardenMath.sizeEntries(luckBoost)
	local total = 0
	for _, e in entries do
		total += e.weight
	end
	local out = {}
	for _, e in entries do
		table.insert(out, { sizeId = e.item, percent = e.weight / total * 100 })
	end
	return out
end

-- Harga jual satu item (Spirit Stone, bulat >= 1).
function GardenMath.sellValue(herbId: string, sizeId: number, mutationId: string?): number
	local herb = Herbs.get(herbId)
	local value = herb.sellValue * Sizes.get(sizeId).valueMult
	if mutationId ~= nil then
		value *= Mutations.get(mutationId).valueMult
	end
	return math.max(1, math.floor(value))
end

local function countMap(map: { [any]: any }?): number
	local total = 0
	if map then
		for _, v in map do
			if type(v) == "number" then
				total += v
			else
				total += 1 -- entri non-angka (mis. petak) dihitung satu
			end
		end
	end
	return total
end

export type EconomyState = {
	spiritStones: number,
	seeds: { [string]: number },
	herbs: { [string]: number },
	plots: { [string]: any },
}

-- Pemain buntu = tidak mampu membeli bibit termurah dan tidak punya apa pun yang bisa menghasilkan uang
-- (bibit, herbal, atau tanaman yang sedang tumbuh). Tanpa aturan ini, panen ukuran Runt yang dijual
-- di bawah harga bibit bisa membuat pemain miskin tidak pernah bisa membeli bibit lagi.
function GardenMath.isStuck(state: EconomyState, cheapestSeedPrice: number): boolean
	return state.spiritStones < cheapestSeedPrice
		and countMap(state.seeds) == 0
		and countMap(state.herbs) == 0
		and countMap(state.plots) == 0
end

-- Harga bibit termurah dari seluruh herbal.
function GardenMath.cheapestSeedPrice(): number
	local cheapest = math.huge
	for _, herb in Herbs.List do
		cheapest = math.min(cheapest, herb.seedPrice)
	end
	return cheapest
end

return GardenMath
