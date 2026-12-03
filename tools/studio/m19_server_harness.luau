--!nocheck
-- Harness uji 2 pemain (M19): Script SEMENTARA di ServerScriptService (RunContext Server), dijalankan dengan
-- StudioTestService:ExecuteMultiplayerTestAsync(2, {}), lalu DIHAPUS (lihat tools/studio/README.md). Bukan bagian game.
-- Fase: kode tebus (sekali per akun, akun lain tetap bisa, batas salah ketik) dan pengaturan per pemain independen.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StudioTestService = game:GetService("StudioTestService")

local Server = ServerScriptService:WaitForChild("Server")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local PlayerData = require(Server.PlayerData)
local CodesList = require(Server.CodesList)

local result = { checks = {}, notes = {} }
local function check(name, ok, detail)
	table.insert(result.checks, { name = name, ok = ok, detail = detail })
end

table.insert(CodesList, { id = "studio_test", code = "STUDIO-1", stones = 100 })

local report = Instance.new("RemoteEvent")
report.Name = "M19Report"
report.Parent = ReplicatedStorage
local ready, done = {}, {}
report.OnServerEvent:Connect(function(player, kind, payload)
	if kind == "ready" then
		ready[player] = true
	elseif kind == "done" and type(payload) == "table" then
		done[`{player.UserId}:{payload.id}`] = payload
	end
end)

local counter = 0
local function send(player, cmd, arg)
	counter += 1
	local id = tostring(counter)
	player:SetAttribute("HArg", arg)
	player:SetAttribute("HCmd", `{cmd}@{id}`)
	return function(timeout)
		local t = os.clock()
		while done[`{player.UserId}:{id}`] == nil and os.clock() - t < (timeout or 15) do
			task.wait(0.1)
		end
		local d = done[`{player.UserId}:{id}`]
		return d and d.data
	end
end

local started = os.clock()
while #Players:GetPlayers() < 2 and os.clock() - started < 90 do
	task.wait(0.5)
end
local ps = Players:GetPlayers()
check("dua pemain masuk", #ps == 2, #ps)
for _, p in ps do
	while (PlayerData.get(p) == nil or not ready[p]) and os.clock() - started < 150 do
		task.wait(0.5)
	end
end
task.wait(2)
local p1, p2 = ps[1], ps[2]
local d1, d2 = PlayerData.get(p1), PlayerData.get(p2)
d1.spiritStones, d2.spiritStones = 0, 0

-- A. Kode tebus ----------------------------------------------------------------------------------------------------
local r = send(p1, "redeem", "  studio-1 ")()
check(
	"kode: p1 menebus (huruf kecil + spasi dinormalkan)",
	r and r.ok == true and r.stones == 100,
	r
)
check(
	"kode: Stone p1 bertambah 100, p2 tetap 0",
	d1.spiritStones == 100 and d2.spiritStones == 0,
	{ d1.spiritStones, d2.spiritStones }
)
r = send(p1, "redeem", "STUDIO-1")()
check("kode: p1 kedua kali ditolak (already)", r and r.ok == false and r.reason == "already", r)
check("kode: Stone p1 tidak bertambah lagi", d1.spiritStones == 100, d1.spiritStones)
r = send(p2, "redeem", "STUDIO-1")()
check(
	"kode: p2 (akun lain) boleh menebus kode yang sama",
	r and r.ok == true and d2.spiritStones == 100,
	r
)
-- salah ketik berulang -> slow_down (batas 5)
local reasons = {}
for i = 1, 7 do
	local x = send(p1, "redeem", "SALAH" .. i)()
	table.insert(reasons, x and x.reason)
	task.wait(0.7) -- Limiter: biaya 3, isi ulang 5/dtk
end
check("kode: salah ketik berulang -> slow_down", table.find(reasons, "slow_down") ~= nil, reasons)
check("kode: p2 tidak ikut tertahan", (send(p2, "redeem", "SALAH")()).reason == "unknown", nil)

-- B. Pengaturan independen per pemain --------------------------------------------------------------------------------
send(p1, "set", "sfx=0.3")()
send(p1, "set", "uiScale=1.2")()
send(p1, "set", "colorblind=true")()
send(p1, "set", "reduceMotion=true")()
task.wait(1)
check(
	"setelan: p1 tersimpan di server",
	d1.settings.sfx == 0.3
		and d1.settings.uiScale == 1.2
		and d1.settings.colorblind == true
		and d1.settings.reduceMotion == true,
	d1.settings
)
check("setelan: p2 tetap bawaan", d2.settings.sfx == nil or d2.settings.sfx == 1, d2.settings)
send(p1, "set", "sfx=abc")()
send(p1, "set", "nokey=1")()
send(p1, "set", "sfx=99")()
task.wait(1)
check(
	"setelan: tipe salah dan kunci asing diabaikan, nilai besar dijepit",
	d1.settings.sfx == 1 and d1.settings.nokey == nil,
	d1.settings
)

StudioTestService:EndTest(result)
