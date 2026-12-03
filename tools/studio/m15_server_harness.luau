--!nocheck
-- Harness uji 2 pemain (M15.4 berkah senior). Disalin SEMENTARA ke ServerScriptService sebagai Script (RunContext Server) lewat MCP Studio,
-- dijalankan dengan StudioTestService:ExecuteMultiplayerTestAsync(2, {}), lalu DIHAPUS (lihat tools/studio/README.md). Bukan bagian game.
-- Pemain 1 = senior (tingkat 5), pemain 2 = pemula (tingkat 2). Fase: dekat (keduanya meditasi), jauh, dekat tetapi senior tidak meditasi.

local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")
local StudioTestService = game:GetService("StudioTestService")

local Server = ServerScriptService:WaitForChild("Server")
local PlayerData = require(Server.PlayerData)
local Cultivation = require(Server.Cultivation)

local result = { checks = {}, notes = {} }
local function check(name, ok, detail)
	table.insert(result.checks, { name = name, ok = ok, detail = detail })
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
task.wait(2)
local senior, novice = ps[1], ps[2]
local ds, dn = PlayerData.get(senior), PlayerData.get(novice)
ds.tier, ds.level, ds.qi = 5, 1, 0
dn.tier, dn.level, dn.qi = 2, 1, 0
ds.createdAt, dn.createdAt = 1, 1 -- tanpa bonus pemula (agar rasio bersih)
Cultivation.refresh(senior)
Cultivation.refresh(novice)

local function setup(posS, posN, medS, medN)
	senior:SetAttribute("HPos", posS)
	novice:SetAttribute("HPos", posN)
	senior:SetAttribute("HMed", medS)
	novice:SetAttribute("HMed", medN)
	-- Tunggu sampai klien benar-benar pindah dan meditasinya sesuai (klien dingin bisa lambat; maks 25 dtk), lalu 1 dtk agar tick stabil.
	local function placed(p, pos, med)
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		return root ~= nil
			and (root.Position - pos).Magnitude < 3
			and (p:GetAttribute("Meditating") == true) == med
	end
	local t0 = os.clock()
	while
		not (placed(senior, posS, medS) and placed(novice, posN, medN)) and os.clock() - t0 < 25
	do
		task.wait(0.25)
	end
	task.wait(1)
end
local function window(seconds)
	local q0, m0 = dn.stats.qiGainedTotal, ds.blessing.merit
	task.wait(seconds)
	return (dn.stats.qiGainedTotal - q0) / seconds, ds.blessing.merit - m0
end

local near = Vector3.new(0, 3.5, -22)
local nearN = Vector3.new(12, 3.5, -22)
local far = Vector3.new(0, 3.5, 22)

setup(near, nearN, true, true)
local rateNear, meritNear = window(10)
check(
	"dekat: Blessed pada pemula",
	novice:GetAttribute("Blessed") == true,
	novice:GetAttribute("Blessed")
)
check(
	"dekat: Blessing pada senior",
	senior:GetAttribute("Blessing") == true,
	senior:GetAttribute("Blessing")
)
check("dekat: senior mendapat Merit", meritNear >= 7, meritNear)
check(
	"senior: atribut Merit cocok data",
	senior:GetAttribute("Merit") == ds.blessing.merit,
	senior:GetAttribute("Merit")
)

setup(far, nearN, true, true)
local rateFar, meritFar = window(10)
check("jauh: tidak Blessed", novice:GetAttribute("Blessed") ~= true, novice:GetAttribute("Blessed"))
check("jauh: tidak ada Merit", meritFar == 0, meritFar)
check(
	"rasio Qi dasar dekat/jauh ~1,25",
	rateFar > 0 and math.abs(rateNear / rateFar - 1.25) < 0.15,
	{ near = rateNear, far = rateFar, ratio = rateNear / math.max(rateFar, 1e-9) }
)

setup(near, nearN, false, true)
local rateIdle, meritIdle = window(8)
check(
	"senior tidak meditasi: tidak Blessed dan tanpa Merit",
	novice:GetAttribute("Blessed") ~= true and meritIdle == 0,
	{ meritIdle, rateIdle }
)
check(
	"pemula King-score memakai Qi dasar (blessing tidak masuk skor)",
	dn.stats.qiGainedMonth <= dn.stats.qiGainedTotal,
	{ dn.stats.qiGainedMonth, dn.stats.qiGainedTotal }
)

result.notes.rates = { near = rateNear, far = rateFar, idle = rateIdle }
StudioTestService:EndTest(result)
