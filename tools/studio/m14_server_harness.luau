--!nocheck
-- Harness uji 2 pemain (M14). Disalin SEMENTARA ke ServerScriptService sebagai Script (RunContext Server) lewat MCP Studio, dijalankan dengan
-- StudioTestService:ExecuteMultiplayerTestAsync(2, {}), lalu DIHAPUS (lihat tools/studio/README.md). Bukan bagian game.
-- Memanggil kode produksi (PlayerData, SpiritVein, SecretRealm, King) di server uji yang sama dengan game.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StudioTestService = game:GetService("StudioTestService")
local Workspace = game:GetService("Workspace")

local Server = ServerScriptService:WaitForChild("Server")
local PlayerData = require(Server.PlayerData)
local SecretRealm = require(Server.SecretRealm)
local King = require(Server.King)
local SpiritVein = require(Server.SpiritVein)
local Realms = require(ReplicatedStorage.Shared.Data.Realms)
local RoutineMath = require(ReplicatedStorage.Shared.RoutineMath)

local report = Instance.new("RemoteEvent")
report.Name = "M14Report"
report.Parent = ReplicatedStorage
local reports: { [string]: { [number]: any } } = {}
report.OnServerEvent:Connect(function(player, key, payload)
	reports[key] = reports[key] or {}
	reports[key][player.UserId] = payload
end)

local result: { [string]: any } = { checks = {}, notes = {} }
local function check(name: string, ok: boolean, detail: any?)
	table.insert(result.checks, { name = name, ok = ok, detail = detail })
end
local function phase(name: string)
	for _, p in Players:GetPlayers() do
		p:SetAttribute("HPhase", `{name}@{os.clock()}`)
	end
end
local function monthQi(p: Player): number
	local d = PlayerData.get(p)
	return if d then d.stats.qiGainedMonth else -1
end

local started = os.clock()
while #Players:GetPlayers() < 2 and os.clock() - started < 90 do
	task.wait(0.5)
end
local ps = Players:GetPlayers()
check("dua pemain masuk", #ps == 2, #ps)
for _, p in ps do
	while PlayerData.get(p) == nil and os.clock() - started < 120 do
		task.wait(0.5)
	end
end
task.wait(3)

-- Setup: kedua pemain tingkat 3 level 1
phase("setup")
task.wait(4)
for _, p in ps do
	local d = PlayerData.get(p)
	check(`setup tingkat 3: {p.Name}`, d ~= nil and d.tier == 3, d and d.tier)
end

-- A. Urat Roh: kedua pemain bermeditasi di titik -> keduanya pemenang, laju = 2,5x laju di luar titik
phase("vein")
task.wait(4)
local base1 = {}
for _, p in ps do
	base1[p] = monthQi(p)
end
task.wait(10)
local veinPart = Workspace.World:FindFirstChild("SpiritVein", true)
local occupied = veinPart and veinPart:GetAttribute("Occupied")
local rates1 = {}
local mult = {}
for _, p in ps do
	rates1[p] = (monthQi(p) - base1[p]) / 10
	mult[p] = SpiritVein.multiplier(p)
end
check("urat: Occupied = 2", occupied == 2, occupied)
local baseRate = RoutineMath.meditationQiPerSecond(3)
for _, p in ps do
	check(`urat: pengali {p.Name} = 2,5`, mult[p] == 2.5, mult[p])
	check(
		`urat: laju {p.Name} ~ 2,5x dasar ({string.format("%.3f", baseRate * 2.5)}/dtk)`,
		math.abs(rates1[p] - baseRate * 2.5) < baseRate * 2.5 * 0.35,
		rates1[p]
	)
end
phase("stopMeditate")
task.wait(2)
phase("novein")
task.wait(4)
local base2 = {}
for _, p in ps do
	base2[p] = monthQi(p)
end
task.wait(10)
for _, p in ps do
	local rate = (monthQi(p) - base2[p]) / 10
	check(
		`urat: di luar titik {p.Name} ~ dasar ({string.format("%.3f", baseRate)}/dtk)`,
		math.abs(rate - baseRate) < baseRate * 0.35,
		rate
	)
	check(
		`urat: di luar titik pengali 1: {p.Name}`,
		SpiritVein.multiplier(p) == 1,
		SpiritVein.multiplier(p)
	)
end
phase("stopMeditate")
task.wait(2)

-- B. Telur: dua pemain mengambil dari sarang yang sama (4 telur), lalu tertangkap -> telur kembali (kekekalan)
local mound = Workspace.World:FindFirstChild("NestMound_spirit_chicken", true)
local eggs0 = mound and mound:GetAttribute("Eggs")
check("sarang ayam awal 4 telur", eggs0 == 4, eggs0)
phase("egg")
-- Sejak M15 penjaga bisa menangkap dalam hitungan detik: ambil cuplikan secepatnya (polling 0,1 dtk, maks 8 dtk) sampai kedua pemain membawa telur.
local carrying, eggsAfterTake = 0, nil
local tEgg = os.clock()
while carrying < 2 and os.clock() - tEgg < 8 do
	task.wait(0.1)
	carrying = 0
	for _, p in ps do
		if p:GetAttribute("CarryingEgg") then
			carrying += 1
		end
	end
	eggsAfterTake = mound and mound:GetAttribute("Eggs")
end
check("telur: dua pemain masing-masing membawa 1", carrying == 2, carrying)
check("telur: sarang tersisa 2", eggsAfterTake == 2, eggsAfterTake)
task.wait(9)
local eggsAfterCatch = mound and mound:GetAttribute("Eggs")
local stillCarrying = 0
for _, p in ps do
	if p:GetAttribute("CarryingEgg") then
		stillCarrying += 1
	end
end
check(
	"telur: setelah tertangkap, jumlah sarang + dibawa = 4 (kekekalan)",
	(eggsAfterCatch or 0) + stillCarrying == 4,
	{ eggsAfterCatch, stillCarrying }
)
phase("eggDone")
task.wait(3)

-- C. Secret Realm: dua pemain masuk, memanen simpul yang sama (jeda per pemain), lalu simpul pusat
SecretRealm.debugShiftDays(1)
task.wait(2)
for _, p in ps do
	local d = PlayerData.get(p)
	d.realm.tokens, d.realm.dayTokens = 0, 0
end
phase("realm")
task.wait(14)
for _, p in ps do
	local d = PlayerData.get(p)
	check(
		`realm: {p.Name} mendapat token dari simpul biasa (>=1)`,
		d.realm.tokens >= 1,
		d.realm.tokens
	)
end
local t1 = PlayerData.get(ps[1]).realm.tokens
local t2 = PlayerData.get(ps[2]).realm.tokens
check(
	"realm: token masing-masing pemain independen (tidak dobel untuk yang lain)",
	t1 <= 12 and t2 <= 12,
	{ t1, t2 }
)
phase("realmHeart")
task.wait(10)
local heart = {}
for _, p in ps do
	heart[p.Name] = PlayerData.get(p).realm.tokens
end
result.notes.realmTokensAfterHeart = heart
phase("stopAll")
task.wait(2)

-- D. King: kedua pemain punya skor dari meditasi; papan berisi keduanya urut benar
King.tick()
task.wait(3)
phase("king")
task.wait(6)
local scores = {}
for _, p in ps do
	scores[p.Name] = monthQi(p)
end
result.notes.scores = scores
local board = reports.king
check(
	"king: kedua klien menerima papan",
	board ~= nil and board[ps[1].UserId] ~= nil and board[ps[2].UserId] ~= nil,
	board
)
if board and board[ps[1].UserId] then
	local b = board[ps[1].UserId]
	local names = {}
	for _, e in b.top or {} do
		names[e.name] = e.qi
	end
	check(
		"king: papan memuat kedua pemain",
		names[ps[1].Name] ~= nil and names[ps[2].Name] ~= nil,
		b.top
	)
	local first, second = b.top and b.top[1], b.top and b.top[2]
	check(
		"king: urutan menurun menurut Qi",
		first ~= nil and second ~= nil and first.qi >= second.qi,
		b.top
	)
end

-- Laporan klien (hasil ActionResult dll.)
result.clientReports = reports
SecretRealm.debugShiftDays(0)
StudioTestService:EndTest(result)
