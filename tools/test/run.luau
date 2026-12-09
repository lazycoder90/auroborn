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
	local path = `{SHARED}/{name}.luau`
	if not fs.isFile(path) then
		path = `{SHARED}/{name}/init.luau` -- modul folder (Rojo init.luau)
	end
	return load(path)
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

-- Binatang: satu binatang Common/Normal tidak boleh melampaui 25% laju tingkat tempat ia terbuka.
-- (M11, keputusan pemilik: batas dilonggarkan dari 15% ke 25% saat Qi binatang digandakan; 12 binatang tetap tidak menggantikan sumber lain.)
for _, beast in Beasts.List do
	local perHour = beast.baseQiPerSecond * 3600
	local tierRate = Realms.expectedQiPerHour(beast.unlockTier)
	check(
		perHour <= tierRate * 0.25,
		`{beast.id}: {perHour} Qi/jam <= 25% laju tingkat {beast.unlockTier} ({string.format(
			"%.0f",
			tierRate * 0.25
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
end
do
	-- M26: jumlah benda yang tumbuh per level (bola Golden Core, pilar Foundation, roda pedang Tribulation).
	local function layerOf(tierId: number, kind: string, shape: string?): any
		for _, layer in Auras.Tiers[tierId].layers do
			if layer.kind == kind and (shape == nil or layer.shape == shape) then
				return layer
			end
		end
		return nil
	end
	local orb = layerOf(4, "orbit", "ball")
	check(
		orb ~= nil and Auras.orbitCount(orb, 1) == 1 and Auras.orbitCount(orb, 10) == 4,
		"Golden Core: 1 bola di level 1, 4 bola di level 10"
	)
	local pillars = layerOf(3, "orbit", "pillar")
	check(
		pillars ~= nil
			and Auras.orbitCount(pillars, 1) == 2
			and Auras.orbitCount(pillars, 10) == 8
			and Auras.orbitCount(pillars, 9) <= 8,
		"Foundation: 2 pilar di level 1, 8 pilar (bagua) di level 10"
	)
	local wheel = layerOf(7, "fan")
	check(
		wheel ~= nil and Auras.orbitCount(wheel, 1) == 3 and Auras.orbitCount(wheel, 10) == 9,
		"Tribulation: roda 3 pedang di level 1, 9 pedang di level 10"
	)
	check(
		approx(Auras.grow({ 2, 11 }, 1), 2, 1e-9)
			and approx(Auras.grow({ 2, 11 }, 10), 11, 1e-9)
			and approx(Auras.grow({ 2, 11 }, 4), 5, 1e-9)
			and approx(Auras.grow({ 2, 11 }, 99), 11, 1e-9),
		"grow: linear dari level 1 ke 10, dijepit"
	)
	check(
		Auras.unlocked({ minLevel = 4 }, 3) == false
			and Auras.unlocked({ minLevel = 4 }, 4) == true
			and Auras.unlocked({}, 1) == true,
		"unlocked: lapisan ber-minLevel baru muncul di level itu"
	)
	check(
		approx(Auras.ghostHeight(1, 0, 3), 0, 1e-9)
			and approx(Auras.ghostHeight(7, 0, 3), 18, 1e-9)
			and approx(Auras.ghostHeight(7, 1, 2.7), 17.2, 1e-9),
		"ghostHeight: kaki salinan avatar tetap di tanah pada skala berapa pun"
	)
end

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

------------------------------------------------------------------ Slot aset gambar (M23)
print("Slot aset gambar")
do
	local AssetsD = shared("Data/Assets")
	local function validId(id: string): boolean
		return id == "" or string.match(id, "^rbxassetid://%d+$") ~= nil
	end
	local texCount, texOk = 0, true
	for name, slot in AssetsD.Textures do
		texCount += 1
		if
			not validId(slot.id)
			or not fs.isFile(`assets/textures/{slot.file}`)
			or (slot.fallback ~= "" and string.sub(slot.fallback, 1, 11) ~= "rbxasset://")
		then
			texOk = false
			print(`        tekstur '{name}' tidak valid atau berkasnya tidak ada`)
		end
	end
	check(texCount >= 16 and texOk, `tekstur: {texCount} slot, id valid, berkas PNG ada`)
	local iconCount, iconOk = 0, true
	for name, slot in AssetsD.Icons do
		iconCount += 1
		if not validId(slot.id) or not fs.isFile(`assets/textures/{slot.file}`) then
			iconOk = false
			print(`        ikon '{name}' tidak valid atau berkasnya tidak ada`)
		end
	end
	check(iconCount >= 33 and iconOk, `ikon: {iconCount} slot, id valid, berkas PNG ada`)
	-- Setiap PNG di assets/textures punya slot (tidak ada gambar yatim) dan pembuatnya menyebut namanya.
	local gen = fs.readFile("tools/textures/gen.py")
	local orphan = {}
	for _, dir in { "particles", "icons" } do
		local known = if dir == "particles" then AssetsD.Textures else AssetsD.Icons
		for _, file in fs.readDir(`assets/textures/{dir}`) do
			local name = string.gsub(file, "%.png$", "")
			local inGen = string.find(gen, `"{name}"`, 1, true) ~= nil
				or (
					string.match(name, "^tier_%d$") ~= nil
					and string.find(gen, "tier_", 1, true) ~= nil
				)
			if known[name] == nil or known[name].file ~= `{dir}/{file}` or not inGen then
				table.insert(orphan, `{dir}/{file}`)
			end
		end
	end
	check(#orphan == 0, `tiap PNG punya slot dan pembuat ({table.concat(orphan, ", ")})`)
	-- Slot buatan uji, supaya uji tetap berlaku setelah pemilik mengisi id slot asli.
	AssetsD.Textures._uji_kosong = { file = "x", id = "", fallback = "rbxasset://cadangan" }
	AssetsD.Textures._uji_isi =
		{ file = "x", id = "rbxassetid://7", fallback = "rbxasset://cadangan" }
	AssetsD.Icons._uji_isi = { file = "x", id = "rbxassetid://9" }
	check(
		AssetsD.texture("_uji_kosong") == "rbxasset://cadangan"
			and AssetsD.texture("_uji_isi") == "rbxassetid://7"
			and AssetsD.icon("_uji_isi") == "rbxassetid://9",
		"id kosong memakai cadangan; id terisi dipakai"
	)
	AssetsD.Textures._uji_kosong = nil
	AssetsD.Textures._uji_isi = nil
	AssetsD.Icons._uji_isi = nil
	check(
		not pcall(AssetsD.texture, "tidak_ada") and not pcall(AssetsD.icon, "tidak_ada"),
		"nama slot tak dikenal ditolak"
	)
	-- Tekstur bawaan hanya boleh ditulis di Data/Assets; modul lain memakai Assets.texture.
	local literal = {}
	for path in files do
		if
			string.sub(path, -5) == ".luau" and not string.find(path, "Data/Assets.luau", 1, true)
		then
			if string.find(fs.readFile(path), "rbxasset://textures/particles/", 1, true) then
				table.insert(literal, path)
			end
		end
	end
	check(#literal == 0, `tekstur partikel hanya lewat Data/Assets ({table.concat(literal, ", ")})`)
end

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

------------------------------------------------------------------ ItemKey
print("ItemKey")
local ItemKey = shared("ItemKey")
local key = ItemKey.make("moonleaf", 3, nil)
check(key == "moonleaf|3|none", "make: tanpa mutasi memakai 'none'")
local parsed = ItemKey.parse(key)
check(
	parsed ~= nil
		and parsed.herbId == "moonleaf"
		and parsed.sizeId == 3
		and parsed.mutationId == nil,
	"parse: kembali ke asal"
)
local parsed2 = ItemKey.parse(ItemKey.make("frost_lotus", 6, "umbral"))
check(
	parsed2 ~= nil and parsed2.mutationId == "umbral" and parsed2.sizeId == 6,
	"parse: dengan mutasi"
)
for _, bad in
	{
		"",
		"moonleaf",
		"moonleaf|3",
		"moonleaf|3|none|x",
		"nope|3|none",
		"moonleaf|0|none",
		"moonleaf|7|none",
		"moonleaf|3.5|none",
		"moonleaf|abc|none",
		"moonleaf|3|nomut",
		string.rep("a", 100),
	}
do
	check(ItemKey.parse(bad) == nil, `parse menolak '{string.sub(bad, 1, 24)}'`)
end
check(
	ItemKey.parse(nil) == nil and ItemKey.parse(42) == nil and ItemKey.parse({}) == nil,
	"parse menolak non-string"
)

------------------------------------------------------------------ SeededRandom
print("SeededRandom")
local SeededRandom = shared("Util/SeededRandom")
local r1, r2, r3 = SeededRandom.new(42), SeededRandom.new(42), SeededRandom.new(43)
local same, differs = true, false
for _ = 1, 100 do
	local a, b, c = r1(), r2(), r3()
	if a ~= b then
		same = false
	end
	if a ~= c then
		differs = true
	end
end
check(same, "seed sama menghasilkan deret sama")
check(differs, "seed berbeda menghasilkan deret berbeda")
local rr = SeededRandom.new(7)
local lo, hi, sum = 1, 0, 0
for _ = 1, 100000 do
	local v = rr()
	lo, hi, sum = math.min(lo, v), math.max(hi, v), sum + v
end
check(
	lo > 0 and hi < 1,
	`hasil selalu di (0,1) ({string.format("%.6f", lo)}..{string.format("%.6f", hi)})`
)
check(
	math.abs(sum / 100000 - 0.5) < 0.01,
	`rata-rata ±0,5 ({string.format("%.4f", sum / 100000)})`
)
check(
	SeededRandom.new(0)() > 0 and SeededRandom.new(-5)() > 0 and SeededRandom.new(2147483646)() > 0,
	"seed 0/negatif/batas tidak menghasilkan 0"
)

------------------------------------------------------------------ GardenMath
print("GardenMath")
local GM = shared("GardenMath")
local Config = shared("Config")
check(
	GM.plotCapacity(1) == 4 and GM.plotCapacity(2) == 6 and GM.plotCapacity(3) == 9,
	"kapasitas petak level 1-3 = 4, 6, 9"
)
check(GM.plotCapacity(4) == 12 and GM.plotCapacity(5) == 16, "kapasitas petak level 4-5 = 12, 16")
check(
	GM.plotCapacity(0) == 4 and GM.plotCapacity(99) == 16 and GM.plotCapacity(5, true) == 16,
	"kapasitas petak: level dijepit 1..5, pass tidak melewati petak fisik (16)"
)
check(
	GM.plotCapacity(5, true) <= Config.PlotsPerIsland,
	"kapasitas tidak melebihi petak fisik pulau"
)

check(GM.growSeconds("moonleaf", 3) == 45, "moonleaf Normal = 45 dtk")
check(GM.growSeconds("moonleaf", 1) == 36, "moonleaf Runt = 36 dtk")
check(GM.growSeconds("moonleaf", 6) == 112, "moonleaf Giant = 112 dtk (dibulatkan turun)")
check(GM.growSeconds("moonleaf", 3, 1.25) == 36, "percepat 25% = 36 dtk")
check(
	GM.growSeconds("moonleaf", 3, 0) == 45
		and GM.growSeconds("moonleaf", 3, 0 / 0) == 45
		and GM.growSeconds("moonleaf", 3, -2) == 45,
	"kecepatan 0/NaN/negatif dianggap 1"
)
check(GM.growSeconds("moonleaf", 3, 1e9) == 1, "lama tumbuh minimal 1 dtk")

local plot = GM.makePlot("moonleaf", 3, 1000)
check(plot.plantedAt == 1000 and plot.readyAt == 1045, "makePlot: readyAt = tanam + lama")
check(
	not GM.isReady(plot, 1044) and GM.isReady(plot, 1045) and GM.isReady(plot, 9999),
	"isReady tepat di batas readyAt"
)
check(
	GM.remainingSeconds(plot, 1000) == 45
		and GM.remainingSeconds(plot, 1030) == 15
		and GM.remainingSeconds(plot, 5000) == 0,
	"sisa waktu"
)
check(
	GM.progress(plot, 1000) == 0
		and approx(GM.progress(plot, 1022.5), 0.5, 0.0001)
		and GM.progress(plot, 2000) == 1,
	"kemajuan 0..1"
)
check(GM.progress(plot, 500) == 0, "kemajuan tidak negatif bila jam mundur")

check(GM.sellValue("moonleaf", 3, nil) == 16, "nilai moonleaf Normal = 16")
check(GM.sellValue("moonleaf", 1, nil) == 9, "nilai moonleaf Runt = 9 (di bawah harga bibit 10)")
check(GM.sellValue("moonleaf", 6, nil) == 80, "nilai moonleaf Giant = 80")
check(GM.sellValue("moonleaf", 3, "dewy") == 24, "mutasi Dewy x1,5 = 24")
check(GM.sellValue("void_peach", 6, "umbral") == 430000 * 5 * 6, "nilai tertinggi = 12.900.000")

local odds = GM.sizeOddsPercent()
local oddsSum, oddsMatches = 0, true
for i, o in odds do
	oddsSum += o.percent
	if not approx(o.percent, Sizes.List[i].weight, 0.0001) then
		oddsMatches = false
	end
end
check(approx(oddsSum, 100, 0.0001), "peluang ukuran berjumlah 100%")
check(oddsMatches, "peluang ukuran = bobot di Sizes (satu sumber)")
local luckOdds = GM.sizeOddsPercent(2)
check(
	luckOdds[6].percent > odds[6].percent and luckOdds[1].percent < odds[1].percent,
	"luck 2x menaikkan ukuran besar dan menurunkan kecil"
)
math.randomseed(2026)
local rolled, N = {}, 100000
for _ = 1, N do
	local id = GM.rollSize(math.random, nil)
	rolled[id] = (rolled[id] or 0) + 1
end
local rollOk = true
for i, o in odds do
	local observed = (rolled[i] or 0) / N * 100
	if math.abs(observed - o.percent) > math.max(0.2, o.percent * 0.08) then
		rollOk = false
	end
end
check(rollOk, "undian ukuran sesuai peluang yang ditampilkan")

local cheapest = GM.cheapestSeedPrice()
check(cheapest == 10, "bibit termurah = 10")
local function state(stones, seeds, herbs, plots)
	return { spiritStones = stones, seeds = seeds, herbs = herbs, plots = plots }
end
check(GM.isStuck(state(9, {}, {}, {}), cheapest), "buntu: 9 batu, tanpa apa pun")
check(not GM.isStuck(state(10, {}, {}, {}), cheapest), "tidak buntu: mampu beli bibit termurah")
check(not GM.isStuck(state(0, { moonleaf = 1 }, {}, {}), cheapest), "tidak buntu: punya bibit")
check(
	not GM.isStuck(state(0, {}, { ["moonleaf|3|none"] = 1 }, {}), cheapest),
	"tidak buntu: punya herbal untuk dijual"
)
check(not GM.isStuck(state(0, {}, {}, { ["1"] = {} }), cheapest), "tidak buntu: ada tanaman tumbuh")

------------------------------------------------------------------ Simulasi ekonomi: jebakan Runt
print("Simulasi ekonomi")
-- Pemain serakah: beli bibit termurah bila mampu, tanam, panen, jual. Satu "siklus" = satu bibit.
-- Mengembalikan (batu akhir, jumlah bantuan diberikan, jumlah siklus buntu tanpa penyelesaian,
-- apakah SETIAP bantuan menghasilkan pemain yang tidak lagi buntu dan benar-benar maju).
local function simulate(startStones, cycles, useRelief)
	local st = { spiritStones = startStones, seeds = {}, herbs = {}, plots = {} }
	local reliefs, unresolved = 0, 0
	local reliefAlwaysWorks = true
	for _ = 1, cycles do
		if st.spiritStones >= 10 then
			st.spiritStones -= 10
			st.seeds.moonleaf = (st.seeds.moonleaf or 0) + 1
		end
		if GM.isStuck(st, GM.cheapestSeedPrice()) then
			if not useRelief then
				unresolved += 1
				break
			end
			reliefs += 1
			st.seeds.moonleaf = (st.seeds.moonleaf or 0) + 1
			-- Properti yang diuji: setelah bantuan, pemain TIDAK lagi buntu...
			if GM.isStuck(st, GM.cheapestSeedPrice()) then
				reliefAlwaysWorks = false
			end
		end
		if (st.seeds.moonleaf or 0) > 0 then
			local before = st.spiritStones
			st.seeds.moonleaf -= 1
			local size = GM.rollSize(math.random, nil)
			st.spiritStones += GM.sellValue("moonleaf", size, nil)
			-- ...dan satu siklus penuh menambah uang (benar-benar maju, bukan berputar di tempat).
			if st.spiritStones <= before then
				reliefAlwaysWorks = false
			end
		end
	end
	return st.spiritStones, reliefs, unresolved, reliefAlwaysWorks
end
math.randomseed(99)
local stuckWithout, reliefTotal, alwaysWorks, minFinal = 0, 0, true, math.huge
local TRIALS = 2000
for _ = 1, TRIALS do
	local _, _, u0 = simulate(10, 200, false)
	if u0 > 0 then
		stuckWithout += 1
	end
	local stones, reliefs, _, works = simulate(10, 200, true)
	reliefTotal += reliefs
	if not works then
		alwaysWorks = false
	end
	minFinal = math.min(minFinal, stones)
end
print(
	`        tanpa bantuan: {stuckWithout}/{TRIALS} pemain (mulai 10 batu) terjebak; dengan bantuan: {reliefTotal} bantuan diberikan total`
)
check(stuckWithout > 0, "TANPA aturan bantuan, pemain miskin memang bisa terjebak (bug nyata)")
check(reliefTotal > 0, "aturan bantuan benar-benar terpakai dalam simulasi")
check(alwaysWorks, "setelah SETIAP bantuan pemain tidak lagi buntu dan satu siklus menambah uang")
check(
	minFinal >= 10,
	`dengan bantuan semua pemain berakhir mampu beli bibit (terendah: {minFinal} batu)`
)

-- Skenario nyata: tujuh pemain menguras bibit common, pemain baru datang dengan 50 batu dan tanpa apa pun.
local SMs = shared("ShopMath")
local drainSlot
for slot = 1000000, 1001000 do
	local ids = {}
	for _, e in SMs.generateStock(slot, nil) do
		ids[e.herbId] = true
	end
	if ids.moonleaf and ids.dewgrass then
		drainSlot = slot
		break
	end
end
local stock = SMs.generateStock(drainSlot, nil)
local remaining, bought = {}, {}
for _, e in stock do
	remaining[e.herbId] = e.stock
end
local totalBought = 0
for player = 1, 6 do
	bought[player] = {}
	local data = { spiritStones = 5000, seeds = {} }
	for _, e in stock do
		if e.herbId == "moonleaf" or e.herbId == "dewgrass" then
			local ok, _, cost = SMs.purchase(
				data,
				e,
				remaining[e.herbId],
				bought[player][e.herbId] or 0,
				4,
				Config.MaxItemCount
			)
			if ok then
				remaining[e.herbId] -= 4
				bought[player][e.herbId] = 4
				totalBought += 4
			end
		end
	end
end
check(
	remaining.moonleaf == 0 and remaining.dewgrass == 0,
	`6 pemain menghabiskan kedua bibit common (sisa {remaining.moonleaf}/{remaining.dewgrass})`
)
local newcomer = { spiritStones = 50, seeds = {}, herbs = {}, plots = {} }
local cheapestNow = SMs.cheapestAvailable(stock, remaining, nil)
print(
	`        bibit termurah yang tersedia bagi pemain baru: {cheapestNow} (termurah global: {GM.cheapestSeedPrice()})`
)
check(cheapestNow > 50, "pemain baru dengan 50 batu tidak mampu membeli apa pun yang tersedia")
check(
	not GM.isStuck(newcomer, GM.cheapestSeedPrice()),
	"ATURAN LAMA (harga termurah global) menganggapnya TIDAK buntu: celah yang dilaporkan audit"
)
check(
	GM.isStuck(newcomer, cheapestNow),
	"ATURAN BARU (termurah yang tersedia) menganggapnya buntu, jadi bantuan diberikan"
)
newcomer.seeds.moonleaf = 1
check(not GM.isStuck(newcomer, cheapestNow), "setelah diberi bibit, pemain tidak buntu lagi")
check(
	SMs.cheapestAvailable(stock, remaining, nil) == cheapestNow,
	"cheapestAvailable murni (tidak mengubah stok)"
)
-- Batas pribadi juga dihitung: pemain yang sudah mencapai batas common tidak bisa membeli common lagi.
local capped = { moonleaf = 4, dewgrass = 4 }
local freshRemaining = {}
for _, e in stock do
	freshRemaining[e.herbId] = e.stock
end
check(
	SMs.cheapestAvailable(stock, freshRemaining, capped) > 15,
	"pemain yang sudah mencapai batas common: termurah tersedia > harga common"
)
check(
	SMs.cheapestAvailable({}, {}, nil) == math.huge,
	"stok kosong: tidak ada yang tersedia (tak hingga)"
)

-- Pacing: untung per detik per petak naik seiring kelangkaan
local meanSize = 0
for _, sz in Sizes.List do
	meanSize += sz.weight / 100 * sz.valueMult
end
local bestByRarity = {}
print("        untung rata-rata per detik per petak:")
for _, herb in Herbs.List do
	local profitPerSec = (herb.sellValue * meanSize - herb.seedPrice) / herb.growSeconds
	bestByRarity[herb.rarity] = math.max(bestByRarity[herb.rarity] or 0, profitPerSec)
	print(
		string.format(
			"          %-16s kelangkaan %d  %7.3f batu/dtk",
			herb.id,
			herb.rarity,
			profitPerSec
		)
	)
end
local monotonic = true
for r = 2, 6 do
	if bestByRarity[r] <= bestByRarity[r - 1] then
		monotonic = false
	end
end
check(monotonic, "untung per detik terbaik naik tiap kelangkaan (ada alasan naik tingkat bibit)")

------------------------------------------------------------------ ShopMath
print("ShopMath")
local SM = shared("ShopMath")
local ShopData = shared("Data/Shop")
check(
	SM.slotIndex(0, 300) == 0 and SM.slotIndex(299, 300) == 0 and SM.slotIndex(300, 300) == 1,
	"slotIndex berganti tepat tiap 300 dtk"
)
check(SM.slotEndsAt(0, 300) == 300 and SM.slotEndsAt(5, 300) == 1800, "slotEndsAt")

local function signature(stock)
	local ids = {}
	for _, e in stock do
		table.insert(ids, e.herbId)
	end
	table.sort(ids)
	return table.concat(ids, ",")
end
local a1, a2 = SM.generateStock(5900000, nil), SM.generateStock(5900000, nil)
check(signature(a1) == signature(a2), "slot sama = stok sama (deterministik)")
local distinctSignatures, seen = 0, {}
for slot = 5900000, 5900199 do
	local sig = signature(SM.generateStock(slot, nil))
	if not seen[sig] then
		seen[sig] = true
		distinctSignatures += 1
	end
end
-- Keragaman: bobot kelangkaan membuat stok memang mirip antar-rotasi (common/uncommon hampir selalu ada),
-- jadi ukurannya bukan angka mutlak, melainkan PRNG tidak boleh jauh di bawah acak sungguhan.
math.randomseed(31337)
local baselineDistinct, baselineSeen = 0, {}
for _ = 1, 200 do
	local sig = signature(SM.generateStockWith(math.random))
	if not baselineSeen[sig] then
		baselineSeen[sig] = true
		baselineDistinct += 1
	end
end
print(
	`        keragaman 200 rotasi: PRNG deterministik {distinctSignatures} himpunan vs acak sungguhan {baselineDistinct}`
)
check(
	distinctSignatures >= baselineDistinct * 0.75,
	"PRNG deterministik tidak jauh kurang beragam dari acak sungguhan (>= 75%)"
)
check(
	distinctSignatures >= 20,
	"stok tidak membeku pada beberapa himpunan saja (>= 20 himpunan berbeda dari 200 rotasi)"
)
-- Tidak ada pola periodik pendek: stok slot n dan n+1 jarang identik.
local consecutiveSame = 0
for slot = 5900000, 5900998 do
	if signature(SM.generateStock(slot, nil)) == signature(SM.generateStock(slot + 1, nil)) then
		consecutiveSame += 1
	end
end
print(`        rotasi berurutan dengan himpunan identik: {consecutiveSame}/999`)
check(consecutiveSame < 200, "rotasi berurutan jarang identik (< 20%)")
check(
	signature(SM.generateStock(5900000, 1)) ~= signature(a1)
		or signature(SM.generateStock(5900000, 2)) ~= signature(a1),
	"salt isi-ulang menghasilkan stok lain"
)

local allSixDistinct, alwaysCommon, sortedByPrice, qtyOk = true, true, true, true
local herbCount, SLOTS_TESTED = {}, 4000
for slot = 1000000, 1000000 + SLOTS_TESTED - 1 do
	local stock = SM.generateStock(slot, nil)
	if #stock ~= ShopData.Slots then
		allSixDistinct = false
	end
	local ids, hasCommon = {}, false
	for i, e in stock do
		if ids[e.herbId] then
			allSixDistinct = false
		end
		ids[e.herbId] = true
		herbCount[e.herbId] = (herbCount[e.herbId] or 0) + 1
		local herb = Herbs.ById[e.herbId]
		if herb.rarity == 1 then
			hasCommon = true
		end
		local rule = ShopData.ByRarity[herb.rarity]
		if
			e.stock ~= rule.stock
			or e.perPlayerCap ~= rule.perPlayerCap
			or e.price ~= herb.seedPrice
		then
			qtyOk = false
		end
		if i > 1 and stock[i - 1].price > e.price then
			sortedByPrice = false
		end
	end
	if not hasCommon then
		alwaysCommon = false
	end
end
check(allSixDistinct, `{SLOTS_TESTED} slot: selalu {ShopData.Slots} herbal berbeda`)
check(alwaysCommon, `{SLOTS_TESTED} slot: SELALU ada bibit common (pemula tidak pernah buntu)`)
check(qtyOk, "jumlah stok, batas per pemain, dan harga sesuai aturan kelangkaan")
check(sortedByPrice, "stok terurut dari termurah")
print("        frekuensi muncul per herbal (dari 4000 rotasi):")
local mythicMax, commonMin = 0, 1
for _, herb in Herbs.List do
	local f = (herbCount[herb.id] or 0) / SLOTS_TESTED
	print(string.format("          %-16s kelangkaan %d  %5.1f%%", herb.id, herb.rarity, f * 100))
	if herb.rarity == 6 then
		mythicMax = math.max(mythicMax, f)
	end
	if herb.rarity == 1 then
		commonMin = math.min(commonMin, f)
	end
end
check(
	mythicMax < 0.15,
	`tiap herbal mythic muncul di <15% rotasi (maks {string.format("%.1f", mythicMax * 100)}%)`
)
check(
	commonMin > 0.6,
	`tiap herbal common muncul di >60% rotasi (min {string.format("%.1f", commonMin * 100)}%)`
)

local entry = { herbId = "moonleaf", stock = 12, price = 10, perPlayerCap = 4 }
local function buy(remaining, bought, qty, stones)
	return SM.checkPurchase(entry, remaining, bought, qty, stones)
end
local ok1 = buy(12, 0, 1, 10)
check(ok1, "beli 1 bibit dengan uang pas: boleh")
for _, bad in { 0, -1, 1.5, 11, 0 / 0, math.huge } do
	local ok, reason = buy(12, 0, bad, 1e9)
	check(not ok and reason == "bad_quantity", `jumlah {tostring(bad)} ditolak: bad_quantity`)
end
local ok2, r2 = buy(2, 0, 3, 1e9)
check(not ok2 and r2 == "sold_out", "stok kurang: sold_out")
local ok3, r3 = buy(12, 3, 2, 1e9)
check(not ok3 and r3 == "cap_reached", "melebihi batas per pemain: cap_reached")
local ok4, r4 = buy(12, 4, 1, 1e9)
check(not ok4 and r4 == "cap_reached", "batas per pemain sudah tercapai: cap_reached")
local ok5, r5 = buy(12, 0, 2, 19)
check(not ok5 and r5 == "not_enough_stones", "uang kurang: not_enough_stones")
check(select(1, buy(12, 2, 2, 20)), "tepat mencapai batas per pemain: boleh")

------------------------------------------------------------------ InventorySanitize
print("InventorySanitize")
local IS = shared("InventorySanitize")
check(
	IS.amount(5.9, 100) == 5 and IS.amount(-3, 100) == 0 and IS.amount(0 / 0, 100) == 0,
	"amount: pecahan dibulatkan turun, negatif/NaN = 0"
)
check(
	IS.amount(math.huge, 100) == 0
		and IS.amount(-math.huge, 100) == 0
		and IS.amount("12", 100) == 0
		and IS.amount(nil, 100) == 0,
	"amount: tak hingga/non-angka = 0"
)
check(IS.amount(1e30, 1000) == 1000, "amount: dibatasi maksimum")

local clean = {
	spiritStones = 50,
	seeds = { moonleaf = 2 },
	herbs = { ["moonleaf|3|none"] = 4 },
	plots = { ["1"] = { herbId = "moonleaf", plantedAt = 100, readyAt = 145, sizeId = 3 } },
}
local copy = TableUtil.deepCopy(clean)
local repairsClean = IS.repair(copy)
check(#repairsClean == 0, "data bersih: tidak ada perbaikan")
check(
	copy.spiritStones == 50
		and copy.seeds.moonleaf == 2
		and copy.herbs["moonleaf|3|none"] == 4
		and copy.plots["1"] ~= nil,
	"data bersih: isi tidak berubah"
)

local dirty = {
	spiritStones = 0 / 0,
	seeds = { moonleaf = -5, ghost_herb = 3, dewgrass = 2.7, jade_bamboo = math.huge },
	herbs = {
		["moonleaf|3|none"] = 4,
		["bad key"] = 2,
		["moonleaf|9|none"] = 1,
		["dewgrass|2|dewy"] = -1,
	},
	plots = {
		["1"] = { herbId = "moonleaf", plantedAt = 100, readyAt = 145, sizeId = 3 },
		["2"] = { herbId = "ghost", plantedAt = 100, readyAt = 145, sizeId = 3 },
		["3"] = { herbId = "moonleaf", plantedAt = 100, readyAt = 0 / 0, sizeId = 3 },
		["17"] = { herbId = "moonleaf", plantedAt = 100, readyAt = 145, sizeId = 3 },
		["x"] = { herbId = "moonleaf", plantedAt = 100, readyAt = 145, sizeId = 3 },
		["4"] = "bukan tabel",
	},
}
local repairsDirty = IS.repair(dirty)
check(#repairsDirty > 0, `data rusak: ada perbaikan ({#repairsDirty})`)
check(dirty.spiritStones == 0, "NaN di spiritStones menjadi 0")
check(
	dirty.seeds.moonleaf == nil and dirty.seeds.ghost_herb == nil and dirty.seeds.jade_bamboo == nil,
	"bibit negatif/asing/tak hingga dibuang"
)
check(dirty.seeds.dewgrass == 2, "bibit pecahan dibulatkan turun")
check(
	dirty.herbs["moonleaf|3|none"] == 4
		and dirty.herbs["bad key"] == nil
		and dirty.herbs["moonleaf|9|none"] == nil
		and dirty.herbs["dewgrass|2|dewy"] == nil,
	"herbal: hanya kunci valid dengan jumlah positif yang tersisa"
)
check(
	dirty.plots["1"] ~= nil
		and dirty.plots["2"] == nil
		and dirty.plots["3"] == nil
		and dirty.plots["17"] == nil
		and dirty.plots["x"] == nil
		and dirty.plots["4"] == nil,
	"petak: hanya yang valid (indeks 1..16, data lengkap) yang tersisa"
)
local survivors = 0
for _ in dirty.plots do
	survivors += 1
end
check(survivors == 1, "tepat 1 petak valid bertahan")
local nilData = { spiritStones = 5 }
IS.repair(nilData)
check(
	type(nilData.seeds) == "table"
		and type(nilData.herbs) == "table"
		and type(nilData.plots) == "table",
	"tabel yang hilang dibuat kosong"
)
local weird = { spiritStones = 1, seeds = "x", herbs = 5, plots = true }
local rw = IS.repair(weird)
check(
	type(weird.seeds) == "table"
		and type(weird.herbs) == "table"
		and type(weird.plots) == "table"
		and #rw >= 3,
	"tipe salah diganti tabel kosong dan dilaporkan"
)

------------------------------------------------------------------ NumberFormat
print("NumberFormat")
local NF = shared("Util/NumberFormat")
check(
	NF.compact(0) == "0" and NF.compact(999) == "999" and NF.compact(12.7) == "12",
	"angka < 1000 bulat turun"
)
check(NF.compact(1000) == "1.0K" and NF.compact(1500) == "1.5K", "K")
check(NF.compact(999949) == "999.9K", "999.949 belum naik akhiran")
check(NF.compact(999950) == "1.0M", "999.950 naik ke 1.0M (bukan 1000.0K)")
check(NF.compact(999999) == "1.0M", "999.999 -> 1.0M")
check(NF.compact(999999999) == "1.0B", "akhiran B")
check(NF.compact(2.5e6, 2) == "2.50M", "desimal 2")
check(NF.compact(1234567, 0) == "1M", "desimal 0")
check(
	NF.compact(1.5e18) == "1.5Qi" or NF.compact(1.5e18) == "1500.0Qa",
	"melewati akhiran terakhir tidak galat"
)
check(NF.compact(-1500) == "-1.5K" and NF.compact(-0.4) == "0", "negatif")
check(NF.compact(0 / 0) == "0" and NF.compact(math.huge) == "∞", "NaN dan tak hingga tidak galat")
check(
	NF.clock(0) == "0:00"
		and NF.clock(59) == "0:59"
		and NF.clock(60) == "1:00"
		and NF.clock(3725) == "1:02:05",
	"clock m:ss dan h:mm:ss"
)
check(
	NF.clock(0.2) == "0:01" and NF.clock(-5) == "0:00",
	"clock membulatkan ke atas, tidak negatif"
)
check(
	NF.duration(0) == "0s"
		and NF.duration(5) == "5s"
		and NF.duration(59) == "59s"
		and NF.duration(60) == "1m 0s"
		and NF.duration(260) == "4m 20s"
		and NF.duration(3599) == "59m 59s"
		and NF.duration(3600) == "1h 0m"
		and NF.duration(7500) == "2h 5m"
		and NF.duration(86399) == "23h 59m"
		and NF.duration(86400) == "1d 0h"
		and NF.duration(90000) == "1d 1h",
	"duration dua satuan terbesar (s, m s, h m, d h)"
)
check(
	NF.duration(0.2) == "1s" and NF.duration(-5) == "0s" and NF.duration(0 / 0) == "0s",
	"duration membulatkan ke atas, tidak negatif, NaN -> 0s"
)

------------------------------------------------------------------ Seed non-linear, kunci kanonik, aksi kebun
do
	print("Perbaikan audit M3")
	local SRnd = shared("Util/SeededRandom")
	local firsts = {}
	for slot = 0, 9 do
		firsts[slot + 1] = SRnd.new(SM.seedForSlot(slot, nil))()
	end
	-- Selisih dihitung secara melingkar (modulo 1): deret linear mengelilingi [0,1) dengan langkah tetap, sehingga
	-- selisih mentahnya berubah hanya karena lompatan melewati 1 (itu yang membuat uji lama lolos padahal seharusnya gagal).
	local diffs, sawtooth = {}, true
	for i = 2, #firsts do
		diffs[i - 1] = (firsts[i] - firsts[i - 1]) % 1
	end
	for i = 2, #diffs do
		local gap = math.abs(diffs[i] - diffs[1])
		if math.min(gap, 1 - gap) > 1e-6 then
			sawtooth = false
		end
	end
	check(not sawtooth, "undian pertama slot berurutan TIDAK berselisih tetap (tidak linear)")
	check(
		SM.seedForSlot(123, nil) == SM.seedForSlot(123, nil)
			and SM.seedForSlot(123, nil) ~= SM.seedForSlot(124, nil),
		"seedForSlot deterministik dan berbeda antar-slot"
	)
	check(SM.seedForSlot(123, nil) ~= SM.seedForSlot(123, 1), "salt mengubah seed")
	check(
		signature(SM.generateStock(77, 1)) == signature(SM.generateStock(77, 1)),
		"stok dengan salt yang sama tetap deterministik"
	)

	for _, bad in
		{
			"moonleaf|0x3|none",
			"moonleaf|3.0|none",
			"moonleaf|3e0|none",
			"moonleaf|+3|none",
			"moonleaf|03|none",
			"moonleaf| 3 |none",
			"moonleaf|3|none ",
		}
	do
		check(ItemKey.parse(bad) == nil, `ItemKey menolak kunci non-kanonik '{bad}'`)
	end
	check(
		ItemKey.parse("moonleaf|3|none") ~= nil and ItemKey.parse("frost_lotus|6|umbral") ~= nil,
		"ItemKey tetap menerima kunci kanonik"
	)

	local canonical = {
		spiritStones = 1,
		seeds = {},
		herbs = {},
		plots = {
			["1"] = { herbId = "moonleaf", plantedAt = 1, readyAt = 2, sizeId = 3 },
			["1.0"] = { herbId = "moonleaf", plantedAt = 1, readyAt = 2, sizeId = 3 },
			["0x2"] = { herbId = "moonleaf", plantedAt = 1, readyAt = 2, sizeId = 3 },
			[" 2 "] = { herbId = "moonleaf", plantedAt = 1, readyAt = 2, sizeId = 3 },
			["02"] = { herbId = "moonleaf", plantedAt = 1, readyAt = 2, sizeId = 3 },
		},
	}
	IS.repair(canonical)
	local plotKeys = {}
	for k in canonical.plots do
		table.insert(plotKeys, k)
	end
	check(
		#plotKeys == 1 and plotKeys[1] == "1",
		"sanitasi petak: hanya kunci kanonik yang bertahan ('1.0', '0x2', ' 2 ', '02' dibuang)"
	)

	local GA = shared("GardenActions")
	local function fresh()
		return { spiritStones = 0, seeds = { moonleaf = 2 }, herbs = {}, plots = {} }
	end
	local d = fresh()
	local okP, whyP = GA.plant(d, 1, "moonleaf", 3, 1000, nil)
	check(
		okP and d.seeds.moonleaf == 1 and d.plots["1"].readyAt == 1045,
		"plant: memakai 1 bibit dan mengatur readyAt"
	)
	local okP2, whyP2 = GA.plant(d, 1, "moonleaf", 3, 1000, nil)
	check(
		not okP2 and whyP2 == "occupied" and d.seeds.moonleaf == 1,
		"plant di petak terisi: occupied, bibit tidak berkurang"
	)
	local okP3, whyP3 = GA.plant(d, 2, "dewgrass", 3, 1000, nil)
	check(
		not okP3 and whyP3 == "no_seed" and d.plots["2"] == nil,
		"plant tanpa bibit: no_seed, petak tetap kosong"
	)
	GA.plant(d, 2, "moonleaf", 1, 1000, nil)
	check(d.seeds.moonleaf == nil, "bibit terakhir dihapus dari tabel (bukan 0)")
	check(
		GA.harvest(d, 1, 1044) == nil and d.plots["1"] ~= nil,
		"harvest sebelum siap: tidak ada yang terjadi"
	)
	check(
		GA.harvest(d, 1, 1045) == "moonleaf|3|none"
			and d.plots["1"] == nil
			and d.herbs["moonleaf|3|none"] == 1,
		"harvest tepat di readyAt"
	)
	check(GA.harvest(d, 1, 9999) == nil, "harvest petak kosong: nil")
	check(
		GA.harvestAll(d, 4, 9999) == 1 and d.herbs["moonleaf|1|none"] == 1,
		"harvestAll memanen sisa petak siap"
	)
	check(GA.harvestAll(d, 4, 9999) == 0, "harvestAll tanpa yang siap: 0")
	local lockedPlot = fresh()
	GA.plant(lockedPlot, 5, "moonleaf", 3, 0, nil)
	check(
		GA.harvestAll(lockedPlot, 4, 9999) == 0 and lockedPlot.plots["5"] ~= nil,
		"harvestAll hanya sampai kapasitas (petak 5 di luar kapasitas 4 tidak dipanen)"
	)

	local s1 = {
		spiritStones = 100,
		seeds = {},
		herbs = { ["moonleaf|1|none"] = 3, ["moonleaf|2|none"] = 2 },
		plots = {},
	}
	local e1, n1 = GA.sell(s1, "moonleaf|1|none", 2)
	check(
		e1 == 18 and n1 == 2 and s1.herbs["moonleaf|1|none"] == 1 and s1.spiritStones == 118,
		"sell 2 Runt = 18, sisa 1"
	)
	local e2, n2 = GA.sell(s1, "moonleaf|1|none", 999999)
	check(
		e2 == 9 and n2 == 1 and s1.herbs["moonleaf|1|none"] == nil,
		"jumlah berlebih dijepit ke yang dimiliki (dibayar 9, bukan 9x999999)"
	)
	for _, badCount in { 0 / 0, -5, 0, math.huge * 0 } do
		local before = s1.spiritStones
		local ee, nn = GA.sell(s1, "moonleaf|2|none", badCount)
		check(
			ee == 0 and nn == 0 and s1.spiritStones == before,
			`sell count {tostring(badCount)}: tidak ada yang terjadi`
		)
	end
	local eAll, nAll = GA.sellAll(s1)
	check(
		eAll == 26 and nAll == 2 and next(s1.herbs) == nil,
		"sellAll menjual semua (2 Small = 26) dan mengosongkan herbal"
	)
	check(select(2, GA.sellAll(s1)) == 0, "sellAll saat kosong: 0")
	local capData = {
		spiritStones = Config.MaxStones - 5,
		seeds = {},
		herbs = { ["moonleaf|6|none"] = 10 },
		plots = {},
	}
	GA.sell(capData, "moonleaf|6|none", 10)
	check(
		capData.spiritStones == Config.MaxStones,
		"uang dijepit di MaxStones (tidak melewati batas presisi)"
	)

	-- Fuzz: urutan aksi acak (termasuk masukan aneh) tidak boleh melanggar invarian apa pun.
	math.randomseed(2027)
	local herbIds = {}
	for _, h in Herbs.List do
		table.insert(herbIds, h.id)
	end
	local weirdCounts = { 0, 1, 2, 5, -1, 1.5, 0 / 0, math.huge, 1e300 }
	local fuzzOk, fuzzMsg = true, ""
	for trial = 1, 300 do
		local fd = { spiritStones = math.random(0, 500), seeds = {}, herbs = {}, plots = {} }
		local now = 1000
		for _ = 1, 120 do
			local op = math.random(1, 5)
			if op == 1 then
				fd.seeds[herbIds[math.random(#herbIds)]] = math.random(0, 3) -- bibit acak (termasuk 0)
			elseif op == 2 then
				GA.plant(
					fd,
					math.random(1, 6),
					herbIds[math.random(#herbIds)],
					math.random(1, 6),
					now,
					nil
				)
			elseif op == 3 then
				now += math.random(0, 4000)
				GA.harvestAll(fd, math.random(1, 6), now)
			elseif op == 4 then
				local keys = {}
				for k in fd.herbs do
					table.insert(keys, k)
				end
				if #keys > 0 then
					GA.sell(fd, keys[math.random(#keys)], weirdCounts[math.random(#weirdCounts)])
				end
			else
				GA.sellAll(fd)
			end
			-- invarian
			local bad = nil
			if
				type(fd.spiritStones) ~= "number"
				or fd.spiritStones ~= fd.spiritStones
				or fd.spiritStones < 0
				or fd.spiritStones > Config.MaxStones
			then
				bad = "stones"
			end
			for _, t in { fd.seeds, fd.herbs } do
				for k, v in t do
					if
						type(v) ~= "number"
						or v ~= v
						or v ~= math.floor(v)
						or v < 0
						or v > Config.MaxItemCount
					then
						bad = "count " .. tostring(k) .. "=" .. tostring(v)
					end
				end
			end
			for k in fd.herbs do
				if ItemKey.parse(k) == nil then
					bad = "bad herb key " .. k
				end
			end
			for k in fd.plots do
				if tonumber(k) == nil or k ~= tostring(tonumber(k)) then
					bad = "bad plot key " .. k
				end
			end
			if bad then
				fuzzOk, fuzzMsg = false, `trial {trial}: {bad}`
				break
			end
		end
		if not fuzzOk then
			break
		end
	end
	check(fuzzOk, `fuzz 300x120 aksi acak: semua invarian terjaga {fuzzMsg}`)

	-- Pembelian murni: pengecekan dan penerapan atomik
	local pd = { spiritStones = 100, seeds = {} }
	local pe = { herbId = "moonleaf", stock = 12, price = 10, perPlayerCap = 4 }
	local okB, whyB, costB = SM.purchase(pd, pe, 12, 0, 3, Config.MaxItemCount)
	check(
		okB and costB == 30 and pd.spiritStones == 70 and pd.seeds.moonleaf == 3,
		"purchase: biaya 30, saldo 70, bibit 3"
	)
	local okB2, whyB2, costB2 = SM.purchase(pd, pe, 12, 3, 2, Config.MaxItemCount)
	check(
		not okB2
			and whyB2 == "cap_reached"
			and costB2 == 0
			and pd.spiritStones == 70
			and pd.seeds.moonleaf == 3,
		"purchase ditolak: data TIDAK berubah"
	)
	local broke = { spiritStones = 9, seeds = {} }
	check(
		not select(1, SM.purchase(broke, pe, 12, 0, 1, Config.MaxItemCount))
			and broke.spiritStones == 9
			and next(broke.seeds) == nil,
		"purchase uang kurang: data tidak berubah"
	)
	local okEdge =
		SM.purchase({ spiritStones = 1e6, seeds = {} }, pe, 12, 0, 10, Config.MaxItemCount)
	check(not okEdge, "purchase qty 10 melebihi batas pribadi 4: ditolak")
	local bigCap = { herbId = "moonleaf", stock = 99, price = 1, perPlayerCap = 99 }
	check(
		select(
			1,
			SM.purchase({ spiritStones = 1e6, seeds = {} }, bigCap, 99, 0, 10, Config.MaxItemCount)
		),
		"purchase qty = 10 persis (batas MaxBuyQuantity): diterima"
	)
	check(
		not select(
			1,
			SM.purchase({ spiritStones = 1e6, seeds = {} }, bigCap, 99, 0, 11, Config.MaxItemCount)
		),
		"purchase qty 11: ditolak"
	)
	local nearMax = { spiritStones = 100, seeds = { moonleaf = Config.MaxItemCount - 1 } }
	SM.purchase(nearMax, bigCap, 99, 0, 5, Config.MaxItemCount)
	check(nearMax.seeds.moonleaf == Config.MaxItemCount, "jumlah bibit dijepit di MaxItemCount")

	-- Pengurasan stok oleh banyak pemain berurutan: stok dan batas pribadi tidak pernah terlampaui.
	local ds = SM.generateStock(drainSlot, nil)
	local rem, bgt = {}, {}
	for _, e in ds do
		rem[e.herbId] = e.stock
	end
	local invariantOk = true
	for round = 1, 3 do
		for player = 1, 12 do
			bgt[player] = bgt[player] or {}
			for _, e in ds do
				local pdata = { spiritStones = 1e9, seeds = {} }
				local ok = SM.purchase(
					pdata,
					e,
					rem[e.herbId],
					bgt[player][e.herbId] or 0,
					math.random(1, 3),
					Config.MaxItemCount
				)
				if ok then
					local q = pdata.seeds[e.herbId]
					rem[e.herbId] -= q
					bgt[player][e.herbId] = (bgt[player][e.herbId] or 0) + q
				end
				if rem[e.herbId] < 0 or (bgt[player][e.herbId] or 0) > e.perPlayerCap then
					invariantOk = false
				end
			end
		end
	end
	check(
		invariantOk,
		"12 pemain x 3 putaran membeli acak: stok tidak pernah negatif dan batas pribadi tidak pernah terlampaui"
	)
end

------------------------------------------------------------------ M4: tungku, pil, makan mentah
do
	print("Tungku (M4)")
	local FM = shared("FurnaceMath")
	local FA = shared("FurnaceActions")
	local FD = shared("Data/Furnace")

	check(
		FM.slotCapacity(1, 1) == 0 and FM.slotCapacity(1, 5) == 0 and FM.slotCapacity(2, 1) == 1,
		"slot tungku: 0 di Mortal (berapa pun level), 1 di level 1"
	)
	check(
		FM.slotCapacity(4, 2) == 2 and FM.slotCapacity(4, 3) == 2 and FM.slotCapacity(5, 4) == 3,
		"slot tungku: level 2 = 2, level 3 = 2 (borongan), level 4 = 3"
	)
	check(
		FM.slotCapacity(8, 5) == 3
			and FM.slotCapacity(8, 5, true) == 4
			and FM.slotCapacity(8, 99) == 3,
		"slot tungku: level 5 = 3, pass +1 = 4 (= Data/Furnace.MaxSlots), level dijepit"
	)
	check(
		FM.brewSeconds("moonleaf", 3, 1, 3) == FM.brewSeconds("moonleaf", 3, 1, 1) * 3
			and FM.brewSeconds("moonleaf", 3, 1.2, 5) < FM.brewSeconds("moonleaf", 3, 1, 5),
		"seduh borongan: waktu x jumlah herbal (tanpa Qi baru); kecepatan 1,2 lebih cepat"
	)
	check(FM.canEatRaw(1) and not FM.canEatRaw(2), "makan mentah hanya di tingkat 1")

	check(
		FM.qiPillValue("moonleaf", 3, nil) == 20 and FM.qiPillValue("moonleaf", 1, nil) == 12,
		"nilai pil: moonleaf Normal 20, Runt 12"
	)
	check(FM.qiPillValue("moonleaf", 3, "dewy") == 30, "nilai pil dengan mutasi Dewy x1,5 = 30")
	check(
		FM.qiPillValue("void_peach", 6, "umbral") == 650000 * 5 * 6,
		"nilai pil tertinggi = 19.500.000"
	)
	check(FM.rawQiValue("moonleaf", 3, nil) == 10, "makan mentah = 50% pil (10)")
	check(FM.rawQiValue("moonleaf", 1, nil) >= 1, "makan mentah minimal 1")
	check(
		FM.brewSeconds("moonleaf", 3) == 27 and FM.brewSeconds("moonleaf", 6) == 67,
		"waktu seduh moonleaf: Normal 27 dtk, Giant 67 dtk"
	)
	check(
		FM.brewSeconds("moonleaf", 3, 0) == 27
			and FM.brewSeconds("moonleaf", 3, 0 / 0) == 27
			and FM.brewSeconds("moonleaf", 3, 1e9) == 1,
		"kecepatan tidak sah dianggap 1; minimal 1 dtk"
	)

	check(
		FM.parsePillKey("breakthrough").kind == "breakthrough" and FM.parsePillKey("qi|18").qi == 18,
		"parsePillKey: bentuk kanonik"
	)
	for _, bad in
		{
			"",
			"qi",
			"qi|",
			"qi|0",
			"qi|-5",
			"qi|018",
			"qi|1.5",
			"qi|0x10",
			"qi| 5",
			"qi|5 ",
			"Qi|5",
			"breakthrough ",
			"pill",
			string.rep("9", 40),
		}
	do
		check(FM.parsePillKey(bad) == nil, `parsePillKey menolak '{string.sub(bad, 1, 20)}'`)
	end
	check(
		FM.parsePillKey(nil) == nil and FM.parsePillKey(5) == nil and FM.parsePillKey({}) == nil,
		"parsePillKey menolak non-string"
	)

	-- Seduh pil Qi
	local function newData(tier)
		return { tier = tier, level = 1, qi = 0, herbs = {}, pills = {}, furnace = {} }
	end
	local fd = newData(1)
	fd.herbs["moonleaf|3|none"] = 2
	local okF, whyF = FA.brewQi(fd, 1, "moonleaf|3|none", 100, nil)
	check(
		not okF and whyF == "locked" and fd.herbs["moonleaf|3|none"] == 2,
		"tungku terkunci di tingkat 1: tidak ada yang berubah"
	)
	fd.tier = 2
	check(
		select(2, FA.brewQi(fd, 2, "moonleaf|3|none", 100, nil)) == "bad_slot",
		"slot 2 belum terbuka di tingkat 2: bad_slot"
	)
	check(
		select(2, FA.brewQi(fd, 0, "moonleaf|3|none", 100, nil)) == "bad_slot"
			and select(2, FA.brewQi(fd, 1.5, "moonleaf|3|none", 100, nil)) == "bad_slot",
		"slot 0 dan 1,5: bad_slot"
	)
	check(
		select(2, FA.brewQi(fd, 1, "ghost|3|none", 100, nil)) == "no_herb"
			and select(2, FA.brewQi(fd, 1, "dewgrass|3|none", 100, nil)) == "no_herb",
		"herbal fiktif / tidak dimiliki: no_herb"
	)
	local okB1 = FA.brewQi(fd, 1, "moonleaf|3|none", 100, nil)
	check(
		okB1
			and fd.herbs["moonleaf|3|none"] == 1
			and fd.furnace["1"].readyAt == 127
			and fd.furnace["1"].output == "qi|20",
		"brewQi: 1 herbal terpakai, siap 27 dtk, output qi|20"
	)
	check(
		select(2, FA.brewQi(fd, 1, "moonleaf|3|none", 100, nil)) == "occupied"
			and fd.herbs["moonleaf|3|none"] == 1,
		"slot terisi: occupied, herbal tidak berkurang"
	)
	check(
		FA.collect(fd, 1, 126) == nil and fd.furnace["1"] ~= nil,
		"collect sebelum siap: tidak ada yang terjadi"
	)
	check(
		FA.collect(fd, 1, 127) == "qi|20" and fd.furnace["1"] == nil and fd.pills["qi|20"] == 1,
		"collect tepat di readyAt: pil masuk, slot kosong"
	)
	check(FA.collect(fd, 1, 9999) == nil, "collect slot kosong: nil")

	-- Pakai pil
	check(
		select(1, FA.usePill(fd, "qi|20", 1)) == 20 and fd.pills["qi|20"] == nil,
		"usePill 1: +20 Qi, tabel dibersihkan"
	)
	fd.pills["qi|20"] = 5
	local q1, n1 = FA.usePill(fd, "qi|20", 99)
	check(
		q1 == 100 and n1 == 5 and fd.pills["qi|20"] == nil,
		"usePill jumlah berlebih dijepit ke yang dimiliki (5 x 20 = 100)"
	)
	fd.pills["qi|20"] = 5
	for _, badCount in { 0, -1, 0 / 0, math.huge * 0 } do
		local q, n = FA.usePill(fd, "qi|20", badCount)
		check(
			q == 0 and n == 0 and fd.pills["qi|20"] == 5,
			`usePill count {tostring(badCount)}: tidak ada yang terjadi`
		)
	end
	fd.pills.breakthrough = 1
	check(
		select(1, FA.usePill(fd, "breakthrough", 1)) == 0 and fd.pills.breakthrough == 1,
		"Pil Terobosan tidak bisa dipakai sebagai Pil Qi"
	)
	check(select(1, FA.usePill(fd, "qi|999", 1)) == 0, "usePill pil yang tidak dimiliki: 0")
	check(select(1, FA.usePill(fd, "qi|0x14", 1)) == 0, "usePill kunci non-kanonik ditolak")

	-- Makan mentah
	local rd = newData(1)
	rd.herbs["moonleaf|3|none"] = 3
	local rq, rn = FA.eatRaw(rd, "moonleaf|3|none", 2)
	check(
		rq == 20 and rn == 2 and rd.herbs["moonleaf|3|none"] == 1,
		"eatRaw 2 moonleaf Normal = 20 Qi"
	)
	local rq2, rn2 = FA.eatRaw(rd, "moonleaf|3|none", 999)
	check(
		rq2 == 10 and rn2 == 1 and rd.herbs["moonleaf|3|none"] == nil,
		"eatRaw jumlah berlebih dijepit (hanya sisa 1)"
	)
	rd.tier = 2
	rd.herbs["moonleaf|3|none"] = 3
	local _, _, whyRaw = FA.eatRaw(rd, "moonleaf|3|none", 1)
	check(
		whyRaw == "not_allowed" and rd.herbs["moonleaf|3|none"] == 3,
		"eatRaw di tingkat 2: not_allowed, herbal tidak berkurang"
	)
	rd.tier = 1
	-- Penjepitan: "Use all"/"Eat all" tidak boleh membuang Qi melewati batas level 10.
	do
		local Realms = require("../../src/shared/Data/Realms")
		local fit =
			{ tier = 1, level = 10, qi = 0, herbs = {}, pills = { ["qi|10"] = 50 }, furnace = {} }
		local room = Realms.qiForLevel(1, 10) -- sisa ruang Qi (level 10, progres 0)
		local gq, used = FA.usePill(fit, "qi|10", 50)
		check(
			used == math.ceil(room / 10) and gq == used * 10 and fit.pills["qi|10"] == 50 - used,
			"usePill dijepit ke jumlah yang muat (sisa pil tetap di tas)"
		)
		check(used < 50, "uji penjepitan bermakna: tumpukan lebih besar dari yang muat")
		local fit2 = {
			tier = 1,
			level = 10,
			qi = room - 1,
			herbs = { ["moonleaf|3|none"] = 9 },
			pills = {},
			furnace = {},
		}
		local _, eatN = FA.eatRaw(fit2, "moonleaf|3|none", 9)
		check(
			eatN == 1 and fit2.herbs["moonleaf|3|none"] == 8,
			"eatRaw: hanya 1 herbal muat saat tinggal 1 Qi"
		)
	end
	for _, badCount in { 0, -2, 0 / 0 } do
		local q, n, why = FA.eatRaw(rd, "moonleaf|3|none", badCount)
		check(
			q == 0 and n == 0 and why == "bad_count" and rd.herbs["moonleaf|3|none"] == 3,
			`eatRaw count {tostring(badCount)}: bad_count, tidak berubah`
		)
	end
	check(
		select(3, FA.eatRaw(rd, "ghost|3|none", 1)) == "bad_item"
			and select(3, FA.eatRaw(rd, "dewgrass|3|none", 1)) == "no_herb",
		"eatRaw item fiktif / tidak dimiliki"
	)

	-- Pil Terobosan
	local bd = newData(2)
	check(
		select(2, FA.brewBreakthrough(bd, 1, 0)) == "not_enough_herbs",
		"terobosan tanpa herbal: not_enough_herbs"
	)
	bd.herbs["jade_bamboo|1|none"] = 1 -- Runt uncommon
	bd.herbs["jade_bamboo|3|none"] = 1
	bd.herbs["ember_root|2|none"] = 1
	bd.herbs["moonleaf|3|none"] = 9 -- common: tidak memenuhi resep tingkat 2 (butuh uncommon)
	check(
		FA.countHerbsOfRarity(bd, 2) == 3 and FA.countHerbsOfRarity(bd, 1) == 9,
		"countHerbsOfRarity menghitung per kelangkaan"
	)
	local before = TableUtil.deepCopy(bd)
	bd.herbs["ember_root|2|none"] = nil
	check(
		select(2, FA.brewBreakthrough(bd, 1, 0)) == "not_enough_herbs"
			and bd.herbs["jade_bamboo|1|none"] == 1
			and next(bd.furnace) == nil,
		"herbal kurang (2 dari 3): ditolak dan TIDAK ada yang dikonsumsi"
	)
	bd.herbs["ember_root|2|none"] = 1
	local okBT, whyBT = FA.brewBreakthrough(bd, 1, 1000)
	check(
		okBT
			and bd.furnace["1"].kind == "breakthrough"
			and bd.furnace["1"].readyAt == 1120
			and bd.furnace["1"].output == "breakthrough",
		"terobosan tingkat 2: seduh 120 dtk, output breakthrough"
	)
	check(
		bd.herbs["jade_bamboo|1|none"] == nil
			and bd.herbs["jade_bamboo|3|none"] == nil
			and bd.herbs["ember_root|2|none"] == nil
			and bd.herbs["moonleaf|3|none"] == 9,
		"tepat 3 herbal uncommon terpakai (termurah dulu), common tidak tersentuh"
	)
	check(select(2, FA.brewBreakthrough(bd, 1, 1000)) == "occupied", "slot terisi: occupied")
	bd.tier = 4 -- dua slot
	bd.furnace = { ["1"] = bd.furnace["1"] }
	bd.herbs["azure_orchid|3|none"] = 9
	check(
		select(2, FA.brewBreakthrough(bd, 2, 1000)) == "already_brewing",
		"tidak bisa menyeduh Pil Terobosan kedua selagi satu diseduh"
	)
	check(
		FA.collect(bd, 1, 1119) == nil
			and FA.collect(bd, 1, 1120) == "breakthrough"
			and bd.pills.breakthrough == 1,
		"collect terobosan: pil masuk saat siap"
	)
	check(
		select(2, FA.brewBreakthrough(bd, 1, 1200)) == "already_have",
		"memegang 1 Pil Terobosan: tidak boleh menyeduh lagi (anti-timbun)"
	)
	bd.pills.breakthrough = nil
	check(
		select(1, FA.brewBreakthrough(bd, 1, 1200)),
		"setelah pil dipakai, boleh menyeduh lagi (resep tingkat 4: epic)"
	)
	local nr = newData(8)
	nr.herbs["void_peach|3|none"] = 9
	check(select(2, FA.brewBreakthrough(nr, 1, 0)) == "no_recipe", "tingkat 8 (puncak): no_recipe")
	check(
		select(2, FA.brewBreakthrough(newData(1), 1, 0)) == "locked",
		"tingkat 1: tungku terkunci (pakai pil awal)"
	)

	-- Resep dapat dicapai lewat toko (kelangkaan yang diminta harus benar-benar muncul)
	print("        keterjangkauan resep Pil Terobosan lewat toko (dari 4000 rotasi):")
	local rarityPresence = {}
	for slot = 2000000, 2003999 do
		local seenR = {}
		for _, e in SM.generateStock(slot, nil) do
			seenR[Herbs.ById[e.herbId].rarity] = true
		end
		for r in seenR do
			rarityPresence[r] = (rarityPresence[r] or 0) + 1
		end
	end
	local recipesReachable = true
	for fromTier = 2, 7 do
		local recipe = FD.BreakthroughRecipes[fromTier]
		local presence = (rarityPresence[recipe.rarity] or 0) / 4000
		print(
			string.format(
				"          tingkat %d -> %d: %d x kelangkaan %d, muncul di %.1f%% rotasi, seduh %d dtk",
				fromTier,
				fromTier + 1,
				recipe.count,
				recipe.rarity,
				presence * 100,
				recipe.brewSeconds
			)
		)
		if presence < 0.03 then
			recipesReachable = false
		end
	end
	check(
		recipesReachable,
		"setiap resep Pil Terobosan memakai kelangkaan yang muncul di toko (>= 3% rotasi)"
	)

	-- Pacing: Qi/jam per slot tungku dekat target tingkat tempat kelangkaan itu relevan
	print("        Qi/jam satu slot tungku (rata-rata ukuran) vs target tingkat:")
	local timeMean = 0
	for _, sz in Sizes.List do
		timeMean += sz.weight / 100 * sz.timeMult
	end
	local rarityTier = { 2, 3, 4, 5, 6, 7 } -- kelangkaan 1..6 -> tingkat tempat ia mulai relevan
	local pacingOk = true
	for _, herb in Herbs.List do
		local brew = herb.growSeconds * FD.QiBrewFactor * timeMean
		local perHour = herb.pillQi * meanSize / brew * 3600
		local tier = rarityTier[herb.rarity]
		local target = Realms.expectedQiPerHour(tier)
		local ratio = perHour / target
		print(
			string.format(
				"          %-16s %9.0f Qi/jam  tingkat %d target %8.0f  rasio %.2fx",
				herb.id,
				perHour,
				tier,
				target,
				ratio
			)
		)
		if ratio < 0.6 or ratio > 1.6 then
			pacingOk = false
		end
	end
	check(
		pacingOk,
		"satu slot tungku menghasilkan 0,6x-1,6x target Qi/jam tingkat tempat kelangkaannya relevan"
	)
	local rawPerHour = FM.rawQiValue("moonleaf", 3, nil)
		/ (Herbs.ById.moonleaf.growSeconds * timeMean)
		* 3600
		* 4
	print(
		string.format(
			"        makan mentah di Mortal (4 petak moonleaf): ±%.0f Qi/jam vs target tingkat 1 %.0f",
			rawPerHour,
			Realms.expectedQiPerHour(1)
		)
	)
	check(
		Realms.Tiers[1].totalQi / rawPerHour * 60 <= 5,
		"tingkat 1 (100 Qi) selesai dalam <= 5 menit dengan 4 petak moonleaf dimakan mentah"
	)

	-- Fuzz: urutan aksi tungku acak tidak boleh melanggar invarian
	math.randomseed(4242)
	local herbKeys = {}
	for _, h in Herbs.List do
		for sz = 1, 6 do
			table.insert(herbKeys, ItemKey.make(h.id, sz, nil))
		end
	end
	local weird = { 0, 1, 2, 5, -1, 1.5, 0 / 0, math.huge, 1e300 }
	local fuzzOk2, fuzzMsg2 = true, ""
	for trial = 1, 300 do
		local d2 =
			{ tier = math.random(1, 8), level = 1, qi = 0, herbs = {}, pills = {}, furnace = {} }
		local now2 = 1000
		for _ = 1, 150 do
			local op = math.random(1, 7)
			if op == 1 then
				d2.herbs[herbKeys[math.random(#herbKeys)]] = math.random(0, 6)
			elseif op == 2 then
				FA.brewQi(d2, math.random(0, 3), herbKeys[math.random(#herbKeys)], now2, nil)
			elseif op == 3 then
				FA.brewBreakthrough(d2, math.random(0, 3), now2)
			elseif op == 4 then
				now2 += math.random(0, 20000)
				FA.collectAll(d2, now2)
			elseif op == 5 then
				local pk = {}
				for k in d2.pills do
					table.insert(pk, k)
				end
				if #pk > 0 then
					FA.usePill(d2, pk[math.random(#pk)], weird[math.random(#weird)])
				end
			elseif op == 6 then
				FA.eatRaw(d2, herbKeys[math.random(#herbKeys)], weird[math.random(#weird)])
			else
				d2.tier = math.random(1, 8)
			end
			local bad = nil
			for _, t in { d2.herbs, d2.pills } do
				for k, v in t do
					if
						type(v) ~= "number"
						or v ~= v
						or v ~= math.floor(v)
						or v < 0
						or v > Config.MaxItemCount
					then
						bad = "count " .. tostring(k) .. "=" .. tostring(v)
					end
				end
			end
			for k in d2.herbs do
				if ItemKey.parse(k) == nil then
					bad = "herb key " .. k
				end
			end
			for k in d2.pills do
				if FM.parsePillKey(k) == nil then
					bad = "pill key " .. k
				end
			end
			if (d2.pills.breakthrough or 0) > 1 then
				bad = "lebih dari 1 Pil Terobosan"
			end
			local brewingBT = 0
			for k, b in d2.furnace do
				if
					tonumber(k) == nil
					or k ~= tostring(tonumber(k))
					or tonumber(k) < 1
					or tonumber(k) > FD.MaxSlots
				then
					bad = "slot key " .. k
				end
				if b.kind == "breakthrough" then
					brewingBT += 1
				end
			end
			if brewingBT > 1 then
				bad = "lebih dari 1 Pil Terobosan diseduh"
			end
			if bad then
				fuzzOk2, fuzzMsg2 = false, `trial {trial}: {bad}`
				break
			end
		end
		if not fuzzOk2 then
			break
		end
	end
	check(fuzzOk2, `fuzz tungku 300x150 aksi acak: semua invarian terjaga {fuzzMsg2}`)

	-- Sanitasi pil dan tungku
	local sd = {
		spiritStones = 1,
		seeds = {},
		herbs = {},
		plots = {},
		pills = {
			breakthrough = 7,
			["qi|20"] = 3,
			["qi|018"] = 2,
			["qi|-4"] = 1,
			ghost = 4,
			["qi|5"] = -2,
			["qi|6"] = 0 / 0,
		},
		furnace = {
			["1"] = { kind = "qi", startedAt = 1, readyAt = 28, output = "qi|20" },
			["2"] = { kind = "breakthrough", startedAt = 1, readyAt = 2, output = "qi|20" }, -- kind tidak cocok dengan output
			["5"] = { kind = "qi", startedAt = 1, readyAt = 28, output = "qi|20" }, -- slot di luar MaxSlots (4)
			["1.0"] = { kind = "qi", startedAt = 1, readyAt = 28, output = "qi|20" },
			["x"] = "bukan tabel",
		},
	}
	local repS = IS.repair(sd)
	check(sd.pills.breakthrough == 1, "sanitasi: Pil Terobosan dibatasi 1")
	check(
		sd.pills["qi|20"] == 3
			and sd.pills["qi|018"] == nil
			and sd.pills["qi|-4"] == nil
			and sd.pills.ghost == nil
			and sd.pills["qi|5"] == nil
			and sd.pills["qi|6"] == nil,
		"sanitasi pil: hanya kunci kanonik dengan jumlah positif"
	)
	local furnaceKeys = {}
	for k in sd.furnace do
		table.insert(furnaceKeys, k)
	end
	check(
		#furnaceKeys == 1 and furnaceKeys[1] == "1",
		"sanitasi tungku: hanya seduhan valid di slot kanonik yang bertahan"
	)
	check(#repS > 0, "sanitasi melaporkan perbaikan")
	local clean2 = {
		spiritStones = 1,
		seeds = {},
		herbs = {},
		plots = {},
		pills = { breakthrough = 1 },
		furnace = {},
	}
	check(
		#IS.repair(clean2) == 0 and clean2.pills.breakthrough == 1,
		"data bersih (pil awal) tidak berubah dan tidak dilaporkan"
	)
	local oldProfile = { spiritStones = 5, seeds = {}, herbs = {}, plots = {} }
	IS.repair(oldProfile)
	check(
		type(oldProfile.pills) == "table" and type(oldProfile.furnace) == "table",
		"profil lama tanpa pills/furnace: dibuat kosong"
	)
end

-- M5: telur, altar tetas, sarang, binatang
do
	print("M5 telur dan binatang")
	local EM = shared("EggMath")
	local EA = shared("EggActions")
	local NestData = shared("Data/Nest")
	local BeastsData = shared("Data/Beasts")

	local function newData(tier)
		return { tier = tier, eggs = {}, beasts = {}, hatchery = {} }
	end

	-- Undian: hanya kelangkaan yang diizinkan sarang, distribusi mendekati bobot
	local seen = {}
	local rngState = 12345
	local function rng()
		rngState = (rngState * 48271) % 2147483647
		return rngState / 2147483647
	end
	local counts = { 0, 0, 0, 0, 0, 0 }
	for _ = 1, 4000 do
		local egg = EM.rollEgg("spirit_chicken", rng)
		counts[egg.rarity] += 1
		seen[egg.sizeId] = true
	end
	check(
		counts[4] == 0 and counts[5] == 0 and counts[6] == 0,
		"sarang ayam tidak menjatuhkan epic ke atas"
	)
	check(approx(counts[1] / 4000, 0.70, 0.04), `ayam common sekitar 70% ({counts[1] / 40}%)`)
	check(approx(counts[3] / 4000, 0.05, 0.02), "ayam rare sekitar 5%")
	local distinctSizes = 0
	for _ in seen do
		distinctSizes += 1
	end
	check(
		distinctSizes >= 4,
		`ukuran telur ikut diundi ({distinctSizes} ukuran berbeda dari 4000 undian)`
	)
	local wolfEpic = 0
	for _ = 1, 4000 do
		if EM.rollEgg("spirit_wolf", rng).rarity == 4 then
			wolfEpic += 1
		end
	end
	check(wolfEpic > 0, "sarang serigala bisa menjatuhkan epic")
	check(not pcall(EM.rollEgg, "phoenix"), "sarang yang tidak ada: galat jelas")

	-- Validasi bentuk
	check(EM.isValidEgg({ beastId = "spirit_chicken", rarity = 1, sizeId = 3 }), "telur valid")
	for _, bad in
		{
			{ beastId = "spirit_chicken", rarity = 0, sizeId = 3 },
			{ beastId = "spirit_chicken", rarity = 1.5, sizeId = 3 },
			{ beastId = "spirit_chicken", rarity = 1, sizeId = 99 },
			{ beastId = "phoenix", rarity = 1, sizeId = 3 },
			{ beastId = "nope", rarity = 1, sizeId = 3 },
			{ beastId = "spirit_chicken", rarity = 0 / 0, sizeId = 3 },
			{ beastId = 5, rarity = 1, sizeId = 3 },
		}
	do
		check(
			not EM.isValidEgg(bad),
			`telur tidak valid ditolak ({tostring(bad.beastId)}/{tostring(bad.rarity)}/{tostring(
				bad.sizeId
			)})`
		)
	end
	check(not EM.isValidEgg("x") and not EM.isValidEgg(nil), "bukan tabel ditolak")
	check(
		EM.isValidEgg({ beastId = "spirit_chicken", rarity = 6, sizeId = 3 }),
		"bentuk telur longgar: ayam mythic tetap sah (item lama tidak dihapus sanitasi)"
	)
	check(
		not EM.isDroppableEgg({ beastId = "spirit_chicken", rarity = 6, sizeId = 3 }),
		"ayam mythic: tidak mungkin dijatuhkan sarang (isDroppableEgg)"
	)
	check(
		EM.isDroppableEgg({ beastId = "young_dragon", rarity = 6, sizeId = 3 })
			and not EM.isDroppableEgg({ beastId = "young_dragon", rarity = 2, sizeId = 3 }),
		"naga: hanya kelangkaan 3-6 yang bisa dijatuhkan"
	)
	check(
		EM.isDroppableEgg(shared("Data/Missions").Login[7].egg),
		"telur hadiah login bisa dijatuhkan sarangnya"
	)
	-- Sanitasi TIDAK menghapus item sah yang kelangkaannya kini di luar bobot sarang (penyetelan M11 aman)
	local keep = {
		herbs = {},
		seeds = {},
		plots = {},
		pills = {},
		furnace = {},
		hatchery = {},
		spiritStones = 1,
		eggs = { { beastId = "spirit_chicken", rarity = 6, sizeId = 3 } },
		beasts = { { beastId = "young_dragon", rarity = 1, sizeId = 3, hatchedAt = 0 } },
	}
	shared("InventorySanitize").repair(keep)
	check(
		#keep.eggs == 1 and #keep.beasts == 1,
		"sanitasi mempertahankan telur/binatang sah walau kelangkaan di luar bobot sarang saat ini"
	)

	-- Pembukaan sarang dan slot
	check(
		EM.nestUnlocked("spirit_chicken", 1) and not EM.nestUnlocked("spirit_wolf", 2),
		"ayam sejak tingkat 1, serigala belum di tingkat 2"
	)
	check(EM.nestUnlocked("spirit_wolf", 3), "serigala terbuka di tingkat 3")
	check(
		EM.nestUnlocked("spirit_crane", 5) and not EM.nestUnlocked("spirit_crane", 4),
		"bangau terbuka di tingkat 5"
	)
	check(
		EM.nestUnlocked("young_dragon", 7) and not EM.nestUnlocked("young_dragon", 6),
		"naga muda terbuka di tingkat 7"
	)
	check(not EM.nestUnlocked("phoenix", 8), "sarang yang tidak ada tidak pernah terbuka")
	check(
		EM.hatchSlots(1) == 1 and EM.hatchSlots(2) == 2 and EM.hatchSlots(3) == 2,
		"slot altar: level 1 = 1, level 2-3 = 2"
	)
	check(
		EM.hatchSlots(4) == 3 and EM.hatchSlots(5) == 4 and EM.hatchSlots(5, true) == 5,
		"slot altar: level 4 = 3, level 5 = 4, pass +1 = 5 (= Nest.HatchSlotsMax)"
	)

	-- Rumus
	local e = { beastId = "spirit_chicken", rarity = 2, sizeId = 3 }
	check(EM.hatchSeconds(e) == 120, "tetas ayam ukuran Normal = 120 dtk")
	check(
		EM.hatchSeconds(e, 2) == 60
			and EM.hatchSeconds(e, 0 / 0) == 120
			and EM.hatchSeconds(e, -1) == 120,
		"kecepatan: x2 separuh; NaN/negatif diabaikan"
	)
	check(approx(EM.qiPerSecond(e), 0.06 * 1.5 * 1, 1e-9), "Qi/detik ayam uncommon Normal = 0,09")

	-- Aksi tas -> altar -> binatang
	local d = newData(1)
	check(EA.addEgg(d, e) and #d.eggs == 1, "addEgg masuk tas")
	check(
		select(2, EA.addEgg(d, { beastId = "x", rarity = 1, sizeId = 3 })) == "bad_egg"
			and #d.eggs == 1,
		"addEgg telur rusak ditolak"
	)
	for _ = 1, 20 do
		EA.addEgg(d, e)
	end
	check(
		#d.eggs == NestData.MaxEggs and select(2, EA.addEgg(d, e)) == "eggs_full",
		"tas telur penuh: eggs_full"
	)
	local before = #d.eggs
	check(
		select(2, EA.place(d, 0, 1, 100)) == "bad_egg"
			and select(2, EA.place(d, before + 1, 1, 100)) == "bad_egg",
		"place indeks luar: bad_egg"
	)
	check(
		select(2, EA.place(d, 1, 2, 100)) == "bad_slot"
			and select(2, EA.place(d, 1, 0 / 0, 100)) == "bad_slot"
			and select(2, EA.place(d, 1, 1.5, 100)) == "bad_slot",
		"place slot 2 di tingkat 1 / NaN / pecahan: bad_slot"
	)
	check(#d.eggs == before and next(d.hatchery) == nil, "penolakan tidak mengubah data")
	check(EA.place(d, 1, 1, 100), "place ke slot 1")
	check(
		#d.eggs == before - 1 and d.hatchery["1"].readyAt == 220,
		"telur pindah ke altar, siap 120 dtk kemudian"
	)
	check(select(2, EA.place(d, 1, 1, 101)) == "occupied", "slot terisi: occupied")
	check(
		select(2, EA.collect(d, 1, 219)) == "not_ready" and d.hatchery["1"] ~= nil,
		"collect sebelum siap: not_ready"
	)
	check(
		select(2, EA.collect(d, 2, 300)) == "bad_slot"
			and select(2, EA.collect(d, 0 / 0, 300)) == "bad_slot",
		"collect slot di luar kapasitas / NaN: bad_slot"
	)
	d.tier = 4
	check(select(2, EA.collect(d, 2, 300)) == "empty", "slot 2 kosong: empty")
	d.tier = 1
	-- beasts_full: telur tidak boleh hilang
	for i = 1, NestData.MaxBeasts do
		d.beasts[i] = { beastId = "spirit_chicken", rarity = 1, sizeId = 3, hatchedAt = 0 }
	end
	local beastRes, why = EA.collect(d, 1, 300)
	check(
		beastRes == nil and why == "beasts_full" and d.hatchery["1"] ~= nil,
		"binatang penuh: telur tetap di altar"
	)
	d.beasts = {}
	local got = EA.collect(d, 1, 220)
	check(
		got ~= nil and got.beastId == "spirit_chicken" and d.hatchery["1"] == nil and #d.beasts == 1,
		"collect tepat di readyAt: binatang masuk, altar kosong"
	)
	check(approx(EA.totalQiPerSecond(d), 0.09, 1e-9), "total Qi/detik dari binatang")

	-- Sarang
	local nest = { beastId = "spirit_chicken", eggs = {}, lastRefillAt = 0 }
	EA.refillNest(nest, 1000, rng)
	check(
		#nest.eggs == NestData.EggsPerNest and nest.lastRefillAt == 1000,
		"refill mengisi penuh dan mencatat waktu"
	)
	check(
		not EA.refillDue(nest, 1000 + NestData.RefillSeconds - 1)
			and EA.refillDue(nest, 1000 + NestData.RefillSeconds),
		"refillDue tepat 300 dtk"
	)
	check(not EA.refillDue(nest, 500), "jam mundur: belum waktunya")
	local taken = EA.takeFromNest(nest)
	check(taken ~= nil and #nest.eggs == NestData.EggsPerNest - 1, "takeFromNest mengurangi 1")
	EA.returnToNest(nest, taken :: any)
	check(#nest.eggs == NestData.EggsPerNest, "returnToNest mengembalikan")
	local extra = EA.returnToNest(nest, { beastId = "spirit_chicken", rarity = 1, sizeId = 3 })
	check(
		extra == false and #nest.eggs == NestData.EggsPerNest,
		"returnToNest tidak melebihi isi ulang (anti-duplikasi) dan melapor false"
	)
	check(
		EA.returnToNest({ beastId = "spirit_chicken", eggs = {}, lastRefillAt = 0 }, e) == true,
		"returnToNest pada sarang tidak penuh: true"
	)
	for _ = 1, 10 do
		EA.takeFromNest(nest)
	end
	check(EA.takeFromNest(nest) == nil, "sarang kosong: nil")

	-- Konservasi: telur tidak tercipta/hilang dalam aksi acak (fuzz)
	for seed = 1, 200 do
		math.randomseed(seed)
		local fd = newData(math.random(1, 8))
		local created = 0
		for _ = 1, 120 do
			local op = math.random(1, 4)
			if op == 1 then
				local ok = EA.addEgg(fd, EM.rollEgg("spirit_chicken", math.random))
				if ok then
					created += 1
				end
			elseif op == 2 then
				EA.place(fd, math.random(-1, 14), math.random(-1, 3), os.time())
			elseif op == 3 then
				EA.collect(fd, math.random(-1, 3), os.time() + math.random(0, 400))
			else
				fd.tier = math.random(1, 8)
			end
		end
		local eggsTotal = #fd.eggs + #fd.beasts
		for _ in fd.hatchery do
			eggsTotal += 1
		end
		check(
			eggsTotal == created,
			`fuzz {seed}: telur+binatang+inkubasi = yang dibuat ({eggsTotal}/{created})`
		)
	end

	-- Sanitasi
	local dirty = {
		eggs = { e, { beastId = "x", rarity = 1, sizeId = 3 }, "rusak" },
		beasts = {
			{ beastId = "spirit_wolf", rarity = 2, sizeId = 3, hatchedAt = 0 / 0 },
			{ beastId = "spirit_wolf", rarity = 9, sizeId = 3 },
		},
		hatchery = {
			["1"] = { egg = e, startedAt = 10, readyAt = 20 },
			["6"] = { egg = e, startedAt = 10, readyAt = 20 },
			["2"] = { egg = e, startedAt = 30, readyAt = 20 },
			["01"] = { egg = e, startedAt = 10, readyAt = 20 },
			["x"] = 5,
		},
		herbs = {},
		seeds = {},
		plots = {},
		pills = {},
		furnace = {},
		spiritStones = 1,
	}
	local reps = IS.repair(dirty)
	check(
		#dirty.eggs == 1 and #dirty.beasts == 1 and dirty.beasts[1].hatchedAt == 0,
		"sanitasi telur/binatang: rusak dibuang, NaN hatchedAt jadi 0"
	)
	check(
		dirty.hatchery["1"] ~= nil
			and dirty.hatchery["2"] == nil
			and dirty.hatchery["6"] == nil
			and dirty.hatchery["01"] == nil
			and dirty.hatchery["x"] == nil,
		"sanitasi altar: hanya slot kanonik 1..5 yang konsisten"
	)
	check(#reps > 0, "sanitasi M5 melaporkan perbaikan")
	local inf = {
		eggs = {},
		beasts = {},
		hatchery = { ["1"] = { egg = e, startedAt = 10, readyAt = math.huge } },
		herbs = {},
		seeds = {},
		plots = {},
		pills = {},
		furnace = {},
		spiritStones = 1,
	}
	IS.repair(inf)
	check(
		inf.hatchery["1"] == nil,
		"sanitasi: readyAt tak hingga dibuang (tidak mengunci slot selamanya)"
	)
	-- Setelah tingkat turun (hanya debug), inkubasi di slot 2 tetap bisa diambil
	local low = {
		tier = 1,
		eggs = {},
		beasts = {},
		hatchery = { ["2"] = { egg = e, startedAt = 0, readyAt = 5 } },
	}
	check(
		EA.collect(low, 2, 10) ~= nil and low.hatchery["2"] == nil,
		"inkubasi di slot di atas kapasitas tetap bisa diambil (telur tidak terkunci)"
	)
	local old = { spiritStones = 5, seeds = {}, herbs = {}, plots = {} }
	IS.repair(old)
	check(
		type(old.eggs) == "table" and type(old.beasts) == "table" and type(old.hatchery) == "table",
		"profil lama: telur/binatang/altar dibuat kosong"
	)
	local overfull = {
		eggs = {},
		beasts = {},
		hatchery = {},
		herbs = {},
		seeds = {},
		plots = {},
		pills = {},
		furnace = {},
		spiritStones = 1,
	}
	for _ = 1, 50 do
		table.insert(overfull.eggs, e)
		table.insert(
			overfull.beasts,
			{ beastId = "spirit_chicken", rarity = 1, sizeId = 3, hatchedAt = 0 }
		)
	end
	IS.repair(overfull)
	check(
		#overfull.eggs == NestData.MaxEggs and #overfull.beasts == NestData.MaxBeasts,
		"sanitasi memotong ke batas tas"
	)
	check(BeastsData.ById.spirit_chicken ~= nil, "data binatang ada")
end

-- M6: fenomena langit, mutasi, Urat Roh
do
	print("M6 fenomena dan urat roh")
	local PM = shared("PhenomenonMath")
	local SVM = shared("SpiritVeinMath")
	local PhenData = shared("Data/Phenomena")
	local MutData = shared("Data/Mutations")
	local VeinData = shared("Data/SpiritVein")
	local ConfigM6 = shared("Config")
	local SLOT = ConfigM6.PhenomenonSlotSeconds

	-- Integritas data
	for _, ph in PhenData.List do
		check(
			ph.mutationId == nil or MutData.ById[ph.mutationId] ~= nil,
			`fenomena {ph.id}: mutasinya ada di Data/Mutations`
		)
		check(
			ph.durationSeconds > 0 and ph.durationSeconds <= SLOT,
			`fenomena {ph.id}: durasi muat dalam 1 slot`
		)
		check(ph.mutationChance >= 0 and ph.mutationChance <= 1, `fenomena {ph.id}: peluang valid`)
		check(ph.tintAmount >= 0 and ph.tintAmount <= 1, `fenomena {ph.id}: kekuatan warna valid`)
	end
	local usedMutations = {}
	for _, ph in PhenData.List do
		if ph.mutationId then
			usedMutations[ph.mutationId] = (usedMutations[ph.mutationId] or 0) + 1
		end
	end
	for _, m in MutData.List do
		check(usedMutations[m.id] == 1, `mutasi {m.id} dipicu tepat satu fenomena`)
	end

	-- Deterministik dan sebaran mengikuti bobot
	local counts = {}
	local total = 0
	for slot = 100000, 100000 + 29999 do
		local id = PM.idForSlot(slot)
		counts[id] = (counts[id] or 0) + 1
		total += 1
	end
	local weightSum = 0
	for _, ph in PhenData.List do
		weightSum += ph.weight
	end
	for _, ph in PhenData.List do
		local expected = ph.weight / weightSum
		check(
			approx((counts[ph.id] or 0) / total, expected, expected * 0.12),
			`sebaran {ph.id}: {string.format("%.3f", (counts[ph.id] or 0) / total)} ~ {string.format(
				"%.3f",
				expected
			)}`
		)
	end
	-- Nilai emas: urutan fenomena tidak boleh berubah diam-diam (server berbeda versi akan tidak sepakat)
	local golden = {}
	for slot2 = 5000, 5011 do
		table.insert(golden, PM.idForSlot(slot2))
	end
	check(
		table.concat(golden, ",")
			== "spirit_rain,clear,spirit_rain,spirit_rain,spirit_rain,clear,blood_moon,aurora,aurora,clear,clear,spirit_rain",
		"urutan fenomena slot 5000-5011 sesuai nilai emas: " .. table.concat(golden, ",")
	)

	-- current(): batas durasi
	local slot = 4242
	local id = PM.idForSlot(slot)
	local start = slot * SLOT
	local c0 = PM.current(start)
	check(
		c0.id == id and c0.startedAt == start and c0.slot == slot,
		"current di awal slot = fenomena slot"
	)
	local dur = PhenData.get(id).durationSeconds
	check(PM.current(start + dur - 1).id == id, "satu detik sebelum durasi habis: masih aktif")
	local after = PM.current(start + dur)
	check(
		(dur == SLOT and after.slot == slot + 1)
			or (after.id == "clear" and after.endsAt == start + SLOT),
		"tepat saat durasi habis: clear sampai akhir slot (atau slot berikutnya bila durasi = slot)"
	)
	local nextSlot = PM.current(start + SLOT)
	check(
		nextSlot.slot == slot + 1 and nextSlot.id == PM.idForSlot(slot + 1)
			or nextSlot.id == "clear",
		"slot berikutnya berganti"
	)
	check(PM.current(start + SLOT - 1).endsAt <= start + SLOT, "endsAt tidak melewati akhir slot")

	-- Cabang "clear setelah durasi habis" dipaksa dengan slot yang fenomenanya berdurasi < 1 slot (thunderstorm/eclipse)
	do
		local shortSlot, shortId
		for candidate = 1, 5000 do
			local cid = PM.idForSlot(candidate)
			if PhenData.get(cid).durationSeconds < SLOT then
				shortSlot, shortId = candidate, cid
				break
			end
		end
		check(shortSlot ~= nil, "ada slot dengan fenomena berdurasi pendek untuk diuji")
		local sStart = (shortSlot :: number) * SLOT
		local sDur = PhenData.get(shortId :: string).durationSeconds
		check(
			PM.current(sStart + sDur - 1).id == shortId,
			"fenomena pendek: aktif sampai detik terakhir durasi"
		)
		local cleared = PM.current(sStart + sDur)
		check(
			cleared.id == "clear"
				and cleared.startedAt == sStart + sDur
				and cleared.endsAt == sStart + SLOT,
			"fenomena pendek: tepat setelah durasi menjadi clear sampai akhir slot"
		)
		check(
			PM.current(sStart + SLOT).slot == (shortSlot :: number) + 1,
			"slot berikutnya dimulai tepat di batas slot"
		)
	end

	-- Mutasi: hanya petak tumbuh & belum bermutasi; peluang sesuai data
	local function growing()
		return { mutationId = nil, readyAt = 1000 }
	end
	check(not PM.rollPlot(growing(), "clear", 0, function()
		return 0
	end), "clear tidak pernah memutasi")
	check(not PM.rollPlot(growing(), "tidak_ada", 0, function()
		return 0
	end), "fenomena asing tidak memutasi")
	check(
		PM.rollPlot(growing(), "spirit_rain", 0, function()
			return 0
		end),
		"rng 0 pada spirit_rain: bermutasi"
	)
	check(not PM.rollPlot(growing(), "spirit_rain", 0, function()
		return 0.9999
	end), "rng tinggi: tidak bermutasi")
	local p1 = growing()
	PM.rollPlot(p1, "spirit_rain", 0, function()
		return 0
	end)
	check(p1.mutationId == "dewy", "mutasi spirit_rain = dewy")
	check(not PM.rollPlot(p1, "blood_moon", 0, function()
		return 0
	end) and p1.mutationId == "dewy", "petak yang sudah bermutasi tidak ditimpa")
	check(not PM.rollPlot({ mutationId = nil, readyAt = 500 }, "spirit_rain", 500, function()
		return 0
	end), "petak yang sudah siap panen tidak bermutasi")
	local hits = 0
	local seedState = 99
	local function lcg()
		seedState = (seedState * 48271) % 2147483647
		return seedState / 2147483647
	end
	for _ = 1, 20000 do
		if PM.rollPlot(growing(), "spirit_rain", 0, lcg) then
			hits += 1
		end
	end
	check(
		approx(hits / 20000, 0.12, 0.01),
		`peluang mutasi spirit_rain ~12% ({string.format("%.3f", hits / 20000)})`
	)
	local plots =
		{ ["1"] = growing(), ["2"] = growing(), ["3"] = { mutationId = "umbral", readyAt = 1000 } }
	check(PM.rollAll(plots, "aurora", 0, function()
		return 0
	end) == 2, "rollAll hanya menghitung petak yang bermutasi sekarang")

	-- Urat roh
	for spot = 1, #VeinData.AnglesDegrees do
		local x, z = SVM.position(spot)
		check(
			approx(math.sqrt(x * x + z * z), VeinData.HubRadius, 1e-6),
			`titik {spot} tepat di radius hub`
		)
	end
	check(not pcall(SVM.position, 99), "titik tidak ada: galat jelas")
	local repeated, distinct = false, {}
	for slot2 = 7000, 7999 do
		if SVM.spotForSlot(slot2) == SVM.spotForSlot(slot2 - 1) then
			repeated = true
		end
		distinct[SVM.spotForSlot(slot2)] = true
	end
	local distinctCount = 0
	for _ in distinct do
		distinctCount += 1
	end
	check(not repeated, "urat tidak pernah tetap di titik yang sama antar-slot")
	check(distinctCount == #VeinData.AnglesDegrees, "semua titik pernah dipakai dalam 1000 slot")
	check(SVM.slotEndsAt(SVM.slotOf(1000)) > 1000, "slotEndsAt di masa depan")
	-- Rebutan
	local w = SVM.winners({
		{ id = 5, since = 10 },
		{ id = 1, since = 12 },
		{ id = 9, since = 10 },
		{ id = 2, since = 11 },
	}, 3)
	check(
		w[5] and w[9] and w[2] and not w[1],
		"3 pertama menurut waktu masuk menang; yang terakhir tidak"
	)
	local tie = SVM.winners({ { id = 8, since = 5 }, { id = 3, since = 5 } }, 1)
	check(tie[3] and not tie[8], "seri waktu: id lebih kecil menang (deterministik)")
	-- Seri waktu diundi adil lewat tieBreak: bukan selalu id terkecil
	do
		local smallWins, trials = 0, 400
		for slotT = 1, trials do
			local claimsT = {}
			for _, uid in { 11, 22, 33, 44 } do
				table.insert(claimsT, { id = uid, since = 5, tie = SVM.tieBreak(uid, slotT) })
			end
			if SVM.winners(claimsT, 1)[11] then
				smallWins += 1
			end
		end
		check(
			smallWins > trials * 0.15 and smallWins < trials * 0.35,
			`seri 4 pemain: id kecil menang ~25% ({smallWins}/{trials})`
		)
		check(SVM.tieBreak(7, 123) == SVM.tieBreak(7, 123), "tieBreak deterministik")
	end
	check(next(SVM.winners({}, 3)) == nil, "tanpa penuntut: tidak ada pemenang")
	check(next(SVM.winners({ { id = 1, since = 0 } }, 0)) == nil, "kapasitas 0: tidak ada pemenang")
	local claims = { { id = 1, since = 1 }, { id = 2, since = 2 } }
	SVM.winners(claims, 1)
	check(claims[1].id == 1 and claims[2].id == 2, "winners tidak mengubah daftar masukan")
end

-- M7: rutinitas, Qi offline, login, misi, tutorial
do
	print("M7 rutinitas dan pemula")
	local RM = shared("RoutineMath")
	local RA = shared("RoutineActions")
	local TM = shared("TutorialMath")
	local MD = shared("Data/Missions")
	local C7 = shared("Config")
	local R7 = shared("Data/Realms")
	local H7 = shared("Data/Herbs")

	-- Integritas data misi
	local kindSet = {}
	for _, k in MD.Kinds do
		kindSet[k] = true
	end
	for _, pool in { MD.Daily, MD.Weekly } do
		local ids = {}
		for _, m in pool do
			check(not ids[m.id] and kindSet[m.kind], `misi {m.id}: id unik dan jenis dikenal`)
			ids[m.id] = true
			check(
				m.target > 0 and m.target == math.floor(m.target),
				`misi {m.id}: target bulat > 0`
			)
			check(
				m.reward.stones >= 0 and m.reward.qiFraction >= 0 and m.reward.qiFraction <= 0.2,
				`misi {m.id}: hadiah wajar (Qi <= 20% biaya level)`
			)
			for herbId in m.reward.seeds or {} do
				check(H7.ById[herbId] ~= nil, `misi {m.id}: bibit hadiah {herbId} ada`)
			end
		end
	end
	check(#MD.Daily >= 6 and #MD.Weekly >= 5, "kolam misi cukup besar untuk variasi")
	check(#MD.Login == 7 and MD.Login[7].egg ~= nil, "hadiah login: siklus 7 hari, hari ke-7 telur")
	check(shared("EggMath").isValidEgg(MD.Login[7].egg), "telur hadiah login valid")
	for tierId = 1, R7.TierCount do
		local anyEligible = false
		for _, m in MD.Daily do
			if m.minTier <= tierId then
				anyEligible = true
			end
		end
		check(anyEligible, `tingkat {tierId}: ada misi harian yang memenuhi syarat`)
	end

	-- Hari dan pekan UTC
	check(
		RM.dayOf(0) == 0 and RM.dayOf(86399) == 0 and RM.dayOf(86400) == 1,
		"dayOf batas tengah malam UTC"
	)
	-- 2026-11-30 adalah Senin; 2026-11-29 Minggu
	local monday = 1796000000 - (1796000000 % 86400) -- hari yang mengandung ts itu (00:00 UTC)
	local weekdayIndex = (RM.dayOf(monday) + 3) % 7 -- 0=Senin (hari 0 = Kamis, indeks 3)
	local mondayStart = monday - weekdayIndex * 86400
	check(
		RM.weekOf(mondayStart) == RM.weekOf(mondayStart + 6 * 86400 + 86399),
		"satu pekan = Senin sampai Minggu"
	)
	check(
		RM.weekOf(mondayStart + 7 * 86400) == RM.weekOf(mondayStart) + 1,
		"pekan berganti tiap Senin"
	)
	check(
		RM.weekOf(mondayStart - 1) == RM.weekOf(mondayStart) - 1,
		"Minggu 23:59:59 masih pekan sebelumnya"
	)

	-- Qi offline
	check(
		RM.offlineQi(1, 0, 59) == 0
			and RM.offlineQi(1, 0, 0 / 0) == 0
			and RM.offlineQi(1, 0, -5) == 0,
		"offline < 60 dtk / NaN / negatif: 0"
	)
	local med1 = RM.meditationQiPerSecond(5) -- tingkat 5: batas tingkat tidak mengikat
	check(
		approx(RM.offlineQi(5, 0, 3600), 3600 * med1 * C7.OfflineEfficiency, 1e-9),
		"offline 1 jam tanpa binatang = meditasi dasar x 75%"
	)
	check(
		approx(RM.offlineQi(5, 0.1, 3600), 3600 * (med1 + 0.1) * C7.OfflineEfficiency, 1e-9),
		"offline menambah laju binatang"
	)
	check(
		RM.offlineQi(3, 0.2, 100 * 3600) == RM.offlineQi(3, 0.2, C7.OfflineQiCapSeconds),
		"offline dibatasi 8 jam"
	)
	check(
		RM.offlineQi(3, 0 / 0, 3600) == RM.offlineQi(3, 0, 3600)
			and RM.offlineQi(3, -5, 3600) == RM.offlineQi(3, 0, 3600),
		"laju binatang NaN/negatif dianggap 0"
	)
	-- Qi offline tidak boleh melompati tingkat: dibatasi pecahan total Qi tingkat itu, termasuk dengan binatang kuat
	local capBinds = 0
	for tierId = 1, R7.TierCount do
		local total = R7.getTier(tierId).totalQi
		local gain = RM.offlineQi(tierId, 0, C7.OfflineQiCapSeconds)
		local strong = RM.offlineQi(tierId, 100, C7.OfflineQiCapSeconds)
		check(
			gain <= total * C7.OfflineTierCapFraction + 1e-9,
			`tingkat {tierId}: offline 8 jam <= {C7.OfflineTierCapFraction * 100}% total Qi tingkat`
		)
		check(
			strong <= total * C7.OfflineTierCapFraction + 1e-9,
			`tingkat {tierId}: binatang sangat kuat tetap terbatas`
		)
		if approx(gain, total * C7.OfflineTierCapFraction, 1e-6) then
			capBinds += 1
		end
	end
	check(
		capBinds >= 1 and capBinds < R7.TierCount,
		`batas tingkat mengikat hanya di tingkat awal ({capBinds} dari {R7.TierCount} tingkat)`
	)

	-- Bonus pemula
	local t0 = 1000000
	check(
		RM.newbieMultiplier(t0, t0 + 1) == 2
			and RM.newbieMultiplier(t0, t0 + C7.NewbieBonusSeconds - 1) == 2,
		"pemula: 2x sepanjang 3 hari"
	)
	check(RM.newbieMultiplier(t0, t0 + C7.NewbieBonusSeconds) == 1, "tepat 3 hari: bonus berakhir")
	check(
		RM.newbieMultiplier(0, t0) == 1 and RM.newbieMultiplier(t0, t0 - 5) == 1,
		"createdAt 0 / jam mundur: tanpa bonus"
	)

	-- Login beruntun
	local s1, new1 = RM.updateStreak(0, 0, 100)
	check(s1 == 1 and new1, "login pertama: streak 1")
	local s2, new2 = RM.updateStreak(100, 1, 101)
	check(s2 == 2 and new2, "hari berurutan: streak naik")
	local s3, new3 = RM.updateStreak(101, 2, 101)
	check(s3 == 2 and not new3, "hari sama: tidak berubah")
	local s4, new4 = RM.updateStreak(101, 5, 103)
	check(s4 == 1 and new4, "bolos sehari: streak reset ke 1")
	local s5, new5 = RM.updateStreak(105, 4, 100)
	check(s5 == 4 and not new5, "jam mundur: tidak berubah dan tidak ada hadiah ganda")
	check(
		RM.loginReward(1) == MD.Login[1]
			and RM.loginReward(7) == MD.Login[7]
			and RM.loginReward(8) == MD.Login[1],
		"hadiah login berputar tiap 7 hari"
	)
	check(
		RM.loginReward(0) == MD.Login[1] and RM.loginReward(15) == MD.Login[1],
		"streak 0 / 15 aman"
	)

	-- Pemilihan dan pergantian misi
	local pick1 = RA.pick(MD.Daily, 1, 3, 777)
	local pick2 = RA.pick(MD.Daily, 1, 3, 777)
	check(
		#pick1 == 3 and table.concat(pick1, ",") == table.concat(pick2, ","),
		"pick: 3 misi dan deterministik menurut seed"
	)
	check(
		pick1[1] ~= pick1[2] and pick1[2] ~= pick1[3] and pick1[1] ~= pick1[3],
		"pick: misi berbeda"
	)
	for seed = 1, 300 do
		for _, id in RA.pick(MD.Daily, 1, 3, seed) do
			check(MD.ById[id].minTier <= 1, "pick tingkat 1 tidak memberi misi yang belum terbuka")
		end
	end
	local variety = {}
	for seed = 1, 200 do
		variety[table.concat(RA.pick(MD.Daily, 3, 3, seed), ",")] = true
	end
	local varietyCount = 0
	for _ in variety do
		varietyCount += 1
	end
	check(varietyCount > 20, `pick bervariasi antar seed ({varietyCount} kombinasi dari 200)`)

	local routine = RA.newRoutine()
	local dailyNew, weeklyNew = RA.rollover(routine, 86400 * 10, 1, 42)
	check(
		dailyNew and weeklyNew and #routine.daily.ids == 3 and #routine.weekly.ids == 3,
		"rollover pertama mengisi harian dan mingguan"
	)
	local dailyAgain = RA.rollover(routine, 86400 * 10 + 500, 1, 42)
	check(not dailyAgain, "hari yang sama: tidak diganti")
	RA.record(routine, routine.daily.ids[1] and MD.ById[routine.daily.ids[1]].kind or "plant", 1)
	local nextDay = RA.rollover(routine, 86400 * 11, 1, 42)
	check(nextDay, "hari berikutnya: misi harian diganti")
	for _, id in routine.daily.ids do
		check(
			routine.daily.progress[id] == 0 and routine.daily.claimed[id] == false,
			"misi baru dimulai dari 0 dan belum diklaim"
		)
	end
	check(
		RA.rollover(routine, 86400 * 11, 1, 42) == false,
		"tidak mengganti lagi di hari yang sama"
	)
	check(
		select(1, RA.rollover(routine, 86400 * 5, 1, 42)) == false and routine.dailyDay == 11,
		"jam mundur: tidak mengganti ke hari lampau"
	)

	-- Pencatatan dan klaim
	local r2 = RA.newRoutine()
	r2.dailyDay, r2.weeklyWeek = 0, 0
	RA.rollover(r2, 86400 * 20, 3, 5)
	local firstId = r2.daily.ids[1]
	local mission = MD.ById[firstId]
	local kind = mission.kind
	RA.record(r2, kind, 0 / 0)
	RA.record(r2, kind, -3)
	RA.record(r2, kind, math.huge)
	RA.record(r2, kind, 0)
	check(r2.daily.progress[firstId] == 0, "jumlah NaN/negatif/tak hingga/0 diabaikan")
	local rewardEarly, whyEarly = RA.claim(r2, "daily", firstId)
	check(
		rewardEarly == nil and whyEarly == "not_complete" and r2.daily.claimed[firstId] == false,
		"klaim sebelum selesai: not_complete"
	)
	RA.record(r2, kind, mission.target * 5)
	check(r2.daily.progress[firstId] == mission.target, "kemajuan dibatasi target")
	check(select(2, RA.claim(r2, "monthly", firstId)) == "bad_scope", "lingkup asing: bad_scope")
	check(select(2, RA.claim(r2, "daily", "tidak_ada")) == "bad_mission", "id asing: bad_mission")
	local weeklyOnly = nil
	for _, m in MD.Weekly do
		if table.find(r2.weekly.ids, m.id) == nil then
			weeklyOnly = m.id
		end
	end
	check(
		select(2, RA.claim(r2, "daily", weeklyOnly :: string)) == "bad_mission",
		"misi mingguan tidak bisa diklaim lewat lingkup harian"
	)
	local got = RA.claim(r2, "daily", firstId)
	check(
		got == mission.reward and r2.daily.claimed[firstId] == true,
		"klaim selesai: hadiah dikembalikan dan ditandai"
	)
	check(
		select(2, RA.claim(r2, "daily", firstId)) == "already_claimed",
		"klaim kedua: already_claimed (tidak ganda)"
	)
	RA.record(r2, kind, 5)
	check(r2.daily.progress[firstId] == mission.target, "misi yang sudah diklaim tidak maju lagi")

	-- Penerapan hadiah
	local pd = { tier = 1, eggs = {}, beasts = {}, hatchery = {}, spiritStones = 10, seeds = {} }
	local qi = RA.applyReward(
		pd,
		{ stones = 100, qiFraction = 0.05, seeds = { moonleaf = 2 }, egg = MD.Login[7].egg },
		1000
	)
	check(
		pd.spiritStones == 110 and pd.seeds.moonleaf == 2 and #pd.eggs == 1 and qi == 50,
		"applyReward: stone, bibit, telur, Qi 5% dari biaya level"
	)
	for _ = 1, 20 do
		table.insert(pd.eggs, MD.Login[7].egg)
	end
	pd.eggs = { table.unpack(pd.eggs, 1, 12) }
	local before2 = pd.spiritStones
	RA.applyReward(pd, { stones = 0, qiFraction = 0, egg = MD.Login[7].egg }, 1000)
	check(
		#pd.eggs == 12 and pd.spiritStones == before2 + 50,
		"tas telur penuh: telur diganti 50 Spirit Stone (tidak hilang)"
	)
	check(RA.applyReward(pd, { stones = 0, qiFraction = 0 }, 1000) == 0, "tanpa pecahan Qi: 0")
	check(
		RA.applyReward(pd, { stones = 0, qiFraction = 0.0001 }, 10) == 1,
		"Qi minimal 1 bila ada pecahan"
	)
	pd.spiritStones = C7.MaxStones - 5
	RA.applyReward(pd, { stones = 1000, qiFraction = 0 }, 1)
	check(pd.spiritStones == C7.MaxStones, "Spirit Stone dibatasi MaxStones")

	-- Tutorial
	check(
		TM.advance(1, "plant") == 2 and TM.advance(2, "harvest") == 3 and TM.advance(3, "eat") == 4,
		"tutorial maju berurutan"
	)
	check(
		TM.advance(1, "harvest") == 1 and TM.advance(2, "plant") == 2,
		"kejadian di luar urutan tidak memajukan"
	)
	check(
		TM.advance(TM.DONE, "plant") == TM.DONE and TM.advance(99, "plant") == 99,
		"langkah selesai/asing tidak berubah"
	)
	check(
		TM.advance(4, "ready") == 5 and TM.advance(5, "breakthrough") == TM.DONE,
		"tutorial selesai setelah terobosan"
	)
	check(
		TM.sync(1, 2, false) == TM.DONE
			and TM.sync(3, 1, true) == 5
			and TM.sync(2, 1, false) == 2
			and TM.sync(6, 1, false) == 6,
		"sync menyesuaikan dengan keadaan nyata"
	)
	check(TM.growSpeed(2, "moonleaf", 3) == 1, "hanya tanam pertama yang dipercepat")
	local fastSeconds =
		shared("GardenMath").growSeconds("moonleaf", 3, TM.growSpeed(1, "moonleaf", 3))
	check(
		fastSeconds == C7.TutorialGrowSeconds,
		`tanam pertama matang tepat {C7.TutorialGrowSeconds} dtk ({fastSeconds})`
	)
	for sizeId = 1, 6 do
		local secs = shared("GardenMath").growSeconds(
			"moonleaf",
			sizeId,
			TM.growSpeed(1, "moonleaf", sizeId)
		)
		check(
			secs >= C7.TutorialGrowSeconds - 1 and secs <= C7.TutorialGrowSeconds,
			`ukuran {sizeId}: tanam pertama ~{C7.TutorialGrowSeconds} dtk ({secs})`
		)
	end

	-- Sanitasi rutinitas
	local IS7 = shared("InventorySanitize")
	local dirty = {
		herbs = {},
		seeds = {},
		plots = {},
		pills = {},
		furnace = {},
		eggs = {},
		beasts = {},
		hatchery = {},
		spiritStones = 1,
		routine = {
			lastLoginDay = 0 / 0,
			streak = -4,
			dailyDay = 5,
			weeklyWeek = 2,
			daily = {
				ids = {
					"d_plant",
					"w_plant",
					"d_plant",
					"ngawur",
					5,
					"d_harvest",
					"d_buy",
					"d_meditate",
				},
				progress = { d_plant = 999, d_harvest = -1, d_buy = "x" },
				claimed = { d_plant = true, d_harvest = "ya" },
			},
			weekly = "rusak",
		},
		tutorial = { step = 3.5 },
	}
	IS7.repair(dirty)
	check(
		dirty.routine.lastLoginDay == 0 and dirty.routine.streak == 0,
		"sanitasi: NaN/negatif pada hari/streak menjadi 0"
	)
	check(
		table.concat(dirty.routine.daily.ids, ",") == "d_plant,d_harvest,d_buy",
		"sanitasi: hanya id harian valid, unik, maks 3"
	)
	check(
		dirty.routine.daily.progress.d_plant == MD.ById.d_plant.target
			and dirty.routine.daily.progress.d_harvest == 0
			and dirty.routine.daily.progress.d_buy == 0,
		"sanitasi: kemajuan dibatasi 0..target, nilai rusak 0"
	)
	check(
		dirty.routine.daily.claimed.d_plant == true
			and dirty.routine.daily.claimed.d_harvest == false,
		"sanitasi: claimed hanya true bila persis true"
	)
	check(#dirty.routine.weekly.ids == 0, "sanitasi: mingguan rusak dikosongkan")
	check(dirty.tutorial.step == 1, "sanitasi: langkah tutorial tak valid direset ke 1")
	-- Hari/pekan di masa depan dijepit (tidak mengunci misi/login selamanya)
	local future = {
		herbs = {},
		seeds = {},
		plots = {},
		pills = {},
		furnace = {},
		eggs = {},
		beasts = {},
		hatchery = {},
		spiritStones = 1,
		routine = {
			lastLoginDay = 99999999,
			streak = 1e9,
			dailyDay = 99999999,
			weeklyWeek = 99999999,
			daily = {},
			weekly = {},
		},
	}
	IS7.repair(future)
	local nowDay, nowWeek = RM.dayOf(os.time()), RM.weekOf(os.time())
	check(
		future.routine.dailyDay <= nowDay
			and future.routine.lastLoginDay <= nowDay
			and future.routine.weeklyWeek <= nowWeek,
		"sanitasi: hari/pekan masa depan dijepit ke sekarang"
	)
	local lockedRoutine = future.routine
	RA.rollover(lockedRoutine, os.time() + 86400, 1, 9)
	check(
		#lockedRoutine.daily.ids == 3,
		"setelah dijepit, pergantian hari berikutnya tetap menghasilkan misi (tidak terkunci)"
	)
	local nextStreak, nextNew =
		RM.updateStreak(lockedRoutine.lastLoginDay, 5, RM.dayOf(os.time()) + 1)
	check(nextNew and nextStreak >= 1, "login berikutnya tidak terkunci")
	check(
		TM.growSpeed(1, "jade_bamboo", 3) == 1 and TM.growSpeed(1, "moonleaf", 3) > 1,
		"tanam cepat hanya untuk bibit pemula (bukan bibit mahal)"
	)
	local legacy = { spiritStones = 5, seeds = {}, herbs = {}, plots = {} }
	IS7.repair(legacy)
	check(
		type(legacy.routine) == "table"
			and legacy.tutorial.step == 1
			and #legacy.routine.daily.ids == 0,
		"profil lama: rutinitas dan tutorial dibuat bersih"
	)
end

-- M8: produk Robux (logika murni)
do
	print("M8 produk dan tanda terima")
	local PMath = shared("ProductMath")
	local MD8 = shared("Data/Monetization")
	local Prod = shared("Data/Products")
	local C8 = shared("Config")
	local UpgradesD = shared("Data/Upgrades")
	local CM8 = shared("CultivationMath")
	local FM8 = shared("FurnaceMath")
	local EM8 = shared("EggMath")
	local GM8 = shared("GardenMath")
	local RM8 = shared("RoutineMath")
	local IS8 = shared("InventorySanitize")
	local now = 1000000

	local function newData()
		return {
			tier = 4,
			spiritStones = 100,
			plots = {},
			furnace = {},
			hatchery = {},
			breakthroughReadyAt = 0,
			monetization = PMath.newState(),
		}
	end

	-- Integritas data produk
	for _, product in Prod.List do
		check(
			product.robloxId >= 0 and product.robloxId == math.floor(product.robloxId),
			`produk {product.key}: robloxId bilangan bulat >= 0 (0 = belum dibuat)`
		)
	end
	for key in MD8.StonePacks do
		check(
			Prod.ByKey[key] ~= nil and Prod.ByKey[key].kind == "product",
			`paket {key} ada di Products`
		)
	end
	for key in MD8.PaidRandom do
		check(Prod.ByKey[key] ~= nil, `produk acak-berbayar {key} ada`)
	end
	for key in MD8.Deferred do
		check(Prod.ByKey[key] ~= nil, `produk ditunda {key} ada`)
	end
	check(
		MD8.StonePacks.StonePackSmall < MD8.StonePacks.StonePackMedium
			and MD8.StonePacks.StonePackMedium < MD8.StonePacks.StonePackLarge,
		"paket Stone makin besar"
	)
	check(MD8.StonePacks.StonePackLarge <= C8.MaxStones, "paket Stone di bawah batas")
	-- Tidak ada produk yang menjual tingkat kultivasi
	for _, product in Prod.List do
		check(
			not string.find(string.lower(product.description), "tier")
				and not string.find(string.lower(product.key), "tier"),
			`produk {product.key}: tidak menjual tingkat`
		)
	end

	-- Tanda terima: tidak bisa dicatat dua kali; dibatasi jumlahnya (yang tertua dibuang)
	local st = PMath.newState()
	check(
		PMath.recordReceipt(st, "A1", 10) and not PMath.recordReceipt(st, "A1", 11),
		"tanda terima: kedua kali ditolak"
	)
	for i = 1, MD8.ReceiptKeep + 50 do
		PMath.recordReceipt(st, "R" .. i, 100 + i)
	end
	local count = 0
	for _ in st.receipts do
		count += 1
	end
	check(count == MD8.ReceiptKeep, `tanda terima dibatasi {MD8.ReceiptKeep} ({count})`)
	check(
		st.receipts["R" .. (MD8.ReceiptKeep + 50)] ~= nil and st.receipts["A1"] == nil,
		"yang tertua dibuang, yang terbaru dipertahankan"
	)

	-- ID Roblox yang sudah diisi harus unik (satu id = satu produk)
	local seenIds = {}
	for _, product in Prod.List do
		if product.robloxId ~= 0 then
			check(not seenIds[product.robloxId], `robloxId {product.robloxId} unik`)
			seenIds[product.robloxId] = true
		end
	end
	-- Pemangkasan tanda terima dengan waktu SAMA: tanda terima terbaru tidak boleh terbuang
	local sameTime = PMath.newState()
	for i = 1, MD8.ReceiptKeep + 30 do
		PMath.recordReceipt(sameTime, "S" .. i, 500)
	end
	check(
		sameTime.receipts["S" .. (MD8.ReceiptKeep + 30)] ~= nil,
		"pemangkasan waktu sama: tanda terima yang baru dicatat tetap ada"
	)
	local sameCount = 0
	for _ in sameTime.receipts do
		sameCount += 1
	end
	check(sameCount == MD8.ReceiptKeep, "pemangkasan waktu sama tetap menjaga batas jumlah")
	-- Paket Stone
	local d = newData()
	check(
		PMath.grant(d, "StonePackSmall", nil, now)
			and d.spiritStones == 100 + MD8.StonePacks.StonePackSmall,
		"paket kecil menambah Stone"
	)
	d.spiritStones = C8.MaxStones - 10
	PMath.grant(d, "StonePackLarge", nil, now)
	check(d.spiritStones == C8.MaxStones, "paket dibatasi MaxStones")

	-- Boost: durasi ditumpuk, bukan diganti
	d = newData()
	PMath.grant(d, "DoubleQi", nil, now)
	check(
		d.monetization.boosts.doubleQiUntil == now + MD8.DoubleQiSeconds
			and PMath.qiBoost(d.monetization, now) == 2,
		"DoubleQi aktif 2x"
	)
	PMath.grant(d, "DoubleQi", nil, now + 10)
	check(
		d.monetization.boosts.doubleQiUntil == now + 2 * MD8.DoubleQiSeconds,
		"DoubleQi kedua menyambung (menumpuk)"
	)
	check(
		PMath.qiBoost(d.monetization, now + 2 * MD8.DoubleQiSeconds) == 1,
		"DoubleQi berakhir tepat pada waktunya"
	)
	PMath.grant(d, "LuckPotion", nil, now)
	check(
		PMath.luckBoost(d.monetization, now) == MD8.LuckPotionBoost
			and PMath.mutationLuck(d.monetization, now) == MD8.LuckMutationMultiplier,
		"ramuan hoki mengangkat ukuran dan mutasi"
	)
	d.monetization.passes.LuckBoost = true
	check(
		approx(PMath.luckBoost(d.monetization, now), MD8.LuckPotionBoost * MD8.LuckPassBoost, 1e-9),
		"hoki ramuan dan pass saling mengalikan"
	)
	check(
		PMath.luckBoost(d.monetization, now + 10 * MD8.LuckSeconds) == MD8.LuckPassBoost,
		"setelah ramuan habis tersisa pass"
	)
	PMath.grant(d, "RunPotion", nil, now)
	d.monetization.passes.RunBoost = true
	check(
		approx(
			PMath.runMultiplier(d.monetization, now),
			MD8.RunPotionMultiplier * MD8.RunPassMultiplier,
			1e-9
		),
		"lari: ramuan x pass"
	)
	check(
		PMath.runMultiplier(PMath.newState(), now) == 1
			and PMath.qiBoost(nil, now) == 1
			and PMath.timerSpeed(nil) == 1
			and PMath.luckBoost(nil, now) == 1,
		"tanpa keadaan: semua pengali 1"
	)

	-- Jimat
	PMath.grant(d, "ProtectTalisman", nil, now)
	PMath.grant(d, "AntiFailTalisman", nil, now)
	PMath.grant(d, "AntiFailTalisman", nil, now)
	check(
		d.monetization.talismans.protect == 1 and d.monetization.talismans.antiFail == 2,
		"jimat bertambah satu per pembelian"
	)

	-- Pass: kapasitas, kecepatan, offline
	local pm = PMath.newState()
	check(
		FM8.slotCapacity(2, 1, false) == 1
			and FM8.slotCapacity(2, 1, true) == 2
			and FM8.slotCapacity(1, 1, true) == 0,
		"pass slot: tungku 2 slot sejak tingkat 2, tetap terkunci di tingkat 1"
	)
	check(EM8.hatchSlots(1, false) == 1 and EM8.hatchSlots(1, true) == 2, "pass slot: altar 2 slot")
	check(
		GM8.plotCapacity(1, false) == C8.StartingPlots
			and GM8.plotCapacity(1, true)
				== math.min(C8.StartingPlots + UpgradesD.PassBonus.garden, C8.PlotsPerIsland),
		"pass slot: petak tambahan sejak tingkat 1"
	)
	check(PMath.timerSpeed(pm) == 1, "tanpa pass: timer normal")
	pm.passes.FasterTimers = true
	check(PMath.timerSpeed(pm) == MD8.FasterTimersMultiplier, "pass: timer 25% lebih cepat")
	check(
		GM8.growSeconds("moonleaf", 3, PMath.timerSpeed(pm)) < GM8.growSeconds("moonleaf", 3, 1),
		"pass mempercepat tanam sungguhan"
	)
	check(PMath.offlineCapSeconds(pm) == C8.OfflineQiCapSeconds, "offline normal 8 jam")
	pm.passes.LongOffline = true
	check(PMath.offlineCapSeconds(pm) == MD8.LongOfflineSeconds, "pass: offline 16 jam")
	check(
		RM8.offlineQi(5, 0, 16 * 3600, MD8.LongOfflineSeconds) > RM8.offlineQi(5, 0, 16 * 3600, nil),
		"offline 16 jam menghasilkan lebih banyak (tingkat 5)"
	)
	local capLimited = RM8.offlineQi(1, 0, 16 * 3600, MD8.LongOfflineSeconds)
	check(
		capLimited <= shared("Data/Realms").getTier(1).totalQi * C8.OfflineTierCapFraction + 1e-9,
		"pass offline tetap tunduk batas pecahan tingkat"
	)

	-- Selesaikan timer
	d = newData()
	check(
		select(2, PMath.grant(d, "FinishTimer", nil, now)) == "no_timer",
		"FinishTimer tanpa timer: ditolak (Robux tidak terbuang)"
	)
	check(
		select(2, PMath.grant(d, "FinishAllTimers", nil, now)) == "no_timer",
		"FinishAllTimers tanpa timer: ditolak"
	)
	d.plots["1"] = { readyAt = now + 100 }
	d.plots["2"] = { readyAt = now - 5 }
	d.furnace["1"] = { readyAt = now + 900 }
	d.hatchery["1"] = { readyAt = now + 400 }
	local timers = PMath.runningTimers(d, now)
	check(
		#timers == 3 and timers[1].kind == "furnace" and timers[3].kind == "plot",
		"runningTimers: hanya yang berjalan, urut terlama dulu"
	)
	check(
		PMath.grant(d, "FinishTimer", nil, now)
			and d.furnace["1"].readyAt == now
			and d.plots["1"].readyAt == now + 100,
		"FinishTimer tanpa target: yang paling lama saja"
	)
	check(
		PMath.grant(d, "FinishTimer", { kind = "plot", slot = 1 }, now)
			and d.plots["1"].readyAt == now,
		"FinishTimer dengan target tepat"
	)
	check(
		select(2, PMath.grant(d, "FinishTimer", { kind = "plot", slot = 2 }, now)) == "no_timer",
		"target yang sudah siap: ditolak"
	)
	check(
		select(2, PMath.grant(d, "FinishTimer", { kind = "plot", slot = 5 }, now)) == "no_timer",
		"target kosong: ditolak"
	)
	check(
		PMath.grant(d, "FinishAllTimers", nil, now) and d.hatchery["1"].readyAt == now,
		"FinishAllTimers menyelesaikan sisanya"
	)
	for _, bad in
		{
			"x",
			5,
			{ kind = "plot" },
			{ kind = "nope", slot = 1 },
			{ kind = "plot", slot = 0 },
			{ kind = "plot", slot = 7 },
			{ kind = "plot", slot = 1.5 },
			{ kind = "plot", slot = 0 / 0 },
		}
	do
		check(
			not PMath.validParam("FinishTimer", bad),
			`parameter FinishTimer tidak valid ditolak ({typeof(bad)})`
		)
	end
	check(
		PMath.validParam("FinishTimer", nil)
			and PMath.validParam("CallPhenomenon", "aurora")
			and not PMath.validParam("CallPhenomenon", nil)
			and not PMath.validParam("DoubleQi", 5),
		"validParam per produk"
	)

	-- Slot terkunci tidak bisa dipilih (Robux tidak terbuang pada timer yang tak terlihat)
	do
		local ld = newData()
		ld.tier = 1
		ld.plots["5"] = { readyAt = now + 500 } -- petak 5 terkunci di tingkat 1 tanpa pass
		ld.plots["1"] = { readyAt = now + 50 }
		ld.furnace["1"] = { readyAt = now + 800 } -- tungku terkunci di tingkat 1
		check(
			#PMath.runningTimers(ld, now) == 1 and PMath.runningTimers(ld, now)[1].slot == "1",
			"timer di slot terkunci tidak dihitung"
		)
		check(
			select(2, PMath.grant(ld, "FinishTimer", { kind = "plot", slot = 5 }, now))
				== "no_timer",
			"FinishTimer ke slot terkunci: ditolak"
		)
		ld.monetization.passes.ExtraSlots = true
		check(#PMath.runningTimers(ld, now) == 2, "dengan ExtraSlots, petak 5 terbuka dan dihitung")
	end

	-- Kredit: pembelian berbayar yang tak lagi bermakna tidak hilang dan tidak macet
	do
		local cd = newData()
		local st1, why1 = PMath.grantOrCredit(cd, "FinishTimer", nil, now)
		check(
			st1 == "credited" and why1 == "no_timer" and cd.monetization.credits.finish == 1,
			"FinishTimer tanpa timer saat tanda terima: menjadi kredit"
		)
		local st2 = PMath.grantOrCredit(cd, "BreakthroughRetry", nil, now)
		check(
			st2 == "credited" and cd.monetization.credits.retry == 1,
			"BreakthroughRetry tanpa jeda: menjadi kredit"
		)
		check(
			PMath.grantOrCredit(cd, "FinishTimer", { kind = "x", slot = 1 }, now) == "credited"
				and cd.monetization.credits.finish == 2,
			"parameter rusak: menjadi kredit (bukan macet)"
		)
		check(
			PMath.grantOrCredit(cd, "DoubleQi", nil, now) == "applied",
			"produk biasa: langsung diberikan"
		)
		check(
			PMath.grantOrCredit(cd, "ExtraSlots", nil, now) == "failed",
			"game pass bukan produk: gagal"
		)
		check(
			select(2, PMath.useCredit(cd, "FinishTimer", nil, now)) == "no_timer"
				and cd.monetization.credits.finish == 2,
			"kredit tidak terpakai bila efek belum bermakna"
		)
		cd.plots["1"] = { readyAt = now + 100 }
		check(
			PMath.useCredit(cd, "FinishTimer", nil, now)
				and cd.monetization.credits.finish == 1
				and cd.plots["1"].readyAt == now,
			"kredit dipakai gratis saat bermakna"
		)
		cd.breakthroughReadyAt = now + 900
		check(
			PMath.useCredit(cd, "BreakthroughRetry", nil, now)
				and cd.monetization.credits.retry == 0
				and cd.breakthroughReadyAt == 0,
			"kredit retry menghapus jeda"
		)
		check(
			select(2, PMath.useCredit(cd, "BreakthroughRetry", nil, now)) == "no_credit",
			"tanpa kredit: no_credit"
		)
		check(
			select(2, PMath.useCredit(cd, "DoubleQi", nil, now)) == "no_credit",
			"produk tanpa kredit: no_credit"
		)
	end

	-- Coba lagi terobosan
	d = newData()
	check(
		select(2, PMath.grant(d, "BreakthroughRetry", nil, now)) == "no_cooldown",
		"BreakthroughRetry tanpa jeda: ditolak"
	)
	d.breakthroughReadyAt = now + 1000
	check(
		PMath.grant(d, "BreakthroughRetry", nil, now) and d.breakthroughReadyAt == 0,
		"BreakthroughRetry menghapus jeda"
	)

	-- Produk global/tak dikenal/pass tidak dikerjakan oleh grant data
	check(
		select(2, PMath.grant(d, "RestockShop", nil, now)) == "not_data_product",
		"produk global ditangani server, bukan grant data"
	)
	check(
		select(2, PMath.grant(d, "tidak_ada", nil, now)) == "unknown_product",
		"produk tak dikenal ditolak"
	)
	check(
		select(2, PMath.grant(d, "ExtraSlots", nil, now)) == "unknown_product",
		"game pass bukan produk sekali pakai"
	)
	check(
		PMath.isPaidRandom("LuckPotion") and not PMath.isPaidRandom("DoubleQi"),
		"penandaan acak-berbayar"
	)
	check(
		PMath.isPaidRandom("RestockShop") and PMath.isPaidRandom("RefillNest"),
		"restock dan isi ulang sarang (hasil diundi acak) juga tunduk kebijakan"
	)

	-- Jimat anti-gagal pada terobosan: gagal tanpa biaya
	local bs = {
		tier = 2,
		level = 10,
		qi = 0,
		pills = { breakthrough = 1 },
		breakthroughReadyAt = 0,
		lastBreakthroughAt = 0,
		firstBreakthroughDone = true,
	}
	local ok1 = CM8.resolveBreakthrough(bs, now, 0.9999, true)
	check(
		ok1 == false and bs.pills.breakthrough == 1 and bs.breakthroughReadyAt == 0 and bs.tier == 2,
		"anti-gagal: pil kembali, tanpa jeda, tingkat tetap"
	)
	local bs2 = {
		tier = 2,
		level = 10,
		qi = 0,
		pills = { breakthrough = 1 },
		breakthroughReadyAt = 0,
		lastBreakthroughAt = 0,
		firstBreakthroughDone = true,
	}
	CM8.resolveBreakthrough(bs2, now, 0.9999, false)
	check(
		bs2.pills.breakthrough == 0 and bs2.breakthroughReadyAt > now,
		"tanpa jimat: gagal tetap membebani (pil hilang, ada jeda)"
	)
	local bs3 = {
		tier = 1,
		level = 10,
		qi = 0,
		pills = { breakthrough = 1 },
		breakthroughReadyAt = 0,
		lastBreakthroughAt = 0,
		firstBreakthroughDone = false,
	}
	check(
		CM8.resolveBreakthrough(bs3, now, 0, true) and bs3.tier == 2 and bs3.pills.breakthrough == 0,
		"jimat tidak mengubah keberhasilan (pil tetap terpakai saat sukses)"
	)

	-- Sanitasi keadaan monetisasi
	local dirty = {
		herbs = {},
		seeds = {},
		plots = {},
		pills = {},
		furnace = {},
		eggs = {},
		beasts = {},
		hatchery = {},
		spiritStones = 1,
		monetization = {
			receipts = { ok1 = 5, [7] = 3, big = "x", nan = 0 / 0 },
			passes = { ExtraSlots = true, SeasonPremium = "ya", Ngawur = true, RestockShop = true },
			boosts = { doubleQiUntil = 1e18, luckUntil = 0 / 0, runUntil = -50 },
			talismans = { protect = -4, antiFail = 1e12 },
		},
	}
	IS8.repair(dirty)
	local mon = dirty.monetization
	check(
		mon.receipts.ok1 == 5
			and mon.receipts[7] == nil
			and mon.receipts.big == nil
			and mon.receipts.nan == nil,
		"sanitasi: hanya tanda terima valid"
	)
	check(
		mon.passes.ExtraSlots == true
			and mon.passes.SeasonPremium == nil
			and mon.passes.Ngawur == nil
			and mon.passes.RestockShop == nil,
		"sanitasi: hanya game pass sah yang bernilai persis true"
	)
	check(
		mon.boosts.doubleQiUntil <= os.time() + 30 * 86400
			and mon.boosts.luckUntil == 0
			and mon.boosts.runUntil == 0,
		"sanitasi: waktu boost dijepit (masa depan jauh/NaN/negatif)"
	)
	check(mon.credits.finish == 0 and mon.credits.call == 0, "sanitasi: kredit ada dan bersih")
	check(
		mon.talismans.protect == 0 and mon.talismans.antiFail == C8.MaxItemCount,
		"sanitasi: jimat dijepit 0..MaxItemCount"
	)
	local old8 = { spiritStones = 5, seeds = {}, herbs = {}, plots = {} }
	IS8.repair(old8)
	check(
		type(old8.monetization) == "table" and old8.monetization.talismans.protect == 0,
		"profil lama: keadaan monetisasi dibuat bersih"
	)
end

-- M9: sarang 4 binatang (integritas)
do
	print("M9 sarang")
	local NestD = shared("Data/Nest")
	local BeastsD = shared("Data/Beasts")
	local RarD = shared("Data/Rarities")
	local EMn = shared("EggMath")
	check(
		#NestD.BeastIds == #BeastsD.List,
		`semua {#BeastsD.List} binatang punya sarang ({#NestD.BeastIds})`
	)
	local prevMin = 0
	for _, beast in BeastsD.List do
		local weights = NestD.RarityWeights[beast.id]
		check(weights ~= nil and #weights >= 3, `sarang {beast.id}: bobot kelangkaan ada`)
		local minRarity, total = 99, 0
		for _, w in weights do
			check(
				RarD.List[w.rarity] ~= nil and w.weight > 0,
				`sarang {beast.id}: kelangkaan {w.rarity} valid`
			)
			minRarity = math.min(minRarity, w.rarity)
			total += w.weight
		end
		check(total == 100, `sarang {beast.id}: bobot berjumlah 100 ({total})`)
		check(
			minRarity >= prevMin,
			`sarang {beast.id}: telur terendah tidak lebih rendah dari sarang sebelumnya`
		)
		prevMin = minRarity
		-- zona makin tinggi makin langka: rata-rata kelangkaan naik
		check(
			EMn.nestUnlocked(beast.id, beast.unlockTier)
				and not EMn.nestUnlocked(beast.id, beast.unlockTier - 1),
			`sarang {beast.id}: terbuka tepat di tingkat {beast.unlockTier}`
		)
		local egg = EMn.rollEgg(beast.id)
		check(
			EMn.isValidEgg(egg) and egg.rarity >= minRarity,
			`sarang {beast.id}: undian telur valid`
		)
	end
	-- Qi/detik binatang naik tajam antar-zona agar alasan naik zona jelas
	for i = 2, #BeastsD.List do
		check(
			BeastsD.List[i].baseQiPerSecond > BeastsD.List[i - 1].baseQiPerSecond * 2,
			`binatang {i}: Qi/detik dasar > 2x binatang sebelumnya`
		)
	end
end

-- M11: tingkat detail aura (LOD)
do
	print("M11 LOD aura")
	local LOD = shared("AuraLod")
	local function entries(list)
		local out = {}
		for _, e in list do
			table.insert(out, { id = e[1], distance = e[2], isLocal = e[3] == true })
		end
		return out
	end
	-- Histeresis (audit M11): dua pemain bergantian terdekat di sekitar batas peringkat tidak bertukar tingkat tiap detik.
	do
		local prev = { [1] = "full", [2] = "none" } -- anggaran penuh = 1 (pemain lokal tidak ada)
		local flip1 = LOD.assign(entries({ { 1, 30 }, { 2, 28 } }), 1, 0, 150, prev)
		check(
			flip1[1] == "full" and flip1[2] == "none",
			"histeresis: yang sudah full tetap full walau lawan sedikit lebih dekat (28 vs 30)"
		)
		local flip2 = LOD.assign(entries({ { 1, 40 }, { 2, 28 } }), 1, 0, 150, prev)
		check(
			flip2[2] == "full" and flip2[1] == "none",
			"histeresis: lawan yang jauh lebih dekat tetap menggantikan (28 vs 40)"
		)
		local noPrev = LOD.assign(entries({ { 1, 30 }, { 2, 28 } }), 1, 0, 150)
		check(noPrev[2] == "full" and noPrev[1] == "none", "tanpa riwayat: yang lebih dekat menang")
		local edgeStay = LOD.assign(entries({ { 1, 160 } }), 1, 1, 150, { [1] = "lite" })
		local edgeOut = LOD.assign(entries({ { 1, 160 } }), 1, 1, 150, { [1] = "none" })
		local edgeFar = LOD.assign(entries({ { 1, 200 } }), 1, 1, 150, { [1] = "lite" })
		check(
			edgeStay[1] ~= "none" and edgeOut[1] == "none" and edgeFar[1] == "none",
			"histeresis jarak: yang terlihat boleh sampai 110% batas; yang tidak, tidak"
		)
	end
	local r = LOD.assign(
		entries({
			{ 1, 5, true },
			{ 2, 10 },
			{ 3, 20 },
			{ 4, 30 },
			{ 5, 40 },
			{ 6, 50 },
			{ 7, 60 },
			{ 8, 70 },
		}),
		3,
		2,
		150
	)
	check(
		r[1] == "full" and r[2] == "full" and r[3] == "full",
		"anggaran penuh: pemain lokal + yang terdekat (3 penuh)"
	)
	check(
		r[4] == "lite" and r[5] == "lite" and r[6] == "none" and r[7] == "none" and r[8] == "none",
		"setelah penuh: ringan sesuai anggaran, sisanya none"
	)
	local far =
		LOD.assign(entries({ { 1, 1, true }, { 2, 151 }, { 3, 149 }, { 4, 0 / 0 } }), 8, 8, 150)
	check(
		far[1] == "full" and far[2] == "none" and far[3] == "full" and far[4] == "none",
		"di luar jarak maksimum / NaN: none; pemain lokal selalu penuh"
	)
	local localFar = LOD.assign(entries({ { 1, 500, true }, { 2, 3 } }), 1, 1, 150)
	check(
		localFar[1] == "full" and localFar[2] == "lite",
		"pemain lokal penuh walau jauh dan memakai anggaran penuh; berikutnya ringan"
	)
	local tie = LOD.assign(entries({ { 9, 10 }, { 4, 10 }, { 7, 10 } }), 1, 1, 150)
	check(
		tie[4] == "full" and tie[7] == "lite" and tie[9] == "none",
		"seri jarak diputus id kecil (stabil)"
	)
	local again = LOD.assign(entries({ { 9, 10 }, { 4, 10 }, { 7, 10 } }), 1, 1, 150)
	check(
		again[4] == tie[4] and again[7] == tie[7] and again[9] == tie[9],
		"hasil sama untuk masukan sama (tidak berkedip)"
	)
	check(next(LOD.assign({}, 3, 3, 150)) == nil, "tanpa pemain: kosong")
	local d, m, l = LOD.budgetFor(false, nil), LOD.budgetFor(true, nil), LOD.budgetFor(false, 3)
	check(
		d.full == 8 and m.full == 3 and l.full == 2 and m.full < d.full and l.full <= m.full,
		"anggaran: desktop > mobile >= kualitas rendah"
	)
	check(
		LOD.budgetFor(true, 3).full == 2 and LOD.budgetFor(false, 10).full == 8,
		"kualitas rendah menang atas jenis perangkat; kualitas normal tidak mengurangi"
	)
	-- Dengan 8 pemain tingkat 8 di mobile, jumlah rig penuh dibatasi
	local crowd = {}
	for i = 1, 8 do
		table.insert(crowd, { i, i * 5, i == 1 })
	end
	local cr = LOD.assign(entries(crowd), m.full, m.lite, 150)
	local fullCount = 0
	for _, level in cr do
		if level == "full" then
			fullCount += 1
		end
	end
	check(fullCount == m.full, `mobile 8 pemain: tepat {m.full} aura penuh ({fullCount})`)
end

-- M10: gelar King bulanan (logika murni)
do
	print("M10 King")
	local KM = shared("KingMath")
	local KD = shared("Data/King")
	local function ts(y, m, d, h)
		-- detik epoch UTC dari tanggal sipil (dihitung terpisah dengan rumus hari-sejak-epoch)
		local yy = if m <= 2 then y - 1 else y
		local era = math.floor(yy / 400)
		local yoe = yy - era * 400
		local mp = (m + 9) % 12
		local doy = math.floor((153 * mp + 2) / 5) + d - 1
		local doe = yoe * 365 + math.floor(yoe / 4) - math.floor(yoe / 100) + doy
		return ((era * 146097 + doe - 719468) * 86400) + (h or 0) * 3600
	end
	-- M27: periode = minggu ISO UTC. Tanggal acuan diketahui dari kalender (bukan dari rumus yang diuji).
	check(
		KM.periodKey(0) == "1970_W01" and KM.periodStartsAt(0) == ts(1969, 12, 29, 0),
		"periodKey: 1 Jan 1970 (Kamis) = minggu 1, mulai Senin 29 Des 1969"
	)
	check(
		KM.periodKey(ts(2026, 12, 8, 12)) == "2026_W50"
			and KM.periodStartsAt(ts(2026, 12, 8, 12)) == ts(2026, 12, 7, 0)
			and KM.periodEndsAt(ts(2026, 12, 8, 12)) == ts(2026, 12, 14, 0),
		"periodKey: Selasa 8 Des 2026 = minggu 50 (Senin 7 - Senin 14 Des)"
	)
	check(
		KM.periodKey(ts(2026, 12, 13, 23) + 3599) == "2026_W50"
			and KM.periodKey(ts(2026, 12, 14, 0)) == "2026_W51",
		"periodKey: berganti tepat Senin 00:00 UTC"
	)
	check(
		KM.periodKey(ts(2027, 1, 1, 12)) == "2026_W53"
			and KM.periodKey(ts(2027, 1, 3, 23)) == "2026_W53"
			and KM.periodKey(ts(2027, 1, 4, 0)) == "2027_W01",
		"periodKey: 1-3 Jan 2027 masih minggu 53 tahun 2026"
	)
	check(
		KM.periodKey(ts(2024, 12, 30, 0)) == "2025_W01"
			and KM.periodKey(ts(2024, 12, 29, 23)) == "2024_W52",
		"periodKey: Senin 30 Des 2024 sudah minggu 1 tahun 2025"
	)
	check(
		KM.periodKey(ts(2021, 1, 3, 12)) == "2020_W53"
			and KM.periodKey(ts(2021, 1, 4, 0)) == "2021_W01",
		"periodKey: 2020 punya 53 minggu"
	)
	check(
		KM.previousKey(ts(2026, 12, 8)) == "2026_W49"
			and KM.previousKey(ts(2027, 1, 5)) == "2026_W53"
			and KM.previousKey(ts(2026, 1, 1)) == "2025_W52",
		"previousKey: minggu biasa dan batas tahun"
	)
	for _, probe in
		{ ts(2026, 3, 1, 0), ts(2026, 12, 31, 23), ts(2027, 1, 1, 0), ts(2028, 2, 29, 5) }
	do
		check(
			KM.periodKey(KM.periodEndsAt(probe)) ~= KM.periodKey(probe)
				and KM.periodKey(KM.periodEndsAt(probe) - 1) == KM.periodKey(probe)
				and KM.periodEndsAt(probe) - KM.periodStartsAt(probe) == 7 * 86400,
			"periodEndsAt tepat di batas periode, panjang 7 hari"
		)
	end
	-- Periode pendek untuk uji
	check(
		KM.periodKey(1000, 600) == "T1"
			and KM.periodKey(1199, 600) == "T1"
			and KM.periodKey(1200, 600) == "T2",
		"periode pendek: kunci T<n>"
	)
	check(
		KM.previousKey(1300, 600) == "T1" and KM.periodEndsAt(1300, 600) == 1800,
		"periode pendek: sebelumnya dan akhir"
	)
	check(
		KM.periodLabel("2026_W50") == "Week 50, 2026"
			and KM.periodLabel("2027_W01") == "Week 1, 2027"
			and KM.periodLabel("2026_11") == "Nov 2026" -- arsip bulanan lama tetap terbaca
			and KM.periodLabel("T5") == "T5",
		"label periode"
	)

	-- Periode terlewat (disusul) dan awal periode
	local pk = KM.previousKeys(ts(2026, 3, 10), nil, 4)
	check(
		table.concat(pk, ",") == "2026_W07,2026_W08,2026_W09,2026_W10",
		"previousKeys: 4 minggu terakhir dari yang tertua (10 Mar 2026 = minggu 11)"
	)
	check(
		table.concat(KM.previousKeys(ts(2027, 1, 12, 23), nil, 3), ",")
			== "2026_W52,2026_W53,2027_W01",
		"previousKeys: melintasi tahun dengan minggu 53"
	)
	check(
		table.concat(KM.previousKeys(ts(2028, 3, 8, 23), nil, 2), ",") == "2028_W08,2028_W09",
		"previousKeys: melewati 29 Feb 2028"
	)
	check(
		table.concat(KM.previousKeys(1300, 600, 3), ",") == "T-1,T0,T1"
			or table.concat(KM.previousKeys(1300, 600, 3), ",") == "T-1,T0,T1",
		"previousKeys: periode pendek"
	)
	check(
		KM.periodStartsAt(ts(2026, 11, 29, 5)) == ts(2026, 11, 23, 0)
			and KM.periodStartsAt(1300, 600) == 1200,
		"periodStartsAt"
	)
	for _, probe in { ts(2026, 3, 1, 0), ts(2026, 12, 31, 23), ts(2027, 1, 1, 0) } do
		check(
			KM.periodStartsAt(KM.periodEndsAt(probe)) == KM.periodEndsAt(probe),
			"periodStartsAt(periodEndsAt) = batas yang sama"
		)
	end

	-- Peringkat
	local raw = {
		{ userId = 5, qi = 100 },
		{ userId = 3, qi = 500 },
		{ userId = 9, qi = 500 },
		{ userId = 7, qi = 0 },
		{ userId = 8, qi = -4 },
		{ userId = 11, qi = 0 / 0 },
		{ userId = 12, qi = math.huge },
		{ userId = 13, qi = 900 },
	}
	local ranked = KM.rank(raw, {}, 10, { [3] = "Cai", [13] = "Mei" })
	check(
		#ranked == 4 and ranked[1].userId == 13 and ranked[1].name == "Mei",
		"rank: skor <= 0, NaN, tak hingga dibuang; teratas benar"
	)
	check(
		ranked[2].userId == 3 and ranked[3].userId == 9,
		"rank: seri Qi diputus UserId kecil dulu (deterministik)"
	)
	check(
		ranked[2].name == "Cai" and ranked[3].name == "Player9",
		"rank: nama dari peta, bawaan Player<id>"
	)
	check(#KM.rank(raw, {}, 2) == 2 and #KM.rank({}, {}, 10) == 0, "rank: dibatasi n; kosong aman")
	local noAdmin = KM.rank(raw, { [13] = true }, 10)
	check(noAdmin[1].userId == 3 and #noAdmin == 3, "rank: admin (terkecuali) tidak ikut peringkat")
	check(KM.rank({ { userId = 1, qi = 5.9 } }, {}, 3)[1].qi == 5, "rank: Qi dibulatkan ke bawah")
	check(raw[1].userId == 5 and #raw == 8, "rank tidak mengubah masukan")

	-- Penentuan, diskualifikasi, konfirmasi
	local top = KM.rank({
		{ userId = 1, qi = 900 },
		{ userId = 2, qi = 800 },
		{ userId = 3, qi = 700 },
		{ userId = 4, qi = 600 },
	}, {}, 10)
	local rec = KM.finalize("2026_10", top, 1000)
	check(
		rec.status == "pending"
			and rec.decidedAt == 1000
			and #rec.ranking == 4
			and KM.winnerOf(rec).userId == 1,
		"finalize: pending, pemenang peringkat 1"
	)
	top[1].qi = 1
	check(rec.ranking[1].qi == 900, "finalize menyalin entri (tidak berbagi tabel)")
	check(KM.rankOf(rec, 3) == 3 and KM.rankOf(rec, 99) == nil, "rankOf")
	check(
		select(2, KM.disqualify(rec, 99)) == "not_listed",
		"diskualifikasi yang tidak terdaftar ditolak"
	)
	check(
		KM.disqualify(rec, 1)
			and KM.winnerOf(rec).userId == 2
			and KM.rankOf(rec, 3) == 2
			and KM.rankOf(rec, 1) == nil,
		"diskualifikasi pemenang: peringkat berikutnya naik, peringkat dihitung ulang"
	)
	check(
		not KM.autoConfirmDue(rec, 1000 + KD.ConfirmWindowSeconds - 1)
			and KM.autoConfirmDue(rec, 1000 + KD.ConfirmWindowSeconds),
		"sah otomatis tepat setelah 48 jam"
	)
	check(
		KM.autoConfirmDue(rec, 1030, 30) and not KM.autoConfirmDue(rec, 1029, 30),
		"jendela konfirmasi bisa dipendekkan (uji)"
	)
	check(
		KM.confirm(rec, 2000) and rec.status == "confirmed" and rec.confirmedAt == 2000,
		"konfirmasi"
	)
	check(
		select(2, KM.confirm(rec, 3000)) == "not_pending" and rec.confirmedAt == 2000,
		"konfirmasi kedua ditolak (tidak mengubah waktu)"
	)
	check(
		select(2, KM.disqualify(rec, 2)) == "not_pending",
		"tidak bisa mendiskualifikasi setelah sah"
	)
	check(not KM.autoConfirmDue(rec, 1e12), "yang sudah sah tidak perlu sah otomatis")
	local all = KM.finalize("x", { { userId = 1, name = "a", qi = 5 } }, 0)
	KM.disqualify(all, 1)
	check(KM.winnerOf(all) == nil, "semua didiskualifikasi: tanpa pemenang")

	-- Riwayat
	local hist = {}
	check(
		KM.addRecord(hist, KM.finalize("2026_09", top, 1))
			and not KM.addRecord(hist, KM.finalize("2026_09", top, 2))
			and #hist == 1,
		"satu catatan per periode"
	)
	for i = 1, KD.HistoryKeep + 5 do
		KM.addRecord(hist, KM.finalize("P" .. i, top, i))
	end
	check(
		#hist == KD.HistoryKeep
			and hist[1].period ~= "2026_09"
			and hist[#hist].period == "P" .. (KD.HistoryKeep + 5),
		"riwayat dipangkas ke HistoryKeep terakhir"
	)
	local h2 = {}
	local c1, c2, p1 = KM.finalize("a", top, 1), KM.finalize("b", top, 2), KM.finalize("c", top, 3)
	KM.confirm(c1, 5)
	KM.confirm(c2, 6)
	for _, r in { c1, c2, p1 } do
		table.insert(h2, r)
	end
	check(
		KM.latestConfirmed(h2) == c2
			and KM.latestPending(h2) == p1
			and KM.findRecord(h2, "a") == c1
			and KM.findRecord(h2, "zz") == nil,
		"latestConfirmed/latestPending/findRecord"
	)
	local solo = KM.finalize("s", { { userId = 1, name = "a", qi = 5 } }, 0)
	KM.confirm(solo, 1)
	KM.disqualify(solo, 1) -- sudah sah: ditolak, tetap sah
	check(KM.latestConfirmed({ solo }) == solo, "latestConfirmed mempertahankan yang sudah sah")

	-- Hadiah dan judul
	check(
		KM.rewardStones(1) == 0
			and KM.rewardStones(11) == 0
			and KM.rewardStones(0) == 0
			and KM.rewardStones(-1) == 0
			and KM.rewardStones(1.5) == 0,
		"Stone: peringkat 1 dan di luar 2-10 = 0"
	)
	local prev = math.huge
	for rank = 2, 10 do
		check(
			KM.rewardStones(rank) > 0 and KM.rewardStones(rank) <= prev,
			`Stone peringkat {rank} > 0 dan tidak naik`
		)
		prev = KM.rewardStones(rank)
	end
	check(
		KM.titleFor(rec, 1) == "Cultivation King - Oct 2026"
			and KM.titleFor(rec, 3) == "Top 3 - Oct 2026",
		"judul peringkat"
	)

	-- Sanitasi catatan dari penyimpanan
	check(
		KM.sanitizeRecord(nil) == nil
			and KM.sanitizeRecord("x") == nil
			and KM.sanitizeRecord({}) == nil
			and KM.sanitizeRecord({ period = "2026_11", status = "weird", decidedAt = 1 })
				== nil,
		"sanitizeRecord: bentuk rusak ditolak"
	)
	local sr = KM.sanitizeRecord({
		period = "2026_11",
		status = "pending",
		decidedAt = 5,
		ranking = {
			{ userId = 1, name = "A", qi = 5.7 },
			{ userId = -4, name = "B", qi = 1 },
			{ userId = 2, name = 77, qi = 3 },
			{ userId = 3, qi = 0 / 0 },
		},
		disqualified = { ["1"] = true, ["x"] = true, ["2"] = "ya" },
		evil = "x",
	})
	check(
		sr ~= nil and #sr.ranking == 2 and sr.ranking[1].qi == 5 and sr.ranking[2].name == "Player2",
		"sanitizeRecord: entri rusak dibuang, nama/qi dirapikan"
	)
	check(
		sr ~= nil
			and sr.disqualified["1"] == true
			and sr.disqualified["x"] == nil
			and sr.disqualified["2"] == nil
			and (sr :: any).evil == nil,
		"sanitizeRecord: diskualifikasi hanya kunci angka bernilai true; field asing dibuang"
	)
	local dup = KM.sanitizeRecord({
		period = "2026_11",
		status = "pending",
		decidedAt = 1,
		ranking = {
			{ userId = 1, name = "A", qi = 5 },
			{ userId = 1, name = "B", qi = 9 },
			{ userId = 2, name = "C", qi = math.huge },
		},
	})
	check(
		dup ~= nil and #dup.ranking == 1 and dup.ranking[1].name == "A",
		"sanitizeRecord: userId ganda dan qi tak hingga dibuang"
	)
	-- Hadiah yang sudah diambil dipotong ke yang TERBARU (bukan acak)
	local claimedRaw = {}
	for i = 1, 60 do
		claimedRaw[string.format("2024_%02d", i % 12 + 1) .. i] = true
	end
	local ks = {}
	for i = 1, 60 do
		table.insert(ks, string.format("P%03d", i))
	end
	local rawClaimed = {}
	for _, k in ks do
		rawClaimed[k] = true
	end
	local kd = {
		herbs = {},
		seeds = {},
		plots = {},
		pills = {},
		furnace = {},
		eggs = {},
		beasts = {},
		hatchery = {},
		spiritStones = 1,
		king = { claimed = rawClaimed, formerKing = true },
	}
	shared("InventorySanitize").repair(kd)
	local kept = 0
	for _ in kd.king.claimed do
		kept += 1
	end
	check(
		kept == 48
			and kd.king.claimed["P060"] == true
			and kd.king.claimed["P013"] == true
			and kd.king.claimed["P012"] == nil
			and kd.king.formerKing == true,
		"claimed dipotong ke 48 TERBARU; formerKing dipertahankan"
	)
	local many = {}
	for i = 1, 40 do
		table.insert(many, { userId = i, name = "n", qi = i })
	end
	check(#KM.sanitizeRecord({
		period = "T1",
		status = "confirmed",
		decidedAt = 1,
		confirmedAt = 2,
		ranking = many,
	}).ranking == KD.BoardSize, "sanitizeRecord: peringkat dibatasi BoardSize")
end

-- M9: validator perintah Elder
do
	print("M9 Elder")
	local EL = shared("ElderMath")
	local function v(action, args)
		return EL.validate(action, args)
	end
	local function rejected(action, args, why)
		local cmd, reason = v(action, args)
		return cmd == nil and reason == why
	end
	-- Aksi dunia
	check(
		select(1, v("refillNests", nil)).action == "refillNests"
			and select(1, v("restockShop", {})).action == "restockShop",
		"aksi dunia tanpa parameter diterima"
	)
	check(select(1, v("phenomenon", { id = "aurora" })).id == "aurora", "phenomenon valid")
	check(
		rejected("phenomenon", { id = "nope" }, "bad_param")
			and rejected("phenomenon", {}, "bad_param")
			and rejected("phenomenon", { id = 5 }, "bad_param"),
		"phenomenon tidak valid ditolak"
	)
	-- Pengumuman
	check(
		select(1, v("announce", { text = "  Halo semua  " })).text == "Halo semua",
		"pengumuman dirapikan (spasi tepi dibuang)"
	)
	check(
		select(1, v("announce", { text = "a\0b\1c\n d" })).text == "abc d",
		"karakter kontrol dibuang"
	)
	check(
		rejected("announce", { text = "" }, "bad_param")
			and rejected("announce", { text = "   " }, "bad_param")
			and rejected("announce", { text = "\0\1" }, "bad_param"),
		"pengumuman kosong/spasi/kontrol saja ditolak"
	)
	check(
		rejected("announce", { text = string.rep("x", EL.MaxAnnounce + 1) }, "bad_param")
			and select(1, v("announce", { text = string.rep("x", EL.MaxAnnounce) })) ~= nil,
		"pengumuman dibatasi 120 karakter"
	)
	check(
		rejected("announce", { text = 5 }, "bad_param")
			and rejected("announce", { text = string.rep("x", 100000) }, "bad_param"),
		"bukan string / raksasa ditolak"
	)
	check(rejected("announce", { text = "\255\254" }, "bad_param"), "UTF-8 rusak ditolak")
	-- Memberi Qi / Stone
	for _, action in { "giveQi", "giveStones" } do
		local cmd = v(action, { userId = 42, amount = 1000 })
		check(cmd ~= nil and cmd.userId == 42 and cmd.amount == 1000, `{action}: valid`)
		for _, badAmount in { 0, -1, 1.5, 0 / 0, math.huge, -math.huge, EL.MaxQi + 1, "5", true } do
			check(
				rejected(action, { userId = 42, amount = badAmount }, "bad_param"),
				`{action}: jumlah {tostring(badAmount)} ditolak`
			)
		end
		check(
			select(1, v(action, { userId = 42, amount = EL.MaxQi })) ~= nil,
			`{action}: batas atas tepat diterima`
		)
		for _, badUser in { 0, -5, 1.5, 0 / 0, math.huge, "42", false } do
			check(
				rejected(action, { userId = badUser, amount = 5 }, "bad_param"),
				`{action}: userId {tostring(badUser)} ditolak`
			)
		end
	end
	-- Bibit
	check(
		select(1, v("giveSeed", { userId = 9, id = "moonleaf", amount = 3 })).id == "moonleaf",
		"giveSeed valid"
	)
	check(
		rejected("giveSeed", { userId = 9, id = "ngawur", amount = 3 }, "bad_param")
			and rejected(
				"giveSeed",
				{ userId = 9, id = "moonleaf", amount = EL.MaxSeeds + 1 },
				"bad_param"
			)
			and rejected("giveSeed", { userId = 9, id = "moonleaf", amount = 0 }, "bad_param"),
		"giveSeed tidak valid ditolak"
	)
	-- Telur: hanya telur yang mungkin dijatuhkan sarangnya
	check(
		select(1, v("giveEgg", { userId = 9, beastId = "spirit_wolf", rarity = 3, sizeId = 4 })).egg.beastId
			== "spirit_wolf",
		"giveEgg valid"
	)
	check(
		rejected(
			"giveEgg",
			{ userId = 9, beastId = "spirit_chicken", rarity = 6, sizeId = 3 },
			"bad_param"
		),
		"telur mustahil (ayam mythic) ditolak"
	)
	check(
		rejected("giveEgg", { userId = 9, beastId = "x", rarity = 1, sizeId = 3 }, "bad_param")
			and rejected(
				"giveEgg",
				{ userId = 9, beastId = "spirit_wolf", rarity = 1.5, sizeId = 3 },
				"bad_param"
			),
		"giveEgg tidak valid ditolak"
	)
	-- Kick
	check(
		select(1, v("kick", { userId = 9 })).text == "Removed by an Elder",
		"kick tanpa alasan: alasan bawaan"
	)
	check(
		select(1, v("kick", { userId = 9, text = "  spam  " })).text == "spam",
		"alasan kick dirapikan"
	)
	check(
		rejected("kick", { userId = 9, text = string.rep("y", EL.MaxReason + 1) }, "bad_param")
			and rejected("kick", { userId = 9, text = "" }, "bad_param"),
		"alasan kick terlalu panjang/kosong ditolak"
	)
	-- Aksi King
	check(
		select(1, v("kingConfirm", nil)).action == "kingConfirm",
		"kingConfirm tanpa parameter diterima"
	)
	check(
		select(1, v("kingDisqualify", { userId = 77 })).userId == 77,
		"kingDisqualify valid (pemain boleh offline)"
	)
	check(
		rejected("kingDisqualify", {}, "bad_param")
			and rejected("kingDisqualify", { userId = -3 }, "bad_param")
			and rejected("kingDisqualify", { userId = 0 / 0 }, "bad_param"),
		"kingDisqualify tanpa/dengan userId rusak ditolak"
	)
	-- Bentuk dan aksi
	check(
		rejected(5, {}, "bad_request")
			and rejected(nil, {}, "bad_request")
			and rejected("phenomenon", "aurora", "bad_request"),
		"action/args bukan bentuk yang benar ditolak"
	)
	check(
		rejected("setTier", { userId = 9, amount = 3 }, "unknown_action"),
		"mengubah tingkat pemain TIDAK ada di daftar aksi"
	)
	check(
		rejected("rm -rf", { userId = 9 }, "unknown_action")
			and rejected("giveTier", { userId = 9 }, "unknown_action"),
		"aksi asing ditolak"
	)
	-- Tidak mengubah tabel masukan dan tidak membawa field tak dikenal
	local input = { userId = 9, amount = 5, extra = "x" }
	local out = v("giveQi", input)
	check(
		out ~= nil and (out :: any).extra == nil and input.amount == 5,
		"field tak dikenal tidak diteruskan; masukan tidak berubah"
	)
end

-- M9: kosmetik
do
	print("M9 kosmetik")
	local CosD = shared("Data/Cosmetics")
	local PM9 = shared("ProductMath")
	local ProdD = shared("Data/Products")
	local IS9 = shared("InventorySanitize")
	local seenColor, seenText = {}, {}
	for _, aura in CosD.AuraColors do
		check(
			aura.productKey == nil
				or (
					ProdD.ByKey[aura.productKey] ~= nil
					and ProdD.ByKey[aura.productKey].kind == "product"
				),
			`aura {aura.id}: produk ada (atau hadiah realm tanpa produk)`
		)
		check(
			string.match(aura.color, "^#%x%x%x%x%x%x$") ~= nil and not seenColor[aura.color],
			`aura {aura.id}: warna hex unik`
		)
		seenColor[aura.color] = true
	end
	for _, title in CosD.Titles do
		check(
			title.productKey == nil or ProdD.ByKey[title.productKey] ~= nil,
			`gelar {title.id}: produk ada (atau hadiah realm tanpa produk)`
		)
		check(
			#title.text >= 3 and #title.text <= 24 and not seenText[title.text],
			`gelar {title.id}: teks 3-24 karakter dan unik`
		)
		seenText[title.text] = true
	end
	for key, info in CosD.ByProductKey do
		check(
			ProdD.ByKey[key] ~= nil
				and (info.kind == "aura" or info.kind == "title" or info.kind == "sword"),
			`kosmetik {key}: terpetakan`
		)
	end

	local st = PM9.newState()
	local data = {
		tier = 1,
		spiritStones = 0,
		plots = {},
		furnace = {},
		hatchery = {},
		breakthroughReadyAt = 0,
		monetization = st,
	}
	check(not PM9.ownsCosmetic(st, "CosmeticAuraGold"), "awalnya tidak dimiliki")
	check(
		select(1, PM9.grantOrCredit(data, "CosmeticAuraGold", nil, 0)) == "applied"
			and PM9.ownsCosmetic(st, "CosmeticAuraGold"),
		"beli kosmetik: dimiliki"
	)
	check(
		select(1, PM9.grantOrCredit(data, "CosmeticAuraGold", nil, 0)) == "applied",
		"pembelian kedua: tetap sukses (idempoten, tanda terima tidak macet)"
	)
	check(
		select(2, PM9.equip(st, "aura", "crimson")) == "not_owned" and st.cosmetics.aura == nil,
		"equip yang belum dimiliki ditolak"
	)
	check(
		PM9.equip(st, "aura", "gold") and st.cosmetics.aura == "gold",
		"equip yang dimiliki berhasil"
	)
	check(PM9.equip(st, "aura", nil) and st.cosmetics.aura == nil, "lepas kosmetik")
	-- M20: pedang terbang
	local seenSword = {}
	for _, sw in CosD.Swords do
		check(
			not seenSword[sw.id] and CosD.SwordById[sw.id] == sw,
			`pedang {sw.id}: id unik dan terindeks`
		)
		seenSword[sw.id] = true
		check(
			sw.productKey == nil or ProdD.ByKey[sw.productKey] ~= nil,
			`pedang {sw.id}: produk ada (atau hadiah)`
		)
		for _, rgbv in { sw.bladeColor, sw.guardColor, sw.trailColor } do
			check(
				#rgbv == 3
					and rgbv[1] >= 0
					and rgbv[1] <= 255
					and rgbv[2] >= 0
					and rgbv[2] <= 255
					and rgbv[3] >= 0
					and rgbv[3] <= 255,
				`pedang {sw.id}: warna RGB sah`
			)
		end
		if sw.bladeSize then
			check(
				sw.bladeSize[1] > 0 and sw.bladeSize[3] >= 3 and sw.bladeSize[3] <= 12,
				`pedang {sw.id}: ukuran wajar`
			)
		end
	end
	local st2 = PM9.newState()
	check(
		select(2, PM9.equip(st2, "sword", "needle")) == "not_owned" and st2.cosmetics.sword == nil,
		"pedang: belum dimiliki ditolak"
	)
	st2.cosmetics.owned["sword:needle"] = true
	check(
		PM9.equip(st2, "sword", "needle")
			and st2.cosmetics.sword == "needle"
			and st2.cosmetics.aura == nil,
		"pedang: dipakai tanpa mengubah aura"
	)
	check(
		select(2, PM9.equip(st2, "sword", "tidak_ada")) == "unknown_id",
		"pedang: id asing ditolak"
	)
	check(PM9.equip(st2, "sword", nil) and st2.cosmetics.sword == nil, "pedang: lepas")
	local prof: any =
		{ monetization = { cosmetics = { owned = { ["sword:needle"] = true }, sword = "needle" } } }
	IS9.repair(prof)
	check(prof.monetization.cosmetics.sword == "needle", "repair: pedang dimiliki tetap terpakai")
	local prof2: any = { monetization = { cosmetics = { owned = {}, sword = "needle" } } }
	IS9.repair(prof2)
	check(prof2.monetization.cosmetics.sword == nil, "repair: pedang tak dimiliki dilepas")
	local flightSrc = fs.readFile("src/server/Flight.luau")
	check(
		string.find(flightSrc, "SwordById", 1, true) ~= nil,
		"Flight server memakai bentuk pedang terpilih"
	)
	check(
		select(2, PM9.equip(st, "aura", "tidak_ada")) == "unknown_id"
			and select(2, PM9.equip(st, "pedang", "x")) == "bad_kind",
		"id/jenis asing ditolak"
	)
	check(
		select(2, PM9.equip(st, "title", "gold")) == "unknown_id",
		"id aura tidak bisa dipakai sebagai gelar"
	)
	PM9.grantOrCredit(data, "CosmeticTitleSwordSaint", nil, 0)
	check(
		PM9.equip(st, "title", "sword_saint") and st.cosmetics.title == "sword_saint",
		"gelar bisa dipakai"
	)

	-- Sanitasi: kepemilikan palsu dan terpilih tanpa dimiliki dibuang
	local dirty = {
		herbs = {},
		seeds = {},
		plots = {},
		pills = {},
		furnace = {},
		eggs = {},
		beasts = {},
		hatchery = {},
		spiritStones = 1,
		monetization = {
			cosmetics = {
				owned = {
					["aura:gold"] = true,
					["aura:ngawur"] = true,
					["title:seeker"] = "ya",
					["xx:gold"] = true,
					[5] = true,
				},
				aura = "crimson",
				title = "seeker",
			},
		},
	}
	IS9.repair(dirty)
	local cos = dirty.monetization.cosmetics
	check(
		cos.owned["aura:gold"] == true
			and cos.owned["aura:ngawur"] == true
			and cos.owned["title:seeker"] == nil
			and cos.owned["xx:gold"] == nil,
		"sanitasi: kepemilikan bentuk sah bernilai true disimpan (id yang kelak dihapus dari katalog tidak hilang); nilai/bentuk rusak dibuang"
	)
	check(
		cos.aura == nil and cos.title == nil,
		"sanitasi: kosmetik terpilih yang tidak dimiliki dilepas"
	)
	local ok = {
		herbs = {},
		seeds = {},
		plots = {},
		pills = {},
		furnace = {},
		eggs = {},
		beasts = {},
		hatchery = {},
		spiritStones = 1,
		monetization = { cosmetics = { owned = { ["aura:azure"] = true }, aura = "azure" } },
	}
	IS9.repair(ok)
	check(
		ok.monetization.cosmetics.aura == "azure",
		"sanitasi: kosmetik terpilih yang dimiliki dipertahankan"
	)
end

-- M9: aura 8 tingkat (integritas data)
do
	print("M9 aura")
	local AuD = shared("Data/Auras")
	local RealmsD = shared("Data/Realms")
	check(
		#AuD.Tiers == RealmsD.TierCount,
		`aura punya tepat {RealmsD.TierCount} tingkat ({#AuD.Tiers})`
	)
	local function isColor(c)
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
	local function isVec(v)
		return type(v) == "table"
			and #v == 3
			and type(v[1]) == "number"
			and type(v[2]) == "number"
			and type(v[3]) == "number"
	end
	local function isRange(r)
		return type(r) == "table" and #r == 2 and type(r[1]) == "number" and type(r[2]) == "number"
	end
	local kinds = AuD.Kinds
	local shapes = { ball = true, dash = true, blade = true, petal = true, pillar = true }
	local AssetsD = shared("Data/Assets")
	local BeastsD = shared("Data/Beasts")
	local function isGrow(v)
		return type(v) == "number" or isRange(v)
	end
	local shapeNames = {}
	local statueShapes = { ball = true, block = true, cylinder = true }
	for id, spec in AuD.Tiers do
		check(
			spec.name == RealmsD.getTier(id).name,
			`aura tingkat {id}: nama sama dengan Realms ({spec.name})`
		)
		check(
			type(spec.shape) == "string" and spec.shape ~= "" and shapeNames[spec.shape] == nil,
			`tingkat {id}: wujud bernama unik ({tostring(spec.shape)})`
		)
		shapeNames[spec.shape] = true
		if id == 1 then
			check(
				#spec.layers == 1 and spec.layers[1].kind == "emitter" and spec.light == nil,
				"Mortal: hanya uap napas, tanpa cahaya"
			)
		else
			check(#spec.layers >= 2, `tingkat {id}: aura punya >= 2 lapisan`)
			check(
				spec.light ~= nil
					and isColor(spec.light.color)
					and spec.light.brightness > 0
					and spec.light.range > 0,
				`tingkat {id}: cahaya aura valid`
			)
		end
		-- M26: wujud dirakit bertahap dan siluetnya tetap terlihat pada detail ringan.
		if id >= 2 then
			local liteShape, open1, open10, grows = 0, 0, 0, false
			local size1, size10 = 0, 0 -- ukuran wujud: lapisan terbuka + benda + diameter/skala
			for _, layer in spec.layers do
				if layer.lite == true and layer.kind ~= "emitter" then
					liteShape += 1
				end
				if AuD.unlocked(layer, 1) then
					open1 += 1
				end
				if AuD.unlocked(layer, 10) then
					open10 += 1
				end
				check(
					not (layer.headOfGhost and layer.lite),
					`tingkat {id}: halo kepala tidak digambar di detail ringan (salinannya tidak ada di sana)`
				)
				for _, lv in { 1, 10 } do
					local size = 0
					if AuD.unlocked(layer, lv) then
						size += 1
						if layer.countPerLevels ~= nil then
							size += AuD.orbitCount(layer, lv)
						end
						if type(layer.diameter) == "table" and layer.kind == "ring" then
							size += AuD.grow(layer.diameter, lv)
						end
						if type(layer.scale) == "table" then
							size += AuD.grow(layer.scale, lv)
						end
					end
					if lv == 1 then
						size1 += size
					else
						size10 += size
					end
				end
				if
					layer.countPerLevels ~= nil
					or type(layer.diameter) == "table" and layer.kind == "ring"
					or type(layer.scale) == "table"
				then
					grows = true
				end
			end
			check(liteShape >= 1, `tingkat {id}: punya lapisan siluet untuk detail ringan`)
			check(
				open1 >= 2 and grows and size10 >= size1 + 3,
				`tingkat {id}: wujud tumbuh dari level 1 ({open1} lapisan) ke 10 ({open10})`
			)
		end
		-- Anggaran: perkiraan instance aura satu pemain di level 10 (docs/budgets.md: dunia <= 3.000).
		do
			local cost = 0
			for _, layer in spec.layers do
				local k = layer.kind
				if k == "emitter" then
					cost += 2
				elseif k == "orbit" then
					cost += 2 * AuD.orbitCount(layer, 10)
				elseif k == "trail" then
					cost += 3
				elseif k == "statue" then
					cost += 2 * #layer.parts
				elseif k == "bolt" then
					cost += 3
				elseif k == "ring" then
					cost += 6
				elseif k == "ribbon" then
					cost += 3 + 2 * AuD.orbitCount(layer, 10)
				elseif k == "fan" then
					cost += 2 + 2 * AuD.orbitCount(layer, 10)
				elseif k == "ghost" then
					cost += 16 + 15 + 1 -- 16 bagian R15 + sendi Motor6D + las (Attachment dibuang)
				elseif k == "beast" then
					local most = 0
					for _, beast in BeastsD.List do
						most = math.max(most, #beast.visual.parts)
					end
					cost += most
				end
			end
			cost += 3 -- cahaya + titik dan emitter meditasi
			check(cost <= 110, `tingkat {id}: aura level 10 <= 110 instance per pemain ({cost})`)
		end
		for i, layer in spec.layers do
			local where = `tingkat {id} lapisan {i}`
			check(kinds[layer.kind] == true, `{where}: jenis dikenal ({tostring(layer.kind)})`)
			check(
				layer.minLevel == nil
					or (
						type(layer.minLevel) == "number"
						and layer.minLevel >= 2
						and layer.minLevel <= 10
						and layer.minLevel == math.floor(layer.minLevel)
					),
				`{where}: minLevel bilangan bulat 2-10`
			)
			if layer.kind == "ring" then
				check(
					AssetsD.Textures[layer.texture] ~= nil
						and isColor(layer.color)
						and isGrow(layer.diameter)
						and type(layer.spin) == "number"
						and type(layer.transparency) == "number"
						and (layer.headOfGhost == true or type(layer.ground) == "number" or isVec(
							layer.offset
						))
						and (layer.angles == nil or isVec(layer.angles)),
					`{where}: cakram lengkap dan teksturnya ada di Data/Assets`
				)
				if layer.headOfGhost then
					local hasGhost = false
					for _, other in spec.layers do
						hasGhost = hasGhost or other.kind == "ghost"
					end
					check(hasGhost, `{where}: halo kepala butuh lapisan ghost di tingkat yang sama`)
				end
			elseif layer.kind == "ribbon" then
				check(
					isColor(layer.color)
						and isGrow(layer.radius)
						and type(layer.y0) == "number"
						and type(layer.y1) == "number"
						and layer.y1 > layer.y0
						and layer.width > 0
						and type(layer.curve) == "number"
						and type(layer.speed) == "number"
						and AuD.orbitCount(layer, 10) <= 8,
					`{where}: pita lengkap`
				)
			elseif layer.kind == "fan" then
				check(
					isColor(layer.color)
						and isVec(layer.offset)
						and isVec(layer.size)
						and layer.radius > 0
						and type(layer.speed) == "number"
						and AuD.orbitCount(layer, 10) >= AuD.orbitCount(layer, 1)
						and AuD.orbitCount(layer, 10) <= 12,
					`{where}: roda lengkap`
				)
			elseif layer.kind == "ghost" or layer.kind == "beast" then
				check(
					isColor(layer.color)
						and isRange(layer.scale)
						and layer.scale[1] >= 1
						and layer.scale[2] > layer.scale[1]
						and layer.scale[2] <= 8
						and isGrow(layer.back)
						and type(layer.lift) == "number"
						and isRange(layer.transparency)
						and layer.transparency[2] < layer.transparency[1],
					`{where}: salinan/roh membesar dan makin pekat per level`
				)
				if layer.kind == "beast" then
					check(
						BeastsD.ById[layer.fallback] ~= nil,
						`{where}: binatang cadangan '{tostring(layer.fallback)}' ada`
					)
				end
			elseif layer.kind == "footstep" then
				check(
					AssetsD.Textures[layer.texture] ~= nil
						and isColor(layer.color)
						and isRange(layer.diameter)
						and layer.diameter[2] > layer.diameter[1]
						and layer.lifetime > 0
						and layer.lifetime <= 3
						and layer.stride >= 2,
					`{where}: jejak langkah lengkap (langkah >= 2 stud supaya tidak menumpuk)`
				)
			end
			if layer.kind == "emitter" then
				check(
					isVec(layer.offset)
						and isColor(layer.color)
						and isRange(layer.lifetime)
						and isRange(layer.speed)
						and isRange(layer.size)
						and isRange(layer.transparency)
						and isVec(layer.accel)
						and type(layer.rate) == "number"
						and layer.rate > 0,
					`{where}: emitter lengkap`
				)
			elseif layer.kind == "orbit" then
				check(
					shapes[layer.shape] == true
						and isVec(layer.size)
						and isColor(layer.color)
						and type(layer.radius) == "number"
						and layer.radius > 0
						and type(layer.speed) == "number"
						and (layer.count ~= nil or layer.countBase ~= nil),
					`{where}: orbit lengkap`
				)
				check(
					AuD.orbitCount(layer, 1) >= 1
						and AuD.orbitCount(layer, 10) >= AuD.orbitCount(layer, 1)
						and AuD.orbitCount(layer, 10) <= 12,
					`{where}: jumlah benda orbit wajar dan tidak menyusut`
				)
			elseif layer.kind == "trail" then
				check(
					isColor(layer.color)
						and layer.lifetime > 0
						and layer.width > 0
						and type(layer.y) == "number",
					`{where}: jejak lengkap`
				)
			elseif layer.kind == "statue" then
				check(
					type(layer.parts) == "table" and #layer.parts >= 1,
					`{where}: statue punya bagian`
				)
				for j, part in layer.parts do
					check(
						statueShapes[part.shape] == true
							and isVec(part.size)
							and isVec(part.offset)
							and isColor(part.color)
							and type(part.transparency) == "number"
							and part.transparency >= 0
							and part.transparency <= 1
							and (part.angles == nil or isVec(part.angles)),
						`{where} bagian {j}: lengkap`
					)
				end
			elseif layer.kind == "bolt" then
				check(
					isColor(layer.color)
						and isRange(layer.interval)
						and layer.interval[1] > 0
						and layer.interval[2] >= layer.interval[1]
						and layer.reach > 0
						and isVec(layer.from),
					`{where}: petir lengkap (selang valid)`
				)
			end
		end
	end
	-- Aura makin kaya per tingkat: jumlah lapisan dan kecerahan tidak menurun drastis
	-- Tiap jenis lapisan di data harus punya cabang pembangun di AuraController (jenis tanpa cabang
	-- lolos semua uji data tetapi tidak menggambar apa pun).
	do
		local source = fs.readFile("src/client/AuraController.luau")
		for kind in AuD.Kinds do
			check(
				string.find(source, `layer.kind == "{kind}"`, 1, true) ~= nil,
				`AuraController membangun jenis lapisan '{kind}'`
			)
		end
	end
	-- Raksasa tingkat 8 jauh lebih besar dari kembaran tingkat 5 (makin tinggi makin diinginkan).
	do
		local function ghostOf(id)
			for _, layer in AuD.Tiers[id].layers do
				if layer.kind == "ghost" then
					return layer
				end
			end
			return nil
		end
		local twin, dharma = ghostOf(5), ghostOf(8)
		check(
			twin ~= nil
				and dharma ~= nil
				and AuD.scaleOf(dharma, 10) >= 4 * AuD.scaleOf(twin, 10)
				and AuD.scaleOf(dharma, 10) * 5.5 >= 38,
			"Dharma Agung level 10 ~40 stud dan >= 4x Jiwa Kembar"
		)
	end
	for id = 3, AuD.Tiers and #AuD.Tiers or 0 do
		local prev, cur = AuD.Tiers[id - 1], AuD.Tiers[id]
		check(
			cur.light.brightness >= prev.light.brightness,
			`tingkat {id}: cahaya tidak lebih redup dari tingkat sebelumnya`
		)
	end
	check(
		AuD.intensity(1) < AuD.intensity(10) and approx(AuD.intensity(10), 1, 1e-9),
		"intensitas naik sampai 1 di level 10"
	)
end

-- M12: pacing (jatah offline bergulir, penurunan meditasi, batas Qi binatang)
do
	print("")
	print("Pacing M12")
	local RM = shared("RoutineMath")
	local RA = shared("RoutineActions")
	local EM = shared("EggMath")
	local EA = shared("EggActions")
	local Cfg = shared("Config")
	local Rl = shared("Data/Realms")
	local CAP = Cfg.OfflineQiCapSeconds
	local NOW = 1_800_000_000

	-- Profil baru/lama (creditAt 0): jatah penuh, pembayaran penuh sampai batas jam.
	local paid, credit = RM.offlineAllowance(0, 0, NOW, 20 * 3600, CAP)
	check(
		paid == CAP and credit == 0,
		"kembali pertama: dibayar penuh sampai batas 8 jam, jatah habis"
	)
	-- Kembali 8 jam kemudian: jatah terisi 1/3 (8 jam dari 24), jadi hanya ~2,67 jam, bukan 8 jam lagi.
	local paid2, credit2 = RM.offlineAllowance(credit, NOW, NOW + 8 * 3600, 8 * 3600, CAP)
	check(
		approx(paid2, CAP / 3, 1e-9) and approx(credit2, 0, 1e-9),
		"kembali 8 jam kemudian: hanya sepertiga jatah"
	)
	-- Tiga kembali dalam 24 jam tidak melebihi satu jatah penuh (+ isi ulang), bukan 3x.
	local total, c, at = 0, 0, NOW
	for i = 1, 3 do
		local p, nc = RM.offlineAllowance(c, at, NOW + i * 8 * 3600, 8 * 3600, CAP)
		total += p
		c, at = nc, NOW + i * 8 * 3600
	end
	check(
		total <= CAP + 1e-6,
		"3 kembali per 24 jam: total detik dibayar <= satu jatah penuh (8 jam)"
	)
	check(total >= CAP * 2 / 3, "tetapi pemain yang kembali tetap dibayar wajar (>= 2/3 jatah)")
	-- Sekali sehari: terisi penuh lagi.
	local paid3 = RM.offlineAllowance(0, NOW, NOW + 24 * 3600, 20 * 3600, CAP)
	check(paid3 == CAP, "sekali per 24 jam: jatah penuh 8 jam tiap hari")
	-- Di bawah batas minimum: tanpa efek.
	local pm, cm = RM.offlineAllowance(5, NOW, NOW + 100, 30, CAP)
	check(pm == 0 and cm == 5, "kurang dari MinOfflineSeconds tidak memakai jatah")
	-- Jam mundur, NaN, negatif.
	local pb = RM.offlineAllowance(100, NOW, NOW - 1000, 8 * 3600, CAP)
	check(pb <= 100 + 1e-9, "jam mundur: tanpa waktu berlalu (tidak ada isi ulang gratis)")
	local pn, cn = RM.offlineAllowance(0 / 0, NOW, NOW + 1, 0 / 0, CAP)
	check(pn == 0 and cn == cn, "away NaN tidak membayar dan jatah tidak rusak")
	local pn2 = RM.offlineAllowance(0 / 0, NOW, NOW + 100000, 3600, CAP)
	check(pn2 >= 0 and pn2 == pn2, "jatah NaN dibersihkan ke 0, hasil terbatas")
	-- Pemegang jatah 16 jam
	local pl = RM.offlineAllowance(0, 0, NOW, 20 * 3600, 16 * 3600)
	check(pl == 16 * 3600, "game pass offline 16 jam: kapasitas 16 jam")
	check(
		RM.offlineBank(0, 0, NOW, CAP) == CAP and RM.offlineBank(0, NOW, NOW, CAP) == 0,
		"offlineBank: profil baru penuh, baru dipakai 0"
	)
	check(
		approx(RM.offlineBank(0, NOW, NOW + 8 * 3600, CAP), CAP / 3, 1e-9),
		"offlineBank: terisi 1/3 per 8 jam"
	)
	check(
		RM.offlineBank(0 / 0, NOW, NOW, CAP) == 0 and RM.offlineBank(-50, NOW, NOW, CAP) == 0,
		"offlineBank: jatah NaN/negatif dibersihkan ke 0 (bukan penuh)"
	)
	check(
		RM.offlineBank(5, NOW, NOW - 1000, CAP) == 5,
		"offlineBank: jam mundur tanpa waktu berlalu (tepat 5)"
	)
	check(
		RM.offlineBank(1e12, NOW, NOW, CAP) == CAP,
		"offlineBank: jatah melebihi kapasitas dijepit"
	)
	check(
		RM.offlineBank(0, 0, NOW, 16 * 3600) == 16 * 3600
			and approx(RM.offlineBank(0, NOW, NOW + 12 * 3600, 16 * 3600), 8 * 3600, 1e-9),
		"offlineBank: kapasitas 16 jam"
	)

	-- Sanitasi memuat memuat field M12 apa adanya (bug nyata: dulu field baru terhapus saat repair membangun ulang routine).
	do
		local ISm = shared("InventorySanitize")
		local TU = shared("Util/TableUtil")
		local snap = { routine = RA.newRoutine() }
		local nowReal = os.time()
		snap.routine.offlineCredit, snap.routine.offlineCreditAt = 1234, nowReal - 50
		snap.routine.meditateDay, snap.routine.meditateSeconds = RM.dayOf(nowReal) - 1, 99
		local keep = TU.deepCopy(snap)
		ISm.repair(keep)
		check(
			keep.routine.offlineCredit == 1234
				and keep.routine.offlineCreditAt == nowReal - 50
				and keep.routine.meditateSeconds == 99
				and keep.routine.meditateDay == RM.dayOf(nowReal) - 1,
			"repair mempertahankan jatah offline dan meditasi harian"
		)
		local bad = { routine = RA.newRoutine() }
		bad.routine.offlineCredit, bad.routine.offlineCreditAt = 1e15, 2 ^ 40
		bad.routine.meditateSeconds, bad.routine.meditateDay = -5, 2 ^ 40
		ISm.repair(bad)
		check(
			bad.routine.offlineCredit <= 2 * 86400
				and bad.routine.offlineCreditAt <= os.time()
				and bad.routine.meditateSeconds >= 0
				and bad.routine.meditateDay <= RM.dayOf(os.time()),
			"repair menjepit nilai rusak (jatah/waktu masa depan)"
		)
	end

	-- Meditasi: penuh sampai batas harian lalu turun; hari baru pulih.
	local routine = RA.newRoutine()
	local day = RM.dayOf(NOW)
	local f1 = RA.meditationFactor(routine, day, 1)
	check(f1 == 1, "meditasi detik pertama hari ini: penuh")
	routine.meditateSeconds = Cfg.MeditateFullSecondsPerDay
	local f2 = RA.meditationFactor(routine, day, 1)
	check(f2 == Cfg.MeditateReducedFactor, "melewati batas harian: hasil turun")
	routine.meditateSeconds = Cfg.MeditateFullSecondsPerDay - 1
	local f3 = RA.meditationFactor(routine, day, 2)
	check(
		approx(f3, (1 + Cfg.MeditateReducedFactor) / 2, 1e-9),
		"rentang yang melewati batas: campuran"
	)
	local f4 = RA.meditationFactor(routine, day + 1, 1)
	check(f4 == 1 and routine.meditateSeconds == 1, "hari UTC berikutnya: pulih penuh")
	-- 24 jam diam: total hasil jauh di bawah 3,8x target harian.
	local r2, sum = RA.newRoutine(), 0
	for _ = 1, 24 * 3600 do
		sum += RA.meditationFactor(r2, day, 1)
	end
	local fullHours = sum / 3600
	check(
		fullHours < 2 + 22 * Cfg.MeditateReducedFactor + 0.01,
		`24 jam meditasi = {string.format("%.2f", fullHours)} jam-penuh (<= 7,5)`
	)

	-- Binatang: total dibatasi laju target tingkat.
	for tier = 1, Rl.TierCount do
		local capQps = Rl.expectedQiPerHour(tier) * Cfg.BeastQiCapFraction / 3600
		check(
			approx(EM.capQiPerSecond(1e12, tier), capQps, 1e-9),
			`tingkat {tier}: batas Qi binatang = {Cfg.BeastQiCapFraction * 100}% laju target`
		)
	end
	check(EM.capQiPerSecond(0.001, 8) == 0.001, "di bawah batas: tidak diubah")
	check(EM.capQiPerSecond(0 / 0, 3) == 0 and EM.capQiPerSecond(-5, 3) == 0, "NaN/negatif -> 0")
	local d = { tier = 5, beasts = {} }
	for i = 1, 12 do
		d.beasts[i] = { beastId = "spirit_crane", rarity = 5, sizeId = 6, hatchedAt = 0 }
	end
	local raw = 0
	for _, b in d.beasts do
		raw += EM.qiPerSecond(b)
	end
	local capped = EA.totalQiPerSecond(d)
	check(raw > capped * 2, "12 bangau Legendary/Colossal: mentah jauh di atas batas")
	check(
		approx(capped, Rl.expectedQiPerHour(5) * Cfg.BeastQiCapFraction / 3600, 1e-9),
		"EggActions.totalQiPerSecond memakai batas"
	)
end

-- M12: Secret Realm (jadwal, token, tukar hadiah)
do
	print("")
	print("Secret Realm")
	local SM = shared("SecretRealmMath")
	local SRD = shared("Data/SecretRealms")
	local PMx = shared("ProductMath")
	local ISx = shared("InventorySanitize")
	local TUx = shared("Util/TableUtil")
	local E0, W = SRD.EpochSeconds, SRD.WindowSeconds

	check(SM.current(E0 - 1) == nil, "sebelum epoch: tidak ada realm")
	local w1 = SM.current(E0)
	check(
		w1 ~= nil and w1.windowNo == 1 and w1.startsAt == E0 and w1.endsAt == E0 + W,
		"epoch = awal jendela 1"
	)
	check(
		w1 ~= nil and SM.current(E0 + W - 1).windowNo == 1 and SM.current(E0 + W).windowNo == 2,
		"pergantian jendela tepat di 14 hari"
	)
	check(SM.current(0 / 0) == nil and SM.current(-5) == nil, "waktu NaN/negatif: tidak ada realm")
	check(w1 ~= nil and w1.claimEndsAt == w1.endsAt + SRD.ClaimGraceSeconds, "masa tenggang klaim")
	check(os.date("!%w", E0) == "1", "epoch jatuh pada hari Senin UTC")
	for _, realm in SRD.List do
		check(
			#SM.validateRealm(realm) == 0,
			`realm {realm.id}: hadiah valid ({table.concat(SM.validateRealm(realm), "; ")})`
		)
		for _, node in realm.nodes do
			local herbs = shared("Data/Herbs")
			check(
				herbs.ById[node.herb.id] ~= nil and node.tokens > 0 and node.cooldownSeconds > 0,
				`realm {realm.id}: simpul {node.id} valid`
			)
		end
		local total = 0
		for _, node in realm.nodes do
			total += node.count * node.tokens
		end
		local cheapest = math.huge
		for _, r in realm.rewards do
			cheapest = math.min(cheapest, r.cost)
		end
		check(
			total >= 5 and cheapest <= realm.dailyTokenCap * 3,
			`realm {realm.id}: hadiah termurah bisa dicapai dalam <= 3 hari`
		)
	end
	-- Pergiliran: realm berikutnya dari daftar (dengan 1 realm = realm yang sama, nomor jendela naik).
	check(SM.windowByNo(1).realm == SM.windowByNo(1 + #SRD.List).realm, "daftar realm bergilir")

	-- Token: batas harian, reset hari, hangus bila jendela berganti.
	local st = SM.newState()
	local win = SM.current(E0 + 100)
	local day = SM.dayOf(E0 + 100)
	local cap = win.realm.dailyTokenCap
	check(SM.award(st, win, day, 5) == 5 and st.tokens == 5, "award: token bertambah")
	check(
		SM.award(st, win, day, cap) == cap - 5 and st.tokens == cap,
		"award: dibatasi batas harian"
	)
	check(SM.award(st, win, day, 1) == 0, "award: setelah batas harian = 0")
	check(
		SM.award(st, win, day + 1, 3) == 3 and st.tokens == cap + 3,
		"award: hari baru menyegarkan batas"
	)
	check(
		SM.award(st, win, day + 1, -4) == 0 and SM.award(st, win, day + 1, 0 / 0) == 0,
		"award: negatif/NaN ditolak"
	)
	local win2 = SM.windowByNo(2)
	SM.award(st, win2, day + 15, 2)
	check(st.windowNo == 2 and st.tokens == 2, "jendela baru: token lama hangus")

	-- Tukar hadiah.
	local function newData()
		local d = { realm = SM.newState(), monetization = PMx.newState() }
		return d
	end
	local d = newData()
	check(
		select(2, SM.exchange(d, E0 + 10, "aura_frost")) == "no_realm",
		"tukar tanpa token/jendela: no_realm"
	)
	SM.award(d.realm, win, day, 10)
	local ok1, why1 = SM.exchange(d, E0 + 10, "aura_frost")
	check(not ok1 and why1 == "not_enough", "tukar dengan token kurang: ditolak")
	d.realm.tokens = 200
	check(select(2, SM.exchange(d, E0 + 10, "nope")) == "unknown_reward", "id hadiah asing ditolak")
	check(select(2, SM.exchange(d, E0 + 10, 123)) == "unknown_reward", "id bukan string ditolak")
	local ok2 = SM.exchange(d, E0 + 10, "aura_frost")
	check(
		ok2 and d.realm.tokens == 140 and d.monetization.cosmetics.owned["aura:frost"] == true,
		"tukar berhasil: token berkurang, kosmetik dimiliki"
	)
	local ok3, why3 = SM.exchange(d, E0 + 10, "aura_frost")
	check(
		not ok3 and why3 == "already_owned" and d.realm.tokens == 140,
		"tukar dua kali: ditolak tanpa biaya"
	)
	local okExp, whyExp = SM.exchange(d, w1.claimEndsAt, "title_wanderer")
	check(
		not okExp and whyExp == "expired" and d.realm.tokens == 140,
		"setelah masa tenggang: kedaluwarsa"
	)
	local okGrace = SM.exchange(d, w1.endsAt + 100, "title_wanderer")
	check(
		okGrace and d.monetization.cosmetics.owned["title:frost_wanderer"] == true,
		"masa tenggang: masih bisa ditukar"
	)
	-- Equip kosmetik hadiah memakai jalur yang sama dengan kosmetik berbayar.
	local eq = PMx.equip(d.monetization, "aura", "frost")
	check(
		eq == true and d.monetization.cosmetics.aura == "frost",
		"kosmetik hadiah realm dapat dipakai"
	)

	-- Pergantian jendela: token otomatis ditukar (termurah dulu) lalu direset.
	local rd = newData()
	SM.award(rd.realm, win, day, 10)
	rd.realm.tokens = 70 -- cukup untuk aura (60), tidak untuk gelar (100)
	local bought = SM.rollover(rd, SM.windowByNo(2))
	check(
		bought == 1
			and rd.monetization.cosmetics.owned["aura:frost"] == true
			and rd.realm.tokens == 0
			and rd.realm.windowNo == 2,
		"rollover: token otomatis ditukar lalu direset"
	)
	check(SM.rollover(rd, SM.windowByNo(2)) == 0, "rollover dua kali: tanpa efek")
	local rd2 = newData()
	rd2.realm.windowNo, rd2.realm.tokens = 1, 500
	check(
		SM.rollover(rd2, SM.windowByNo(2)) == 2
			and rd2.monetization.cosmetics.owned["title:frost_wanderer"] == true,
		"rollover: beberapa hadiah bila token cukup"
	)
	-- Herbal simpul tidak menjadi jalur Qi di luar pacing: Qi pil per token x batas harian <= laju Qi/jam target tingkat masuk.
	do
		local FM = shared("FurnaceMath")
		local RlD = shared("Data/Realms")
		for _, realm in SRD.List do
			local nodes = {}
			for _, n in realm.nodes do
				table.insert(nodes, n)
			end
			table.insert(nodes, realm.heart)
			local worst = 0
			for _, n in nodes do
				local qi = FM.qiPillValue(n.herb.id, n.herb.sizeId, n.herb.mutationId)
				worst = math.max(worst, qi / n.tokens)
			end
			local perDay = worst * realm.dailyTokenCap
			check(
				perDay <= RlD.expectedQiPerHour(realm.minTier),
				`realm {realm.id}: Qi pil herbal maks per hari ({math.floor(perDay)}) <= 1 jam target tingkat {realm.minTier}`
			)
		end
	end

	-- Simpul: jeda per pemain.
	check(
		SM.nodeReady(nil, 100, 40) and not SM.nodeReady(100, 120, 40) and SM.nodeReady(100, 140, 40),
		"nodeReady: jeda per simpul"
	)
	check(SM.nodeReady(500, 100, 40), "nodeReady: jam mundur tidak mengunci")

	-- Nomor jendela dari data rusak dijepit ke jendela yang mungkin (klaim tidak bisa tak pernah kedaluwarsa).
	do
		local far = { realm = { windowNo = 1e6, tokens = 5 } }
		ISx.repair(far)
		local maxNo = math.floor((os.time() - E0) / W) + 1
		check(far.realm.windowNo <= maxNo, "repair: windowNo dijepit ke jendela sekarang")
	end
	-- Sanitasi: field realm dipertahankan; sampah dijepit; id hadiah asing dibuang.
	local pd = { realm = SM.newState() }
	local keepNo = math.max(0, math.floor((os.time() - E0) / W) + 1) -- jendela terbesar yang mungkin sekarang
	pd.realm.windowNo, pd.realm.tokens, pd.realm.claimed =
		keepNo, 77, { aura_frost = true, hack = true }
	local keep = TUx.deepCopy(pd)
	ISx.repair(keep)
	check(
		keep.realm.tokens == 77
			and keep.realm.windowNo == keepNo
			and keep.realm.claimed.aura_frost == true
			and keep.realm.claimed.hack == nil,
		"repair: realm dipertahankan, id asing dibuang"
	)
	local junk =
		{ realm = { windowNo = -4, tokens = 1e30, day = 2 ^ 40, dayTokens = 0 / 0, claimed = "x" } }
	ISx.repair(junk)
	check(
		junk.realm.tokens <= 1e6
			and junk.realm.windowNo >= 0
			and junk.realm.dayTokens == 0
			and next(junk.realm.claimed) == nil,
		"repair: sampah realm dijepit"
	)
	local missing = {}
	ISx.repair(missing)
	check(
		type(missing.realm) == "table" and missing.realm.tokens == 0,
		"repair: profil lama tanpa realm diberi default"
	)
end

-- M12: Season Pass
do
	print("")
	print("Season Pass")
	local SnM = shared("SeasonMath")
	local SnD = shared("Data/Season")
	local PMs = shared("ProductMath")
	local ISs = shared("InventorySanitize")
	local TUs = shared("Util/TableUtil")
	local CfgS = shared("Config")
	local E0 = SnD.EpochSeconds

	check(#SnM.validate() == 0, `data musim konsisten ({table.concat(SnM.validate(), "; ")})`)
	check(
		SnM.current(E0 - 1) == nil and SnM.current(0 / 0) == nil,
		"sebelum epoch / NaN: tidak ada musim"
	)
	local w1 = SnM.current(E0)
	check(
		w1 ~= nil and w1.seasonNo == 1 and w1.endsAt == E0 + 28 * 86400,
		"musim 1 mulai di epoch, 28 hari"
	)
	check(
		SnM.current(E0 + 28 * 86400 - 1).seasonNo == 1
			and SnM.current(E0 + 28 * 86400).seasonNo == 2,
		"pergantian musim tepat 28 hari"
	)
	check(
		SnM.tierOf(0) == 0
			and SnM.tierOf(59) == 0
			and SnM.tierOf(60) == 1
			and SnM.tierOf(1e9) == SnD.TierCount
			and SnM.tierOf(-5) == 0
			and SnM.tierOf(0 / 0) == 0,
		"tierOf: batas tingkat dan nilai rusak"
	)

	-- Hadiah tidak pernah Qi/tingkat, jalur premium >= gratis, kosmetik ada.
	local premiumMore = true
	for tier = 1, SnD.TierCount do
		local f, p = SnD.Free[tier], SnD.Premium[tier]
		if (p.stones or 0) <= (f.stones or 0) then
			premiumMore = false
		end
		local fieldsOk = true
		for k in f do
			if k ~= "stones" and k ~= "seeds" and k ~= "cosmetic" then
				fieldsOk = false
			end
		end
		for k in p do
			if k ~= "stones" and k ~= "seeds" and k ~= "cosmetic" then
				fieldsOk = false
			end
		end
		if not fieldsOk then
			check(false, `tingkat {tier}: hadiah hanya stones/seeds/cosmetic`)
		end
	end
	check(premiumMore, "tiap tingkat: Stone premium > gratis")
	check(
		SnD.rewardFor(SnD.List[1], "premium", 10).cosmetic ~= nil
			and SnD.rewardFor(SnD.List[1], "premium", 20).cosmetic ~= nil
			and SnD.rewardFor(SnD.List[1], "premium", 30).cosmetic ~= nil,
		"kosmetik premium di tingkat 10/20/30"
	)

	-- Poin
	local st = SnM.newState()
	check(
		SnM.award(st, w1, "mission_daily") == 10 and st.points == 10 and st.seasonNo == 1,
		"award: misi harian +10"
	)
	check(SnM.award(st, w1, "ngawur") == 0 and st.points == 10, "award: kejadian asing = 0")
	st.points = SnD.TierCount * SnD.PointsPerTier - 5
	check(
		SnM.award(st, w1, "breakthrough") == 5 and SnM.award(st, w1, "login") == 0,
		"award: dibatasi total musim"
	)
	local w2 = SnM.windowByNo(2)
	st.free["3"] = true
	SnM.award(st, w2, "login")
	check(
		st.seasonNo == 2 and st.points == 10 and next(st.free) == nil,
		"musim baru: poin dan klaim lama hangus"
	)

	-- Klaim
	local function newData()
		return {
			season = SnM.newState(),
			spiritStones = 0,
			seeds = {},
			monetization = PMs.newState(),
		}
	end
	local d = newData()
	check(
		select(2, SnM.claim(d, E0 + 5, 1, "free", false)) == "no_season",
		"klaim tanpa poin/musim: no_season"
	)
	SnM.award(d.season, w1, "login") -- 10 poin
	check(
		select(2, SnM.claim(d, E0 + 5, 1, "free", false)) == "locked",
		"klaim tingkat belum tercapai: locked"
	)
	d.season.points = 60 * 10
	local ok1, _, r1 = SnM.claim(d, E0 + 5, 1, "free", false)
	check(ok1 and r1 ~= nil and d.spiritStones == SnD.Free[1].stones, "klaim gratis: Stone masuk")
	check(
		select(2, SnM.claim(d, E0 + 5, 1, "free", false)) == "already_claimed"
			and d.spiritStones == SnD.Free[1].stones,
		"klaim dua kali: ditolak tanpa tambahan"
	)
	local okS, _, rS = SnM.claim(d, E0 + 5, 5, "free", false)
	check(okS and rS ~= nil and d.seeds.moonleaf == 3, "klaim tingkat 5: bibit masuk")
	check(
		select(2, SnM.claim(d, E0 + 5, 2, "premium", false)) == "premium_required",
		"premium tanpa pass: ditolak"
	)
	local before = d.spiritStones
	local okP = SnM.claim(d, E0 + 5, 2, "premium", true)
	check(
		okP and d.spiritStones == before + SnD.Premium[2].stones,
		"premium dengan pass: Stone masuk"
	)
	local okC = SnM.claim(d, E0 + 5, 10, "premium", true)
	check(
		okC and d.monetization.cosmetics.owned["aura:ember"] == true,
		"tingkat 10 premium: kosmetik dimiliki"
	)
	check(
		select(2, SnM.claim(d, E0 + 5, 0, "free", false)) == "bad_request"
			and select(2, SnM.claim(d, E0 + 5, 31, "free", false)) == "bad_request",
		"tingkat di luar 1..30: ditolak"
	)
	check(
		select(2, SnM.claim(d, E0 + 5, 1.5, "free", false)) == "bad_request"
			and select(2, SnM.claim(d, E0 + 5, "3", "free", false)) == "bad_request",
		"tingkat pecahan/teks: ditolak"
	)
	check(
		select(2, SnM.claim(d, E0 + 5, 3, "vip", true)) == "bad_request"
			and select(2, SnM.claim(d, E0 + 5, 3, nil, true)) == "bad_request",
		"jalur asing: ditolak"
	)
	check(
		select(2, SnM.claim(d, w1.claimEndsAt, 3, "free", false)) == "expired",
		"setelah masa tenggang: expired"
	)
	check(SnM.claim(d, w1.endsAt + 100, 3, "free", false), "masa tenggang: masih bisa klaim")
	d.spiritStones = CfgS.MaxStones - 1
	SnM.claim(d, E0 + 5, 4, "free", false)
	check(d.spiritStones <= CfgS.MaxStones, "Stone dibatasi MaxStones")

	-- Pergantian musim: hadiah tercapai yang belum diambil diklaim otomatis (premium hanya bila punya pass).
	do
		local rd = newData()
		rd.season.seasonNo, rd.season.points = 1, 60 * 10
		local n = SnM.rollover(rd, SnM.windowByNo(2), true)
		local expectStones = 0
		for t = 1, 10 do
			expectStones += SnD.Free[t].stones + SnD.Premium[t].stones
		end
		check(
			n == 20
				and rd.spiritStones == expectStones
				and rd.monetization.cosmetics.owned["aura:ember"] == true,
			"rollover musim dengan pass: gratis + premium diklaim otomatis"
		)
		check(
			rd.season.seasonNo == 2 and rd.season.points == 0 and next(rd.season.free) == nil,
			"rollover musim: poin direset"
		)
		local rd2 = newData()
		rd2.season.seasonNo, rd2.season.points = 1, 60 * 3
		rd2.season.free["1"] = true
		local n2 = SnM.rollover(rd2, SnM.windowByNo(2), false)
		check(
			n2 == 2
				and rd2.monetization.cosmetics.owned["aura:ember"] == nil
				and rd2.spiritStones == SnD.Free[2].stones + SnD.Free[3].stones,
			"rollover musim tanpa pass: hanya gratis yang belum diambil"
		)
		check(SnM.rollover(rd2, SnM.windowByNo(2), false) == 0, "rollover dua kali: tanpa efek")
	end

	-- Pacing: pemain rajin harian dapat sekitar tingkat 20-30; pemain minimal tidak menyelesaikannya
	local daily = SnD.Points.mission_daily * 3 + SnD.Points.login
	local weekly = SnD.Points.mission_weekly * 3
	local diligent = daily * 28 + weekly * 4 + SnD.Points.breakthrough * 3
	check(
		diligent >= 20 * SnD.PointsPerTier and diligent <= SnD.TierCount * SnD.PointsPerTier + 60,
		`pemain rajin mencapai tingkat {SnM.tierOf(diligent)} (20-30)`
	)
	local casual = (SnD.Points.login + SnD.Points.mission_daily) * 14
	check(
		SnM.tierOf(casual) < 15,
		`pemain santai (14 hari, 1 misi) tidak menuntaskan: tingkat {SnM.tierOf(casual)}`
	)

	-- Sanitasi
	local snap = { season = SnM.newState() }
	snap.season.seasonNo, snap.season.points, snap.season.free, snap.season.premium =
		1, 300, { ["5"] = true, ["99"] = true, x = true }, { ["10"] = true }
	local keep = TUs.deepCopy(snap)
	ISs.repair(keep)
	check(
		keep.season.points == 300
			and keep.season.free["5"] == true
			and keep.season.free["99"] == nil
			and keep.season.free.x == nil
			and keep.season.premium["10"] == true,
		"repair: musim dipertahankan, tingkat asing dibuang"
	)
	local junk = { season = { seasonNo = -3, points = 1e30, free = "x", premium = 5 } }
	ISs.repair(junk)
	check(
		junk.season.points <= 1800 and junk.season.seasonNo >= 0 and next(junk.season.free) == nil,
		"repair: sampah musim dijepit"
	)
	local missing = {}
	ISs.repair(missing)
	check(
		type(missing.season) == "table" and missing.season.points == 0,
		"repair: profil lama tanpa musim diberi default"
	)
end

-- M13: skala UI responsif
do
	print("")
	print("UiScale")
	local USM = shared("UiScaleMath")
	-- Harus ada begitu modul dimuat, sebelum fungsi apa pun dipanggil (audit M24: sempat tersarang di menuWidth
	-- sehingga Hotbar gagal di require dan klien tidak pernah mulai). Blok ini pemakai pertama modul di berkas uji.
	check(
		type(USM.Hud) == "table"
			and type(USM.toastY) == "function"
			and type(USM.hotbarWidth) == "function"
			and type(USM.floatBottom) == "function",
		"UiScaleMath.Hud dan pembantu tata letak ada saat modul dimuat"
	)
	check(
		USM.scaleFor(1920, 1080) == USM.MaxScale
			and USM.scaleFor(900, 620) == 1
			and approx(USM.scaleFor(1366, 768), 768 / USM.UpscaleHeight, 1e-9)
			and USM.scaleFor(1100, 700) == 1
			and USM.MaxScale > 1
			and USM.MaxScale <= 1.6,
		"layar desain: skala 1; membesar hanya bila panel tertinggi tetap muat, sampai MaxScale"
	)
	-- Panel tertinggi (Elder 560, di tengah 0,45 tinggi) + inset bilah atas 58 px harus muat saat diperbesar.
	do
		local fits = true
		for _, vp in { { 1280, 720 }, { 1366, 768 }, { 1600, 900 }, { 1920, 1080 }, { 2560, 1440 } } do
			local usable = (vp[2] - 58) / USM.scaleFor(vp[1], vp[2])
			if usable * 0.45 - 560 / 2 < 0 then
				fits = false
				print(`        panel 560 terpotong di {vp[1]}x{vp[2]} (tinggi pakai {usable})`)
			end
		end
		check(fits, "skala naik tidak memotong panel tertinggi di monitor umum")
	end
	check(
		approx(USM.scaleFor(800, 360), 360 / 620, 1e-9),
		"ponsel landscape 800x360: skala mengikuti tinggi"
	)
	check(
		approx(USM.scaleFor(600, 844), 600 / 900, 1e-9) and USM.scaleFor(390, 844) == USM.MinScale,
		"portrait: skala mengikuti lebar, ponsel sempit dibatasi MinScale"
	)
	check(USM.scaleFor(100, 100) == USM.MinScale, "layar sangat kecil: dibatasi MinScale")
	check(
		USM.scaleFor(0, 500) == 1 and USM.scaleFor(0 / 0, 500) == 1 and USM.scaleFor(-5, 5) == 1,
		"ukuran tak valid: skala 1"
	)
end

-- M13: hadiah Qi misi dihitung dari biaya level saat misi dipilih
do
	print("")
	print("Snapshot biaya level misi")
	local RAx = shared("RoutineActions")
	local MDx = shared("Data/Missions")
	local ISq = shared("InventorySanitize")
	local TUq = shared("Util/TableUtil")
	local routine = RAx.newRoutine()
	RAx.rollover(routine, 86400 * 10, 3, 77, 5000)
	check(
		routine.daily.levelCost == 5000 and routine.weekly.levelCost == 5000,
		"rollover menyimpan biaya level saat memilih"
	)
	local id = routine.daily.ids[1]
	routine.daily.progress[id] = MDx.ById[id].target
	local reward, _, cost = RAx.claim(routine, "daily", id)
	check(
		reward ~= nil and cost == 5000,
		"klaim mengembalikan biaya level saat dipilih (bukan level saat klaim)"
	)
	local routine2 = RAx.newRoutine()
	RAx.rollover(routine2, 86400 * 10, 3, 77, 0 / 0)
	check(
		routine2.daily.levelCost == 0,
		"biaya level NaN disimpan sebagai 0 (server memakai level saat klaim)"
	)
	local snap = { routine = routine }
	local keep = TUq.deepCopy(snap)
	ISq.repair(keep)
	check(keep.routine.daily.levelCost == 5000, "repair mempertahankan levelCost misi")
	local junk = {
		routine = {
			daily = { ids = {}, levelCost = -1e30 },
			weekly = { ids = {}, levelCost = "x" },
		},
	}
	ISq.repair(junk)
	check(
		junk.routine.daily.levelCost == 0 and junk.routine.weekly.levelCost == 0,
		"repair: levelCost rusak = 0"
	)
end

-- Skor King hanya dari Qi aktivitas (opsi b)
do
	print("")
	print("Skor King: sumber Qi")
	local KMs = shared("KingMath")
	for _, src in { "meditation", "beast", "pill", "raw_herb" } do
		check(KMs.countsForScore(src), `sumber {src}: dihitung`)
	end
	for _, src in
		{ "mission", "login", "offline", "breakthrough_witness", "elder", "debug", "ngawur" }
	do
		check(not KMs.countsForScore(src), `sumber {src}: tidak dihitung`)
	end
	check(
		not KMs.countsForScore(nil) and not KMs.countsForScore(""),
		"sumber kosong/nil: tidak dihitung"
	)
	-- Semua sumber yang diberikan server harus sengaja: tiap nama di grantQi ada di daftar putih ATAU daftar yang dikecualikan.
	local known = {
		meditation = "in",
		beast = "in",
		pill = "in",
		raw_herb = "in",
		blessing = "out",
		mission = "out",
		login = "out",
		offline = "out",
		breakthrough_witness = "out",
		elder = "out",
		debug = "out",
	}
	local src = fs.readFile("src/server/Cultivation.luau")
		.. fs.readFile("src/server/Routine.luau")
		.. fs.readFile("src/server/Hatch.luau")
		.. fs.readFile("src/server/Furnace.luau")
		.. fs.readFile("src/server/Elder.luau")
		.. fs.readFile("src/server/DebugCommands.luau")
		.. fs.readFile("src/server/Peak.luau")
		.. fs.readFile("src/server/Flight.luau")
	local unknown = {}
	for name in string.gmatch(src, "grantQi%b()") do
		for quoted in string.gmatch(name, '"([%w_]+)"') do
			if known[quoted] == nil then
				table.insert(unknown, quoted)
			end
		end
	end
	check(
		#unknown == 0,
		`semua sumber grantQi dikenal untuk skor King (asing: {table.concat(unknown, ",")})`
	)
end

-- M14: sanitasi field inti profil
do
	print("")
	print("Sanitasi field inti (M14)")
	local ISc = shared("InventorySanitize")
	local R14 = shared("Data/Realms")
	local good = {
		tier = 4,
		level = 7,
		qi = 1234.5,
		createdAt = 1_700_000_000,
		lastSeen = 1_700_000_500,
		lastBreakthroughAt = 1_700_000_100,
		breakthroughReadyAt = 0,
		stats = { qiGainedTotal = 50, qiGainedMonth = 20 },
	}
	local keep = {}
	for k, v in good do
		keep[k] = if type(v) == "table" then table.clone(v) else v
	end
	ISc.repair(keep)
	check(
		keep.tier == 4
			and keep.level == 7
			and keep.qi == 1234.5
			and keep.stats.qiGainedMonth == 20
			and keep.createdAt == 1_700_000_000,
		"nilai sah tidak diubah"
	)
	local bad = {
		tier = 99,
		level = -3,
		qi = -5,
		createdAt = 2 ^ 60,
		lastSeen = 0 / 0,
		lastBreakthroughAt = "x",
		breakthroughReadyAt = 1e300,
		stats = { qiGainedTotal = 0 / 0, qiGainedMonth = -7 },
	}
	ISc.repair(bad)
	check(
		bad.tier == R14.TierCount and bad.level == 1 and bad.qi == 0,
		"tier/level/qi korup dijepit"
	)
	check(
		bad.createdAt <= os.time() and bad.lastSeen == 0 and bad.lastBreakthroughAt == 0,
		"waktu masa depan/NaN/teks diperbaiki"
	)
	check(
		bad.breakthroughReadyAt <= os.time() + 30 * 86400,
		"jeda terobosan tak masuk akal dijepit 30 hari"
	)
	check(bad.stats.qiGainedTotal == 0 and bad.stats.qiGainedMonth == 0, "statistik korup = 0")
	local partial = { spiritStones = 5 }
	local rep = ISc.repair(partial)
	check(
		partial.tier == nil and #rep == 0,
		"field yang tidak ada tidak dibuat/diperbaiki oleh repair (reconcile yang mengisi)"
	)
end

-- Tema cuaca siang cerah & batas kehalusan tint fenomena
do
	print("Tema cuaca siang cerah")
	local WT = shared("Data/WorldTheme")
	local PhenDay = shared("Data/Phenomena")

	local function validRgb(c): boolean
		return type(c) == "table"
			and #c == 3
			and type(c[1]) == "number"
			and type(c[2]) == "number"
			and type(c[3]) == "number"
			and c[1] >= 0
			and c[1] <= 255
			and c[2] >= 0
			and c[2] <= 255
			and c[3] >= 0
			and c[3] <= 255
	end
	local function meanRgb(c): number
		return (c[1] + c[2] + c[3]) / 3
	end

	-- Senja abadi (M23): matahari rendah tetapi belum terbenam, cukup terang untuk membaca aset peta.
	check(
		WT.Lighting.clockTime >= 17
			and WT.Lighting.clockTime <= 17.7
			and WT.Lighting.geographicLatitude == 0,
		`senja: matahari 4-15 derajat di atas cakrawala pada lintang 0 ({WT.Lighting.clockTime})`
	)
	check(
		WT.Lighting.brightness >= 1.5 and WT.Lighting.brightness <= 2.6,
		`kecerahan senja 1,5-2,6 ({WT.Lighting.brightness})`
	)
	check(
		validRgb(WT.Lighting.ambient)
			and meanRgb(WT.Lighting.ambient) >= 90
			and meanRgb(WT.Lighting.ambient) <= 130,
		"ambient senja: tidak gelap gulita, tidak seterang siang"
	)
	check(
		validRgb(WT.Lighting.outdoorAmbient)
			and meanRgb(WT.Lighting.outdoorAmbient) >= 110
			and meanRgb(WT.Lighting.outdoorAmbient) <= 150,
		"outdoorAmbient senja dalam rentang terbaca"
	)
	check(
		validRgb(WT.Lighting.colorShiftTop)
			and WT.Lighting.colorShiftTop[1] > WT.Lighting.colorShiftTop[3],
		"colorShiftTop hangat (merah > biru)"
	)
	check(
		WT.Sky.sunAngularSize > 0 and WT.Sky.celestialBodiesShown == true,
		"matahari senja ditampilkan"
	)
	check(
		WT.Atmosphere.density <= 0.42 and WT.Atmosphere.haze <= 2.1,
		`atmosfer senja tidak menutupi peta (density={WT.Atmosphere.density}, haze={WT.Atmosphere.haze})`
	)
	check(
		validRgb(WT.Atmosphere.color)
			and validRgb(WT.Atmosphere.decay)
			and WT.Atmosphere.color[1] > WT.Atmosphere.color[3],
		"warna atmosfer senja hangat dan valid"
	)
	check(
		WT.Bloom.intensity >= 0.3
			and WT.Bloom.intensity <= 1
			and WT.Bloom.size > 0
			and WT.Bloom.threshold >= 1
			and WT.Bloom.threshold <= 1.5,
		"Bloom senja: hanya Neon/aura berpendar (ambang 1-1.5), permukaan putih biasa tidak memutih"
	)
	check(
		WT.ColorCorrection.brightness >= -0.05
			and WT.ColorCorrection.brightness <= 0.05
			and validRgb(WT.ColorCorrection.tintColor)
			and meanRgb(WT.ColorCorrection.tintColor) >= 220,
		"ColorCorrection senja netral dan valid"
	)
	check(
		WT.Lamp.lightEnabled == true
			and WT.Lamp.lightBrightness > 0
			and WT.Lamp.lightBrightness <= 3,
		"lentera menyala di senja"
	)
	check(validRgb(WT.Lamp.postColor) and validRgb(WT.Lamp.bulbColor), "warna lentera valid")
	for key, rgb in WT.Palette do
		check(validRgb(rgb), `palet dunia '{key}' RGB valid`)
	end
	check(
		WT.Terrain.decoration == false and validRgb(WT.Terrain.grassColor),
		"Terrain: helai rumput dimatikan dan warna Grass valid (petak harus terlihat)"
	)
	-- Tanah = Grass (tekstur rumput; LeafyGrass ditolak di Studio karena bintik daun). Helai 3D dicegah oleh
	-- Decoration = false di tema + Rojo project (diuji di bawah), jadi keduanya harus tetap berpasangan.
	do
		local WLg = shared("Data/WorldLayout")
		local grassOps = 0
		for _, op in shared("WorldMath").terrainOps(WLg) do
			if op.material == "Grass" then
				grassOps += 1
			end
		end
		check(
			WLg.ground.material == "Grass" and grassOps > 0 and WT.Terrain.decoration == false,
			`tanah Grass tanpa helai: Decoration tema harus false ({grassOps} operasi Grass)`
		)
	end
	-- Script tidak boleh menulis Terrain.Decoration (uji Studio M16.7: galatnya menghentikan World.start
	-- setelah Baseplate dihapus, pemain jatuh terus). Nilainya harus datang dari Rojo project.
	local project = require("@lune/serde").decode("json", fs.readFile("default.project.json"))
	local terrainProps = project.tree.Workspace
		and project.tree.Workspace.Terrain
		and project.tree.Workspace.Terrain["$properties"]
	check(
		terrainProps ~= nil and terrainProps.Decoration == WT.Terrain.decoration,
		"Rojo project: Workspace.Terrain.$properties.Decoration sama dengan WorldTheme.Terrain.decoration"
	)
	check(
		string.find(
			fs.readFile("src/server/World.luau"),
			"pcall(function()\n\t\tterrain.Decoration = WorldTheme.Terrain.decoration",
			1,
			true
		) ~= nil,
		"World.buildTerrain: Terrain.Decoration hanya dicoba dalam pcall"
	)
	check(
		validRgb(WT.Water.color)
			and WT.Water.transparency >= 0
			and WT.Water.transparency <= 1
			and WT.Water.waveSize >= 0
			and WT.Water.waveSpeed >= 0
			and WT.Water.reflectance >= 0
			and WT.Water.reflectance <= 1,
		"pengaturan air Terrain valid"
	)
	for i, flower in WT.Flowers do
		check(validRgb(flower), `warna bunga {i} RGB valid`)
	end
	for _, key in
		{ "treeTrunk", "treeCanopy", "rock", "torii", "banner", "pavilionRoof", "bridgeRail" }
	do
		check(WT.Palette[key] ~= nil, `palet dekorasi '{key}' ada`)
	end

	for _, ph in PhenDay.List do
		check(
			ph.tintAmount >= 0 and ph.tintAmount <= 0.2,
			`fenomena {ph.id}: tintAmount halus di siang hari ({ph.tintAmount})`
		)
		local rHex, gHex, bHex = string.match(ph.tint, "^#(%x%x)(%x%x)(%x%x)$")
		local r = tonumber(rHex or "", 16)
		local g = tonumber(gHex or "", 16)
		local b = tonumber(bHex or "", 16)
		check(r ~= nil and g ~= nil and b ~= nil, `fenomena {ph.id}: format hex tint valid`)
		if r ~= nil and g ~= nil and b ~= nil then
			-- WorldEvents mencampur putih (255) dengan tint sebesar tintAmount.
			local effR = 255 + (r - 255) * ph.tintAmount
			local effG = 255 + (g - 255) * ph.tintAmount
			local effB = 255 + (b - 255) * ph.tintAmount
			local effMean = (effR + effG + effB) / 3
			local maxDrop = math.max(255 - effR, 255 - effG, 255 - effB)
			local meanStr = string.format("%.1f", effMean)
			local dropStr = string.format("%.1f", maxDrop)
			check(effMean >= 225, `fenomena {ph.id}: tint efektif terang (mean={meanStr})`)
			if ph.id ~= "clear" then
				check(maxDrop >= 15, `fenomena {ph.id}: rona efektif terlihat ({dropStr})`)
			end
		end
	end
end

------------------------------------------------------------------ Perintah debug: klien dan server sinkron (M15)
print("Perintah debug sinkron")
do
	local clientSrc = fs.readFile("src/client/DebugCommands.luau")
	local serverSrc = fs.readFile("src/server/DebugCommands.luau")
	local clientList = string.match(clientSrc, "local COMMANDS = {(.-)}") or ""
	local clientSet, serverSet = {}, {}
	for name in string.gmatch(clientList, '"(%w+)"') do
		clientSet[name] = true
	end
	for name in string.gmatch(serverSrc, "\n\t(%w+) = function%(") do
		serverSet[name] = true
	end
	local missingClient, missingServer = {}, {}
	for name in serverSet do
		if not clientSet[name] then
			table.insert(missingClient, name)
		end
	end
	for name in clientSet do
		if not serverSet[name] then
			table.insert(missingServer, name)
		end
	end
	check(
		next(serverSet) ~= nil and next(clientSet) ~= nil,
		"daftar perintah klien dan server terbaca"
	)
	check(
		#missingClient == 0,
		`semua perintah server terdaftar di klien (kurang: {table.concat(missingClient, ", ")})`
	)
	check(
		#missingServer == 0,
		`semua perintah klien punya penangan server (kurang: {table.concat(missingServer, ", ")})`
	)
end

------------------------------------------------------------------ WorldLayout / WorldMath (M15 peta Lembah Sekte)
print("WorldLayout / WorldMath")
do
	local L = shared("Data/WorldLayout")
	local WM = shared("WorldMath")
	local NestD = shared("Data/Nest")
	local Cfg = shared("Config")
	local Realms15 = shared("Data/SecretRealms")

	-- Pulau gabungan: satu dek di selatan hub (lebih rendah) berisi 8 halaman 56x56 dalam kisi; bedeng 4x4 muat.
	do
		local I = L.islands
		check(L.hub.radius == 70 and I.size == 56, "hub 70 / halaman 56")
		check(
			I.count == Cfg.MaxPlayers and #I.columnsX * #I.rowsZ == I.count,
			"satu halaman per pemain: kolom x baris = MaxPlayers"
		)
		local c1, c8 = WM.islandCenter(L, 1), WM.islandCenter(L, I.count)
		check(
			c1.x == I.columnsX[1]
				and c1.z == I.rowsZ[1]
				and c8.x == I.columnsX[#I.columnsX]
				and c8.z == I.rowsZ[#I.rowsZ],
			"halaman 1 di kolom/baris pertama, halaman terakhir di kolom/baris terakhir"
		)
		local centersDistinct = true
		for i = 1, I.count do
			for j = i + 1, I.count do
				local a, b = WM.islandCenter(L, i), WM.islandCenter(L, j)
				if a.x == b.x and a.z == b.z then
					centersDistinct = false
				end
			end
		end
		check(centersDistinct, "tiap halaman punya pusat sendiri")
		check(I.deckY <= L.surfaceY - 10, `pulau lebih rendah dari hub (dek Y {I.deckY})`)
		-- Seluruh pulau di selatan hub (+Z = bawah pada peta playground), di luar sungai cincin.
		check(
			I.commons.minZ > L.moat.outerRadius and I.commons.minX < 0 and I.commons.maxX > 0,
			"dek pulau di selatan hub, di luar sungai cincin"
		)
		local inDeck, facesStreet, spawnOnStreetSide = true, true, true
		for i = 1, I.count do
			for _, corner in WM.islandCorners(L, i) do
				if not WM.pointOnCommons(L, corner, 0) then
					inDeck = false
				end
			end
			local c, f = WM.islandCenter(L, i), WM.islandForward(L, i)
			if f.x ~= 0 or f.z * (I.streetZ - c.z) <= 0 then
				facesStreet = false
			end
			-- Titik muncul (lokal z = spawnZ < 0 = arah hadap) harus di sisi jalan dan di dalam halaman.
			local spawn = { x = c.x - f.x * I.spawnZ, z = c.z - f.z * I.spawnZ }
			if
				math.abs(spawn.z - I.streetZ) >= math.abs(c.z - I.streetZ)
				or not WM.pointInIsland(L, i, spawn, -3)
			then
				spawnOnStreetSide = false
			end
			-- Halaman tidak menutup jalan tengah maupun jalan dari kaki tangga.
			check(
				not WM.pointInIsland(L, i, { x = c.x, z = I.streetZ }, 3)
					and not WM.pointInIsland(L, i, { x = 0, z = c.z }, 3),
				`halaman {i} tidak menutup jalan tengah / jalan tangga`
			)
		end
		check(
			I.streetZ > I.rowsZ[1] + I.size / 2 + 4
				and I.streetZ < I.rowsZ[#I.rowsZ] - I.size / 2 - 4,
			"jalan tengah di antara baris halaman (lebar >= 8)"
		)
		check(inDeck, "semua halaman (termasuk Rim) di atas dek pulau")
		check(facesStreet, "tiap halaman menghadap jalan tengah")
		check(spawnOnStreetSide, "titik muncul halaman di sisi jalan, di dalam halaman")
		check(
			I.commons.drop > 0 and I.commons.drop <= 0.5,
			"dek sedikit di bawah Base halaman (tanpa Z-fight)"
		)
		for _, p in I.streetLamps do
			check(
				WM.pointOnCommons(L, p, -1)
					and not WM.pointInAnyIsland(L, p, 1)
					and math.abs(p.x) > 4,
				"lampu jalan di dek, di luar halaman, tidak di tengah jalan tangga"
			)
		end

		-- Danau: mengelilingi dek, terpisah dari sungai cincin oleh tanggul, lebih rendah dari dek.
		local K = L.lake
		check(
			K.minX <= I.commons.minX - 8
				and K.maxX >= I.commons.maxX + 8
				and K.maxZ >= I.commons.maxZ + 8
				and K.minZ < I.commons.minZ,
			"danau mengelilingi dek (air di semua sisi kecuali kaki tangga)"
		)
		check(K.minZ - L.moat.outerRadius >= 8, "tanggul >= 8 stud antara sungai cincin dan danau")
		check(
			WM.insideGround(L, { x = K.minX, z = K.maxZ }, 20)
				and WM.insideGround(L, { x = K.maxX, z = K.maxZ }, 20),
			"danau di dalam tanah"
		)
		check(
			K.waterTopY < I.deckY - I.commons.drop and K.waterTopY - (K.floorY + 1) >= 3,
			"air danau di bawah dek dan cukup dalam untuk berenang"
		)
		check(K.waterTopY < L.moat.waterTopY, "air danau lebih rendah dari sungai cincin")
		check(
			K.floorY > L.terrainTopY - L.ground.depth
				and K.floorY < I.deckY - I.commons.thickness + 0.01,
			"dasar danau di dalam blok tanah; lempeng dek tidak menembus dasar"
		)
		-- Penghalang keliling danau: tiap titik tepi tertutup kecuali tapak tangga; tidak menimpa dek.
		do
			local walls = WM.lakeBarriers(L)
			local function covered(p): boolean
				for _, w in walls do
					if
						math.abs(p.x - w.x) <= w.sx / 2 + 0.01
						and math.abs(p.z - w.z) <= w.sz / 2 + 0.01
					then
						return true
					end
				end
				return false
			end
			local open, openOutsideStair = 0, 0
			local function sample(p)
				if not covered(p) then
					open += 1
					if not WM.pointOnStair(L, p, 0) then
						openOutsideStair += 1
					end
				end
			end
			for x = K.minX, K.maxX, 0.5 do
				sample({ x = x, z = K.minZ })
				sample({ x = x, z = K.maxZ })
			end
			for z = K.minZ, K.maxZ, 0.5 do
				sample({ x = K.minX, z = z })
				sample({ x = K.maxX, z = z })
			end
			check(
				openOutsideStair == 0,
				`tepi danau tertutup penghalang ({openOutsideStair} titik terbuka)`
			)
			check(open > 0, "penghalang danau tidak menutup Tangga Agung")
			local clear = true
			for _, w in walls do
				for _, corner in
					{
						{ x = w.x - w.sx / 2, z = w.z - w.sz / 2 },
						{ x = w.x + w.sx / 2, z = w.z + w.sz / 2 },
					}
				do
					if WM.pointOnCommons(L, corner, 4) then
						clear = false
					end
				end
			end
			check(clear, "penghalang danau jauh dari dek pulau")
			check(
				K.barrierHeight >= 10 and K.barrierDepth >= 2,
				"penghalang danau lebih tinggi dari lompatan dan menutup lereng tepi"
			)
			check(
				L.grandStair.damWallTopY + L.grandStair.damBarrierHeight >= K.barrierHeight,
				"penghalang tanggul tangga setinggi penghalang danau (tanpa celah di sambungan)"
			)
			check(
				L.grandStair.width / 2 + L.grandStair.wallThickness < K.maxX,
				"celah tangga di dalam sisi utara danau"
			)
		end
		check(#K.ramps >= 2, "danau punya ramp keluar air")
		for _, ramp in K.ramps do
			local onEdge = (ramp.dirX == 1 and ramp.x == I.commons.maxX)
				or (ramp.dirX == -1 and ramp.x == I.commons.minX)
			check(
				onEdge
					and ramp.z - K.rampWidth / 2 >= I.commons.minZ
					and ramp.z + K.rampWidth / 2 <= I.commons.maxZ
					and not WM.pointInAnyIsland(L, { x = ramp.x - ramp.dirX * 4, z = ramp.z }, 0)
					and WM.pointInLake(L, { x = ramp.x + ramp.dirX * K.rampRun, z = ramp.z }, -1),
				"ramp danau menempel tepi dek di ujung jalan, turun ke dalam danau"
			)
		end
		check(
			I.deckY - I.commons.drop - K.rampDepth < K.waterTopY - 1,
			"ujung bawah ramp danau di bawah permukaan air"
		)

		-- Tangga Agung: satu-satunya penghubung hub <-> pulau.
		local S = L.grandStair
		local steps, landings, foot = WM.stairSteps(L), WM.stairLandings(L), WM.stairEnd(L)
		check(#steps == S.flights * S.stepsPerFlight, `jumlah anak tangga ({#steps})`)
		check(foot.y == I.deckY, `tangga turun tepat ke dek ({foot.y} == {I.deckY})`)
		check(foot.z == I.commons.minZ, `kaki tangga di tepi utara dek ({foot.z})`)
		check(
			landings[1].z0 < L.hub.radius
				and landings[1].z1 == S.startZ
				and landings[1].y == L.surfaceY,
			"bordes atas bertumpu di lantai hub dan menyambung anak tangga pertama"
		)
		local stairOk = true
		local prevY, prevEdge = L.surfaceY, S.startZ
		local nextLanding = 2
		for i, step in steps do
			local z0 = step.z - step.run / 2
			if z0 ~= prevEdge then
				-- celah hanya boleh berupa bordes tengah setinggi anak tangga sebelumnya
				local landing = landings[nextLanding]
				if
					not landing
					or landing.z0 ~= prevEdge
					or landing.z1 ~= z0
					or landing.y ~= prevY
				then
					stairOk = false
				end
				nextLanding += 1
			end
			if prevY - step.y <= 0 or prevY - step.y > 0.5 or step.run < 1.5 then
				stairOk = false
			end
			prevY, prevEdge = step.y, step.z + step.run / 2
			if i == #steps and (prevEdge ~= foot.z or step.y ~= foot.y) then
				stairOk = false
			end
		end
		check(stairOk, "anak tangga turun terus <= 0,5 stud, tanpa celah; jeda hanya bordes")
		check(
			nextLanding == #landings + 1 and #landings == S.flights,
			"tiap jeda rangkaian punya bordes"
		)
		check(
			S.width >= 2 * L.pilgrimRoad.bridgeWidth,
			`Tangga Agung megah: lebar {S.width} >= 2x jembatan utara`
		)
		check(
			S.baseY < L.moat.floorY and S.baseY < K.waterTopY,
			"badan tangga pejal sampai di bawah dasar sungai"
		)
		check(
			WM.pointOnBridge(L, { x = 0, z = 90 }, 0)
				and WM.pointOnStair(L, { x = S.width / 2, z = foot.z }, 0)
				and not WM.pointOnStair(L, { x = S.width / 2 + S.wallThickness + 1, z = 90 }, 0)
				and not WM.pointOnStair(L, { x = 0, z = foot.z + 1 }, 0),
			"tapak tangga = lebar + dinding, dari bordes atas sampai kaki"
		)
		-- Hanya dua penyeberangan sungai: Tangga Agung (selatan) dan jembatan utara. Keliling tengah sungai disapu.
		local crossings, wasOn = 0, WM.pointOnBridge(L, WM.ringPoint(96, 359.5), 0)
		for a = 0, 359.5, 0.5 do
			local on = WM.pointOnBridge(L, WM.ringPoint(96, a), 0)
			if on and not wasOn then
				crossings += 1
			end
			wasOn = on
		end
		check(
			crossings == 2,
			`hanya tangga dan jembatan utara yang menyeberangi sungai ({crossings})`
		)
		check(
			not WM.pointOnStair(L, { x = L.hub.stand.x, z = L.hub.stand.z }, 6)
				and not WM.pointOnStair(L, WM.hubBuildingPoint(L.hub.eventStage), 14),
			"mulut tangga di hub tidak tertutup lapak atau panggung"
		)
		local deepCuts, topCuts = 0, 0
		local plugAt, cutAt = 0, 0
		for index, op in WM.terrainOps(L) do
			if
				op.kind == "cylinder"
				and op.material == L.ground.material
				and op.radius == L.moat.innerRadius
			then
				plugAt = index
			end
			if
				op.material == "Air"
				and op.kind == "block"
				and op.sx == S.width + 2 * S.wallThickness
			then
				local z0, z1, y0 = op.z - op.sz / 2, op.z + op.sz / 2, op.y - op.sy / 2
				if z0 <= L.hub.radius and z1 >= K.minZ and y0 <= S.baseY then
					deepCuts += 1
					cutAt = index
				elseif z0 <= S.topLandingZ and z1 >= L.hub.radius and y0 >= L.surfaceY then
					topCuts += 1 -- di atas lantai hub: tidak boleh menggali lantai/pilar hub
				end
			end
		end
		check(deepCuts == 1, "satu galian Terrain dari tepi hub sampai danau, sedalam badan tangga")
		check(
			plugAt > 0 and cutAt > plugAt,
			"galian tangga dilakukan setelah pilar hub diisi (tidak tertimbun lagi)"
		)
		-- Tanggul bukan jalan pintas: dinding penahan di atas tanah, penghalang lebih tinggi dari lompatan (7,2).
		check(
			S.damWallTopY > L.surfaceY + 2 and S.damBarrierHeight >= 8,
			"ruas tangga di tanggul berdinding penahan + penghalang di atas tinggi lompat"
		)
		check(topCuts == 1, "Terrain di atas bordes atas dikosongkan tanpa menggali lantai hub")
	end
	-- Inti hub lama (r < 35) tidak bergeser: gerbang Realm, lampu, kios, lapak, gazebo, titik muncul.
	check(
		L.hub.lampRadius == 28
			and L.hub.kiosk.z == -14
			and L.hub.stand.z == 14
			and L.hub.spawn.z == 9,
		"inti hub lama tidak berubah (lampu r28, kios z-14, lapak z14, spawn z9)"
	)

	-- Tanah dan permukaan.
	check(
		L.terrainTopY < L.surfaceY and L.surfaceY - L.terrainTopY <= 1,
		"permukaan Terrain sedikit di bawah puncak Part (tanpa celah, tanpa Z-fight)"
	)
	check(
		L.moat.floorY > L.terrainTopY - L.ground.depth,
		"dasar sungai di dalam blok tanah (tidak menembus void)"
	)

	-- Sungai cincin mengelilingi hub.
	check(L.moat.innerRadius >= L.hub.radius + 2, "tepi dalam sungai di luar hub")
	check(
		L.surfaceY - L.moat.waterTopY >= 8,
		"permukaan air cukup rendah: tidak bisa melompat keluar tanpa ramp"
	)
	check(L.moat.rampBottomY < L.moat.waterTopY, "ujung bawah ramp di bawah air")
	check(#WM.moatRamps(L) >= 4, "sungai punya ramp keluar di beberapa sisi")
	for _, ramp in WM.moatRamps(L) do
		check(
			not WM.pointOnBridge(L, { x = ramp.x, z = ramp.z }, 1)
				and WM.pointInMoat(L, { x = ramp.x, z = ramp.z }, 0),
			"ramp di dalam sungai dan tidak di bawah jembatan"
		)
	end
	local minCornerR = math.huge
	for i = 1, L.islands.count do
		for _, corner in WM.islandCorners(L, i) do
			minCornerR = math.min(minCornerR, WM.distance(corner, { x = 0, z = 0 }))
		end
	end
	check(
		minCornerR > L.moat.outerRadius + 2,
		`sudut pulau di luar sungai ({string.format("%.1f", minCornerR)})`
	)

	-- Pulau tidak saling tumpang tindih.
	local overlap = false
	for i = 1, L.islands.count do
		for j = 1, L.islands.count do
			if i ~= j then
				for _, corner in WM.islandCorners(L, i) do
					if WM.pointInIsland(L, j, corner, 0) then
						overlap = true
					end
				end
			end
		end
	end
	check(not overlap, "tidak ada pulau yang tumpang tindih")

	-- Hutan liar dan jalur berkelok.
	local BeastsD = shared("Data/Beasts")
	local GMw = shared("GuardianMath")
	local grovesSeen = {}
	local prevGrove = nil
	-- Tata letak lama (cincin r215): pusat sarang ~95,6 stud dari pusat pulau terdekat. Yang baru harus lebih jauh.
	local OLD_ISLAND_DISTANCE = 95.6
	for _, grove in L.groves.list do
		grovesSeen[grove.beastId] = true
		local gc = WM.groveCenter(L, grove)
		check(
			WM.insideGround(L, gc, L.groves.padSize)
				and not WM.pointInMoat(L, gc, L.groves.padSize / 2),
			`hutan {grove.beastId} di dalam tanah, di luar sungai`
		)
		check(
			not WM.pointInHollow(L, gc, L.groves.padSize)
				and not WM.pointInMountain(L, gc, L.groves.padSize),
			`hutan {grove.beastId} bebas lubang Realm dan gunung`
		)
		for i = 1, L.islands.count do
			check(
				not WM.pointInIsland(L, i, gc, L.groves.padSize / 2 + 4),
				`hutan {grove.beastId} bebas pulau {i}`
			)
		end
		for i = 1, L.islands.count do
			check(
				WM.distance(gc, WM.islandCenter(L, i)) > OLD_ISLAND_DISTANCE + 10,
				`hutan {grove.beastId} lebih jauh dari pulau {i} daripada tata letak lama`
			)
		end
		if prevGrove then
			local pc = WM.groveCenter(L, prevGrove)
			local o = { x = 0, z = 0 }
			check(
				BeastsD.ById[grove.beastId].unlockTier > BeastsD.ById[prevGrove.beastId].unlockTier,
				`hutan {grove.beastId} tingkat buka lebih tinggi dari {prevGrove.beastId}`
			)
			check(
				WM.distance(gc, o) > WM.distance(pc, o) and gc.z < pc.z,
				`hutan {grove.beastId} lebih jauh dari pusat dan lebih ke utara daripada {prevGrove.beastId}`
			)
			check(
				GMw.giveUpDistance(grove.beastId) > GMw.giveUpDistance(prevGrove.beastId),
				`penjaga {grove.beastId} mengejar lebih jauh daripada {prevGrove.beastId}`
			)
		end
		local path = WM.nestPath(L, grove)
		local len = WM.polylineLength(path)
		-- Ruas panjang (>= 150): penjaga hanya mengejar bagian awalnya, tidak sampai sarang sebelumnya.
		check(
			GMw.giveUpDistance(grove.beastId) >= 0.35 * len
				and GMw.giveUpDistance(grove.beastId) <= 0.8 * len,
			`penjaga {grove.beastId} menyerah di 0,35..0,8 x ruas masuknya ({string.format(
				"%.1f",
				len
			)})`
		)
		check(
			len >= L.paths.minLength and len <= L.paths.maxLength,
			`jalur {grove.beastId} panjang {string.format("%.1f", len)} dalam [{L.paths.minLength}, {L.paths.maxLength}]`
		)
		if prevGrove then
			local pc = WM.groveCenter(L, prevGrove)
			check(
				approx(WM.distance(path[1], pc), L.groves.padSize / 2, 0.01)
					and approx(
						WM.distance(path[1], gc),
						WM.distance(pc, gc) - L.groves.padSize / 2,
						0.01
					),
				`awal jalur {grove.beastId} di tepi alas {prevGrove.beastId} yang menghadap sarang ini`
			)
		else
			check(
				path[1].x == L.groves.trailStart.x and path[1].z == L.groves.trailStart.z,
				`awal jalur {grove.beastId} di awal jejak`
			)
			check(
				WM.pointOnRoad(L, path[1], 14) or WM.pointInShrine(L, path[1], 6),
				"awal jejak menempel jalan peziarah / kuil"
			)
		end
		check(
			WM.distance(path[#path], gc) <= L.groves.padSize / 2 + 0.01,
			`akhir jalur {grove.beastId} di tepi alas hutan`
		)
		for k, p in path do
			check(
				not WM.pointInMoat(L, p, 0) and not WM.pointInHollow(L, p, 0),
				`titik {k} jalur {grove.beastId} bebas sungai/lubang`
			)
			check(not WM.pointInAnyIsland(L, p, 0), `titik {k} jalur {grove.beastId} bebas pulau`)
			check(
				not WM.pointInMountain(L, p, L.paths.width),
				`titik {k} jalur {grove.beastId} bebas gunung`
			)
		end
		for _, seg in WM.pathSegments(L, grove) do
			for _, shrine in WM.shrines(L) do
				check(
					WM.distanceToSegment({ x = shrine.x, z = shrine.z }, seg.from, seg.to)
						>= L.pilgrimRoad.shrinePadRadius + L.paths.width / 2,
					`jalur {grove.beastId} tidak menembus kuil {shrine.id}`
				)
			end
			for i = 1, L.islands.count do
				check(
					WM.distanceToSegment(WM.islandCenter(L, i), seg.from, seg.to)
						>= L.islands.size * 0.7072 + L.paths.width / 2,
					`jalur {grove.beastId} tidak menembus pulau {i}`
				)
			end
			check(
				WM.distanceToSegment(L.hollow.center, seg.from, seg.to)
					>= L.hollow.wallOuterRadius + L.paths.width / 2,
				`jalur {grove.beastId} tidak menembus dinding lubang Realm`
			)
		end
		for _, hill in WM.hillsAlongPath(L, grove) do
			local minD = math.huge
			for _, seg in WM.pathSegments(L, grove) do
				minD = math.min(
					minD,
					WM.distanceToSegment({ x = hill.x, z = hill.z }, seg.from, seg.to)
				)
			end
			check(
				minD >= hill.radius + L.paths.width / 2,
				`bukit {grove.beastId} tidak menutup jalur`
			)
			check(
				not WM.pointInAnyIsland(L, { x = hill.x, z = hill.z }, hill.radius),
				`bukit {grove.beastId} bebas pulau`
			)
			local hp = { x = hill.x, z = hill.z }
			check(
				WM.distance(hp, L.hollow.center) >= L.hollow.wallOuterRadius + hill.radius
					and not WM.pointInMountain(L, hp, hill.radius),
				`bukit {grove.beastId} bebas dinding lubang Realm dan gunung`
			)
			check(
				not WM.pointOnRoad(L, hp, hill.radius) and not WM.pointInShrine(L, hp, hill.radius),
				`bukit {grove.beastId} bebas jalan peziarah dan kuil`
			)
			check(WM.insideGround(L, hp, hill.radius), `bukit {grove.beastId} di dalam tanah`)
		end
		check(
			#WM.pathLanterns(L, grove) == L.paths.lanterns,
			`lentera jalur {grove.beastId} = {L.paths.lanterns}`
		)
		local home = WM.nestHome(L, grove)
		check(
			WM.distance(path[#path], home) + 2 <= Cfg.NestInteractDistance,
			`ujung jalur {grove.beastId} dalam jangkauan ambil telur`
		)
		check(
			approx(WM.distance(path[#path], home), 10.66, 0.05),
			`rumah penjaga {grove.beastId} ~10,7 stud dari ujung jalur (setara tata letak lama)`
		)
		local props = WM.nestProps(L, grove)
		for k, p in { props.totem, props.lamps[1], props.lamps[2] } do
			check(
				WM.nestPropClearance(L, grove, p) >= 2 and WM.pointInGrove(L, grove, p, 0),
				`lampu/totem {k} sarang {grove.beastId} di alas, lega dari jalur dan patroli`
			)
		end
		-- Pencuri yang lari menjauhi penjaga tidak boleh sampai ke tepi dunia sebelum penjaga menyerah.
		check(
			WM.insideGround(L, gc, GMw.giveUpDistance(grove.beastId) + 10),
			`lingkaran kejar {grove.beastId} di dalam tanah (sisa >= 10 stud)`
		)
		prevGrove = grove
	end
	for _, beastId in NestD.BeastIds do
		check(grovesSeen[beastId], `setiap binatang sarang punya hutan liar ({beastId})`)
	end
	local pathOps, hillOps = 0, 0
	for _, op in WM.terrainOps(L) do
		if op.material == L.paths.material and op.sx == L.paths.width then
			pathOps += 1
		elseif op.kind == "ball" and op.material == L.paths.hill.material then
			hillOps += 1
		end
	end
	check(
		pathOps == 3 * #L.groves.list and hillOps == 2 * #L.groves.list,
		`Terrain memuat semua ruas jalur ({pathOps}) dan bukit ({hillOps}) tiap sarang`
	)

	-- Lubang Realm mengelilingi zona realm; masuk hanya lewat teleport.
	local realm = Realms15.ById.frozen_lotus_hollow
	check(
		L.hollow.center.x == realm.zoneCenter[1] and L.hollow.center.z == realm.zoneCenter[3],
		"pusat lubang = zoneCenter realm"
	)
	check(
		L.hollow.innerRadius >= realm.zoneRadius + 6,
		"radius dalam lubang >= radius evakuasi realm (zoneRadius + 6)"
	)
	check(
		L.hollow.wallOuterRadius > L.hollow.innerRadius and L.hollow.wallHeight >= 20,
		"dinding lubang tebal dan tinggi"
	)
	local hollowEdge = { x = L.hollow.center.x, z = L.hollow.center.z - L.hollow.wallOuterRadius }
	check(
		L.hollow.wallHeight - WM.mountainHeightAt(L, hollowEdge) >= 12,
		"gunung tidak menjadi tangga masuk lubang"
	)
	local barrierLen = 0
	for _, seg in WM.barrierSegments(L) do
		barrierLen += seg.length
	end
	check(barrierLen >= 2 * math.pi * L.hollow.innerRadius, "penghalang menutup keliling lubang")
	for i = 1, L.islands.count do
		for _, corner in WM.islandCorners(L, i) do
			check(
				not WM.pointInHollow(L, corner, 20) and not WM.pointInMountain(L, corner, 20),
				`pulau {i} jauh dari lubang dan gunung`
			)
		end
	end
	check(
		not WM.pointInHollow(L, L.mountain.center, L.mountain.baseRadius),
		"alas gunung bebas lubang Realm"
	)

	-- Gunung dan Puncak.
	local puncak = WM.puncakCenter(L)
	check(
		puncak.y == L.surfaceY + L.mountain.height
			and WM.mountainHeightAt(L, L.mountain.center) == L.mountain.height,
		"Puncak di atas gunung"
	)
	check(WM.mountainHeightAt(L, { x = 0, z = 0 }) == 0, "gunung tidak menyentuh hub")
	check(WM.insideGround(L, L.mountain.center, L.mountain.baseRadius), "gunung di dalam tanah")
	check(#WM.mountainTrail(L) == L.mountain.trail.stones, "jejak batu gunung lengkap")

	-- Operasi Terrain.
	local ops = WM.terrainOps(L)
	local materials = {}
	for _, m in L.materials do
		materials[m] = true
	end
	check(#ops >= 20 and #ops <= 200, `jumlah operasi Terrain wajar ({#ops})`)
	check(
		ops[1].kind == "block"
			and ops[1].sx == L.ground.halfSize * 2
			and ops[1].material == L.ground.material,
		"operasi pertama = hamparan tanah"
	)
	local allOk, waterOk = true, true
	for _, op in ops do
		if not materials[op.material] or not WM.insideGround(L, { x = op.x, z = op.z }, 0) then
			allOk = false
		end
		if op.material == "Water" then
			local inMoat = op.kind == "cylinder" and op.radius <= L.moat.outerRadius
			local inLake = op.kind == "block"
				and WM.pointInLake(L, { x = op.x - op.sx / 2, z = op.z - op.sz / 2 }, 0)
				and WM.pointInLake(L, { x = op.x + op.sx / 2, z = op.z + op.sz / 2 }, 0)
				and op.y + op.sy / 2 <= L.lake.waterTopY
			if not (inMoat or inLake) then
				waterOk = false
			end
		end
	end
	check(allOk, "semua operasi Terrain memakai material terdaftar dan berada di dalam tanah")
	check(waterOk, "air hanya di sungai cincin dan danau pulau")

	-- Dekorasi deterministik, tidak di area terpakai, dalam anggaran.
	local decos = WM.decorations(L)
	local decos2 = WM.decorations(L)
	local same = #decos == #decos2
	for i, d in decos do
		local e = decos2[i]
		if not e or d.x ~= e.x or d.z ~= e.z or d.kind ~= e.kind then
			same = false
		end
	end
	check(same, "dekorasi deterministik (seed sama = identik)")
	local counts = {}
	local reservedHit, spacingHit = false, false
	local expected = {}
	for _, zone in L.decor.zones do
		counts[zone.kind] = 0
		expected[zone.kind] = (expected[zone.kind] or 0)
			+ zone.count * (if zone.aroundGroves then #L.groves.list else 1)
	end
	for i, d in decos do
		counts[d.kind] += 1
		if WM.isReserved(L, { x = d.x, z = d.z }, L.decor.reserveMargin - 0.01) then
			reservedHit = true
		end
		for j = i + 1, #decos do
			local e = decos[j]
			if e.kind == d.kind then
				-- Penempatan memeriksa titik baru terhadap semua dekorasi sejenis dengan jarak zonanya sendiri,
				-- jadi jarak terkecil yang dijamin = minSpacing terkecil di antara zona sejenis.
				local zoneMin = math.huge
				for _, zone in L.decor.zones do
					if zone.kind == d.kind then
						zoneMin = math.min(zoneMin, zone.minSpacing)
					end
				end
				if WM.distance({ x = d.x, z = d.z }, { x = e.x, z = e.z }) < zoneMin then
					spacingHit = true
				end
			end
		end
	end
	for kind, n in expected do
		check(counts[kind] == n, `dekorasi {kind} = {n}`)
	end
	-- Hutan liar: setiap sarang dikelilingi pohon (dulu 0 pohon dalam 60 stud di tiga sarang terjauh).
	for _, grove in L.groves.list do
		local gc = WM.groveCenter(L, grove)
		local trees = 0
		for _, d in decos do
			if d.kind == "tree" and WM.distance({ x = d.x, z = d.z }, gc) <= 60 then
				trees += 1
			end
		end
		check(trees >= 12, `hutan {grove.beastId} dikelilingi pohon ({trees} dalam 60 stud)`)
	end
	check(
		not reservedHit,
		"tidak ada dekorasi di hub/sungai/danau pulau/tangga/jembatan/hutan/jalur/lubang/gunung"
	)
	check(not spacingHit, "jarak antar-dekorasi sejenis terjaga")
	local altSeed = table.clone(L.decor)
	altSeed.seed = L.decor.seed + 1
	local altLayout = setmetatable({ decor = altSeed }, { __index = L })
	local decosAlt = WM.decorations(altLayout)
	check(
		decosAlt[1] and (decosAlt[1].x ~= decos[1].x or decosAlt[1].z ~= decos[1].z),
		"seed berbeda -> penempatan berbeda"
	)
	local fixed = WM.fixedDecorations(L)
	check(
		#fixed == 1 + #L.groves.list * L.paths.lanterns + #WM.roadLanterns(L),
		"dekorasi tetap: gerbang agung + lentera jalur + lentera jalan peziarah"
	)
	local estimate = WM.instanceEstimate(L, decos, fixed)
	check(
		estimate <= L.decor.budget,
		`estimasi instance dekorasi {estimate} <= anggaran {L.decor.budget}`
	)

	-- Gerbang Realm tetap di hub, tidak menghalangi jembatan.
	local gate = { x = L.realmGate.x, z = L.realmGate.z }
	-- Lentera hub: bebas dari bingkai gerbang Alam (setengah lebar 7,5 + atap lentera) dan dari poros jembatan/tangga.
	do
		local lampsOk = true
		for i = 0, L.hub.lampCount - 1 do
			local deg = (i + 0.5) * 360 / L.hub.lampCount + L.hub.lampOffsetDeg
			local p = WM.ringPoint(L.hub.lampRadius, deg)
			local offAxis = math.min(deg % 180, 180 - deg % 180)
			if WM.distance(p, gate) < 9.5 or offAxis < 10 then
				lampsOk = false
			end
		end
		check(
			lampsOk,
			"lentera hub: >= 9,5 stud dari gerbang Alam, >= 10 derajat dari poros utara/selatan"
		)
	end
	check(
		WM.distance(gate, { x = 0, z = 0 }) < L.hub.radius and not WM.pointOnBridge(L, gate, 2),
		"gerbang Realm di hub, > 6 dari jembatan"
	)
	check(
		string.find(fs.readFile("src/server/SecretRealm.luau"), "WorldLayout.realmGate.x", 1, true)
			~= nil,
		"server gerbang Realm membaca WorldLayout.realmGate (bukan angka kembar)"
	)

	-- M21: ruang event hub (r35-70): bangunan di poros tengah antar-jembatan, tidak menutup jembatan, tidak bertumpuk.
	do
		local H = L.hub
		local bridgeAxes = { 0, L.pilgrimRoad.angleDeg } -- Tangga Agung (selatan) dan jembatan utara
		local function angularGap(a: number, b: number): number
			local d = math.abs(a - b) % 360
			return math.min(d, 360 - d)
		end
		local entries = { H.eventStage }
		for _, b in H.buildings do
			table.insert(entries, b)
		end
		check(#entries >= 7, `hub punya panggung + bangunan event ({#entries})`)
		check(#H.eventLots.anglesDeg == 5, "5 lahan event kosong bertanda")
		local PropsM21 = shared("Data/Props")
		local inRing, clearOfBridges, known = true, true, true
		for _, b in entries do
			if b.radius < 35 or b.radius + 8 > H.radius - 4 then
				inRing = false
			end
			for _, axis in bridgeAxes do
				if angularGap(b.angleDeg, axis) < 15 then
					clearOfBridges = false
				end
			end
			if not pcall(PropsM21.get, b.prop) then
				known = false
			end
		end
		check(inRing, "bangunan hub di cincin event (r35 sampai tepi - 12)")
		check(clearOfBridges, "bangunan hub >= 15 derajat dari poros jembatan mana pun")
		check(known, "semua bangunan hub memakai properti yang ada di Data/Props")
		local lots = WM.eventLotPoints(L)
		local lotsOk = #lots == 5
		for i, a in lots do
			if WM.distance(a, { x = 0, z = 0 }) + H.eventLots.size / 2 > H.radius - 4 then
				lotsOk = false
			end
			for _, axis in bridgeAxes do
				if angularGap(H.eventLots.anglesDeg[i], axis) < 15 then
					lotsOk = false
				end
			end
			for j = i + 1, #lots do
				if WM.distance(a, lots[j]) < H.eventLots.size + 2 then
					lotsOk = false
				end
			end
			for _, b in entries do
				local bp = WM.hubBuildingPoint(b)
				if WM.distance(a, bp) < H.eventLots.size / 2 + 6 then
					lotsOk = false
				end
			end
		end
		check(lotsOk, "lahan event di dalam hub, jauh dari jembatan, bangunan, dan satu sama lain")
		local buildingsOk = true
		for i, a in entries do
			for j = i + 1, #entries do
				if WM.distance(WM.hubBuildingPoint(a), WM.hubBuildingPoint(entries[j])) < 12 then
					buildingsOk = false
				end
			end
		end
		check(buildingsOk, "bangunan hub tidak bertumpuk (>= 12 stud)")
		check(
			L.moat.innerRadius >= H.radius + 2 and L.moat.innerRadius == 76,
			"tepi dalam sungai 76 (hub 70 + 6)"
		)
	end

	-- Tori agung: lebar bersih >= jembatan utara, berdiri di tanah hub (bukan di jembatan).
	do
		-- Lebar bersih gerbang (dari part Props.gate) diuji di blok properti.
		check(L.torii.grandScale >= 3.2, "gerbang agung skala >= 3,2")
		check(L.pilgrimRoad.bridgeWidth == 12, "jembatan utara 12 stud")
		local grand = 0
		local toriiOk = true
		for _, d in WM.fixedDecorations(L) do
			if d.kind == "torii" then
				local r = WM.distance({ x = d.x, z = d.z }, { x = 0, z = 0 })
				local onHubSide = r < L.moat.innerRadius
				local onIslandSide = r > L.moat.outerRadius
				if not (onHubSide or onIslandSide) then
					toriiOk = false
				end
				if onHubSide and r > L.hub.radius then
					toriiOk = false
				end
				if d.scale == L.torii.grandScale then
					grand += 1
				end
			end
		end
		check(toriiOk, "pusat gerbang di tanah hub atau di luar sungai")
		-- Keempat tiang (bukan hanya pusat): sudut terluar tiap alas tiang masih di darat, 1 stud dari tebing sungai.
		do
			local PropsG = shared("Data/Props")
			local parts = PropsG.gate(
				L.torii.postHeight * L.torii.grandScale,
				L.torii.postHalfSpan * L.torii.grandScale
			)
			local centerR = L.hub.radius - 2.5 -- sama dengan WM.fixedDecorations
			local farthest = 0
			for _, part in parts do
				if part.collide then
					local x = math.abs(part.offset[1]) + part.size[1] / 2
					local z = centerR + math.abs(part.offset[3]) + part.size[3] / 2
					farthest = math.max(farthest, math.sqrt(x * x + z * z))
				end
			end
			check(
				farthest > L.hub.radius and farthest <= L.moat.innerRadius - 1,
				`tiang gerbang agung di darat: sudut terjauh r {farthest} <= tebing sungai - 1`
			)
		end
		check(grand == 1, "satu gerbang agung di jembatan utara")
	end

	-- M21: jalan peziarah dan 4 kuil.
	do
		local road = L.pilgrimRoad
		local pb = WM.pilgrimBridge(L)
		check(
			road.angleDeg == 180
				and WM.distance(pb.from, { x = 0, z = -L.hub.radius }) < 1e-6
				and WM.distance(pb.to, road.points[1]) < 1e-6
				and WM.distance(pb.to, { x = 0, z = 0 }) > L.moat.outerRadius,
			"jembatan utara: dari tepi hub sampai melewati sungai, menyambung titik pertama jalan"
		)
		check(
			WM.pointOnBridge(L, { x = 0, z = -90 }, 0) and not WM.pointInMoat(L, road.points[1], 0),
			"jembatan utara dihitung sebagai jembatan; ujungnya di luar sungai"
		)
		-- Jembatan batu lengkung: ujung rata dengan lantai hub dan jalan, puncak di tengah, simetris, landai.
		do
			local arc = WM.bridgeArc(L)
			local n = #arc
			check(
				n == road.bridgeSegments + 1
					and road.bridgeSegments % 2 == 0
					and road.bridgeSegments >= 6,
				"busur jembatan: jumlah potong genap (puncak di sambungan), minimal 6"
			)
			check(
				arc[1].y == L.surfaceY
					and approx(arc[n].y, L.surfaceY, 1e-9)
					and approx(arc[1].x, pb.from.x, 1e-9)
					and approx(arc[1].z, pb.from.z, 1e-9)
					and approx(arc[n].x, pb.to.x, 1e-9)
					and approx(arc[n].z, pb.to.z, 1e-9),
				"busur jembatan: kedua ujung di surfaceY, tepat di ujung bentang"
			)
			local mid = arc[(n + 1) / 2]
			check(
				approx(mid.y, L.surfaceY + road.bridgeRise, 1e-9)
					and road.bridgeRise >= 2
					and road.bridgeRise <= 5,
				"busur jembatan: puncak = bridgeRise di tengah, agak melengkung (2..5 stud)"
			)
			local arcOk = true
			local maxSlope = 0
			for i = 1, n do
				if not approx(arc[i].y, arc[n + 1 - i].y, 1e-9) or arc[i].y > mid.y + 1e-9 then
					arcOk = false
				end
				if i < n then
					local run = WM.distance(arc[i], arc[i + 1])
					local rising = arc[i + 1].y > arc[i].y
					if run <= 0 or rising ~= (i < (n + 1) / 2) then
						arcOk = false
					end
					maxSlope = math.max(
						maxSlope,
						math.deg(math.atan2(math.abs(arc[i + 1].y - arc[i].y), run))
					)
				end
			end
			check(arcOk, "busur jembatan: simetris, naik sampai tengah lalu turun")
			check(maxSlope <= 20, `busur jembatan: kemiringan terbesar {maxSlope} <= 20 derajat`)
			check(
				road.bridgeWallHeight >= 2.5
					and road.bridgeWidth - 2 * road.bridgeWallThickness >= 8,
				"langkan jembatan: tinggi >= 2,5 dan jalan bersih >= 8 stud"
			)
			local piersOk = #road.bridgePierFractions >= 2
			for _, f in road.bridgePierFractions do
				local r = L.hub.radius + f * WM.distance(pb.from, pb.to)
				if r < L.moat.innerRadius + 3 or r > L.moat.outerRadius - 3 then
					piersOk = false
				end
			end
			check(piersOk, "pilar jembatan berdiri di dalam sungai (bukan di tebing)")
		end
		local roadOk = true
		for k, p in road.points do
			if
				WM.pointInAnyIsland(L, p, road.width / 2)
				or WM.pointInHollow(L, p, road.width / 2)
				or WM.pointInMoat(L, p, road.width / 2)
			then
				roadOk = false
			end
			for _, grove in L.groves.list do
				if WM.pointInGrove(L, grove, p, road.width / 2) then
					roadOk = false
				end
			end
		end
		for _, seg in WM.roadSegments(L) do
			-- tidak menembus cekungan Realm di tengah ruas (titik tengah dan seperempat)
			for _, t in { 0.25, 0.5, 0.75 } do
				local q = {
					x = seg.from.x + (seg.to.x - seg.from.x) * t,
					z = seg.from.z + (seg.to.z - seg.from.z) * t,
				}
				if
					WM.pointInHollow(L, q, road.width / 2)
					or WM.pointInAnyIsland(L, q, road.width / 2)
				then
					roadOk = false
				end
			end
		end
		check(roadOk, "jalan peziarah bebas pulau, cekungan Realm, sungai, dan hutan liar")
		local last = road.points[#road.points]
		local trail1 = WM.mountainTrail(L)[1]
		check(
			WM.distance(last, { x = trail1.x, z = trail1.z }) <= 2,
			"jalan berakhir di awal jejak gunung"
		)
		check(
			WM.distance({ x = trail1.x, z = trail1.z }, { x = 0, z = 0 })
				< WM.distance(L.mountain.center, { x = 0, z = 0 }),
			"jejak gunung mulai di sisi yang menghadap hub"
		)

		local shrines = WM.shrines(L)
		check(#shrines == 4, "4 kuil")
		local prevDist, prevTier = 0, 0
		local shrinesOk = true
		for _, sh in shrines do
			local d = WM.shrineDistance(L, sh)
			if d <= prevDist or sh.minTier <= prevTier then
				shrinesOk = false
			end
			prevDist, prevTier = d, sh.minTier
			local p = { x = sh.x, z = sh.z }
			local pad = road.shrinePadRadius
			if
				WM.pointInAnyIsland(L, p, pad)
				or WM.pointInHollow(L, p, pad)
				or WM.pointInMoat(L, p, pad)
				or WM.pointOnBridge(L, p, pad)
			then
				shrinesOk = false
			end
			for _, grove in L.groves.list do
				if WM.pointInGrove(L, grove, p, pad) then
					shrinesOk = false
				end
			end
			-- di tepi jalan, bukan di atasnya (jalan tidak terhalang), tapi dekat (<= 30 stud)
			local nearest = math.huge
			for _, seg in WM.roadSegments(L) do
				nearest = math.min(nearest, WM.distanceToSegment(p, seg.from, seg.to))
			end
			if sh.id < 4 and (nearest > 30 or nearest < road.width / 2 + 1) then
				shrinesOk = false
			end
			if sh.id < 4 and WM.pointInMountain(L, p, 0) then
				shrinesOk = false
			end
		end
		check(
			shrinesOk,
			"kuil: jarak dan minTier naik ketat, di luar pulau/cekungan/hutan, di tepi jalan"
		)
		check(
			WM.pointInMountain(L, { x = shrines[4].x, z = shrines[4].z }, 0)
				and shrines[4].y > L.terrainTopY + 10,
			"kuil 4 berdiri di lereng gunung (di atas tanah)"
		)
		check(shrines[1].minTier == 3 and shrines[4].minTier == 7, "kuil minTier 3, 4, 5, 7")
		local plazaOk = true
		for _, d in WM.decorations(L) do
			if
				WM.pointOnRoad(L, { x = d.x, z = d.z }, 0)
				or WM.pointInShrine(L, { x = d.x, z = d.z }, 0)
			then
				plazaOk = false
			end
		end
		check(plazaOk, "dekorasi acak tidak menimpa jalan peziarah atau kuil")
		local opsRoad = 0
		for _, op in WM.terrainOps(L) do
			if
				op.material == road.material
				and op.kind == "block"
				and op.sz
				and op.sx == road.width
			then
				opsRoad += 1
			end
		end
		check(opsRoad == #road.points - 1, "satu operasi Terrain per ruas jalan peziarah")
		check(#WM.roadLanterns(L) >= 6, "jalan peziarah berlentera")
	end

	-- M21: bedeng tunggal. Slot tidak berpindah saat kapasitas naik; bedeng muat di pulau tanpa menabrak tungku/altar.
	do
		local shapes =
			{ [4] = { 2, 2 }, [6] = { 3, 2 }, [9] = { 3, 3 }, [12] = { 4, 3 }, [16] = { 4, 4 } }
		for cap, dims in shapes do
			local g = WM.plotGrid(cap)
			check(
				g.cols == dims[1] and g.rows == dims[2] and #g.slots == cap,
				`plotGrid({cap}) = {dims[1]}x{dims[2]} dengan {cap} slot`
			)
		end
		local stable = true
		local big = WM.plotGrid(16)
		for cap = 1, 16 do
			local g = WM.plotGrid(cap)
			for i, slot in g.slots do
				if slot.x ~= big.slots[i].x or slot.z ~= big.slots[i].z then
					stable = false
				end
			end
		end
		check(stable, "posisi slot i sama untuk semua kapasitas (tanaman tidak berpindah)")
		local distinct, inside = true, true
		for cap = 1, 16 do
			local g = WM.plotGrid(cap)
			for i, a in g.slots do
				if
					math.abs(a.x - g.bedCenterX) > g.bedWidth / 2 - g.cell / 2 + 0.01
					or math.abs(a.z - g.bedCenterZ) > g.bedDepth / 2 - g.cell / 2 + 0.01
				then
					inside = false
				end
				for j = i + 1, #g.slots do
					local b = g.slots[j]
					if
						math.abs(a.x - b.x) < g.cell - 0.01
						and math.abs(a.z - b.z) < g.cell - 0.01
					then
						distinct = false
					end
				end
			end
		end
		check(distinct and inside, "slot tidak bertumpuk dan semuanya di dalam bedeng")
		check(
			WM.plotGrid(5).cols == 3
				and #WM.plotGrid(5).slots == 5
				and #WM.plotGrid(99).slots == 16
				and #WM.plotGrid(0).slots == 1,
			"plotGrid: kapasitas 5 memakai tahap 3x2; dijepit 1..16"
		)
		check(WM.MaxPlots == 16, "maksimum 16 slot (4x4)")
		-- Bedeng 4x4 tidak menabrak tungku, altar, titik muncul, atau lampu (koordinat lokal pulau).
		local anchor = WM.plotAnchor(L)
		local minX, maxX =
			anchor.x + big.bedCenterX - big.bedWidth / 2,
			anchor.x + big.bedCenterX + big.bedWidth / 2
		local minZ, maxZ =
			anchor.z + big.bedCenterZ - big.bedDepth / 2,
			anchor.z + big.bedCenterZ + big.bedDepth / 2
		local function discHitsBed(cx: number, cz: number, r: number): boolean
			local nx, nz = math.clamp(cx, minX, maxX), math.clamp(cz, minZ, maxZ)
			return math.sqrt((cx - nx) ^ 2 + (cz - nz) ^ 2) < r
		end
		local F, A = L.islands.furnace, L.islands.altar
		check(
			not discHitsBed(F.x, F.z, F.radius + 1),
			"bedeng 4x4 tidak menabrak tungku (jarak >= 1)"
		)
		check(
			not discHitsBed(A.x, A.z, A.half * 1.4143) and A.x - A.half > maxX,
			"bedeng 4x4 tidak menabrak altar"
		)
		check(
			maxZ < L.islands.spawnZ + 40 and minZ > L.islands.spawnZ + 3 + 1,
			"bedeng 4x4 tidak menabrak titik muncul pulau"
		)
		check(
			math.abs(F.x) + F.radius < L.islands.size / 2 and A.x + A.half < L.islands.size / 2,
			"tungku dan altar di dalam pulau"
		)
		-- Muat di pulau: bedeng 4x4 + sisa ruang (sumbu lokal pulau; anchor = pusat sel pertama).
		check(
			big.bedWidth <= L.islands.size - 20 and big.bedDepth <= L.islands.size - 20,
			`bedeng 4x4 ({big.bedWidth} x {big.bedDepth}) muat di pulau {L.islands.size} dengan ruang tepi`
		)
	end

	-- Ekspor peta playground: berjalan, tiap item lengkap, dan salinan posisi hardcode server belum usang
	-- (tools/map_export.luau `expect` gagal bila literal di World.luau/KingPlaza.luau berubah).
	local map = require("../map_export")(shared, function(path: string)
		return fs.readFile(path)
	end)
	local complete = true
	for _, item in map.items do
		if
			not (
				item.id
				and item.name
				and item.desc
				and item.instance
				and item.source
				and item.shape
				and item.layer
			)
		then
			complete = false
		end
	end
	check(
		#map.items > 150 and complete,
		`playground peta: {#map.items} item, semua bernama + deskripsi + instance + sumber`
	)
end

------------------------------------------------------------------ MeditationPose
print("MeditationPose")
do
	local Pose = shared("Data/MeditationPose")
	local PoseMath = shared("MeditationPoseMath")

	local KNOWN_R15 = {
		Root = true,
		Waist = true,
		Neck = true,
		LeftHip = true,
		RightHip = true,
		LeftKnee = true,
		RightKnee = true,
		LeftAnkle = true,
		RightAnkle = true,
		LeftShoulder = true,
		RightShoulder = true,
		LeftElbow = true,
		RightElbow = true,
		LeftWrist = true,
		RightWrist = true,
	}
	local jointCount, jointsOk = 0, true
	for name, joint in Pose.R15 do
		jointCount += 1
		if not KNOWN_R15[name] then
			jointsOk = false
			print(`        sendi tidak dikenal: {name}`)
		end
		for _, axis in { "x", "y", "z" } do
			local v = joint[axis]
			if type(v) ~= "number" or v ~= v or v < -180 or v > 180 then
				jointsOk = false
				print(`        sudut di luar [-180,180]: {name}.{axis}`)
			end
		end
	end
	check(
		jointCount >= 8 and jointsOk,
		`pose R15: {jointCount} sendi bernama Motor6D R15, sudut di [-180, 180]`
	)
	check(
		Pose.R15.LeftHip ~= nil
			and Pose.R15.RightHip ~= nil
			and Pose.R15.LeftKnee ~= nil
			and Pose.R15.RightKnee ~= nil,
		"pose R15 melipat kedua pinggul dan lutut (duduk, bukan berdiri)"
	)
	check(
		Pose.R15.LeftHip.y == -Pose.R15.RightHip.y and Pose.R15.LeftKnee.z == -Pose.R15.RightKnee.z,
		"pose kiri/kanan simetris"
	)
	check(Pose.BlendSeconds > 0 and Pose.BlendSeconds <= 1, "durasi paduan pose di (0, 1] detik")
	check(
		Pose.SeatedHipHeightFraction > 0 and Pose.SeatedHipHeightFraction < 1,
		"HipHeight duduk lebih rendah dari berdiri"
	)
	check(
		Pose.StartGraceSeconds >= 0.5 and Pose.StartGraceSeconds < 3,
		"masa tenggang awal >= 0.5 s (badan turun) dan < 3 s (tick 1 s)"
	)

	-- stepAlpha
	check(PoseMath.stepAlpha(0, 1, 0.1, 0.4) == 0.25, "stepAlpha naik sebesar dt/blend")
	check(PoseMath.stepAlpha(1, 0, 0.1, 0.4) == 0.75, "stepAlpha turun sebesar dt/blend")
	check(PoseMath.stepAlpha(0.9, 1, 0.5, 0.4) == 1, "stepAlpha tidak melampaui 1")
	check(PoseMath.stepAlpha(0.1, 0, 0.5, 0.4) == 0, "stepAlpha tidak di bawah 0")
	check(PoseMath.stepAlpha(0.3, 1, 0, 0.4) == 0.3, "stepAlpha dt=0 tidak berubah")
	check(PoseMath.stepAlpha(0.3, 1, -1, 0.4) == 0.3, "stepAlpha dt negatif tidak mundur")
	check(PoseMath.stepAlpha(0.3, 1, 0.1, 0) == 1, "stepAlpha blend=0 langsung ke target")
	local a, frames = 0, 0
	while a < 1 and frames < 1000 do
		a = PoseMath.stepAlpha(a, 1, 1 / 60, Pose.BlendSeconds)
		frames += 1
	end
	check(
		a == 1 and math.abs(frames - Pose.BlendSeconds * 60) <= 1,
		`paduan penuh dalam ~BlendSeconds pada 60 fps ({frames} frame)`
	)

	-- ease
	check(PoseMath.ease(0) == 0 and PoseMath.ease(1) == 1, "ease(0)=0, ease(1)=1")
	check(PoseMath.ease(-1) == 0 and PoseMath.ease(2) == 1, "ease dibatasi di [0, 1]")
	local monotone, prev = true, -1
	for i = 0, 20 do
		local e = PoseMath.ease(i / 20)
		if e < prev then
			monotone = false
		end
		prev = e
	end
	check(monotone, "ease monoton naik")

	-- inGrace
	check(PoseMath.inGrace(10, 10.5, 1.5), "inGrace: di dalam jendela")
	check(not PoseMath.inGrace(10, 11.5, 1.5), "inGrace: tepat di batas sudah lewat")
	check(not PoseMath.inGrace(10, 20, 1.5), "inGrace: lama setelahnya")
	check(not PoseMath.inGrace(nil, 10, 1.5), "inGrace: tidak bermeditasi (nil)")
	check(not PoseMath.inGrace(10, 9, 1.5), "inGrace: waktu sebelum mulai")

	-- seatedHipHeight
	check(PoseMath.seatedHipHeight(2, 0.25) == 0.5, "HipHeight duduk R15 bawaan: 2 x 0.25 = 0.5")
	check(PoseMath.seatedHipHeight(2, -1) == 0, "HipHeight duduk tidak negatif")
	check(PoseMath.seatedHipHeight(2, 5) == 2, "HipHeight duduk tidak melebihi berdiri")
end

------------------------------------------------------------------ M15 Penjaga doze (GuardianMath)
print("")
print("M15 Penjaga doze")
do
	local GM = shared("GuardianMath")
	local NestD = shared("Data/Nest")
	local g = NestD.Guardian
	check(
		g.AwakeSeconds > 0
			and g.DozeSeconds > 0
			and g.AwakeSeconds + g.DozeSeconds == GM.cycleSeconds(),
		`siklus = terjaga + terlelap ({GM.cycleSeconds()} dtk)`
	)
	check(g.DozeSeconds < g.AwakeSeconds, "terlelap lebih singkat dari terjaga")
	check(
		g.DozeReactionSeconds > g.ReactionSeconds,
		"reaksi saat terlelap lebih lama (head start pencuri)"
	)
	check(
		g.DozeChaseSpeed < g.ChaseSpeed and g.DozeChaseSpeed > 16,
		"kejar saat terlelap lebih lambat, tapi masih lebih cepat dari pemain (16)"
	)
	check(GM.offsetSeconds(0) == 0, "seed 0 tanpa geseran")

	-- Fase per detik, seed 0: [0, Awake) terjaga, [Awake, siklus) terlelap, lalu berulang.
	local cycle = GM.cycleSeconds()
	local allOk = true
	for t = 0, cycle * 2 do
		local phase, endsAt = GM.phase(t, 0)
		local expected = if (t % cycle) < g.AwakeSeconds then "awake" else "dozing"
		if phase ~= expected or endsAt <= t then
			allOk = false
		end
	end
	check(allOk, "seed 0: fase per detik selama 2 siklus sesuai dan endsAt > now")
	local p0, e0 = GM.phase(0, 0)
	check(p0 == "awake" and e0 == g.AwakeSeconds, `t=0 terjaga, berakhir di {g.AwakeSeconds}`)
	local pA, eA = GM.phase(g.AwakeSeconds, 0)
	check(pA == "dozing" and eA == cycle, `t={g.AwakeSeconds} terlelap, berakhir di {cycle}`)
	check(
		select(1, GM.phase(g.AwakeSeconds - 1, 0)) == "awake",
		"sedetik sebelum terlelap masih terjaga"
	)
	check(
		select(1, GM.phase(cycle - 1, 0)) == "dozing",
		"sedetik sebelum siklus habis masih terlelap"
	)
	check(select(1, GM.phase(cycle, 0)) == "awake", "awal siklus berikutnya terjaga")
	check(select(1, GM.phase(1e9 + 3, 0)) == "awake", "jam besar (epoch) tetap valid")

	-- Seed berbeda menggeser siklus: tidak semua sarang terlelap bersamaan.
	local seeds = #NestD.BeastIds
	local dozingAtOnce = 0
	local staggered = false
	for t = 0, cycle - 1 do
		local count = 0
		for seed = 0, seeds - 1 do
			if GM.phase(t, seed) == "dozing" then
				count += 1
			end
		end
		dozingAtOnce = math.max(dozingAtOnce, count)
		if GM.phase(t, 0) ~= GM.phase(t, 1) then
			staggered = true
		end
	end
	check(staggered, "seed 0 dan 1 berbeda fase pada suatu waktu")
	check(
		dozingAtOnce < seeds,
		`tidak pernah semua {seeds} penjaga terlelap bersamaan (maks {dozingAtOnce})`
	)
	check(GM.phase(10, seeds) == GM.phase(10, 0), "seed melingkar modulo jumlah sarang")

	-- Reaksi / kecepatan per fase.
	check(GM.reactionSeconds("awake") == g.ReactionSeconds, "reaksi terjaga = ReactionSeconds")
	check(
		GM.reactionSeconds("dozing") == g.DozeReactionSeconds,
		"reaksi terlelap = DozeReactionSeconds"
	)
	check(GM.chaseSpeed("awake") == g.ChaseSpeed, "kejar terjaga = ChaseSpeed")
	check(GM.chaseSpeed("dozing") == g.DozeChaseSpeed, "kejar terlelap = DozeChaseSpeed")

	-- Override per sarang.
	check(
		GM.giveUpDistance("spirit_chicken") == g.GiveUpDistance,
		"tanpa override: jarak menyerah umum"
	)
	NestD.GuardianOverrides.spirit_chicken = { GiveUpDistance = 55 }
	check(GM.giveUpDistance("spirit_chicken") == 55, "override GiveUpDistance dipakai")
	check(
		GM.giveUpDistance("spirit_wolf") == NestD.GuardianOverrides.spirit_wolf.GiveUpDistance,
		"override tidak bocor ke sarang lain"
	)
	NestD.GuardianOverrides.spirit_chicken = nil
end

------------------------------------------------------------------ M15 Resonansi meditasi + Paviliun Puncak
print("")
print("M15 Resonansi + Puncak")
do
	local CM = shared("CultivationMath")
	local Cfg = shared("Config")
	local PeakD = shared("Data/Peak")
	local PM = shared("PeakMath")
	local VeinD = shared("Data/SpiritVein")
	local Realms15 = shared("Data/Realms")
	local WL = shared("Data/WorldLayout")
	local WM = shared("WorldMath")

	-- Knob
	check(
		Cfg.ResonanceMultiplier > 1 and Cfg.ResonanceMultiplier <= 1.25,
		`ResonanceMultiplier kecil (1 < {Cfg.ResonanceMultiplier} <= 1,25): pacing < 5%/hari`
	)
	check(
		Cfg.ResonanceRadius > 0 and Cfg.ResonanceMinOthers >= 2,
		"radius > 0, minimal 2 pemain lain"
	)

	-- neighboursWithin: batas inklusif, diri dikecualikan, indeks tak ada = 0.
	local pts = {
		{ x = 0, z = 0 },
		{ x = 8, z = 0 }, -- tepat di batas 8: ikut
		{ x = 0, z = 8.01 }, -- sedikit di luar
		{ x = -3, z = 4 }, -- 5 stud
	}
	check(
		CM.neighboursWithin(pts, 1, 8) == 2,
		"tetangga: batas 8 inklusif, 8,01 tidak, diri tidak dihitung"
	)
	check(CM.neighboursWithin(pts, 2, 8) == 1, "tetangga dari titik 2: hanya titik 1")
	check(CM.neighboursWithin(pts, 9, 8) == 0, "indeks tak ada = 0")
	check(CM.neighboursWithin({ { x = 1, z = 1 } }, 1, 8) == 0, "sendirian = 0")

	-- resonanceMultiplier
	check(CM.resonanceMultiplier(1, 2, 1.15) == 1, "1 tetangga < ambang 2: tanpa bonus")
	check(CM.resonanceMultiplier(2, 2, 1.15) == 1.15, "2 tetangga = ambang: bonus")
	check(
		CM.resonanceMultiplier(7, 2, 1.15) == 1.15,
		"bonus tidak bertumpuk dengan lebih banyak tetangga"
	)

	-- meditationMultiplier: hasil kali; nil/NaN/<=0/inf = 1.
	check(
		approx(CM.meditationMultiplier(2.5, 1.5, 1.15, 0.25), 2.5 * 1.5 * 1.15 * 0.25, 1e-9),
		"hasil kali 4 faktor"
	)
	check(CM.meditationMultiplier(nil, nil, nil, nil) == 1, "semua nil = 1")
	check(CM.meditationMultiplier(0 / 0, 1.5, 1, 1) == 1.5, "NaN dianggap 1")
	check(
		CM.meditationMultiplier(-2, 1, 1, 1) == 1
			and CM.meditationMultiplier(math.huge, 1, 1, 1) == 1,
		"<= 0 dan inf dianggap 1"
	)

	-- Puncak: data dan geometri.
	check(
		PeakD.MinTier == Realms15.TierCount,
		"Puncak hanya untuk tingkat tertinggi (MinTier = TierCount)"
	)
	check(
		Realms15.getTier(PeakD.MinTier).unlocks == "Mountain peak",
		"teks unlock tingkat 8 = Mountain peak"
	)
	check(
		PeakD.QiMultiplier > 1 and PeakD.QiMultiplier <= VeinD.QiMultiplier,
		`1 < Peak.QiMultiplier ({PeakD.QiMultiplier}) <= SpiritVein.QiMultiplier ({VeinD.QiMultiplier})`
	)
	check(
		PeakD.Radius > 0 and PeakD.Radius <= WL.mountain.puncak.radius,
		"radius Puncak di dalam platform puncak"
	)
	local c = PM.center()
	local pc = WM.puncakCenter(WL)
	check(c.x == pc.x and c.y == pc.y and c.z == pc.z, "pusat Puncak = WorldMath.puncakCenter")
	check(PM.inside({ x = c.x, y = c.y + 3, z = c.z }), "berdiri di tengah puncak: di dalam")
	check(
		PM.inside({ x = c.x + PeakD.Radius, y = c.y, z = c.z }),
		"tepat di tepi radius: di dalam (inklusif)"
	)
	check(
		not PM.inside({ x = c.x + PeakD.Radius + 0.01, y = c.y, z = c.z }),
		"sedikit di luar radius: di luar"
	)
	check(
		not PM.inside({ x = c.x, y = c.y - PeakD.HeightTolerance - 0.01, z = c.z }),
		"terlalu rendah: di luar"
	)
	check(
		not PM.inside({ x = c.x, y = c.y + PeakD.HeightTolerance + 0.01, z = c.z }),
		"terlalu tinggi (melayang): di luar"
	)
	check(not PM.inside({ x = 0, y = 0, z = 0 }), "hub: di luar")
	check(PM.multiplier(PeakD.MinTier, true) == PeakD.QiMultiplier, "tingkat 8 di puncak: pengali")
	check(PM.multiplier(PeakD.MinTier - 1, true) == 1, "tingkat 7 di puncak: tanpa pengali")
	check(PM.multiplier(PeakD.MinTier, false) == 1, "tingkat 8 di luar puncak: tanpa pengali")
end

------------------------------------------------------------------ M15 Terbang pedang (FlightMath)
print("")
print("M15 Terbang pedang")
do
	local FD = shared("Data/Flight")
	local FM = shared("FlightMath")
	local Realms15 = shared("Data/Realms")
	local WL = shared("Data/WorldLayout")
	local RemotesSrc = fs.readFile("src/shared/Remotes.luau")

	check(
		Realms15.getTier(FD.MinTier).unlocks == "Sword flight",
		`tingkat {FD.MinTier} membuka "Sword flight"`
	)
	check(FD.Speed > 16 and FD.VerticalSpeed > 0, "terbang lebih cepat dari lari (16)")
	check(FD.MaxY > WL.surfaceY + WL.mountain.height, "batas tinggi di atas puncak gunung")
	check(FD.MinY < WL.moat.floorY, "batas bawah di bawah dasar sungai")
	check(FD.MinY < WL.lake.floorY, "batas bawah di bawah dasar danau pulau")
	check(string.find(RemotesSrc, '"SetFlying"', 1, true) ~= nil, "remote SetFlying terdaftar")

	local function state(over)
		local s = {
			alive = true,
			tier = FD.MinTier,
			carrying = false,
			meditating = false,
			stunned = false,
			busy = false,
			x = 0,
			y = 5,
			z = 0,
		}
		for k, v in over do
			s[k] = v
		end
		return s
	end
	check(FM.canStartFlight(state({})) == true, "tingkat 6 di hub, sehat: boleh terbang")
	check(select(2, FM.canStartFlight(state({ alive = false }))) == "dead", "mati: dead")
	check(
		select(2, FM.canStartFlight(state({ tier = FD.MinTier - 1 }))) == "tier",
		"tingkat 5: tier"
	)
	check(
		select(2, FM.canStartFlight(state({ carrying = true }))) == "carrying",
		"bawa telur: carrying"
	)
	check(
		select(2, FM.canStartFlight(state({ meditating = true }))) == "meditating",
		"meditasi: meditating"
	)
	check(select(2, FM.canStartFlight(state({ stunned = true }))) == "stunned", "pingsan: stunned")
	check(select(2, FM.canStartFlight(state({ busy = true }))) == "busy", "terobosan: busy")
	check(
		select(2, FM.canStartFlight(state({ x = WL.hollow.center.x, z = WL.hollow.center.z })))
			== "realm",
		"di lubang Realm: realm"
	)
	check(
		select(
			2,
			FM.canStartFlight(state({ alive = false, tier = 1, carrying = true, stunned = true }))
		) == "dead",
		"urutan alasan: dead sebelum tier/carrying/stunned"
	)
	check(
		select(2, FM.canStartFlight(state({ tier = 1, carrying = true }))) == "tier",
		"urutan alasan: tier sebelum carrying"
	)
	check(
		not FM.inHollow(
			WL.hollow.center.x,
			WL.hollow.center.z + WL.hollow.wallOuterRadius + FD.HollowMargin + 1
		),
		"tepat di luar margin lubang: bukan realm"
	)

	-- clampVelocity
	local vx, vy, vz = FM.clampVelocity(100, 0, 0, 5)
	check(approx(vx, FD.Speed, 1e-9) and vz == 0, "mendatar dibatasi Speed")
	vx, vy, vz = FM.clampVelocity(30, 0, 40, 5)
	check(
		approx(math.sqrt(vx * vx + vz * vz), FD.Speed, 1e-9),
		"mendatar diagonal dibatasi Speed (bukan per sumbu)"
	)
	vx, vy, vz = FM.clampVelocity(10, 0, 0, 5)
	check(vx == 10, "di bawah batas: tidak diubah")
	vx, vy, vz = FM.clampVelocity(0, 999, 0, 5)
	check(vy == FD.VerticalSpeed, "naik dibatasi VerticalSpeed")
	vx, vy, vz = FM.clampVelocity(0, -999, 0, 5)
	check(vy == -FD.VerticalSpeed, "turun dibatasi VerticalSpeed")
	vx, vy, vz = FM.clampVelocity(0 / 0, math.huge, -math.huge, 5)
	check(vx == 0 and vy == 0 and vz == 0, "NaN/inf = 0")
	vx, vy, vz = FM.clampVelocity(0, 10, 0, FD.MaxY)
	check(vy == 0, "di batas tinggi: tidak naik")
	vx, vy, vz = FM.clampVelocity(0, -10, 0, FD.MaxY)
	check(vy == -10, "di batas tinggi: masih boleh turun")
	vx, vy, vz = FM.clampVelocity(0, -10, 0, FD.MinY)
	check(vy == 0, "di batas bawah: tidak turun")

	-- shouldEndFlight
	check(FM.shouldEndFlight(state({})) == false, "terbang normal: lanjut")
	check(select(2, FM.shouldEndFlight(state({ alive = false }))) == "dead", "mati: berhenti")
	check(
		select(2, FM.shouldEndFlight(state({ tier = FD.MinTier - 1 }))) == "tier",
		"tingkat turun di bawah MinTier: berhenti"
	)
	check(
		select(2, FM.shouldEndFlight(state({ carrying = true }))) == "carrying",
		"dapat telur: berhenti"
	)
	check(
		select(2, FM.shouldEndFlight(state({ stunned = true }))) == "stunned",
		"pingsan: berhenti"
	)
	check(select(2, FM.shouldEndFlight(state({ busy = true }))) == "busy", "terobosan: berhenti")
	check(
		select(2, FM.shouldEndFlight(state({ meditating = true }))) == "meditating",
		"meditasi: berhenti"
	)
	check(
		select(2, FM.shouldEndFlight(state({ x = WL.hollow.center.x, z = WL.hollow.center.z })))
			== "realm",
		"masuk lubang Realm: berhenti"
	)
	check(
		FM.shouldEndFlight(state({ y = FD.MaxY + FD.HeightTolerance })) == false,
		"tepat di toleransi tinggi: lanjut"
	)
	check(
		select(2, FM.shouldEndFlight(state({ y = FD.MaxY + FD.HeightTolerance + 0.01 })))
			== "too_high",
		"di atas toleransi: too_high"
	)
	check(
		select(2, FM.shouldEndFlight(state({ y = FD.MinY - 1 }))) == "too_low",
		"jatuh di bawah MinY: too_low"
	)
end

------------------------------------------------------------------ M15 Pendamping binatang
print("")
print("M15 Pendamping")
do
	local EA = shared("EggActions")
	local EM = shared("EggMath")
	local BeastsD = shared("Data/Beasts")
	local IS15 = shared("InventorySanitize")
	local RemotesSrc = fs.readFile("src/shared/Remotes.luau")
	check(
		string.find(RemotesSrc, '"SetCompanion"', 1, true) ~= nil,
		"remote SetCompanion terdaftar"
	)

	local function fresh()
		return {
			tier = 3,
			eggs = {},
			hatchery = {},
			beasts = {
				{ beastId = "spirit_chicken", rarity = 1, sizeId = 3, hatchedAt = 0 },
				{ beastId = "spirit_wolf", rarity = 4, sizeId = 2, hatchedAt = 0 },
			},
			companion = 0,
		}
	end
	local d = fresh()
	check(EA.setCompanion(d, 2) == true and d.companion == 2, "pilih indeks 2: aktif")
	check(EA.companionBeast(d).beastId == "spirit_wolf", "companionBeast = binatang indeks 2")
	check(
		EA.setCompanion(d, 2) == true and d.companion == 0,
		"pilih indeks yang sama: dilepas (bolak-balik)"
	)
	check(EA.companionBeast(d) == nil, "tanpa pendamping: nil")
	EA.setCompanion(d, 1)
	check(EA.setCompanion(d, 0) == true and d.companion == 0, "0 melepas")
	check(
		select(2, EA.setCompanion(d, 3)) == "bad_index" and d.companion == 0,
		"di luar daftar: bad_index"
	)
	check(select(2, EA.setCompanion(d, -1)) == "bad_index", "negatif: bad_index")
	check(select(2, EA.setCompanion(d, 1.5)) == "bad_index", "pecahan: bad_index")
	check(select(2, EA.setCompanion(d, 0 / 0)) == "bad_index", "NaN: bad_index")
	check(select(2, EA.setCompanion(d, "1")) == "bad_index", "string: bad_index")
	check(
		EA.companionBeast({ beasts = d.beasts, companion = nil }) == nil,
		"companion nil: tidak ada"
	)

	-- Kunci atribut bolak-balik.
	local key = EM.companionKey(d.beasts[2])
	check(key == "spirit_wolf:4:2", `kunci pendamping = beastId:rarity:sizeId ({key})`)
	local parsed = EM.parseCompanionKey(key)
	check(
		parsed ~= nil
			and parsed.beastId == "spirit_wolf"
			and parsed.rarity == 4
			and parsed.sizeId == 2,
		"parse kunci kembali ke telur yang sama"
	)
	check(EM.parseCompanionKey("spirit_wolf:9:2") == nil, "kelangkaan tak ada: nil")
	check(EM.parseCompanionKey("dragon:1:1") == nil, "binatang tak ada: nil")
	check(EM.parseCompanionKey("spirit_wolf:1") == nil, "bentuk kurang: nil")
	check(EM.parseCompanionKey("spirit_wolf:1:1:1") == nil, "bentuk lebih: nil")
	check(
		EM.parseCompanionKey(123) == nil and EM.parseCompanionKey(nil) == nil,
		"bukan string: nil"
	)

	-- Sanitasi: indeks tak valid direset + catatan; field lain dipertahankan.
	local bad = fresh()
	bad.companion = 5
	local reps = IS15.repair(bad)
	local noted = false
	for _, r in reps do
		if string.find(r, "companion", 1, true) then
			noted = true
		end
	end
	check(bad.companion == 0 and noted, "sanitasi: indeks di luar daftar -> 0 + catatan")
	check(#bad.beasts == 2 and bad.tier == 3, "sanitasi mempertahankan binatang dan tingkat")
	local ok15 = fresh()
	ok15.companion = 2
	IS15.repair(ok15)
	check(ok15.companion == 2, "sanitasi mempertahankan indeks valid")
	local none = fresh()
	none.companion = nil
	IS15.repair(none)
	check(none.companion == 0, "profil lama tanpa field: 0")
	local frac = fresh()
	frac.companion = 1.5
	IS15.repair(frac)
	check(frac.companion == 0, "pecahan -> 0")

	-- Data visual lengkap (M16: nama unik, warna body/accent/dark/eye, peran sendi, >= 1 kaki atau sayap).
	local COLORS = { body = true, accent = true, dark = true, eye = true }
	local ROLES = { leg = true, wing = true, tail = true, head = true }
	for _, beast in BeastsD.List do
		local v = beast.visual
		local okParts = type(v) == "table" and type(v.parts) == "table" and #v.parts >= 8
		local hasBody, hasLimb = false, false
		local names = {}
		if okParts then
			for _, p in v.parts do
				if p.name == "Body" then
					hasBody = true
				end
				if names[p.name] then
					okParts = false
				end
				names[p.name] = true
				if
					not (p.shape == "Block" or p.shape == "Ball" or p.shape == "Cylinder")
					or #p.size ~= 3
					or #p.offset ~= 3
					or p.size[1] <= 0
					or p.size[2] <= 0
					or p.size[3] <= 0
					or not COLORS[p.color]
					or (p.role ~= nil and not ROLES[p.role])
					or (p.role ~= nil and p.shape == "Cylinder")
					or (p.phase ~= nil and (p.phase < 0 or p.phase >= 1))
					or (p.rot ~= nil and #p.rot ~= 3)
				then
					okParts = false
				end
				if p.role == "leg" or p.role == "wing" then
					hasLimb = true
				end
			end
		end
		check(
			okParts and hasBody and hasLimb and #v.body == 3 and #v.accent == 3 and #v.eye == 3,
			`visual {beast.id} lengkap (Body, nama unik, bentuk, warna, sendi)`
		)
	end
	check(BeastsD.GuardianScale > 1, "penjaga lebih besar dari skala 1")
	check(
		BeastsD.CompanionScale > 0 and BeastsD.CompanionScale < 1,
		"pendamping lebih kecil dari induk"
	)
end

------------------------------------------------------------------ M15 Visual tanaman
print("")
print("M15 Visual tanaman")
do
	local HerbsD = shared("Data/Herbs")
	local MutD = shared("Data/Mutations")
	local GM15 = shared("GardenMath")
	local t = HerbsD.StageThresholds
	check(
		#t == 2 and t[1] > 0 and t[1] < t[2] and t[2] < 1,
		`ambang tahap naik ketat di (0,1): {t[1]}, {t[2]}`
	)

	-- 12 herbal x 3 tahap, tiap tahap >= 1 bagian valid; tahap dewasa lebih tinggi dari tunas.
	for _, herb in HerbsD.List do
		local v = HerbsD.Visuals[herb.id]
		local form = v and HerbsD.Forms[v.form]
		local okForm = form ~= nil and #form == 3
		local top = {}
		if okForm then
			for stage = 1, 3 do
				local parts = form[stage]
				okForm = okForm and type(parts) == "table" and #parts >= 1
				top[stage] = -math.huge
				for _, p in parts or {} do
					if
						not (p.shape == "Block" or p.shape == "Ball" or p.shape == "Cylinder")
						or #p.size ~= 3
						or #p.offset ~= 3
						or not (p.color == "main" or p.color == "leaf")
					then
						okForm = false
					else
						top[stage] = math.max(top[stage], p.offset[2] + p.size[2] / 2)
					end
				end
			end
		end
		check(
			okForm and #v.main == 3 and #v.leaf == 3,
			`visual {herb.id}: bentuk '{v and v.form}' 3 tahap, warna RGB`
		)
		check(
			okForm and top[1] < top[2] and top[2] < top[3],
			`visual {herb.id}: tiap tahap lebih tinggi`
		)
	end
	local okVisualFn = pcall(HerbsD.visual, "moonleaf")
	local badVisualFn = pcall(HerbsD.visual, "unknown_herb")
	check(okVisualFn and not badVisualFn, "Herbs.visual: herbal ada -> tabel, tidak ada -> error")

	-- growthStage: batas inklusif, NaN -> 1, di luar rentang dijepit.
	check(GM15.growthStage(0) == 1, "progress 0: tahap 1")
	check(GM15.growthStage(t[1] - 0.001) == 1, "tepat di bawah ambang 1: tahap 1")
	check(GM15.growthStage(t[1]) == 2, "tepat di ambang 1: tahap 2 (inklusif)")
	check(GM15.growthStage(t[2] - 0.001) == 2, "tepat di bawah ambang 2: tahap 2")
	check(GM15.growthStage(t[2]) == 3, "tepat di ambang 2: tahap 3 (inklusif)")
	check(GM15.growthStage(1) == 3, "progress 1: tahap 3")
	check(GM15.growthStage(0 / 0) == 1, "NaN: tahap 1")
	check(GM15.growthStage(-5) == 1 and GM15.growthStage(7) == 3, "di luar rentang dijepit 1..3")

	-- Semua mutasi punya warna kilau RGB.
	for _, m in MutD.List do
		local g = m.glow
		local okGlow = type(g) == "table" and #g == 3
		if okGlow then
			for _, c in g do
				if type(c) ~= "number" or c < 0 or c > 255 then
					okGlow = false
				end
			end
		end
		check(okGlow, `mutasi {m.id} punya glow RGB`)
	end
end

------------------------------------------------------------------ M15 Juice, suara, penanda tutorial
print("")
print("M15 Juice + suara + penanda tutorial")
do
	local JM = shared("JuiceMath")
	local SoundsD = shared("Data/Sounds")
	local TM15 = shared("TutorialMath")

	-- qiDelta
	local a = { tier = 2, level = 3, qi = 100, cost = 500 }
	check(JM.qiDelta(nil, a) == 0, "prev nil: 0")
	check(
		JM.qiDelta(a, { tier = 2, level = 3, qi = 160, cost = 500 }) == 60,
		"level sama: selisih qi"
	)
	check(
		JM.qiDelta(a, { tier = 2, level = 3, qi = 50, cost = 500 }) == 0,
		"qi turun di level sama: 0, bukan negatif"
	)
	check(
		JM.qiDelta(a, { tier = 2, level = 4, qi = 20, cost = 700 }) == 420,
		"naik level: sisa biaya lama (400) + qi baru (20)"
	)
	check(JM.qiDelta(a, { tier = 3, level = 1, qi = 5, cost = 900 }) == 0, "ganti tingkat: 0")
	check(
		JM.qiDelta(a, { tier = 2, level = 2, qi = 999, cost = 400 }) == 0,
		"level turun (reset debug): 0"
	)

	-- accumulate: tumpuk sampai interval, lalu kosong.
	local acc = { total = 0, since = nil }
	check(JM.accumulate(acc, 10, 0, 0.8) == nil and acc.total == 10, "t=0: ditumpuk, belum tampil")
	check(JM.accumulate(acc, 5, 0.5, 0.8) == nil and acc.total == 15, "t=0,5: masih ditumpuk")
	check(JM.accumulate(acc, 0, 0.79, 0.8) == nil, "t=0,79: belum lewat interval")
	check(
		JM.accumulate(acc, 0, 0.8, 0.8) == 15 and acc.total == 0 and acc.since == nil,
		"t=0,8: tampil 15, tumpukan kosong"
	)
	check(JM.accumulate(acc, 0, 5, 0.8) == nil, "tanpa selisih baru: tidak tampil lagi")
	check(
		JM.accumulate(acc, 0, 6, 0.8) == nil and acc.since == nil,
		"delta 0 tidak memulai tumpukan"
	)

	-- shake
	check(
		JM.shakeMagnitude(0) == 0 and JM.shakeMagnitude(1) == 1 and JM.shakeMagnitude(0.5) == 0.25,
		"besar guncangan = trauma^2"
	)
	check(
		JM.shakeMagnitude(5) == 1 and JM.shakeMagnitude(-1) == 0 and JM.shakeMagnitude(0 / 0) == 0,
		"trauma dijepit 0..1, NaN = 0"
	)
	check(
		JM.decayTrauma(1, 0.5, 0.6) == 0.7 and JM.decayTrauma(0.1, 1, 0.6) == 0,
		"trauma meluruh linear, tidak negatif"
	)

	-- targetKind
	check(TM15.targetKind(1) == "plot" and TM15.targetKind(2) == "plot", "langkah 1-2: petak")
	check(TM15.targetKind(3) == "bag" and TM15.targetKind(4) == "bag", "langkah 3-4: Bag")
	check(TM15.targetKind(5) == "breakthrough", "langkah 5: Breakthrough")
	check(TM15.targetKind(6) == nil and TM15.targetKind(0) == nil, "selesai / 0: nil")
	check(TM15.targetKind(2.5) == nil and TM15.targetKind(0 / 0) == nil, "pecahan / NaN: nil")
	check(#TM15.Targets == #TM15.Steps, "setiap langkah tutorial punya sasaran")

	-- Bentuk slot suara.
	local required = {
		"harvest",
		"hatch",
		"levelup",
		"breakthrough",
		"caught",
		"buy",
		"bell",
		"crown",
		"ambient",
		"music",
	}
	for _, name in required do
		check(SoundsD.Slots[name] ~= nil, `slot suara '{name}' ada`)
	end
	for name, slot in SoundsD.Slots do
		local okId = slot.id == "" or string.match(slot.id, "^rbxassetid://%d+$") ~= nil
		check(okId, `slot {name}: id kosong atau rbxassetid://<angka>`)
		check(
			type(slot.volume) == "number" and slot.volume > 0 and slot.volume <= 1,
			`slot {name}: volume (0,1]`
		)
	end
	check(
		SoundsD.Slots.ambient.looped == true
			and SoundsD.Slots.music.looped == true
			and SoundsD.Slots.crown.looped ~= true,
		"slot ambien dan musik berulang, penobatan tidak"
	)
	check(
		string.find(fs.readFile("src/client/Sfx.luau"), "startLoops", 1, true) ~= nil
			and string.find(fs.readFile("src/client/Main.client.luau"), "Sfx.startLoops()", 1, true) ~= nil
			and string.find(
					fs.readFile("src/client/GardenUi.luau"),
					'Sfx.play("crown")',
					1,
					true
				)
				~= nil,
		"pemutar loop dipanggil dari Main; penobatan King memutar 'crown'"
	)
	check(
		SoundsD.get("harvest") ~= nil and SoundsD.get("nope") == nil,
		"Sounds.get: slot ada / tidak ada"
	)
end

------------------------------------------------------------------ M16 Hotbar
print("M16 Hotbar")
do
	local HB = shared("HotbarMath")
	local IK16 = shared("ItemKey")
	local TM16 = shared("TutorialMath")
	local FurnaceD16 = shared("Data/Furnace")

	check(HB.MaxSlots == 10, "hotbar 10 slot (tombol 1-9,0)")
	check(
		HB.keyToIndex("One") == 1
			and HB.keyToIndex("Nine") == 9
			and HB.keyToIndex("Zero") == 10
			and HB.keyToIndex("M") == nil
			and HB.keyToIndex(5) == nil,
		"keyToIndex: One..Nine = 1..9, Zero = 10, lainnya nil"
	)

	local herbKey = IK16.make("moonleaf", 3, nil)
	local rareKey = IK16.make("jade_bamboo", 3, nil)
	local slots = HB.build(
		{ jade_bamboo = 2, moonleaf = 5 },
		{ [herbKey] = 4, [rareKey] = 1 },
		{ breakthrough = 1, ["qi|40"] = 2, ["qi|18"] = 3 },
		1,
		"jade_bamboo"
	)
	local kinds = {}
	for _, s in slots do
		table.insert(kinds, `{s.kind}:{s.key}`)
	end
	check(
		table.concat(kinds, ",")
			== `pill_break:breakthrough,seed:moonleaf,seed:jade_bamboo,pill_qi:qi|18,pill_qi:qi|40,herb:{rareKey},herb:{herbKey}`,
		"urutan: pil terobosan, bibit (kelangkaan naik), pil Qi (Qi naik), herbal (nilai turun)"
	)
	check(
		slots[3].selected == true and slots[2].selected == false and slots[1].selected == false,
		"bibit terpilih ditandai, hanya bibit"
	)
	check(
		slots[1].count == 1 and slots[2].count == 5 and slots[4].count == 3 and slots[6].count == 1,
		"jumlah per slot"
	)
	check(
		slots[2].color == "#B8B8B8" and slots[3].color == "#5FD068",
		"warna bibit = warna kelangkaan"
	)
	check(
		slots[2].label == "Moonleaf seed" and slots[4].label == "Qi Pill +18",
		"label bibit dan pil Qi"
	)

	local noRaw = HB.build({}, { [herbKey] = 4 }, {}, FurnaceD16.RawHerbMaxTier + 1, nil)
	check(#noRaw == 0, "herbal mentah hilang dari hotbar di atas tingkat makan mentah")
	check(
		#HB.build({}, { [herbKey] = 4 }, {}, 1, nil) == 1,
		"herbal mentah tampil di tingkat Mortal"
	)

	local manySeeds = {}
	for _, herb in Herbs.List do
		manySeeds[herb.id] = 1
	end
	local full = HB.build(manySeeds, {}, { breakthrough = 1 }, 1, nil)
	check(
		#full == HB.MaxSlots and full[1].kind == "pill_break",
		"dipotong di 10 slot, pil terobosan dulu"
	)

	local junk = HB.build(
		{ moonleaf = 0, dewgrass = -2, jade_bamboo = 0 / 0 },
		{ ["bukan|kunci"] = 3 },
		{ ["qi|x"] = 2, breakthrough = 0 },
		1,
		nil
	)
	check(#junk == 0, "jumlah 0/negatif/NaN, kunci herbal atau pil rusak diabaikan")

	check(
		string.find(TM16.Steps[5].text, "Breakthrough Pill") ~= nil
			and TM16.targetKind(5) == "breakthrough",
		"tutorial langkah 5 mengarahkan ke Pil Terobosan di hotbar"
	)

	-- Melayang saat terobosan (M16.3): naik selesai jauh sebelum hasil, tinggi wajar.
	local C16 = shared("Config")
	check(
		C16.BreakthroughLiftStuds > 0
			and C16.BreakthroughLiftStuds <= 6
			and C16.BreakthroughLiftSeconds > 0
			and C16.BreakthroughLiftSeconds < C16.BreakthroughSceneSeconds / 2,
		"melayang: 0 < tinggi <= 6 stud, naik < setengah lama adegan"
	)
end

------------------------------------------------------------------ M16 UI modern (sistem desain UiKit)
print("")
print("M16 UI modern")
do
	-- Semua warna antarmuka berasal dari UiKit.Theme: modul UI tidak boleh memuat Color3.fromRGB(angka).
	-- Dikecualikan: UiKit.luau (pemilik palet) dan modul adegan/visual dunia (warna dari Data/Auras dll.).
	local UI_MODULES = {
		"GardenUi",
		"FurnaceUi",
		"HatchUi",
		"RoutineUi",
		"StoreUi",
		"ElderUi",
		"KingUi",
		"RealmUi",
		"SeasonUi",
		"WorldEvents",
		"Toast",
		"FlightController",
		"Hotbar",
		"CultivationHud",
		"TrainingUi",
		"AlbumUi",
		"SettingsUi",
	}
	local offenders = {}
	for _, name in UI_MODULES do
		local text = fs.readFile(`src/client/{name}.luau`)
		if string.find(text, "Color3%.fromRGB%(%s*%d") then
			table.insert(offenders, name)
		end
		if not string.find(text, "UiKit.Theme", 1, true) then
			table.insert(offenders, `{name} (tanpa UiKit.Theme)`)
		end
	end
	check(
		#offenders == 0,
		`modul UI tanpa Color3.fromRGB(angka) dan memakai UiKit.Theme (pelanggar: {table.concat(
			offenders,
			", "
		)})`
	)

	-- Palet lengkap: setiap token Theme ada dan merupakan Color3 (dibaca dari sumber karena UiKit butuh Roblox).
	local kitSource = fs.readFile("src/client/UiKit.luau")
	for _, token in
		{
			"bg",
			"card",
			"slot",
			"track",
			"stroke",
			"text",
			"muted",
			"primary",
			"primaryActive",
			"success",
			"successText",
			"warn",
			"warnText",
			"gold",
			"danger",
			"dangerText",
			"accent",
			"accentText",
			"info",
			"infoText",
		}
	do
		check(
			string.find(kitSource, `\n\t{token} = Color3.fromRGB(`, 1, true) ~= nil,
			`UiKit.Theme.{token} didefinisikan`
		)
	end
	check(
		string.find(kitSource, "function UiKit.menuButton(", 1, true) ~= nil
			and string.find(kitSource, "function UiKit.chip(", 1, true) ~= nil
			and string.find(kitSource, "function UiKit.card(", 1, true) ~= nil,
		"UiKit menyediakan menuButton, chip, card"
	)

	-- Tombol menu kanan: tiap panel memakai urutan unik (tanpa tumpang tindih).
	local orders: { [number]: string } = {}
	local dup = {}
	for _, name in UI_MODULES do
		local text = fs.readFile(`src/client/{name}.luau`)
		for key, order in
			string.gmatch(text, 'UiKit%.menuButton%(%s*gui,%s*"%w+",%s*"(%w)",%s*(%d+)')
		do
			local n = tonumber(order) :: number
			if orders[n] then
				table.insert(dup, `{order}: {orders[n]} vs {name}`)
			end
			orders[n] = `{name}/{key}`
		end
	end
	check(
		#dup == 0 and orders[1] ~= nil,
		`urutan tombol menu unik (ganda: {table.concat(dup, ", ")})`
	)

	-- Slot suara klik tombol (M16.4) ada di Data/Sounds.
	local SoundsUi = shared("Data/Sounds")
	check(
		type(SoundsUi.Slots.click) == "table" and type(SoundsUi.Slots.click.id) == "string",
		"Data/Sounds punya slot 'click'"
	)
end

------------------------------------------------------------------ M16 Rig binatang + properti
print("")
print("M16 Rig binatang + properti")
do
	local BRM = shared("BeastRigMath")
	local BeastsR = shared("Data/Beasts")
	local PropsD = shared("Data/Props")

	local leg = {
		name = "LegL",
		shape = "Block",
		size = { 0.4, 1.6, 0.5 },
		offset = { -0.5, -1.3, -1 },
		color = "body",
		role = "leg",
		phase = 0,
	}
	local legR = table.clone(leg)
	legR.name, legR.offset, legR.phase = "LegR", { 0.5, -1.3, -1 }, 0.5

	-- Kaki: sendi di pangkal atas, lengan turun setengah tinggi; fase 0 -> lurus, 0,25 -> ayun maksimum.
	local p0 = BRM.pose(leg, 0, 1, 0, 0)
	check(
		approx(p0.pivot[2], -0.5, 0.001)
			and approx(p0.arm[2], -0.8, 0.001)
			and approx(p0.anim[1], 0, 0.001),
		"kaki: pivot di pangkal atas, lengan -tinggi/2, fase 0 lurus"
	)
	local p25 = BRM.pose(leg, 0.25, 1, 0, 0)
	check(approx(p25.anim[1], BRM.LegSwing, 0.001), "kaki: fase 0,25 = ayun maksimum")
	local r25 = BRM.pose(legR, 0.25, 1, 0, 0)
	check(approx(r25.anim[1], -BRM.LegSwing, 0.001), "kaki kanan (fase 0,5) berlawanan dengan kiri")
	check(
		approx(BRM.pose(leg, 0.25, 0.5, 0, 0).anim[1], BRM.LegSwing * 0.5, 0.001),
		"amplitudo menskalakan ayun"
	)
	check(approx(BRM.pose(leg, 0.25, 1, 1, 0).anim[1], 0, 0.001), "terlelap: kaki diam")

	-- Sayap: pivot di sisi dekat tubuh, kiri/kanan mengepak ke arah yang sama (cermin).
	local wingL = {
		name = "WingL",
		shape = "Block",
		size = { 2, 0.2, 1 },
		offset = { -1.5, 0.4, 0 },
		color = "body",
		role = "wing",
	}
	local wingR = table.clone(wingL)
	wingR.offset = { 1.5, 0.4, 0 }
	local wl, wr = BRM.pose(wingL, 0.25, 1, 0, 0), BRM.pose(wingR, 0.25, 1, 0, 0)
	check(
		approx(wl.pivot[1], -0.5, 0.001)
			and approx(wr.pivot[1], 0.5, 0.001)
			and approx(wl.anim[3], -wr.anim[3], 0.001),
		"sayap: pivot dekat tubuh, kiri/kanan cermin"
	)

	-- Ekor: pivot di ujung depan; kepala: pivot di pangkal leher, menunduk saat terlelap.
	local tail = {
		name = "Tail",
		shape = "Block",
		size = { 0.4, 0.4, 1.6 },
		offset = { 0, 0.6, 2.3 },
		color = "accent",
		role = "tail",
	}
	local tp = BRM.pose(tail, 0, 1, 0, 0)
	check(
		approx(tp.pivot[3], 1.5, 0.001) and approx(tp.arm[3], 0.8, 0.001),
		"ekor: pivot di pangkal depan"
	)
	local head = {
		name = "Head",
		shape = "Block",
		size = { 1.3, 1.2, 1.5 },
		offset = { 0, 0.9, -2 },
		color = "body",
		role = "head",
	}
	check(
		BRM.pose(head, 0, 0, 1, 0).anim[1] < -0.3 and BRM.pose(head, 0, 0, 0, 0).anim[1] == 0,
		"kepala menunduk saat terlelap (sudut X negatif = mendongak ke bawah)"
	)
	check(
		BRM.pose(wingL, 0.25, 1, 0, 0).anim[3] < 0 and BRM.pose(wingR, 0.25, 1, 0, 0).anim[3] > 0,
		"sayap: lengan kiri (-x) butuh sudut Z negatif agar ujung naik, kanan positif"
	)
	-- Pose diam sama dengan offset: pivot + lengan = offset untuk tiap peran.
	local restOk = true
	for _, part in { leg, legR, wingL, wingR, tail, head } do
		local pose = BRM.pose(part, 0, 0, 0, 0)
		for i = 1, 3 do
			if not approx(pose.pivot[i] + pose.arm[i], part.offset[i], 0.001) then
				restOk = false
			end
		end
	end
	check(restOk, "pivot + lengan = offset (pose diam di tempat semula)")

	-- Bagian diam: identitas + rot derajat -> radian.
	local horn = {
		name = "Horn",
		shape = "Block",
		size = { 0.2, 1, 0.2 },
		offset = { 0.4, 1.7, -2.3 },
		rot = { -90, 0, 0 },
		color = "accent",
	}
	local hp = BRM.pose(horn, 0.7, 1, 0, 3)
	check(
		approx(hp.pivot[2], 1.7, 0.001)
			and hp.anim[1] == 0
			and hp.arm[1] == 0
			and approx(hp.rot[1], -math.pi / 2, 0.001),
		"bagian tanpa peran: diam, rot dalam radian"
	)

	-- Fase dan amplitudo.
	check(approx(BRM.advance(0.9, BRM.StrideStuds * 0.2, 1), 0.1, 0.001), "fase berulang 0..1")
	check(
		approx(BRM.advance(0, BRM.StrideStuds, 2), 0.5, 0.001),
		"skala 2: langkah dua kali lebih panjang"
	)
	check(
		BRM.amplitude(0, 1) == BRM.IdleBreath and BRM.amplitude(1000, 1) == 1,
		"amplitudo: diam = napas, lari = 1"
	)
	check(approx(BRM.amplitude(BRM.RunSpeed, 2), 0.5, 0.001), "amplitudo mengikuti skala")

	-- Jarak kaki ke tanah: skala 1,6 serigala = (1,3 + 0,8) x 1,6.
	local wolf = BeastsR.get("spirit_wolf").visual
	check(approx(BRM.groundOffset(wolf, 1.6), 2.1 * 1.6, 0.001), "groundOffset serigala x1,6")
	for _, beast in BeastsR.List do
		check(
			BRM.groundOffset(beast.visual, 1) > 0.5,
			`{beast.id}: ada bagian di bawah pusat tubuh (kaki)`
		)
	end

	-- Properti: bagian utama pertama bernama seperti sebelumnya, nama unik, ukuran > 0, warna RGB, material dikenal.
	local MATERIALS = {
		Wood = true,
		WoodPlanks = true,
		Fabric = true,
		Metal = true,
		Ceramic = true,
		Grass = true,
		Slate = true,
		Cobblestone = true,
		Marble = true,
		Neon = true,
		SmoothPlastic = true,
		ClayRoofTiles = true,
	}
	local SHAPES = { Block = true, Ball = true, Cylinder = true, Wedge = true }
	local MAIN = {
		ShopKiosk = "ShopKiosk",
		SellStand = "SellStand",
		Furnace = "Furnace",
		Altar = "Altar",
		KingPlaceholder = "KingPlaceholder",
		EventStage = "EventStage",
		NoticeBoard = "NoticeBoard",
		FestivalStall = "FestivalStall",
		Shrine = "Shrine",
		Paifang = "Paifang",
		StoneLion = "StoneLion",
		IncenseBurner = "IncenseBurner",
		RealmGateFrame = "RealmGateFrame",
	}
	check(#PropsD.List == 13, "13 properti")
	for _, id in PropsD.List do
		local prop = PropsD.get(id)
		local ok = prop.main == MAIN[id] and #prop.parts >= 6 and prop.parts[1].name == prop.main
		local names = {}
		for _, part in prop.parts do
			if names[part.name] then
				ok = false
			end
			names[part.name] = true
			local c = part.color
			if
				#part.size ~= 3
				or part.size[1] <= 0
				or part.size[2] <= 0
				or part.size[3] <= 0
				or #part.offset ~= 3
				or type(c) ~= "table"
				or #c ~= 3
				or c[1] < 0
				or c[1] > 255
				or c[2] < 0
				or c[2] > 255
				or c[3] < 0
				or c[3] > 255
				or not MATERIALS[part.material]
				or (part.shape ~= nil and not SHAPES[part.shape])
				or (part.rot ~= nil and #part.rot ~= 3)
				or (part.transparency ~= nil and (part.transparency < 0 or part.transparency >= 1))
			then
				ok = false
			end
		end
		check(ok, `properti {id}: utama pertama, nama unik, ukuran/warna/material sah`)
	end
	-- Bagian utama kios, lapak, tungku, altar tetap padat (prompt dan jarak interaksi mengandalkannya).
	for _, id in
		{
			"ShopKiosk",
			"SellStand",
			"Furnace",
			"Altar",
			"EventStage",
			"NoticeBoard",
			"FestivalStall",
			"Shrine",
			"Paifang",
			"StoneLion",
			"IncenseBurner",
			"RealmGateFrame",
		}
	do
		check(PropsD.get(id).parts[1].collide == true, `properti {id}: bagian utama padat`)
	end

	-- Gaya Tiongkok: daftar part hasil pembangkit sah (nama unik, ukuran > 0, bahan dikenal).
	local function listOk(parts): boolean
		local names = {}
		for _, part in parts do
			if
				names[part.name]
				or part.size[1] <= 0
				or part.size[2] <= 0
				or part.size[3] <= 0
				or not MATERIALS[part.material]
				or (part.shape ~= nil and not SHAPES[part.shape])
			then
				return false
			end
			names[part.name] = true
		end
		return true
	end
	-- Atap melengkung: 4 bilah tepi miring + 4 ujung sudut terangkat (lebih curam), semuanya genteng, dan tiap
	-- bilah naik ke arah LUAR (ujung luarnya lebih tinggi daripada pusat badan atap).
	local function curvedRoof(parts, roofName: string): boolean
		local body, eaves, tips = nil, 0, 0
		for _, part in parts do
			if part.name == roofName then
				body = part
			end
		end
		if not body or body.material ~= "ClayRoofTiles" then
			return false
		end
		for _, part in parts do
			local suffix = string.sub(part.name, #roofName + 1)
			local isEave = string.sub(part.name, 1, #roofName + 4) == roofName .. "Eave"
			local isTip = string.sub(part.name, 1, #roofName + 3) == roofName .. "Tip"
			if (isEave and #suffix == 5) or (isTip and #suffix == 5) then
				local rot = part.rot
				if
					not rot
					or part.material ~= "ClayRoofTiles"
					or part.offset[2] <= body.offset[2]
				then
					return false
				end
				-- Arah luar di x/z = tanda (offset - pusat badan); kemiringan harus menaikkan sisi itu.
				local dx, dz = part.offset[1] - body.offset[1], part.offset[3] - body.offset[3]
				if math.abs(dx) > 1e-6 and rot[3] * dx <= 0 and not (isEave and rot[3] == 0) then
					return false
				end
				if math.abs(dz) > 1e-6 and rot[1] * dz >= 0 and not (isEave and rot[1] == 0) then
					return false
				end
				if isEave then
					if rot[1] == 0 and rot[3] == 0 then
						return false
					end
					eaves += 1
				else
					if rot[1] == 0 or rot[3] == 0 then
						return false
					end
					tips += 1
				end
			end
		end
		return eaves == 4 and tips == 4
	end
	for id, roofs in
		{
			ShopKiosk = { "Roof" },
			SellStand = { "Roof" },
			EventStage = { "Roof" },
			NoticeBoard = { "Roof" },
			FestivalStall = { "Roof" },
			Shrine = { "Roof" },
			Paifang = { "RoofCenter", "RoofL", "RoofR" },
			RealmGateFrame = { "Roof" },
		}
	do
		for _, roofName in roofs do
			check(
				curvedRoof(PropsD.get(id).parts, roofName),
				`{id}.{roofName}: atap genteng dengan tepi dan sudut terangkat`
			)
		end
	end
	for _, id in PropsD.List do
		for _, part in PropsD.get(id).parts do
			if part.material == "Fabric" and string.find(part.name, "Roof") then
				check(false, `{id}.{part.name}: atap tidak boleh kain datar`)
			end
		end
	end
	local LW = shared("Data/WorldLayout")
	local pav = PropsD.pavilion(LW.hub.gazebo.radius, LW.hub.gazebo.postHeight)
	check(
		listOk(pav) and curvedRoof(pav, "RoofLower") and curvedRoof(pav, "RoofUpper"),
		"paviliun: part sah, dua tingkat atap melengkung"
	)
	local small = PropsD.pavilion(3, 7)
	check(
		listOk(small) and #small == #pav,
		"paviliun kecil: part sah, jumlah part tidak bergantung ukuran"
	)
	check(LW.decor.partsPerKind.pavilion == #pav + 1, `partsPerKind.pavilion = {#pav} part + Model`)
	local gateHeight = LW.torii.postHeight * LW.torii.grandScale
	local gateHalf = LW.torii.postHalfSpan * LW.torii.grandScale
	local gate = PropsD.gate(gateHeight, gateHalf)
	check(
		listOk(gate) and curvedRoof(gate, "RoofCenter") and gate[1].collide == true,
		"gerbang agung: part sah, atap melengkung, tiang padat"
	)
	check(LW.decor.partsPerKind.torii == #gate + 1, `partsPerKind.torii = {#gate} part + Model`)
	check(
		PropsD.gateOpening(gateHeight, gateHalf) > LW.pilgrimRoad.bridgeWidth,
		"bukaan tengah gerbang agung lebih lebar dari jembatan utara"
	)
	-- Bukaan dihitung dari part yang sebenarnya: jarak antar-alas tiang tengah.
	do
		local left, right
		for _, part in gate do
			if part.name == "PaifangBase" then
				left = part
			elseif part.name == "PostInnerRBase" then
				right = part
			end
		end
		check(
			left ~= nil
				and right ~= nil
				and approx(
					(right.offset[1] - right.size[1] / 2) - (left.offset[1] + left.size[1] / 2),
					PropsD.gateOpening(gateHeight, gateHalf),
					1e-6
				),
			"gateOpening sama dengan celah antar-alas tiang tengah"
		)
	end
	check(
		approx(PropsD.gateOpening(14, 4.5), 6.6, 1e-6) and #PropsD.Paifang.parts == #gate,
		"Paifang tangga = gerbang yang sama pada tinggi 14 (bukaan 6,6)"
	)
	local lantern = PropsD.lantern()
	check(
		listOk(lantern)
			and #lantern <= 5
			and lantern[1].name == "LampBulb"
			and lantern[1].material == "Neon",
		"lentera: maks 5 part, rumah lentera Neon di urutan pertama (tempat PointLight)"
	)
	check(
		LW.decor.partsPerKind.lantern == #lantern + 1,
		`partsPerKind.lantern = {#lantern} part + PointLight`
	)
	local badGet = pcall(PropsD.get, "nope")
	check(not badGet, "Props.get: properti tidak ada -> error")
end

-- M15: realm kedua dan musim kedua (cukup berkas data)
do
	print("")
	print("M15 realm #2 / musim #2")
	local SRd = shared("Data/SecretRealms")
	local SMr = shared("SecretRealmMath")
	local SnDa = shared("Data/Season")
	local SnMa = shared("SeasonMath")
	local PMa = shared("ProductMath")
	local realmIds = {}
	for _, realm in SRd.List do
		realmIds[realm.id] = true
	end
	check(
		#SRd.List == 3 and realmIds.rime_spire == true and #SMr.validateRealm(SRd.List[3]) == 0,
		"tiga realm dengan id berbeda; realm 3 valid"
	)
	check(
		SMr.windowByNo(1).realm.id == "frozen_lotus_hollow"
			and SMr.windowByNo(2).realm.id == "ember_caldera"
			and SMr.windowByNo(3).realm.id == "rime_spire"
			and SMr.windowByNo(4).realm.id == "frozen_lotus_hollow",
		"jendela bergilir antar tiga realm"
	)
	check(#SMr.validateRealm(SRd.List[2]) == 0, "realm 2: hadiah valid")
	local g2 = SRd.List[2].heart.guardian
	check(
		g2.chaseSpeed ~= nil
			and g2.chaseSpeed < 16
			and g2.chaseSpeed > SRd.GuardianChaseSpeed
			and g2.reactionSeconds > SRd.GuardianReactionSeconds,
		"realm 2: penjaga lebih cepat dari realm 1 tetapi lebih lambat dari pemain, reaksi lebih lambat"
	)
	local allIds = {}
	for _, r in SRd.List do
		for _, rw in r.rewards do
			check(allIds[rw.id] == nil, `id hadiah unik: {rw.id}`)
			allIds[rw.id] = true
		end
	end
	check(
		#SnDa.List == 3 and #SnMa.validate() == 0,
		`tiga musim; data konsisten ({table.concat(SnMa.validate(), "; ")})`
	)
	check(
		SnDa.rewardFor(SnDa.List[1], "premium", 10).cosmetic.id
			~= SnDa.rewardFor(SnDa.List[2], "premium", 10).cosmetic.id,
		"kosmetik premium berbeda tiap musim"
	)
	check(SnDa.rewardFor(SnDa.List[2], "free", 10).cosmetic == nil, "jalur gratis tanpa kosmetik")
	-- Klaim di musim 2 memberi kosmetik musim 2
	local d =
		{ season = SnMa.newState(), spiritStones = 0, seeds = {}, monetization = PMa.newState() }
	local w2 = SnMa.windowByNo(2)
	SnMa.award(d.season, w2, "breakthrough")
	d.season.points = 60 * 10
	local ok = SnMa.claim(d, w2.startsAt + 5, 10, "premium", true)
	check(
		ok
			and d.monetization.cosmetics.owned["aura:sunforge"] == true
			and d.monetization.cosmetics.owned["aura:ember"] == nil,
		"musim 2: tingkat 10 premium memberi Sunforge, bukan Ember"
	)
	-- Musim 3: tingkat 10 premium memberi pedang Emberedge
	local d3 =
		{ season = SnMa.newState(), spiritStones = 0, seeds = {}, monetization = PMa.newState() }
	local w3 = SnMa.windowByNo(3)
	SnMa.award(d3.season, w3, "breakthrough")
	d3.season.points = 60 * 10
	check(
		SnMa.claim(d3, w3.startsAt + 5, 10, "premium", true)
			and d3.monetization.cosmetics.owned["sword:emberedge"] == true,
		"musim 3: tingkat 10 premium memberi pedang Emberedge"
	)
	-- Rollover dari musim 2 ke 3 (daftar bergilir: musim 1 lagi) memakai hadiah musim LAMA
	local d2 =
		{ season = SnMa.newState(), spiritStones = 0, seeds = {}, monetization = PMa.newState() }
	d2.season.seasonNo, d2.season.points = 2, 60 * 10
	SnMa.rollover(d2, SnMa.windowByNo(3), true)
	check(
		d2.monetization.cosmetics.owned["aura:sunforge"] == true
			and d2.monetization.cosmetics.owned["aura:ember"] == nil,
		"rollover memakai hadiah musim yang berakhir (Sunforge), bukan musim baru"
	)
end

-- M15: lintasan latihan
do
	print("")
	print("Lintasan latihan")
	local TM = shared("TrainingMath")
	local TD = shared("Data/Training")
	local ISt = shared("InventorySanitize")
	local PMt = shared("ProductMath")
	-- Geometri
	local x1, z1 = TM.position(1)
	local x2, z2 = TM.position(2)
	check(approx(math.sqrt(x1 * x1 + z1 * z1), TD.Radius, 1e-9), "checkpoint 1 di radius lintasan")
	check(
		approx(math.sqrt((x2 - x1) ^ 2 + (z2 - z1) ^ 2), TM.legLength(), 1e-9),
		"panjang ruas = jarak antar checkpoint berurutan"
	)
	check(
		#TM.order() == TD.Checkpoints and TM.order()[#TM.order()] == 1 and TM.order()[1] == 2,
		"urutan: 2..N lalu kembali ke 1"
	)
	check(
		TD.Radius < 35 and TD.PassRadius * 2 < TM.legLength(),
		"lintasan di dalam hub; jari-jari lewat tidak menutupi ruas"
	)
	-- Peringkat
	check(
		TM.rankFor(25) == 0
			and TM.rankFor(20) == 1
			and TM.rankFor(16) == 2
			and TM.rankFor(10.5) == 5
			and TM.rankFor(8) == 5,
		"rankFor: batas inklusif, makin cepat makin tinggi"
	)
	check(TM.rankFor(0 / 0) == 0 and TM.rankFor(-3) == 0, "rankFor: NaN/negatif = 0")
	check(
		approx(TM.agilityMultiplier(5), 1.1, 1e-9)
			and TM.agilityMultiplier(99) == 1.1
			and TM.agilityMultiplier(-4) == 1
			and TM.agilityMultiplier(0 / 0) == 1,
		"agility: +2%/peringkat, maks +10%"
	)
	-- Kelayakan: peringkat 5 harus mungkin pada kecepatan maksimum tanpa bonus, dan waktu minimum anti-teleport di bawahnya
	local pathMin = (TM.legLength() - 2 * TD.PassRadius) * TD.Checkpoints
	check(
		pathMin / 16 < TD.RankSeconds[5],
		`peringkat 5 ({TD.RankSeconds[5]} dtk) layak dicapai pada 16 stud/dtk (min lurus {string.format(
			"%.1f",
			pathMin / 16
		)} dtk)`
	)
	check(
		TD.MinRunSeconds <= pathMin / (16 * 1.1 * 1.2),
		"MinRunSeconds tidak menolak lari sah tercepat (Agility + ramuan)"
	)
	-- Selesai
	local st = TM.newState()
	local r1 = TM.complete(st, 4)
	check(
		not r1.accepted and st.runs == 0 and st.best == 0,
		"terlalu cepat (< MinRunSeconds) ditolak tanpa mengubah state"
	)
	local r2 = TM.complete(st, 18)
	check(
		r2.accepted
			and r2.rank == 1
			and r2.newRank
			and r2.stones == TD.RankStones[1]
			and st.best == 18,
		"lari 18 dtk: peringkat 1, Stone peringkat 1"
	)
	local r3 = TM.complete(st, 19)
	check(
		r3.accepted and not r3.newRank and r3.stones == 0 and st.best == 18 and st.runs == 2,
		"lebih lambat: terbaik tetap, tanpa Stone"
	)
	local r4 = TM.complete(st, 10.6)
	check(
		r4.rank == 4 and r4.stones == TD.RankStones[2] + TD.RankStones[3] + TD.RankStones[4],
		"melompat ke peringkat 4: Stone semua peringkat yang dilewati"
	)
	local r5 = TM.complete(st, 10.6)
	check(
		r5.stones == 0 and not r5.newRank,
		"peringkat yang sama lagi: tanpa Stone (tidak bisa diulang untuk Stone)"
	)
	check(
		not TM.complete(st, 0 / 0).accepted and not TM.complete(st, 999).accepted,
		"NaN dan di atas MaxRunSeconds ditolak"
	)
	-- Sanitasi
	local keep = { training = { best = 12, rank = 3, runs = 9 } }
	ISt.repair(keep)
	check(
		keep.training.best == 12 and keep.training.rank == 3 and keep.training.runs == 9,
		"repair: data latihan sah dipertahankan"
	)
	local lie = { training = { best = 25, rank = 5, runs = -1 } }
	ISt.repair(lie)
	check(
		lie.training.rank == 0 and lie.training.runs == 0,
		"repair: peringkat tidak boleh lebih tinggi dari yang dibuktikan waktu terbaik"
	)
	local junk = { training = { best = 1, rank = 99, runs = 0 / 0 } }
	ISt.repair(junk)
	check(
		junk.training.best == 0 and junk.training.rank == 0,
		"repair: waktu terbaik mustahil (di bawah minimum) dibuang"
	)
	local none = {}
	ISt.repair(none)
	check(
		none.training ~= nil and none.training.best == 0,
		"repair: profil lama tanpa latihan diberi default"
	)
end

-- M15: album koleksi
do
	print("")
	print("Album koleksi")
	local AM = shared("AlbumMath")
	local AD = shared("Data/Album")
	local GA = shared("GardenActions")
	local EA = shared("EggActions")
	local ISa = shared("InventorySanitize")
	local PMa = shared("ProductMath")
	local CosA = shared("Data/Cosmetics")

	local function newData(): any
		return {
			album = AM.newState(),
			spiritStones = 0,
			herbs = {},
			beasts = {},
			plots = {},
			eggs = {},
			hatchery = {},
			tier = 1,
			monetization = PMa.newState(),
		}
	end

	-- Katalog: 12 herbal x 6 varian, 15 kombinasi binatang, kosmetik yang tidak dijual (tanpa Collector)
	check(#AM.entries("herbs") == 72, "halaman Herb: 12 herbal x (normal + 5 mutasi)")
	check(
		#AM.entries("beasts") == 15,
		"halaman Beast: kelangkaan yang bisa muncul dari sarang (3+4+4+4)"
	)
	local free = 0
	for _, a in CosA.AuraColors do
		if a.productKey == nil then
			free += 1
		end
	end
	for _, t in CosA.Titles do
		if t.productKey == nil then
			free += 1
		end
	end
	check(
		#AM.entries("cosmetics") == free - 1,
		"halaman Cosmetics: semua hadiah gratis kecuali Collector"
	)
	for _, m in AD.Milestones do
		check(
			m.stones > 0 and m.percent >= 1 and m.percent <= 100,
			`tonggak {m.id}: Stone positif, persen 1-100`
		)
		check(
			m.titleId == nil or CosA.TitleById[m.titleId] ~= nil,
			`tonggak {m.id}: gelar ada di katalog`
		)
	end

	-- Pencatatan lewat aksi nyata
	local d = newData()
	d.plots["1"] =
		{ herbId = "moonleaf", plantedAt = 0, readyAt = 10, sizeId = 2, mutationId = "dewy" }
	d.plots["2"] = { herbId = "moonleaf", plantedAt = 0, readyAt = 10, sizeId = 2 }
	GA.harvest(d, 1, 100)
	GA.harvest(d, 2, 100)
	check(
		AM.found(d, "herbs", "moonleaf|dewy") and AM.found(d, "herbs", "moonleaf|normal"),
		"panen mencatat herbal normal dan bermutasi"
	)
	check(
		not AM.found(d, "herbs", "moonleaf|umbral"),
		"mutasi yang belum pernah dipanen tidak tercatat"
	)
	d.plots["3"] =
		{ herbId = "moonleaf", plantedAt = 0, readyAt = 1000, sizeId = 2, mutationId = "umbral" }
	GA.harvest(d, 3, 100)
	check(not AM.found(d, "herbs", "moonleaf|umbral"), "panen yang belum siap tidak mencatat")
	AM.noteHerb(d, "moonleaf", "bukan_mutasi")
	AM.noteHerb(d, "herbal_palsu", nil)
	check(
		not AM.found(d, "herbs", "moonleaf|bukan_mutasi"),
		"id mutasi/herbal tidak dikenal diabaikan"
	)
	d.hatchery["1"] =
		{ egg = { beastId = "spirit_wolf", rarity = 3, sizeId = 1 }, startedAt = 0, readyAt = 5 }
	EA.collect(d, 1, 10)
	check(AM.found(d, "beasts", "spirit_wolf|3"), "tetas mencatat binatang dan kelangkaannya")
	AM.noteBeast(d, "spirit_wolf", 6)
	check(
		not AM.found(d, "beasts", "spirit_wolf|6"),
		"kelangkaan yang tidak ada di sarangnya diabaikan"
	)
	check(
		GA.harvest({ plots = {}, herbs = {}, seeds = {}, spiritStones = 0 } :: any, 1, 1) == nil,
		"data uji lama tanpa album tetap jalan"
	)

	-- Persentase dan klaim
	local ok1, r1 = AM.claim(d, "herbs_25")
	check(not ok1 and r1 == "not_reached", "klaim sebelum tercapai ditolak")
	for i, e in AM.entries("herbs") do
		if i <= 18 then
			local id, variant = string.match(e, "^(.-)|(.*)$")
			AM.noteHerb(d, id, if variant == "normal" then nil else variant)
		end
	end
	check(AM.percent(d, "herbs") >= 25, "18 dari 72 herbal = 25%")
	local ok2, _, stones2 = AM.claim(d, "herbs_25")
	check(ok2 and stones2 == 200 and d.spiritStones == 200, "klaim tercapai: Stone masuk sekali")
	local ok3, r3 = AM.claim(d, "herbs_25")
	check(
		not ok3 and r3 == "already" and d.spiritStones == 200,
		"klaim ganda ditolak, Stone tidak bertambah"
	)
	check(select(2, AM.claim(d, 123)) == "bad_request", "id bukan string ditolak")
	check(select(2, AM.claim(d, "tidak_ada")) == "unknown", "id tonggak tidak dikenal ditolak")
	check(
		select(2, AM.claim({ spiritStones = 0 } :: any, "herbs_25")) == "no_data",
		"tanpa album: no_data"
	)

	-- Collector: semua halaman >= 50%
	local c = newData()
	for _, page in { "herbs", "beasts" } do
		local list = AM.entries(page)
		for i = 1, math.ceil(#list / 2) do
			local id, variant = string.match(list[i], "^(.-)|(.*)$")
			if page == "herbs" then
				AM.noteHerb(c, id, if variant == "normal" then nil else variant)
			else
				AM.noteBeast(c, id, tonumber(variant) :: number)
			end
		end
	end
	check(
		select(2, AM.claim(c, "collector")) == "not_reached",
		"Collector belum bisa tanpa halaman Cosmetics"
	)
	local cos = AM.entries("cosmetics")
	for i = 1, math.ceil(#cos / 2) do
		c.monetization.cosmetics.owned[cos[i]] = true
	end
	local okc, _, stonesc, titlec = AM.claim(c, "collector")
	check(
		okc
			and stonesc == 1000
			and titlec == "collector"
			and c.monetization.cosmetics.owned["title:collector"] == true,
		"Collector: Stone + gelar kosmetik"
	)
	check(
		AM.progress(c, "cosmetics") == math.ceil(#cos / 2),
		"gelar Collector tidak dihitung di halaman Cosmetics"
	)
	local capd = newData()
	capd.spiritStones = shared("Config").MaxStones
	for _, e in AM.entries("herbs") do
		local id, variant = string.match(e, "^(.-)|(.*)$")
		AM.noteHerb(capd, id, if variant == "normal" then nil else variant)
	end
	AM.claim(capd, "herbs_100")
	check(capd.spiritStones == shared("Config").MaxStones, "Stone dijepit ke batas aman")

	-- Sanitasi: buang entri palsu, pertahankan sah, isi dari inventaris lama
	local dirty: any = {
		album = {
			herbs = { moonleaf = { normal = true, hantu = true }, palsu = { normal = true } },
			beasts = { spirit_wolf = { ["3"] = true, ["9"] = true } },
			claimed = { herbs_25 = true, palsu = true },
		},
		herbs = { ["dewgrass|1|crimson"] = 2 },
		beasts = { { beastId = "spirit_chicken", rarity = 1, sizeId = 1, hatchedAt = 0 } },
	}
	ISa.repair(dirty)
	check(
		AM.found(dirty, "herbs", "moonleaf|normal")
			and not AM.found(dirty, "herbs", "moonleaf|hantu"),
		"repair: entri sah dipertahankan, palsu dibuang"
	)
	check(
		dirty.album.herbs.palsu == nil and not AM.found(dirty, "beasts", "spirit_wolf|9"),
		"repair: herbal/kelangkaan palsu dibuang"
	)
	check(
		dirty.album.claimed.herbs_25 == true and dirty.album.claimed.palsu == nil,
		"repair: hanya tonggak sah yang terklaim"
	)
	check(
		AM.found(dirty, "herbs", "dewgrass|crimson")
			and AM.found(dirty, "beasts", "spirit_chicken|1"),
		"repair: profil lama diisi dari inventaris"
	)
	local old: any = {}
	ISa.repair(old)
	check(
		old.album ~= nil and old.album.claimed ~= nil,
		"repair: profil tanpa album diberi default"
	)
end

-- M15: berkah senior
do
	print("")
	print("Berkah senior")
	local BM = shared("BlessingMath")
	local BD = shared("Data/Blessing")
	local CosB = shared("Data/Cosmetics")
	local ISb = shared("InventorySanitize")
	local PMb = shared("ProductMath")

	check(
		BD.SeniorMinTier > BD.NoviceMaxTier,
		"peran tidak tumpang tindih: pemberi di atas penerima"
	)
	check(
		BM.isSenior(5)
			and not BM.isSenior(4)
			and BM.isNovice(3)
			and not BM.isNovice(4)
			and not BM.isNovice(0),
		"peran menurut tingkat (5+ senior, 1-3 pemula, 4 tidak keduanya)"
	)
	check(
		BM.inRange(0, 0, BD.Radius, 0) and not BM.inRange(0, 0, BD.Radius + 0.01, 0),
		"jarak: tepat di radius masuk, sedikit di luar tidak"
	)
	check(
		BM.inRange(0, 0, 21, 21) and not BM.inRange(0, 0, 22, 22),
		"jarak datar memakai diagonal (x dan z)"
	)
	check(
		not BM.inRange(0, 0, 0 / 0, 0) and not BM.inRange(0, 0, math.huge, 0),
		"jarak NaN/tak hingga: di luar"
	)
	-- Hadiah: tetap, kosmetik ada di katalog, tidak dijual
	for _, r in BD.Rewards do
		local ok = if r.kind == "aura"
			then CosB.AuraById[r.cosmeticId] ~= nil
			else CosB.TitleById[r.cosmeticId] ~= nil
		check(ok, `hadiah {r.id}: kosmetik ada di katalog`)
	end
	check(
		CosB.AuraById.mentor.productKey == nil and CosB.TitleById.mentor.productKey == nil,
		"kosmetik Mentor tidak dijual"
	)
	check(
		BD.Rewards[1].merit == 500 and BD.Rewards[2].merit == 2000,
		"hadiah di 500 dan 2000 Merit"
	)
	check(
		BD.Rewards[2].merit > BD.DailyMeritCap,
		"hadiah 2000 butuh lebih dari satu hari (batas harian)"
	)

	-- Merit: batas harian, pergantian hari, nilai buruk
	local st = BM.newState()
	check(BM.award(st, 100, 1) == 1 and st.merit == 1 and st.dayMerit == 1, "1 detik = 1 Merit")
	check(
		BM.award(st, 100, 0 / 0) == 0 and BM.award(st, 100, -5) == 0 and BM.award(st, 100, 0) == 0,
		"detik NaN/negatif/nol: 0"
	)
	local capSt = BM.newState()
	local total = 0
	for _ = 1, BD.DailyMeritCap + 500 do
		total += BM.award(capSt, 100, 1)
	end
	check(
		total == BD.DailyMeritCap and capSt.merit == BD.DailyMeritCap,
		"Merit berhenti di batas harian"
	)
	check(BM.award(capSt, 101, 1) == 1 and capSt.dayMerit == 1, "hari UTC baru: batas harian pulih")
	check(
		BM.award(capSt, 100, 1) == 1,
		"hari mundur dianggap hari lain (reset), tidak ada celah merugikan"
	)
	local huge = BM.newState()
	huge.merit = BD.MaxMerit
	check(BM.award(huge, 1, 100) == 0 and huge.merit == BD.MaxMerit, "total Merit dijepit MaxMerit")

	-- Hadiah diberikan sekali per ambang
	local mon = PMb.newState()
	local rs = BM.newState()
	rs.merit = 499
	check(
		#BM.grantRewards(rs, mon) == 0 and next(mon.cosmetics.owned) == nil,
		"499 Merit: belum ada hadiah"
	)
	rs.merit = 500
	local g1 = BM.grantRewards(rs, mon)
	check(
		#g1 == 1 and g1[1] == "mentor_500" and mon.cosmetics.owned["aura:mentor"] == true,
		"500 Merit: aura Mentor"
	)
	check(#BM.grantRewards(rs, mon) == 0, "hadiah tidak diberikan dua kali")
	rs.merit = 2500
	local g2 = BM.grantRewards(rs, mon)
	check(
		#g2 == 1 and mon.cosmetics.owned["title:mentor"] == true,
		"2000 Merit: gelar Senior Mentor"
	)
	local both = BM.newState()
	both.merit = 5000
	check(
		#BM.grantRewards(both, PMb.newState()) == 2,
		"melompati ambang: semua hadiah yang terlewat diberikan"
	)

	-- Sanitasi
	local ok1: any =
		{ blessing = { merit = 600, day = 5, dayMerit = 10, rewards = { mentor_500 = true } } }
	ISb.repair(ok1)
	check(
		ok1.blessing.merit == 600 and ok1.blessing.rewards.mentor_500 == true,
		"repair: data sah dipertahankan"
	)
	local lie: any = { blessing = { merit = 100, rewards = { mentor_2000 = true, palsu = true } } }
	ISb.repair(lie)
	check(
		next(lie.blessing.rewards) == nil,
		"repair: hadiah yang tidak didukung Merit atau tidak dikenal dibuang"
	)
	local junk: any =
		{ blessing = { merit = 0 / 0, day = math.huge, dayMerit = -9, rewards = "x" } }
	ISb.repair(junk)
	check(
		junk.blessing.merit == 0 and junk.blessing.dayMerit == 0 and junk.blessing.day <= 1e9,
		"repair: angka rusak dijepit"
	)
	local clamp: any = { blessing = { merit = 1e12, dayMerit = 1e9 } }
	ISb.repair(clamp)
	check(
		clamp.blessing.merit == BD.MaxMerit and clamp.blessing.dayMerit == BD.DailyMeritCap,
		"repair: Merit dan Merit harian dijepit"
	)
	local none: any = {}
	ISb.repair(none)
	check(none.blessing ~= nil and none.blessing.merit == 0, "repair: profil lama diberi default")

	-- Server: bonus berkah lewat sumber "blessing" (di luar skor King), ikut pengali pemula/penguat seperti meditasinya
	local cult = fs.readFile("src/server/Cultivation.luau")
	check(
		string.find(cult, '"blessing"', 1, true) ~= nil
			and string.find(cult, "blessing = true", 1, true) == nil,
		"Cultivation: sumber blessing ada dan ikut pengali meditasi (tidak di daftar tanpa pengali)"
	)
end

print("")
print("M19 pengaturan pemain")
do
	local SM = shared("SettingsMath")
	local SD = shared("Data/Settings")
	local IS = shared("InventorySanitize")

	local d = SM.newState()
	local allDefaults = true
	for _, def in SD.Defs do
		if d[def.key] ~= def.default then
			allDefaults = false
		end
	end
	check(
		allDefaults and #SD.Defs == 6,
		"settings: newState memuat semua kunci dengan nilai bawaan"
	)

	-- coerce: tipe, NaN, tak hingga, rentang, kelipatan step
	local sfx = SD.ByKey.sfx
	check(
		SM.coerce(sfx, "1") == nil and SM.coerce(sfx, true) == nil,
		"settings: angka menolak string/boolean"
	)
	check(
		SM.coerce(sfx, 0 / 0) == nil and SM.coerce(sfx, math.huge) == nil,
		"settings: NaN dan tak hingga ditolak"
	)
	check(SM.coerce(sfx, 5) == 1 and SM.coerce(sfx, -3) == 0, "settings: angka dijepit ke rentang")
	check(SM.coerce(sfx, 0.33) == 0.3, "settings: angka dibulatkan ke kelipatan step")
	check(
		SM.coerce(SD.ByKey.reduceMotion, 1) == nil
			and SM.coerce(SD.ByKey.reduceMotion, true) == true,
		"settings: boolean hanya menerima boolean"
	)

	-- set: kunci asing / tipe salah tidak mengubah keadaan
	local s = SM.newState()
	local ok1, why1 = SM.set(s, "admin", true)
	local ok2, why2 = SM.set(s, 5, true)
	local ok3, why3 = SM.set(s, "uiScale", "besar")
	check(
		not ok1 and why1 == "bad_key" and not ok2 and why2 == "bad_key",
		"settings: kunci asing/bukan string ditolak"
	)
	check(
		not ok3 and why3 == "bad_value" and s.uiScale == 1 and s.admin == nil,
		"settings: nilai salah tidak mengubah state"
	)
	check(SM.set(s, "uiScale", 1.2) and s.uiScale == 1.2, "settings: perubahan sah tersimpan")
	check(SM.set(s, "uiScale", 9) and s.uiScale == 1.2, "settings: nilai di luar rentang dijepit")

	-- sanitize / repair profil
	local clean =
		SM.sanitize({ sfx = "keras", uiScale = 0.1, markers = false, evil = true, colorblind = 3 })
	check(
		clean.sfx == 1
			and clean.uiScale == 0.8
			and clean.markers == false
			and clean.evil == nil
			and clean.colorblind == false,
		"settings: sanitize memperbaiki tipe, rentang, kunci asing"
	)
	local profile: any = { settings = { lowFx = true, sfx = 0.5 } }
	IS.repair(profile)
	check(
		profile.settings.lowFx == true
			and profile.settings.sfx == 0.5
			and profile.settings.uiScale == 1,
		"repair: pengaturan dipertahankan, kunci hilang diberi bawaan"
	)
	local old: any = {}
	IS.repair(old)
	check(
		old.settings ~= nil and old.settings.reduceMotion == false,
		"repair: profil lama diberi pengaturan bawaan"
	)

	-- remote terdaftar; server memakai Limiter + SettingsMath.set; klien tidak menulis data langsung
	check(
		string.find(fs.readFile("src/shared/Remotes.luau"), '"SetSetting"', 1, true) ~= nil,
		"settings: remote SetSetting terdaftar"
	)
	local srv = fs.readFile("src/server/Settings.luau")
	check(
		string.find(srv, "Limiter.consume", 1, true) ~= nil
			and string.find(srv, "SettingsMath.set", 1, true) ~= nil,
		"settings: handler server memakai Limiter dan SettingsMath.set"
	)
end

print("")
print("M19 kode tebus")
do
	local CM = shared("CodesMath")
	local CD = shared("Data/Codes")
	local IS = shared("InventorySanitize")
	local list = {
		{ id = "welcome", code = "WELCOME-1", stones = 100 },
		{ id = "later", code = "LATER", stones = 50, startsAt = 2000 },
		{ id = "old", code = "OLD", stones = 50, expiresAt = 500 },
	}
	check(
		CM.normalize("  welcome-1 ") == "WELCOME-1",
		"codes: normalisasi huruf besar dan spasi tepi"
	)
	check(
		CM.normalize(5) == nil
			and CM.normalize("") == nil
			and CM.normalize("a b") == nil
			and CM.normalize("a;b") == nil,
		"codes: input aneh ditolak"
	)
	check(
		CM.normalize(string.rep("A", 33)) == nil and CM.normalize(string.rep("A", 32)) ~= nil,
		"codes: batas panjang 32"
	)

	local s = CM.newState()
	local ok, why, stones = CM.redeem(s, 1000, "welcome-1", list)
	check(
		ok and why == nil and stones == 100 and s.used.welcome == true,
		"codes: kode sah memberi Stone dan tercatat"
	)
	local ok2, why2 = CM.redeem(s, 1000, "WELCOME-1", list)
	check(not ok2 and why2 == "already", "codes: kode sama tidak bisa dua kali")
	local _, whyU = CM.redeem(s, 1000, "NOPE", list)
	local _, whyN = CM.redeem(s, 1000, "LATER", list)
	local _, whyE = CM.redeem(s, 1000, "OLD", list)
	local _, whyB = CM.redeem(s, 1000, 42, list)
	check(
		whyU == "unknown" and whyN == "not_yet" and whyE == "expired" and whyB == "bad_input",
		"codes: alasan penolakan benar"
	)
	check(
		s.used.later == nil and s.used.old == nil,
		"codes: penolakan tidak menandai kode terpakai"
	)
	local s2 = CM.newState()
	check(
		CM.redeem(s2, 1000, "WELCOME-1", list) == true,
		"codes: akun lain bisa memakai kode yang sama"
	)
	check(
		CD.List == nil,
		"codes: daftar kode tidak ada di shared (klien bisa membaca ReplicatedStorage)"
	)
	local serverList = load("src/server/CodesList.luau")
	check(#serverList == 0, "codes: daftar server bawaan kosong (kode promosi ditambah pemilik)")
	for _, entry in serverList do
		check(
			entry.stones > 0 and entry.code == string.upper(entry.code),
			`codes: entri {entry.id} sah`
		)
	end

	local f = { count = 0, windowStart = 0 }
	for _ = 1, CD.MaxFailures do
		check(CM.allowAttempt(f, 10), "codes: percobaan sebelum batas diizinkan")
		CM.noteFailure(f, 10)
	end
	check(not CM.allowAttempt(f, 10), "codes: setelah batas salah ketik, ditahan")
	check(
		CM.allowAttempt(f, 10 + CD.FailureWindowSeconds),
		"codes: jendela habis, boleh mencoba lagi"
	)

	local profile: any =
		{ codes = { used = { ok = true, [5] = true, bad = "x", [string.rep("z", 65)] = true } } }
	IS.repair(profile)
	check(
		profile.codes.used.ok == true
			and profile.codes.used.bad == nil
			and next(profile.codes.used, "ok") == nil,
		"repair: kode terpakai dibersihkan"
	)
	local old: any = {}
	IS.repair(old)
	check(
		old.codes ~= nil and next(old.codes.used) == nil,
		"repair: profil lama diberi keadaan kode kosong"
	)

	local srv = fs.readFile("src/server/Codes.luau")
	check(
		string.find(srv, "Limiter.consume", 1, true) ~= nil
			and string.find(srv, "CodesMath.redeem", 1, true) ~= nil
			and string.find(srv, "Config.MaxStones", 1, true) ~= nil
			and string.find(srv, "CodesList", 1, true) ~= nil
			and string.find(srv, 'reason = "full"', 1, true) ~= nil,
		"codes: server memakai Limiter, CodesMath.redeem, dan batas Stone"
	)
	check(string.find(srv, "grantQi", 1, true) == nil, "codes: hadiah bukan Qi")
	check(
		string.find(fs.readFile("src/shared/Remotes.luau"), '"RedeemCode"', 1, true) ~= nil,
		"codes: remote RedeemCode terdaftar"
	)
end

print("")
print("M19 layar muat, layar pendek, gamepad")
do
	local USM = shared("UiScaleMath")
	check(USM.menuFit(900, 10) == 1, "menuFit: layar tinggi tidak mengecilkan kolom")
	local short = USM.menuFit(300, 10)
	check(
		short < 1 and short >= USM.MenuMinFit,
		"menuFit: layar pendek mengecilkan, tidak di bawah batas"
	)
	-- M24: kisi dua kolom. 10 tombol = 5 baris; 9 tombol tetap 5 baris; 1 tombol = 1 baris.
	check(
		USM.MenuColumns == 2
			and USM.menuRows(10) == 5
			and USM.menuRows(9) == 5
			and USM.menuRows(1) == 1
			and USM.menuRows(0) == 0
			and USM.menuHeight(0) == 0
			and USM.menuWidth() == 2 * USM.MenuButtonSize + USM.MenuGap,
		"kisi menu: baris dan ukuran dihitung dari 2 kolom"
	)
	local content = 5 * USM.MenuButtonSize + 4 * USM.MenuGap
	check(USM.menuHeight(10) == content, "kisi menu: tinggi 10 tombol = 5 baris")
	-- M24: tata letak HUD tidak saling tumpang pada ukuran desain.
	do
		local H = USM.Hud
		local W, Hh = USM.DesignWidth, USM.DesignHeight
		-- Review pemilik 2026-12-09: tengah layar hanya notifikasi; status di kolom kiri, aksi di kanan bawah.
		local y, stacked = 0, true
		for _, slot in USM.LeftOrder do
			stacked = stacked and USM.leftY(slot) == y
			y += USM.leftHeight(slot) + H.gap
		end
		check(
			stacked and #USM.LeftOrder == 4 and USM.LeftOrder[1] == "card",
			"HUD kiri: kartu, chip, pelacak, banner bertumpuk tanpa tumpang, kartu paling atas"
		)
		-- Pada lebar desain kolom kiri dan toast berbagi rentang X, jadi pemisahnya vertikal: wadah toast
		-- (3 entri dalam toastHeight) selesai sebelum kolom kiri mulai.
		check(
			USM.toastY() + H.toastHeight + H.gap <= H.leftTopScale * Hh,
			"HUD kiri: kolom status mulai di bawah wadah toast pada tinggi desain"
		)
		check(
			H.leftTopScale >= 0.3 and H.leftTopScale * Hh + y - H.gap <= Hh - H.bottom,
			"HUD kiri: mulai di sepertiga layar dan seluruh kolom muat pada tinggi desain (tinggi chat tidak diuji)"
		)
		check(
			USM.toastY() == H.margin and USM.toastY() + H.toastHeight <= Hh - USM.floatBottom() - 60,
			"HUD tengah: toast di atas, tidak turun ke teks melayang di atas hotbar"
		)
		check(USM.floatBottom() >= H.bottom + H.slot, "HUD: teks melayang mulai di atas hotbar")
		local stack = USM.actionStackHeight(H.actionSlots)
		check(
			stack == 3 * H.actionHeight + 2 * H.gap and USM.actionStackHeight(0) == 0,
			"tumpukan aksi: tinggi 3 tombol + 2 celah"
		)
		check(
			USM.actionRight(false, 0.6) == H.margin
				and USM.actionRight(true, 1) * 1 >= 170
				and USM.actionRight(true, 0.5) * 0.5 >= 170
				and USM.actionRight(true, 0 / 0) == USM.actionRight(true, 1),
			"tumpukan aksi: tepi kanan; di sentuh >= 170 piksel layar untuk tombol lompat pada skala berapa pun"
		)
		-- Kisi menu terpusat vertikal: setelah menuFit, tepi bawahnya harus di atas tumpukan aksi.
		for _, height in { Hh, 760, 560 } do
			local fit = USM.menuFit(USM.menuAvailable(height), 10)
			local menuBottom = height / 2 + USM.menuHeight(10) * fit / 2
			check(
				fit >= USM.MenuMinFit and menuBottom <= height - H.bottom - stack,
				`kisi menu tidak menabrak tumpukan aksi pada tinggi {height}`
			)
		end
		local hotbarRight = W / 2 + USM.hotbarWidth(10) / 2
		check(
			USM.actionBottom(false) == H.bottom and USM.actionBottom(true) >= H.bottom + H.slot,
			"tumpukan aksi: di sentuh berada di atas hotbar (bisa bergeser ke atasnya)"
		)
		check(
			hotbarRight <= W - USM.actionRight(false, 1) - 170,
			"tumpukan aksi (lebar ~170) tidak menabrak hotbar pada lebar desain"
		)
		check(
			USM.hotbarWidth(10) == 10 * H.slot + 9 * H.slotGap
				and USM.hotbarWidth(10) <= W - 2 * (H.margin + USM.menuWidth()),
			"HUD: hotbar 10 slot muat di antara kisi menu pada lebar desain"
		)
	end
	check(
		USM.menuFit(content + USM.MenuMargin, 10) == 1 and USM.menuFit(100, 10) == USM.MenuMinFit,
		"menuFit: pas dan batas bawah"
	)
	check(
		USM.menuFit(0 / 0, 10) == 1 and USM.menuFit(500, 0) == 1 and USM.menuFit(-5, 3) == 1,
		"menuFit: input aneh aman"
	)

	local LD = shared("Data/Loading")
	check(
		#LD.Tips >= 3 and LD.TimeoutSeconds > LD.MinSeconds and LD.FadeSeconds > 0,
		"loading: data sah"
	)
	for _, tip in LD.Tips do
		check(type(tip) == "string" and #tip > 0 and #tip < 100, "loading: tips pendek")
	end
	local proj = fs.readFile("default.project.json")
	check(
		string.find(proj, "ReplicatedFirst", 1, true) ~= nil
			and string.find(proj, "src/loading", 1, true) ~= nil,
		"loading: dipetakan ke ReplicatedFirst"
	)
	local ld = fs.readFile("src/loading/Loading.client.luau")
	check(
		string.find(ld, "RemoveDefaultLoadingScreen", 1, true) ~= nil
			and string.find(ld, "TimeoutSeconds", 1, true) ~= nil,
		"loading: layar bawaan dicopot dan ada batas waktu"
	)
	check(
		string.find(fs.readFile("src/client/Main.client.luau"), 'SetAttribute("AuroReady"', 1, true)
			~= nil,
		"loading: Main menandai siap"
	)

	local kit = fs.readFile("src/client/UiKit.luau")
	check(
		string.find(kit, "GuiService.SelectedObject", 1, true) ~= nil
			and string.find(kit, "ButtonY", 1, true) ~= nil
			and string.find(kit, "UiScaleMath.menuFit", 1, true) ~= nil,
		"UiKit: fokus gamepad, tombol Y, dan skala kolom menu"
	)
end

print("")
print("M20 rotasi Spirit Vein")
do
	local SVM = shared("SpiritVeinMath")
	local VD = shared("Data/SpiritVein")
	check(
		VD.MaxHoldSeconds > 0 and VD.MaxHoldSeconds < VD.SlotSeconds,
		"vein: batas pegang positif dan lebih pendek dari satu slot"
	)
	local function ids(set)
		local out = {}
		for id in set do
			table.insert(out, id)
		end
		table.sort(out)
		return table.concat(out, ",")
	end
	-- 3 pemegang lama (since 0) + 1 pendatang (since 200) pada now=200, batas 150
	local claims = {
		{ id = 1, since = 0 },
		{ id = 2, since = 0 },
		{ id = 3, since = 0 },
		{ id = 4, since = 200 },
	}
	check(
		ids(SVM.winnersRotating(claims, 3, 200, 150)) == "1,2,4",
		"vein: pendatang menang, satu pemegang lama menyerahkan kursi"
	)
	check(
		ids(SVM.winnersRotating(claims, 3, 100, 150)) == "1,2,3",
		"vein: belum lewat batas, urutan biasa"
	)
	check(
		ids(SVM.winnersRotating({ { id = 1, since = 0 } }, 3, 9999, 150)) == "1",
		"vein: tanpa rebutan pemegang lama tetap dapat bonus"
	)
	check(ids(SVM.winnersRotating({
		{ id = 1, since = 0 },
		{ id = 2, since = 0 },
		{ id = 3, since = 0 },
		{ id = 4, since = 0 },
	}, 3, 9999, 150)) == "1,2,3", "vein: semua lama dan penuh: tetap kapasitas")
	local manyFresh = {
		{ id = 1, since = 0 },
		{ id = 5, since = 190 },
		{ id = 6, since = 191 },
		{ id = 7, since = 192 },
		{ id = 8, since = 193 },
	}
	check(
		ids(SVM.winnersRotating(manyFresh, 3, 200, 150)) == "5,6,7",
		"vein: pendatang penuh mengalahkan pemegang lama"
	)
	check(
		string.find(fs.readFile("src/server/SpiritVein.luau"), "winnersRotating", 1, true) ~= nil,
		"vein: server memakai rotasi"
	)
	check(
		string.find(fs.readFile("src/server/SpiritVein.luau"), "since[player] = stepTime", 1, true)
			~= nil,
		"vein: yang digeser rotasi masuk belakang antrean"
	)
	check(
		string.find(fs.readFile("src/client/StoreUi.luau"), "mon.cosmetics.sword}", 1, true) ~= nil,
		"toko: tanda segar mencakup pedang terpilih"
	)
end

------------------------------------------------------------------ M22: upgrade stasiun
print("")
print("M22 upgrade stasiun")
local function testM22()
	local UD = shared("Data/Upgrades")
	local UM = shared("UpgradeMath")
	local GM = shared("GardenMath")
	local FM = shared("FurnaceMath")
	local EM = shared("EggMath")
	local WLd = shared("Data/WorldLayout")
	local WMu = shared("WorldMath")
	local Cfgu = shared("Config")
	local FDu = shared("Data/Furnace")
	local NDu = shared("Data/Nest")
	local ISu = shared("InventorySanitize")

	-- Integritas data: level 1 gratis, biaya dan tier naik, kapasitas tidak turun, tepat 5 level.
	for _, kind in UD.Kinds do
		local levels = UD.get(kind).levels
		local ok = #levels == UD.MaxLevel and levels[1].cost == 0
		for i = 2, #levels do
			if
				levels[i].cost <= levels[i - 1].cost
				or levels[i].minTier < levels[i - 1].minTier
				or levels[i].capacity < levels[i - 1].capacity
				or levels[i].minTier < 1
				or levels[i].minTier > 8
			then
				ok = false
			end
		end
		check(
			ok,
			`upgrade {kind}: 5 level, level 1 gratis, biaya naik ketat, tier/kapasitas tidak turun`
		)
	end
	check(
		UD.get("garden").levels[5].capacity == Cfgu.PlotsPerIsland
			and Cfgu.PlotsPerIsland == WMu.MaxPlots,
		"petak level 5 = 16 = slot fisik per pulau = WorldMath.MaxPlots"
	)
	check(
		UD.maxCapacity("furnace") == FDu.MaxSlots and UD.maxCapacity("altar") == NDu.HatchSlotsMax,
		"kapasitas maksimum tungku/altar (level 5 + pass) = batas data (Furnace.MaxSlots, Nest.HatchSlotsMax)"
	)
	local altarOk = true
	for i, lv in UD.get("altar").levels do
		if i == 1 then
			altarOk = altarOk and lv.shrine == nil
		else
			local sh = WLd.pilgrimRoad.shrines[i - 1]
			altarOk = altarOk and sh ~= nil and lv.shrine == sh.id and lv.minTier == sh.minTier
		end
	end
	check(altarOk, "altar level 2-5 memakai kuil 1-4 dan minTier sama dengan kuil")
	check(
		UD.get("furnace").levels[3].batch == 3
			and UD.get("furnace").levels[5].batch == 5
			and UD.get("furnace").levels[5].speed == 1.2
			and UD.get("altar").levels[3].speed == 1.15
			and UD.get("altar").levels[5].speed == 1.3,
		"efek: tungku borongan 3/5 + 20% cepat, altar 15% / 30% cepat"
	)
	local noRobux = true
	for _, kind in UD.Kinds do
		for _, lv in UD.get(kind).levels do
			if (lv :: any).robux ~= nil or (lv :: any).robloxId ~= nil then
				noRobux = false
			end
		end
	end
	check(noRobux, "upgrade hanya dengan Spirit Stone (tanpa Robux)")

	-- Level dan efek.
	check(
		UM.level({ tier = 1 }, "garden") == 1 and UM.level({ tier = 4 }, "garden") == 2,
		"tanpa data upgrades: level setara kapasitas lama (tier >= 4 = level 2)"
	)
	check(
		UM.level({ tier = 1, upgrades = { garden = 99 } }, "garden") == 5
			and UM.level({ tier = 1, upgrades = { garden = 0 / 0 } }, "garden") == 1
			and UM.level({ tier = 1, upgrades = { garden = -3 } }, "garden") == 1,
		"level dijepit 1..5, NaN -> bawaan"
	)
	check(
		UM.furnaceBatch({ tier = 4, upgrades = { furnace = 3 } }) == 3
			and UM.furnaceBatch({ tier = 4, upgrades = { furnace = 2 } }) == 1
			and UM.speed({ tier = 7, upgrades = { altar = 5 } }, "altar") == 1.3
			and UM.speed({ tier = 7, upgrades = { altar = 1 } }, "altar") == 1,
		"borongan dan kecepatan dari level"
	)

	-- check / purchase: tiap alasan, urutan, dan efek.
	local function mk(tier: number, stones: number, ups: any)
		return {
			tier = tier,
			spiritStones = stones,
			upgrades = ups or { garden = 1, furnace = 1, altar = 1 },
		}
	end
	local d = mk(3, 100, nil)
	local ok1, why1 = UM.purchase(d, "garden")
	check(
		not ok1 and why1 == "not_enough_stones" and d.spiritStones == 100 and d.upgrades.garden == 1,
		"Stone 100 < biaya 400: ditolak, Stone dan level tidak berubah"
	)
	d = mk(1, 999, nil)
	local ok2, why2 = UM.purchase(d, "garden")
	check(
		not ok2 and why2 == "tier_too_low" and d.spiritStones == 999 and d.upgrades.garden == 1,
		"tier kurang: ditolak, Stone dan level tidak berubah"
	)
	d = mk(2, 399, nil)
	local ok3, why3 = UM.purchase(d, "garden")
	check(
		not ok3 and why3 == "not_enough_stones" and d.spiritStones == 399,
		"Stone kurang 1: ditolak"
	)
	d = mk(2, 400, nil)
	local ok4, why4, lv4 = UM.purchase(d, "garden")
	check(
		ok4 and why4 == nil and lv4 == 2 and d.spiritStones == 0 and d.upgrades.garden == 2,
		"Stone pas: level naik, Stone terpotong biaya"
	)
	check(GM.plotCapacity(UM.level(d, "garden")) == 6, "petak level 2 = 6 petak")
	local ok5, why5 = UM.purchase(mk(8, 1e9, { garden = 5, furnace = 1, altar = 1 }), "garden")
	check(not ok5 and why5 == "max_level", "level maksimum: ditolak")
	local ok6, why6 = UM.purchase(mk(8, 1e9, nil), "bogus" :: any)
	check(not ok6 and why6 == "bad_kind", "jenis tidak dikenal: ditolak")
	local ok7, why7 = UM.purchase(mk(8, 1e9, nil), 5 :: any)
	check(not ok7 and why7 == "bad_kind", "jenis bukan string: ditolak")
	d = mk(3, 1e9, nil)
	local ok8, why8 = UM.purchase(d, "altar", nil)
	check(
		not ok8 and why8 == "wrong_shrine" and d.upgrades.altar == 1,
		"altar tanpa dekat kuil: ditolak"
	)
	local ok9, why9 = UM.purchase(d, "altar", 2)
	check(not ok9 and why9 == "wrong_shrine", "altar di kuil yang salah: ditolak")
	local ok10, _, lv10 = UM.purchase(d, "altar", 1)
	check(
		ok10 and lv10 == 2 and EM.hatchSlots(UM.level(d, "altar")) == 2,
		"altar di kuil 1: level 2 = 2 slot tetas"
	)
	local ok11, why11 = UM.purchase(d, "altar", 2)
	check(not ok11 and why11 == "tier_too_low", "altar L3 butuh tier 4 walau di kuil 2")
	d.tier = 4
	local ok12, _, lv12 = UM.purchase(d, "altar", 2)
	check(
		ok12 and lv12 == 3 and UM.speed(d, "altar") == 1.15,
		"altar L3 di kuil 2 + tier 4: 15% lebih cepat"
	)
	-- Tiap pembelian hanya menyentuh satu stasiun.
	check(
		d.upgrades.garden == 1 and d.upgrades.furnace == 1,
		"pembelian altar tidak mengubah stasiun lain"
	)
	-- Stone NaN tidak lolos.
	local ok13, why13 = UM.purchase(mk(8, 0 / 0, nil), "garden")
	check(not ok13 and why13 == "not_enough_stones", "Stone NaN: ditolak")
	-- Tanpa tabel upgrades (profil mentah): pembelian membuatnya dari level lama.
	local raw = { tier = 4, spiritStones = 1e6 }
	local okr = UM.purchase(raw, "furnace")
	check(
		okr and raw.upgrades.furnace == 3 and raw.upgrades.garden == 2,
		"tanpa tabel upgrades: dibuat dari level setara kapasitas lama lalu naik"
	)

	-- Migrasi v1 -> v2: kapasitas sesudah >= sebelum untuk semua tier dan pass; idempoten.
	local function oldPlots(tier: number, pass: boolean)
		return math.min(4 + ((tier >= 4 or pass) and 2 or 0), 6)
	end
	local function oldFurnace(tier: number, pass: boolean)
		if tier < 2 then
			return 0
		end
		return 1 + ((tier >= 4 or pass) and 1 or 0)
	end
	local function oldHatch(tier: number, pass: boolean)
		return 1 + ((tier >= 4 or pass) and 1 or 0)
	end
	local migrated = true
	for tier = 1, 8 do
		for _, pass in { false, true } do
			local lv = UM.legacyLevels(tier)
			local again = UM.legacyLevels(tier)
			if
				GM.plotCapacity(lv.garden, pass) < oldPlots(tier, pass)
				or FM.slotCapacity(tier, lv.furnace, pass) < oldFurnace(tier, pass)
				or EM.hatchSlots(lv.altar, pass) < oldHatch(tier, pass)
				or again.garden ~= lv.garden
				or again.furnace ~= lv.furnace
				or again.altar ~= lv.altar
			then
				migrated = false
			end
		end
	end
	check(
		migrated,
		"legacyLevels: kapasitas sesudah >= sebelum (tier 1-8, dengan/tanpa pass); fungsi murni, hasil sama bila diulang"
	)
	local initSrc = fs.readFile("src/server/PlayerData/init.luau")
	local tmplSrc = fs.readFile("src/server/PlayerData/Template.luau")
	check(
		string.find(initSrc, "data.dataVersion < 2", 1, true) ~= nil
			and string.find(initSrc, "UpgradeMath.legacyLevels(data.tier)", 1, true) ~= nil
			and string.find(tmplSrc, "dataVersion = 2", 1, true) ~= nil
			and string.find(
					tmplSrc,
					"upgrades = { garden = 1, furnace = 1, altar = 1 }",
					1,
					true
				)
				~= nil,
		"sumber memuat: dataVersion 2 + migrasi legacyLevels + Template default level 1 (hanya cek teks)"
	)

	-- Sanitasi: level rusak dijepit; kunci slot sampai batas baru.
	local dirtyU =
		{ tier = 5, upgrades = { garden = 7.8, furnace = "x", altar = -2 }, spiritStones = 1 }
	local repsU = ISu.repair(dirtyU)
	check(
		dirtyU.upgrades.garden == 5
			and dirtyU.upgrades.furnace == 2
			and dirtyU.upgrades.altar == 1
			and #repsU >= 3,
		"sanitasi upgrades: angka dijepit 1..5, bukan angka -> level setara kapasitas lama (tier >= 4 = 2)"
	)
	local dirtyU2 = { tier = 1, upgrades = "rusak", spiritStones = 1 }
	ISu.repair(dirtyU2)
	check(
		type(dirtyU2.upgrades) == "table" and dirtyU2.upgrades.garden == 1,
		"sanitasi upgrades: bukan tabel -> level bawaan"
	)
	local plotsU = { tier = 1, spiritStones = 1, plots = {} }
	plotsU.plots["16"] = { herbId = "moonleaf", plantedAt = 1, readyAt = 2, sizeId = 3 }
	plotsU.plots["17"] = { herbId = "moonleaf", plantedAt = 1, readyAt = 2, sizeId = 3 }
	ISu.repair(plotsU)
	check(
		plotsU.plots["16"] ~= nil and plotsU.plots["17"] == nil,
		"sanitasi petak: slot 16 sah, 17 dibuang"
	)

	-- Borongan tungku (level 3: 3 herbal sejenis per slot; level 5: 5). Waktu x jumlah, Qi per jam tetap.
	local FAu = shared("FurnaceActions")
	local key = "moonleaf|3|none"
	local function furn(level: number, herbs: number)
		return {
			tier = 5,
			level = 1,
			qi = 0,
			upgrades = { garden = 1, furnace = level, altar = 1 },
			herbs = { [key] = herbs },
			pills = {},
			furnace = {},
		}
	end
	local f1 = furn(3, 5)
	local okb, whyb = FAu.brewQi(f1, 1, key, 1000, 1, 3)
	local brewed = f1.furnace["1"]
	check(
		okb and whyb == nil and f1.herbs[key] == 2 and brewed.count == 3,
		"borongan 3: 3 herbal terpakai, brew.count = 3"
	)
	check(
		brewed.readyAt - brewed.startedAt == FM.brewSeconds("moonleaf", 3, 1, 3)
			and brewed.readyAt - brewed.startedAt == FM.brewSeconds("moonleaf", 3, 1, 1) * 3,
		"borongan 3: waktu seduh = 3 x satu herbal (tanpa Qi/jam tambahan)"
	)
	check(FAu.collect(f1, 1, 1000) == nil, "borongan: belum siap di awal")
	check(
		FAu.collect(f1, 1, brewed.readyAt) == brewed.output
			and f1.pills[brewed.output] == 3
			and f1.furnace["1"] == nil,
		"borongan: hasil 3 pil Qi sejenis saat siap, slot kosong"
	)
	local f2 = furn(3, 5)
	local okc, whyc = FAu.brewQi(f2, 1, key, 1000, 1, 4)
	check(
		not okc and whyc == "bad_count" and f2.herbs[key] == 5 and next(f2.furnace) == nil,
		"borongan 4 di level 3 (batas 3): bad_count, herbal utuh"
	)
	for _, bad in { 0, -1, 1.5, 0 / 0, math.huge, "3" } do
		local fb = furn(5, 9)
		local okd, whyd = FAu.brewQi(fb, 1, key, 1000, 1, bad :: any)
		check(
			not okd and whyd == "bad_count" and fb.herbs[key] == 9 and next(fb.furnace) == nil,
			`borongan count {tostring(bad)}: bad_count, tak ada yang terpakai`
		)
	end
	local f3 = furn(2, 9)
	local oke, whye = FAu.brewQi(f3, 1, key, 1000, 1, 2)
	check(
		not oke and whye == "bad_count" and f3.herbs[key] == 9,
		"level 2 tidak punya borongan: count 2 ditolak"
	)
	local f4 = furn(5, 2)
	local okf, whyf = FAu.brewQi(f4, 1, key, 1000, 1, 5)
	check(
		not okf and whyf == "no_herb" and f4.herbs[key] == 2,
		"borongan 5 dengan 2 herbal: no_herb, herbal utuh"
	)
	local okg = FAu.brewQi(furn(5, 9), 1, key, 1000, 1, 5)
	check(okg, "borongan 5 di level 5 berhasil")
	local f5 = furn(1, 3)
	FAu.brewQi(f5, 1, key, 1000, 1, nil)
	check(
		f5.herbs[key] == 2 and f5.furnace["1"].count == nil,
		"tanpa count: 1 herbal, brew.count = nil (profil lama sah)"
	)
	local f6 = furn(5, 9)
	FAu.brewQi(f6, 1, key, 1000, 1.2, 5)
	check(
		f6.furnace["1"].readyAt - 1000 < FM.brewSeconds("moonleaf", 3, 1, 5),
		"tungku level 5: kecepatan 1,2 memperpendek borongan"
	)
	local furnaceSrc = fs.readFile("src/server/Furnace.luau")
	check(
		string.find(furnaceSrc, 'UpgradeMath.speed(data, "furnace")', 1, true) ~= nil
			and string.find(
					fs.readFile("src/server/Hatch.luau"),
					'UpgradeMath.speed(data, "altar")',
					1,
					true
				)
				~= nil,
		"sumber memuat: kecepatan upgrade tungku dan altar dipakai saat seduh/tetas (hanya cek teks)"
	)
	local egg = { beastId = "spirit_chicken", rarity = 1, sizeId = 3 }
	check(
		EM.hatchSeconds(egg, 1.3) < EM.hatchSeconds(egg, 1)
			and EM.hatchSeconds(egg, 1.3) >= math.floor(EM.hatchSeconds(egg, 1) / 1.3),
		"altar level 5: tetas 30% lebih cepat"
	)
	-- Sanitasi seduhan borongan.
	local sb = {
		tier = 5,
		spiritStones = 1,
		furnace = {
			["1"] = { kind = "qi", startedAt = 1, readyAt = 5, output = "qi|20", count = 3 },
			["2"] = { kind = "qi", startedAt = 1, readyAt = 5, output = "qi|20", count = 9 },
			["3"] = {
				kind = "breakthrough",
				startedAt = 1,
				readyAt = 5,
				output = "breakthrough",
				count = 2,
			},
			["4"] = { kind = "qi", startedAt = 1, readyAt = 5, output = "qi|20", count = 1.5 },
		},
	}
	ISu.repair(sb)
	check(
		sb.furnace["1"] ~= nil
			and sb.furnace["2"] == nil
			and sb.furnace["3"] == nil
			and sb.furnace["4"] == nil,
		"sanitasi seduhan: count 2..5 untuk pil Qi sah; 9, pecahan, atau pada Pil Terobosan dibuang"
	)

	-- FinishTimer (Robux) ditolak untuk seduhan borongan: satu pembelian tidak boleh menghasilkan sampai 5 pil.
	local PMu = shared("ProductMath")
	local function robuxData()
		return {
			tier = 5,
			spiritStones = 0,
			plots = {},
			hatchery = {},
			breakthroughReadyAt = 0,
			monetization = PMu.newState(),
			upgrades = { garden = 1, furnace = 5, altar = 1 },
			furnace = {
				["1"] = { kind = "qi", startedAt = 0, readyAt = 5000, output = "qi|20", count = 5 },
				["2"] = { kind = "qi", startedAt = 0, readyAt = 3000, output = "qi|20" },
			},
		}
	end
	local rd = robuxData()
	local okx, whyx = PMu.canGrant(rd, "FinishTimer", { kind = "furnace", slot = 1 }, 100)
	check(
		not okx and whyx == "batch_brew",
		"FinishTimer pada seduhan borongan: ditolak (batch_brew)"
	)
	local oky = PMu.canGrant(rd, "FinishTimer", { kind = "furnace", slot = 2 }, 100)
	check(oky, "FinishTimer pada seduhan biasa tetap sah")
	local timersX = PMu.runningTimers(rd, 100)
	check(#timersX == 1 and timersX[1].slot == "2", "runningTimers tidak memuat seduhan borongan")
	PMu.grant(rd, "FinishAllTimers", nil, 100)
	check(
		rd.furnace["1"].readyAt == 5000 and rd.furnace["2"].readyAt == 100,
		"FinishAllTimers melewati seduhan borongan, menyelesaikan yang biasa"
	)
	local rd2 = robuxData()
	rd2.furnace["2"] = nil
	check(
		not PMu.canGrant(rd2, "FinishAllTimers", nil, 100)
			and not PMu.canGrant(rd2, "FinishTimer", nil, 100),
		"hanya seduhan borongan berjalan: tidak ada timer untuk dibeli (Robux tidak terbuang)"
	)
	local okz = PMu.canGrant(rd2, "FinishTimer", { kind = "furnace", slot = 1 }, 6000)
	check(not okz, "seduhan borongan yang sudah selesai: tidak ada timer")

	-- Remote dan modul server terdaftar (kontrak tidak boleh hilang diam-diam).
	check(
		string.find(fs.readFile("src/shared/Remotes.luau"), '"StationUpgrade"', 1, true) ~= nil
			and string.find(
					fs.readFile("src/server/Main.server.luau"),
					"Upgrades.start()",
					1,
					true
				)
				~= nil,
		"sumber memuat: StationUpgrade di Remotes dan Upgrades.start di Main.server (hanya cek teks)"
	)
	local srvSrc = fs.readFile("src/server/Upgrades.luau")
	check(
		string.find(srvSrc, "Limiter.consume", 1, true) ~= nil
			and string.find(srvSrc, "UpgradeMath.purchase", 1, true) ~= nil
			and string.find(srvSrc, "World.isNear", 1, true) ~= nil
			and string.find(srvSrc, "too_far", 1, true) ~= nil,
		"sumber memuat: Upgrades server memakai laju + jarak + purchase murni (hanya cek teks)"
	)
end
testM22()

print("")
if failures > 0 then
	print(`{failures} pengujian GAGAL`)
	process.exit(1)
else
	print("semua pengujian lolos")
end
