--!nocheck
-- Ekspor data permainan ke JSON untuk dokumentasi/playground.
-- (kepala pemuat disalin dari balance.luau) Laporan penyeimbangan (M11): Qi/jam per sumber di tiap tingkat dibanding target. Hanya membaca data; tidak mengubah apa pun.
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
	local path = `{SHARED}/{name}.luau`
	if not fs.isFile(path) then
		path = `{SHARED}/{name}/init.luau` -- modul folder (Rojo init.luau)
	end
	return load(path)
end

local serde = require("@lune/serde")
local MODULES = {
	"Realms",
	"Herbs",
	"Sizes",
	"Rarities",
	"Beasts",
	"Mutations",
	"Phenomena",
	"Shop",
	"Nest",
	"Furnace",
	"SpiritVein",
	"King",
	"Missions",
	"Cosmetics",
	"Products",
	"Monetization",
	"Auras",
	"SecretRealms",
	"Season",
	"Peak",
	"Flight",
	"Sounds",
	"WorldLayout",
	"Props",
}

-- Salin murni: buang fungsi, siklus, dan indeks ById (duplikat).
local function clean(v: any, depth: number): any
	if depth > 8 then
		return nil
	end
	local t = typeof(v)
	if t == "function" or t == "userdata" or t == "thread" then
		return nil
	end
	if t == "number" and (v ~= v or v == math.huge or v == -math.huge) then
		return nil
	end
	if t ~= "table" then
		return v
	end
	local out = {}
	-- Tabel berkunci bilangan: tetap larik (serde mengisi lubang kecil dengan null), kecuali jarang (mis. {[10]=..,[20]=..}): kunci jadi teks.
	local count, maxKey, isArray = 0, 0, true
	for k in v do
		count += 1
		if type(k) == "number" and k >= 1 and k == math.floor(k) then
			maxKey = math.max(maxKey, k)
		else
			isArray = false
		end
	end
	if count == 0 or maxKey > count * 2 + 8 then
		isArray = false
	end
	for k, x in v do
		if k ~= "ById" then
			out[if isArray then k else tostring(k)] = clean(x, depth + 1)
		end
	end
	return out
end

local result = { Config = clean(shared("Config"), 0) }
for _, name in MODULES do
	result[name] = clean(shared(`Data/{name}`), 0)
end
result.Map = clean(
	require("./map_export")(shared, function(path: string)
		return fs.readFile(path)
	end),
	0
)
fs.writeFile(process.args[1] or "docs/playground/data.json", serde.encode("json", result))
print("ok")
