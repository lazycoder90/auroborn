--!nocheck
-- Harness uji 2 pemain (M20): Script SEMENTARA di ServerScriptService (RunContext Server), dijalankan dengan
-- StudioTestService:ExecuteMultiplayerTestAsync(2, {}), lalu DIHAPUS. Bukan bagian game.
-- Fase: pedang kosmetik (milik, pakai, terlihat klien lain, ukuran), hadiah Season 3, jendela Realm 3.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StudioTestService = game:GetService("StudioTestService")
local Workspace = game:GetService("Workspace")

local Server = ServerScriptService:WaitForChild("Server")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local PlayerData = require(Server.PlayerData)
local Cultivation = require(Server.Cultivation)
local SecretRealm = require(Server.SecretRealm)
local Season = require(Server.Season)

local result = { checks = {}, notes = {} }
local function check(name, ok, detail)
	table.insert(result.checks, { name = name, ok = ok, detail = detail })
end

local report = Instance.new("RemoteEvent")
report.Name = "M20Report"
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
for _, d in { d1, d2 } do
	d.tier, d.level, d.qi = 6, 1, 0
	d.createdAt = 1
end
Cultivation.refresh(p1)
Cultivation.refresh(p2)

-- A. Pedang: tidak dimiliki ditolak; dimiliki bisa dipakai; terlihat p2; ukuran sesuai data -------------------------
send(p1, "equip", "sword:needle")()
task.wait(0.5)
check(
	"pedang: belum dimiliki -> tidak terpasang",
	d1.monetization.cosmetics.sword == nil,
	d1.monetization.cosmetics.sword
)
d1.monetization.cosmetics.owned["sword:needle"] = true
send(p1, "equip", "sword:needle")()
task.wait(0.5)
check(
	"pedang: dimiliki -> terpasang dan atribut SwordShape",
	d1.monetization.cosmetics.sword == "needle" and p1:GetAttribute("SwordShape") == "needle",
	p1:GetAttribute("SwordShape")
)
check(
	"pedang: p2 tidak ikut berubah",
	d2.monetization.cosmetics.sword == nil and p2:GetAttribute("SwordShape") == nil,
	nil
)
send(p1, "equip", "sword:tidak_ada")()
send(p1, "equip", "title:needle")()
task.wait(0.5)
check(
	"pedang: id/jenis salah tidak mengubah pilihan",
	d1.monetization.cosmetics.sword == "needle",
	d1.monetization.cosmetics.sword
)
send(p1, "fly", "1")()
local t0 = os.clock()
local rig
repeat
	task.wait(0.2)
	rig = p1.Character and p1.Character:FindFirstChild("SwordRig")
until rig or os.clock() - t0 > 6
local blade = rig and rig:FindFirstChild("Blade")
check(
	"pedang: rig dibangun saat terbang, panjang 9 (Needle)",
	blade ~= nil and math.abs(blade.Size.Z - 9) < 0.01,
	blade and blade.Size
)
local seen = send(p2, "seeSword", p1.Name)()
check(
	"pedang: klien p2 melihat pedang Needle milik p1",
	seen and seen.z and math.abs(seen.z - 9) < 0.01 and seen.shape == "needle",
	seen
)
send(p1, "fly", "0")()
task.wait(1)
check(
	"pedang: rig hilang setelah berhenti terbang",
	p1.Character:FindFirstChild("SwordRig") == nil,
	nil
)
send(p2, "fly", "1")()
task.wait(1.5)
local rig2 = p2.Character and p2.Character:FindFirstChild("SwordRig")
local blade2 = rig2 and rig2:FindFirstChild("Blade")
check(
	"pedang: p2 tanpa pilihan memakai bentuk bawaan (panjang 7)",
	blade2 ~= nil and math.abs(blade2.Size.Z - 7) < 0.01,
	blade2 and blade2.Size
)
send(p2, "fly", "0")()

-- B. Season 3: tingkat 10 premium memberi pedang Emberedge --------------------------------------------------------
Season.debugShiftDays(56 + 1) -- jendela 3 (hari 56-84)
task.wait(1)
d1.monetization.passes.SeasonPremium = true
d1.season = { seasonNo = 3, points = 600, free = {}, premium = {} }
send(p1, "seasonClaim", "10")()
task.wait(1)
check(
	"season 3: tingkat 10 premium memberi sword:emberedge",
	d1.monetization.cosmetics.owned["sword:emberedge"] == true,
	d1.season
)
check(
	"season 3: p2 tanpa pass tidak mendapat apa-apa",
	d2.monetization.cosmetics.owned["sword:emberedge"] == nil,
	nil
)
Season.debugShiftDays(0)

-- C. Realm 3: jendela ketiga membangun zona Rime Spire ------------------------------------------------------------
SecretRealm.debugShiftDays(28)
task.wait(2)
local win = SecretRealm.windowInfo()
check("realm: jendela 3 = Rime Spire", win and win.realm.id == "rime_spire", win and win.realm.id)
local zone = Workspace.World:FindFirstChild("SecretRealm")
check(
	"realm: zona Rime Spire berisi gale_lily_1",
	zone ~= nil and zone:FindFirstChild("gale_lily_1") ~= nil,
	nil
)
SecretRealm.debugShiftDays(0)
task.wait(2)
check(
	"realm: kembali ke Frozen Lotus",
	SecretRealm.windowInfo().realm.id == "frozen_lotus_hollow",
	nil
)

StudioTestService:EndTest(result)
