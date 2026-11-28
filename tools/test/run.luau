--!nocheck
-- Uji logika murni di luar Studio. Jalankan dari akar proyek:  lune run tools/test/run.luau
-- Memuat modul dengan `require(script.Parent.X)` memakai pemuat kecil di bawah.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local SHARED = "src/shared"

local cache = {}

-- Membuat objek tiruan `script` untuk berkas di `path`: .Parent mengarah ke folder, nama anak ke modul.
local function makeNode(path: string)
	return setmetatable({ __path = path }, {
		__index = function(_, name)
			if name == "Parent" then
				return makeNode((string.gsub(path, "/[^/]+$", "")))
			end
			local asFile = `{path}/{name}.luau`
			local asInit = `{path}/{name}/init.luau`
			if fs.isFile(asFile) then
				return makeNode(asFile)
			elseif fs.isFile(asInit) then
				return makeNode(asInit)
			end
			return makeNode(`{path}/{name}`)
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

local failures = 0
local function check(condition: boolean, message: string)
	if condition then
		print(`  ok    {message}`)
	else
		failures += 1
		print(`  FAIL  {message}`)
	end
end

local function approx(a: number, b: number, tolerance: number): boolean
	return math.abs(a - b) <= tolerance * math.max(math.abs(a), math.abs(b), 1)
end

------------------------------------------------------------------ Realms
print("Realms")
local Realms = shared("Data/Realms")
check(Realms.TierCount == 8, "8 tingkat")
check(Realms.LevelsPerTier == 10, "10 level per tingkat")

local cumulativeDays = 0
for _, tier in Realms.Tiers do
	local sum = 0
	local previous = 0
	local increasing = true
	for level = 1, Realms.LevelsPerTier do
		local cost = Realms.qiForLevel(tier.id, level)
		sum += cost
		if cost < previous then
			increasing = false
		end
		previous = cost
	end
	check(
		approx(sum, tier.totalQi, 0.001),
		`{tier.name}: jumlah 10 level = totalQi ({sum} vs {tier.totalQi})`
	)
	check(increasing, `{tier.name}: biaya level tidak menurun`)

	cumulativeDays += tier.targetDays
	local perHour = Realms.expectedQiPerHour(tier.id)
	print(
		string.format(
			"        %-22s target %7.2f hari (kumulatif %6.1f)  butuh %9.0f Qi/jam efektif",
			tier.name,
			tier.targetDays,
			cumulativeDays,
			perHour
		)
	)
end
check(
	approx(cumulativeDays, 73.2, 0.01),
	`kumulatif sampai Immortal selesai ±73 hari ({string.format("%.1f", cumulativeDays)})`
)
local expectedDays = { 5 / 1440, 25 / 1440, 2 / 24, 3, 7, 14, 21, 28 }
for i, days in expectedDays do
	check(
		approx(Realms.Tiers[i].targetDays, days, 0.0001),
		`{Realms.Tiers[i].name}: targetDays sesuai spesifikasi`
	)
end
check(Realms.Tiers[1].breakthroughChance == 1, "terobosan pertama dijamin")
check(Realms.Tiers[8].breakthroughChance == 0, "tingkat tertinggi tidak punya terobosan")
for i = 1, Realms.TierCount - 1 do
	local c = Realms.Tiers[i].breakthroughChance
	check(c > 0 and c <= 1, `{Realms.Tiers[i].name}: peluang terobosan di (0,1]`)
end
check(Realms.isMaxTier(8) and not Realms.isMaxTier(7), "isMaxTier")

------------------------------------------------------------------ Data
print("Data")
local Rarities = shared("Data/Rarities")
local Sizes = shared("Data/Sizes")
local Herbs = shared("Data/Herbs")
local Beasts = shared("Data/Beasts")
local Mutations = shared("Data/Mutations")
local Phenomena = shared("Data/Phenomena")
local Products = shared("Data/Products")

check(#Rarities.List == 6, "6 kelangkaan")
local raritiesOrdered = true
for i, r in Rarities.List do
	if r.id ~= i then
		raritiesOrdered = false
	end
end
check(raritiesOrdered, "id kelangkaan sama dengan urutan")
check(#Herbs.List == 12, "12 herbal")
for rarityId = 1, 6 do
	check(#Herbs.byRarity(rarityId) == 2, `kelangkaan {rarityId}: tepat 2 herbal`)
end
local previousPrice = 0
local pricesIncrease = true
for _, herb in Herbs.List do
	if herb.seedPrice < previousPrice then
		pricesIncrease = false
	end
	previousPrice = herb.seedPrice
	check(Rarities.List[herb.rarity] ~= nil, `{herb.id}: kelangkaan valid`)
	check(herb.sellValue > herb.seedPrice, `{herb.id}: harga jual > harga bibit`)
end
check(pricesIncrease, "harga bibit naik mengikuti urutan")

-- Nilai jual rata-rata (menimbang ukuran) harus jelas lebih besar dari harga bibit.
local meanSizeMult = 0
for _, s in Sizes.List do
	meanSizeMult += s.weight / 100 * s.valueMult
end
for _, herb in Herbs.List do
	local ev = herb.sellValue * meanSizeMult
	check(
		ev >= herb.seedPrice * 1.3,
		`{herb.id}: nilai jual rata-rata {string.format("%.1f", ev)} >= 1,3 x bibit {herb.seedPrice}`
	)
end

-- Binatang: satu binatang Common/Normal tidak boleh melampaui 15% laju tingkat tempat ia terbuka.
for _, beast in Beasts.List do
	local perHour = beast.baseQiPerSecond * 3600
	local tierRate = Realms.expectedQiPerHour(beast.unlockTier)
	check(
		perHour <= tierRate * 0.15,
		`{beast.id}: {perHour} Qi/jam <= 15% laju tingkat {beast.unlockTier} ({string.format(
			"%.0f",
			tierRate * 0.15
		)})`
	)
end

local sizeWeight = 0
for _, s in Sizes.List do
	sizeWeight += s.weight
end
check(approx(sizeWeight, 100, 0.001), `bobot ukuran berjumlah 100 ({sizeWeight})`)
check(#Beasts.List == 4, "4 binatang roh")
for _, phenomenon in Phenomena.List do
	if phenomenon.mutationId ~= nil then
		check(
			Mutations.ById[phenomenon.mutationId] ~= nil,
			`{phenomenon.id}: mutasi '{phenomenon.mutationId}' ada`
		)
	end
end
check(Products.isEnabled("DoubleQi") == false, "produk belum punya id Roblox (nonaktif)")
local sellsProgress = false
for _, product in Products.List do
	local text = string.lower(product.key .. " " .. product.name .. " " .. product.description)
	if
		string.find(text, "tier")
		or string.find(text, "realm")
		or string.find(text, "level up")
		or string.find(text, "rank up")
	then
		sellsProgress = true
		print(`        produk mencurigakan: {product.key}`)
	end
end
check(not sellsProgress, "tidak ada produk yang menjual kenaikan tingkat kultivasi")

local seenIds = {}
local idsUnique = true
for _, product in Products.List do
	if product.robloxId ~= 0 then
		if seenIds[product.robloxId] then
			idsUnique = false
		end
		seenIds[product.robloxId] = true
	end
end
check(idsUnique, "id Roblox produk tidak ganda")

------------------------------------------------------------------ TableUtil
print("TableUtil")
local TableUtil = shared("Util/TableUtil")
local original = { a = 1, nested = { b = 2 }, list = { 1, 2, 3 } }
local copy = TableUtil.deepCopy(original)
copy.nested.b = 99
copy.list[1] = 42
check(original.nested.b == 2 and original.list[1] == 1, "deepCopy tidak berbagi tabel")

local profile = { tier = 3, stats = { qiGainedTotal = 500 }, eggs = { { beastId = "x" } } }
local template =
	{ tier = 1, level = 1, stats = { qiGainedTotal = 0, qiGainedMonth = 0 }, eggs = {}, plots = {} }
TableUtil.reconcile(profile, template)
check(profile.tier == 3, "reconcile: nilai lama tidak berubah")
check(profile.level == 1, "reconcile: kunci baru diisi")
check(
	profile.stats.qiGainedTotal == 500 and profile.stats.qiGainedMonth == 0,
	"reconcile: rekursif pada tabel bertingkat"
)
check(#profile.eggs == 1, "reconcile: larik tidak disentuh")
check(profile.plots ~= template.plots, "reconcile: default disalin, bukan dibagi")

------------------------------------------------------------------ WeightedRandom
print("WeightedRandom")
local WeightedRandom = shared("Util/WeightedRandom")
local entries = Sizes.weightedEntries()
local counts = {}
local N = 200000
math.randomseed(12345)
for _ = 1, N do
	local id = WeightedRandom.pick(entries, math.random)
	counts[id] = (counts[id] or 0) + 1
end
for _, s in Sizes.List do
	local observed = (counts[s.id] or 0) / N * 100
	check(
		math.abs(observed - s.weight) < math.max(0.15, s.weight * 0.08),
		`ukuran {s.name}: {string.format("%.2f", observed)}% (target {s.weight}%)`
	)
end

print("")
if failures > 0 then
	print(`{failures} pengujian GAGAL`)
	process.exit(1)
else
	print("semua pengujian lolos")
end
