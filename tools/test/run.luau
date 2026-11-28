--!nocheck
-- Uji logika murni di luar Studio. Jalankan dari akar proyek:  lune run tools/test/run.luau
-- Memuat modul dengan `require(script.Parent.X)` memakai pemuat kecil di bawah.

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
			if name == "Parent" then
				return makeNode((string.gsub(path, "/[^/]+$", "")))
			end
			local asFile = `{path}/{name}.luau`
			local asInit = `{path}/{name}/init.luau`
			if files[asFile] then
				return makeNode(asFile)
			elseif files[asInit] then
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

------------------------------------------------------------------ CultivationMath
print("CultivationMath")
local CM = shared("CultivationMath")

local function newState(tier, level, qi)
	return {
		tier = tier,
		level = level,
		qi = qi,
		breakthroughReadyAt = 0,
		lastBreakthroughAt = 0,
		firstBreakthroughDone = false,
		pills = { breakthrough = 1 },
	}
end

local st = newState(1, 1, 0)
local c1 = Realms.qiForLevel(1, 1)
local gained, applied = CM.addQi(st, c1)
check(gained == 1 and st.level == 2 and st.qi == 0, "Qi sebesar biaya level menaikkan 1 level")
check(approx(applied, c1, 0.0001), "Qi terpakai sama dengan yang ditambahkan")

st = newState(1, 1, 0)
gained = CM.addQi(st, c1 + 1.5)
check(st.level == 2 and approx(st.qi, 1.5, 0.0001), "kelebihan Qi terbawa ke level berikutnya")

st = newState(1, 1, 0)
gained, applied = CM.addQi(st, 1e9)
check(st.level == 10 and st.tier == 1, "Qi berlebih berhenti di level 10 dan tidak naik tingkat")
check(gained == 9, "9 level naik dari level 1 ke 10")
check(
	approx(applied, Realms.Tiers[1].totalQi, 0.0001),
	"Qi terpakai = total Qi tingkat (kelebihan hilang)"
)
check(CM.isReady(st), "level 10 penuh = siap terobosan")
local _, again = CM.addQi(st, 50)
check(again == 0, "Qi tidak bertambah saat sudah penuh")

for _, tier in Realms.Tiers do
	local s2 = newState(tier.id, 1, 0)
	CM.addQi(s2, tier.totalQi)
	check(CM.isReady(s2), `{tier.name}: totalQi tepat mengisi 10 level`)
end

-- Aturan terobosan
local function ready(tier)
	local s2 = newState(tier, 10, 0)
	s2.qi = CM.cost(s2)
	return s2
end
local ok, reason = CM.checkBreakthrough(newState(1, 5, 0), 1000)
check(not ok and reason == "not_ready", "belum penuh: not_ready")
ok, reason = CM.checkBreakthrough(ready(8), 1000)
check(not ok and reason == "max_tier", "tingkat tertinggi: max_tier")
local s3 = ready(2)
s3.pills.breakthrough = 0
ok, reason = CM.checkBreakthrough(s3, 1000)
check(not ok and reason == "no_pill", "tanpa pil: no_pill")
s3 = ready(2)
s3.breakthroughReadyAt = 2000
ok, reason = CM.checkBreakthrough(s3, 1000)
check(not ok and reason == "cooldown", "dalam jeda gagal: cooldown")
s3 = ready(5)
s3.lastBreakthroughAt = 1000
ok, reason = CM.checkBreakthrough(s3, 1000 + 3600)
check(not ok and reason == "too_soon", "jeda minimum tingkat 5: too_soon")
ok = CM.checkBreakthrough(s3, 1000 + Realms.Tiers[5].minGapSeconds)
check(ok, "setelah jeda minimum lewat: boleh")
ok = CM.checkBreakthrough(ready(1), 1000)
check(ok, "tingkat 1 penuh + pil: boleh")

-- Hasil terobosan
local s4 = ready(1)
local success = CM.resolveBreakthrough(s4, 5000, 0.9999)
check(
	success and s4.tier == 2 and s4.level == 1 and s4.qi == 0,
	"terobosan pertama selalu berhasil (peluang 100%)"
)
check(
	s4.pills.breakthrough == 0 and s4.firstBreakthroughDone and s4.lastBreakthroughAt == 5000,
	"pil terpakai dan penanda tersimpan"
)

local s5 = ready(2)
success = CM.resolveBreakthrough(s5, 5000, 0.95) -- peluang 0,9: roll 0,95 gagal
check(not success and s5.tier == 2 and s5.level == 10, "gagal: tingkat tidak berubah")
check(CM.isReady(s5), "gagal: Qi tetap penuh")
check(
	s5.breakthroughReadyAt == 5000 + Realms.Tiers[2].failCooldownSeconds,
	"gagal: jeda coba lagi dipasang"
)
check(s5.pills.breakthrough == 0, "gagal: pil tetap terpakai")
local s6 = ready(2)
success = CM.resolveBreakthrough(s6, 5000, 0.85)
check(success and s6.tier == 3, "roll di bawah peluang: berhasil")

------------------------------------------------------------------ Auras
print("Auras")
local Auras = shared("Data/Auras")
check(#Auras.Tiers == Realms.TierCount, "ada entri aura untuk tiap tingkat")
for i, tier in Realms.Tiers do
	check(
		Auras.Tiers[i].name == tier.name,
		`aura tingkat {i}: nama cocok dengan Realms ({tier.name})`
	)
end
check(
	approx(Auras.intensity(1), 0.4, 0.0001) and approx(Auras.intensity(10), 1, 0.0001),
	"intensitas 0,4 di level 1 dan 1,0 di level 10"
)
local monotonic = true
for level = 2, 10 do
	if Auras.intensity(level) <= Auras.intensity(level - 1) then
		monotonic = false
	end
end
check(monotonic, "intensitas naik tiap level")

local function validColor(c)
	if type(c) ~= "table" or #c ~= 3 then
		return false
	end
	for _, v in c do
		if type(v) ~= "number" or v < 0 or v > 255 then
			return false
		end
	end
	return true
end
local emitterFields = {
	"texture",
	"rate",
	"lifetime",
	"speed",
	"size",
	"transparency",
	"lightEmission",
	"spread",
	"accel",
	"offset",
}
for i = 2, 4 do
	local spec = Auras.Tiers[i]
	check(#spec.layers > 0, `aura {spec.name}: punya lapisan efek`)
	if spec.light then
		check(
			validColor(spec.light.color) and spec.light.brightness > 0,
			`aura {spec.name}: lampu valid`
		)
	end
	local layersOk = true
	for _, layer in spec.layers do
		if not validColor(layer.color) then
			layersOk = false
		end
		if layer.kind == "emitter" then
			for _, f in emitterFields do
				if layer[f] == nil then
					layersOk = false
					print(`        {spec.name}: emitter kekurangan '{f}'`)
				end
			end
		elseif layer.kind == "orbit" then
			if layer.radius == nil or layer.speed == nil or layer.size == nil or layer.y == nil then
				layersOk = false
			end
		elseif layer.kind == "trail" then
			if layer.lifetime == nil or layer.width == nil or layer.y == nil then
				layersOk = false
			end
		else
			layersOk = false
		end
	end
	check(layersOk, `aura {spec.name}: semua lapisan lengkap dan valid`)
end
local orb = Auras.Tiers[4].layers[1]
check(
	Auras.orbitCount(orb, 1) == 1 and Auras.orbitCount(orb, 10) == 4,
	"Golden Core: 1 bola di level 1, 4 bola di level 10"
)
check(Auras.orbitCount(Auras.Tiers[3].layers[1], 1) == 12, "Foundation: 12 garis putus-putus")

------------------------------------------------------------------ Tekstur partikel
print("Tekstur partikel")
-- Ekstensi .dna sudah tidak dimuat klien Roblox (status Failure di Studio); yang berlaku .dds.
-- Uji ini hanya menangkap regresi ekstensi; ketersediaan aset tetap harus dibuktikan di Studio.
local legacyTextures = {}
for path in files do
	if string.sub(path, -5) == ".luau" then
		local text = fs.readFile(path)
		if string.find(text, "rbxasset://textures/particles/[%w_]+%.dna") then
			table.insert(legacyTextures, path)
		end
	end
end
check(
	#legacyTextures == 0,
	`tidak ada tekstur partikel berekstensi .dna (ditemukan di: {table.concat(legacyTextures, ", ")})`
)

------------------------------------------------------------------ Rahasia tidak di modul shared
print("Rahasia")
-- Isi ReplicatedStorage terbaca semua klien. Daftar admin hanya boleh ada di src/server.
local sharedConfig = shared("Config")
check(sharedConfig.AdminUserIds == nil, "shared/Config tidak memuat AdminUserIds")
local leaked = {}
for path in files do
	if string.sub(path, 1, 11) == "src/shared/" and string.sub(path, -5) == ".luau" then
		if string.find(fs.readFile(path), "AdminUserIds", 1, true) then
			table.insert(leaked, path)
		end
	end
end
check(
	#leaked == 0,
	`tidak ada 'AdminUserIds' di src/shared (ditemukan di: {table.concat(leaked, ", ")})`
)

print("")
if failures > 0 then
	print(`{failures} pengujian GAGAL`)
	process.exit(1)
else
	print("semua pengujian lolos")
end
