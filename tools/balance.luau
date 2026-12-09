--!nocheck
-- Laporan penyeimbangan (M11): Qi/jam per sumber di tiap tingkat dibanding target. Hanya membaca data; tidak mengubah apa pun.
-- Jalankan dari akar proyek:  lune run tools/balance.luau
-- Asumsi dicetak di awal; angka adalah BATAS ATAS/perkiraan kasar untuk menemukan sumber yang jauh dari target, bukan prediksi pasti.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local SHARED = "src/shared"

local cache = {}

-- Daftar berkas dipindai sekali di awal (fs tidak boleh dipanggil di dalam metamethod).
local files = {}
local function scan(dir: string)
	for _, name in fs.readDir(dir) do
		local path = `{dir}/{name}`
		if fs.isDir(path) then
			scan(path)
		else
			files[path] = true
		end
	end
end
scan("src")

-- Membuat objek tiruan `script` untuk berkas di `path`: .Parent mengarah ke folder, nama anak ke modul.
local function makeNode(path: string)
	return setmetatable({ __path = path }, {
		__index = function(_, name)
			-- Modul init.luau = folder: anaknya ada di folder itu, induknya folder di atasnya (seperti Rojo).
			local isInit = string.sub(path, -10) == "/init.luau"
			local base = if isInit then string.sub(path, 1, -11) else path
			if name == "Parent" then
				return makeNode((string.gsub(base, "/[^/]+$", "")))
			end
			local asFile = `{base}/{name}.luau`
			local asInit = `{base}/{name}/init.luau`
			if files[asFile] then
				return makeNode(asFile)
			elseif files[asInit] then
				return makeNode(asInit)
			end
			return makeNode(`{base}/{name}`)
		end,
	})
end

local function load(path: string)
	if cache[path] ~= nil then
		return cache[path]
	end
	local source = fs.readFile(path)
	local env = {
		script = makeNode(path),
		require = function(node)
			return load(node.__path)
		end,
	}
	setmetatable(env, { __index = _G })
	local chunk = luau.load(luau.compile(source), { debugName = path, environment = env })
	local result = chunk()
	cache[path] = result
	return result
end

local function shared(name: string)
	return load(`{SHARED}/{name}.luau`)
end

local Realms = shared("Data/Realms")
local UpgradeMath = shared("UpgradeMath")
local Herbs = shared("Data/Herbs")
local Sizes = shared("Data/Sizes")
local Rarities = shared("Data/Rarities")
local Beasts = shared("Data/Beasts")
local ShopData = shared("Data/Shop")
local NestData = shared("Data/Nest")
local Furnace = shared("Data/Furnace")
local SpiritVein = shared("Data/SpiritVein")
local Config = shared("Config")
local GardenMath = shared("GardenMath")
local FurnaceMath = shared("FurnaceMath")
local EggMath = shared("EggMath")
local RoutineMath = shared("RoutineMath")

-- Rata-rata berbobot ukuran
local totalW, avgTime, avgValue, avgBeast = 0, 0, 0, 0
for _, size in Sizes.List do
	totalW += size.weight
	avgTime += size.weight * size.timeMult
	avgValue += size.weight * size.valueMult
	avgBeast += size.weight * size.beastQiMult
end
avgTime /= totalW
avgValue /= totalW
avgBeast /= totalW

print("ASUMSI")
print(
	`  ukuran rata-rata: waktu x{string.format("%.2f", avgTime)}, nilai x{string.format(
		"%.2f",
		avgValue
	)}, binatang x{string.format("%.2f", avgBeast)}`
)
print(
	"  kebun: semua herbal diracik jadi pil (batas atas), petak penuh dan tungku tidak membatasi; dibatasi stok bibit per pemain (12 rotasi/jam)"
)
print(
	"  binatang: 12 binatang terbaik terbuka (kondisi mapan setelah berhari-hari), Qi hanya saat online (jam efektif)"
)
print("  meditasi: laju dasar; urat: 2,5x untuk yang menang rebutan")
print("")

local ShopMath = shared("ShopMath")
-- Stok per pemain per rotasi dipantau lewat simulasi: peluang herbal muncul x batas pemain, dirata-rata 4000 rotasi.
local herbCapPerRotation = {}
do
	local N = 4000
	for slot = 1, N do
		for _, entry in ShopMath.generateStock(100000 + slot) do
			herbCapPerRotation[entry.herbId] = (herbCapPerRotation[entry.herbId] or 0)
				+ entry.perPlayerCap
		end
	end
	for id, v in herbCapPerRotation do
		herbCapPerRotation[id] = v / N
	end
end

local function bestGardenQiPerHour(tier)
	local plots = GardenMath.plotCapacity(UpgradeMath.legacyLevels(tier).garden) -- kapasitas lama (tanpa upgrade)
	local rotationsPerHour = 3600 / Config.ShopRotationSeconds
	-- daftar kandidat: Qi pil per detik petak, dibatasi stok
	local candidates = {}
	for _, herb in Herbs.List do
		local pill = FurnaceMath.qiPillValue(herb.id, 3, nil) * avgValue
		local growth = herb.growSeconds * avgTime
		local capPerRotation = herbCapPerRotation[herb.id] or 0
		table.insert(candidates, {
			herb = herb,
			qiPerPlotHour = pill * 3600 / growth,
			seedsPerHourCap = capPerRotation * rotationsPerHour,
			growth = growth,
			pill = pill,
		})
	end
	table.sort(candidates, function(a, b)
		return a.qiPerPlotHour > b.qiPerPlotHour
	end)
	local plotHoursLeft = plots -- petak-jam per jam
	local total = 0
	for _, c in candidates do
		if plotHoursLeft <= 0 then
			break
		end
		-- seeds per jam yang bisa ditanam dengan sisa petak: plotHoursLeft * 3600 / growth; dibatasi stok
		local plantable = plotHoursLeft * 3600 / c.growth
		local seeds = math.min(plantable, c.seedsPerHourCap)
		total += seeds * c.pill
		plotHoursLeft -= seeds * c.growth / 3600
	end
	return total
end

local function beastsQiPerHour(tier)
	local best = nil
	for _, beast in Beasts.List do
		if beast.unlockTier <= tier and EggMath.nestUnlocked(beast.id, tier) then
			best = beast
		end
	end
	if best == nil then
		return 0, nil
	end
	-- kelangkaan rata-rata sarang itu
	local weights = NestData.RarityWeights[best.id]
	local sum, tot = 0, 0
	for _, w in weights do
		sum += w.weight * Rarities.get(w.rarity).beastQiMult
		tot += w.weight
	end
	local perBeast = best.baseQiPerSecond * (sum / tot) * avgBeast * 3600
	return perBeast * NestData.MaxBeasts, best
end

print(
	string.format(
		"%-3s %-22s %12s %12s %12s %12s %12s %8s",
		"T",
		"Tingkat",
		"TARGET/jam",
		"meditasi",
		"+urat 2,5x",
		"kebun(pil)",
		"binatang",
		"sumber/target"
	)
)
for tierId = 1, Realms.TierCount do
	local target = Realms.expectedQiPerHour(tierId)
	local med = RoutineMath.meditationQiPerSecond(tierId) * 3600
	local vein = med * SpiritVein.QiMultiplier
	local garden = if tierId >= Furnace.UnlockTier then bestGardenQiPerHour(tierId) else 0
	local rawEat = 0
	if tierId == 1 then
		-- Mortal: makan mentah 50%
		rawEat = bestGardenQiPerHour(1) * Furnace.RawHerbEfficiency
	end
	local beasts, bestBeast = beastsQiPerHour(tierId)
	local total = med + garden + rawEat + beasts
	print(
		string.format(
			"%-3d %-22s %12.0f %12.0f %12.0f %12.0f %12.0f %7.2fx",
			tierId,
			Realms.getTier(tierId).name,
			target,
			med,
			vein,
			garden + rawEat,
			beasts,
			total / target
		)
	)
end
print("")
print(
	"Baca: kolom terakhir = (meditasi + kebun + binatang) / target. ~1x = sehat; jauh di atas = tingkat terlalu cepat; jauh di bawah = terlalu lambat."
)
print(
	"Urat 2,5x hanya untuk 3 pemain tiap 5 menit, jadi tidak masuk total; ditampilkan sebagai pembanding terhadap target."
)

print("")
print(
	"RINCIAN HERBAL (ukuran Normal x rata-rata): Qi pil, tumbuh (dtk), stok/jam, Qi/jam bila stok habis ditanam"
)
for _, herb in Herbs.List do
	local pill = FurnaceMath.qiPillValue(herb.id, 3, nil) * avgValue
	local cap = (herbCapPerRotation[herb.id] or 0) * 3600 / Config.ShopRotationSeconds
	print(
		string.format(
			"  %-16s r%d  pil %8.0f  tumbuh %6.0f  seeds/jam %6.1f  Qi/jam %9.0f  harga bibit %7d  jual %7d",
			herb.name,
			herb.rarity,
			pill,
			herb.growSeconds * avgTime,
			cap,
			pill * cap,
			herb.seedPrice,
			herb.sellValue
		)
	)
end
