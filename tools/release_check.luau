--!nocheck
-- Pemeriksaan kesiapan rilis (M11): produk Robux, konfigurasi server, dan nilai uji yang tidak boleh terbawa ke produksi.
-- Hanya membaca; keluar dengan kode 1 bila ada PENGHALANG. Jalankan dari akar proyek:  lune run tools/release_check.luau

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
			-- init.luau: anak-anaknya ada di folder yang sama (konvensi Rojo)
			local base = if string.sub(path, -10) == "/init.luau"
				then string.sub(path, 1, -11)
				else path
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

local Products = shared("Data/Products")
local Cosmetics = shared("Data/Cosmetics")
local MonetizationData = shared("Data/Monetization")

local blockers, warnings = {}, {}

local function read(path)
	return fs.readFile(path)
end

-- 1. Produk Robux
local filled, empty = 0, {}
local seen = {}
for _, product in Products.List do
	if product.robloxId ~= 0 then
		filled += 1
		if seen[product.robloxId] then
			table.insert(
				blockers,
				`robloxId {product.robloxId} dipakai dua kali ({seen[product.robloxId]} dan {product.key})`
			)
		end
		seen[product.robloxId] = product.key
	else
		table.insert(empty, product.key)
	end
end
print(`Produk: {filled}/{#Products.List} sudah punya robloxId.`)
for _, key in empty do
	if MonetizationData.Deferred[key] then
		print(`  (ditunda, abaikan) {key}`)
	else
		table.insert(
			warnings,
			`produk {key} belum punya robloxId (tidak bisa dibeli di server nyata)`
		)
	end
end

-- 2. Konfigurasi server
local serverConfig = string.gsub(read("src/server/ServerConfig.luau"), "%-%-[^\n]*", "") -- tanpa komentar
local adminLine = string.match(serverConfig, "AdminUserIds = {([^}]*)}")
local adminCount = 0
if adminLine then
	for _ in string.gmatch(adminLine, "%d+") do
		adminCount += 1
	end
end
if adminCount == 0 then
	table.insert(
		blockers,
		"ServerConfig.AdminUserIds kosong: tidak ada admin (panel Elder dan konfirmasi King tidak bisa dipakai)"
	)
else
	print(`Admin terdaftar: {adminCount} UserId (periksa bahwa ini UserId yang benar).`)
end
for _, name in { "KingPeriodSeconds", "KingConfirmWindowSeconds" } do
	local value = string.match(serverConfig, name .. "%s*=%s*([^%s,:]+)")
	if value ~= nil and value ~= "nil" then
		table.insert(
			blockers,
			`ServerConfig.{name} = {value}: nilai UJI tidak boleh ada di rilis (harus nil)`
		)
	end
end

-- 3. Admin tidak boleh ada di shared (terbaca klien)
local function scan(dir)
	for _, name in fs.readDir(dir) do
		local path = `{dir}/{name}`
		if fs.isDir(path) then
			scan(path)
		elseif string.find(read(path), "AdminUserIds", 1, true) then
			table.insert(
				blockers,
				`AdminUserIds muncul di {path} (ReplicatedStorage terbaca semua klien)`
			)
		end
	end
end
scan("src/shared")
scan("src/client")

-- 4. Kosmetik punya produk
for key, _ in Cosmetics.ByProductKey do
	if Products.ByKey[key] == nil then
		table.insert(blockers, `kosmetik {key} tidak punya entri di Products`)
	end
end

-- 5. Nama game
local config = read("src/shared/Config.luau")
local gameName = string.match(config, 'GameName = "([^"]*)"')
if gameName == "Auroborn" then
	table.insert(warnings, 'GameName masih nama kerja "Auroborn" (keputusan nama menunggu pemilik)')
end

-- 6. Rotasi realm dan musim (M20): epoch Senin 00:00 UTC, id unik, hadiah kosmetik ada
local Realms = load(`{SHARED}/Data/SecretRealms/init.luau`)
local SeasonData = shared("Data/Season")
for _, pair in { { "SecretRealms", Realms.EpochSeconds }, { "Season", SeasonData.EpochSeconds } } do
	local days = pair[2] / 86400
	if days ~= math.floor(days) or (math.floor(days) + 3) % 7 ~= 0 then
		table.insert(blockers, `{pair[1]}.EpochSeconds bukan Senin 00:00 UTC`)
	end
end
local seenIds = {}
for _, realm in Realms.List do
	if seenIds[realm.id] then
		table.insert(blockers, `id realm ganda: {realm.id}`)
	end
	seenIds[realm.id] = true
	for _, reward in realm.rewards do
		local catalog = Cosmetics.byKind(reward.kind)
		if catalog == nil or catalog[reward.cosmeticId] == nil then
			table.insert(
				blockers,
				`realm {realm.id}: hadiah {reward.id} merujuk kosmetik yang tidak ada`
			)
		end
	end
end
for _, season in SeasonData.List do
	if seenIds[season.id] then
		table.insert(blockers, `id musim ganda: {season.id}`)
	end
	seenIds[season.id] = true
	for tier, c in season.cosmetics do
		local catalog = Cosmetics.byKind(c.kind)
		if catalog == nil or catalog[c.id] == nil then
			table.insert(blockers, `musim {season.id} tingkat {tier}: kosmetik {c.id} tidak ada`)
		end
	end
end
print(
	`Rotasi: {#Realms.List} realm (siklus {#Realms.List * 14} hari), {#SeasonData.List} musim (siklus {#SeasonData.List * 28} hari).`
)
if #SeasonData.List < 3 then
	table.insert(warnings, "kurang dari 3 musim: rotasi musim berulang dalam kurang dari 84 hari")
end

print("")
for _, w in warnings do
	print("PERINGATAN: " .. w)
end
for _, b in blockers do
	print("PENGHALANG: " .. b)
end
print(`\n{#blockers} penghalang, {#warnings} peringatan.`)
if #blockers > 0 then
	process.exit(1)
end
