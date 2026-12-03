--!nocheck
-- Simulasi Stone dan kecepatan Season Pass (M20): menghitung (bukan mengacak) total Stone hadiah per musim dan berapa hari
-- pemain teladan menamatkan 30 tingkat dari poin misi/login/terobosan. Angka asumsi dicetak; ini batas atas/bawah kasar, bukan prediksi.
-- Jalankan dari akar proyek:  lune run tools/simulate_season.luau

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

local Season = shared("Data/Season")
local Missions = shared("Data/Missions")

local days = Season.WindowSeconds / 86400

local freeStones, premiumStones = 0, 0
for tier = 1, Season.TierCount do
	freeStones += Season.Free[tier].stones or 0
	premiumStones += Season.Premium[tier].stones or 0
end

-- Poin per hari: login + semua misi harian selesai; mingguan selesai sekali per 7 hari.
local daily = Season.Points.login + Missions.DailyCount * Season.Points.mission_daily
local weekly = Missions.WeeklyCount * Season.Points.mission_weekly
local perDay = daily + weekly / 7
local needed = Season.TierCount * Season.PointsPerTier

print(
	`Musim {days} hari, {Season.TierCount} tingkat x {Season.PointsPerTier} poin = {needed} poin.`
)
print(
	`Stone hadiah: gratis {freeStones}, premium {premiumStones} (total premium + gratis {freeStones + premiumStones}).`
)
print(`Stone per hari musim (jalur gratis penuh): {string.format("%.0f", freeStones / days)}.`)
print(
	`Poin/hari pemain teladan (login + {Missions.DailyCount} harian + {Missions.WeeklyCount} mingguan/7): {string.format(
		"%.1f",
		perDay
	)}.`
)
for _, extra in { 0, 5, 10, 15, 20 } do
	local points = perDay * days + extra * Season.Points.breakthrough
	local daysToFinish = (needed - extra * Season.Points.breakthrough) / perDay
	print(
		`  {extra} terobosan/musim: {string.format("%.0f", points)} poin dalam {days} hari -> {if points
				>= needed
			then "tamat"
			else "TIDAK tamat"} (hari penuh {string.format("%.1f", daysToFinish)})`
	)
end
