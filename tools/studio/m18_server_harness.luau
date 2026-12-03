--!nocheck
-- Harness uji 2 pemain (M18): Script SEMENTARA di ServerScriptService (RunContext Server), dijalankan dengan
-- StudioTestService:ExecuteMultiplayerTestAsync(2, {}), lalu DIHAPUS (lihat tools/studio/README.md). Bukan bagian game.
-- Fase: Album, Training, Secret Realm 2 (jendela digeser), adegan terobosan (melayang terlihat klien lain, gerbang realm menolak).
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
local AlbumMath = require(Shared.AlbumMath)
local CultivationMath = require(Shared.CultivationMath)
local SecretRealms = require(Shared.Data.SecretRealms)

local result = { checks = {}, notes = {} }
local function check(name, ok, detail)
	table.insert(result.checks, { name = name, ok = ok, detail = detail })
end

local report = Instance.new("RemoteEvent")
report.Name = "M18Report"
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
-- Mengirim perintah ke klien; mengembalikan fungsi tunggu (data klien atau nil bila lewat batas).
local function send(player, cmd, arg, pos)
	counter += 1
	local id = tostring(counter)
	player:SetAttribute("HArg", arg)
	player:SetAttribute("HPos", pos)
	player:SetAttribute("HCmd", `{cmd}@{id}`)
	return function(timeout)
		local t = os.clock()
		while done[`{player.UserId}:{id}`] == nil and os.clock() - t < (timeout or 30) do
			task.wait(0.1)
		end
		local d = done[`{player.UserId}:{id}`]
		return d and d.data, d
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
	d.tier, d.level, d.qi = 3, 1, 0
	d.createdAt = 1
	d.spiritStones = 0
end
Cultivation.refresh(p1)
Cultivation.refresh(p2)

-- A. Album: p1 menemukan semua herbal -> klaim sah sekali; p2 tidak ikut terpengaruh -------------------------------
for _, entry in AlbumMath.entries("herbs") do
	local herbId, variant = string.match(entry, "^(.-)|(.*)$")
	AlbumMath.noteHerb(d1, herbId, if variant == "normal" then nil else variant)
end
local c1 = send(p1, "claim", "herbs_25")()
check("album: p1 klaim herbs_25 berhasil", c1 and c1.ok == true, c1)
check("album: p1 mendapat 200 Stone", d1.spiritStones == 200, d1.spiritStones)
local c2 = send(p1, "claim", "herbs_25")()
check("album: klaim ulang ditolak (already)", c2 and c2.ok == false and c2.reason == "already", c2)
check("album: Stone tidak bertambah lagi", d1.spiritStones == 200, d1.spiritStones)
local c3 = send(p2, "claim", "herbs_25")()
check(
	"album: p2 (belum menemukan) ditolak not_reached, Stone p2 tetap 0",
	c3 and c3.reason == "not_reached" and d2.spiritStones == 0,
	{ c3, d2.spiritStones }
)
local c4 = send(p2, "claim", "tidak_ada")()
check("album: id asing ditolak unknown", c4 and c4.reason == "unknown", c4)

-- B. Training: kedua pemain berlari bersamaan, hasil independen -----------------------------------------------------
local w1 = send(p1, "train", nil)
local w2 = send(p2, "train", nil)
local t1, t2 = w1(70), w2(70)
local function judged(t)
	return t ~= nil and (t.action == "training_done" or t.action == "training_fail")
end
check("training: p1 lari selesai dan dinilai server", judged(t1), t1)
check("training: p2 lari selesai dan dinilai server", judged(t2), t2)
local function trainOk(t, d, before)
	if t == nil or t.action ~= "training_done" then
		return t ~= nil
			and t.action == "training_fail" -- gagal sah (mis. terlalu lambat) tidak memberi Stone
			and d.spiritStones == before
	end
	return d.training.runs == 1
		and d.spiritStones == before + (t.stones or 0)
		and d.training.best > 0
end
check("training: p1 data cocok hasil (runs/best/Stone)", trainOk(t1, d1, 200), { t1, d1.training })
check("training: p2 data cocok hasil (runs/best/Stone)", trainOk(t2, d2, 0), { t2, d2.training })
result.notes.training = { t1, t2 }
for _, p in ps do
	check(
		`training: {p.Name} tidak lagi berlari`,
		p:GetAttribute("TrainingRun") == nil,
		p:GetAttribute("TrainingRun")
	)
end

-- C. Secret Realm 2: geser jendela 14 hari -> Ember Caldera ------------------------------------------------------------
check(
	"realm: jendela awal = Frozen Lotus Hollow",
	SecretRealm.windowInfo().realm.id == "frozen_lotus_hollow",
	SecretRealm.windowInfo().realm.id
)
SecretRealm.debugShiftDays(SecretRealms.WindowSeconds / 86400)
task.wait(2)
local win = SecretRealm.windowInfo()
check(
	"realm: jendela berikut = Ember Caldera",
	win and win.realm.id == "ember_caldera",
	win and win.realm.id
)
local zone = Workspace.World:FindFirstChild("SecretRealm")
check(
	"realm: zona Ember dibangun (cinder_bloom_1, penjaga Warden)",
	zone ~= nil
		and zone:FindFirstChild("cinder_bloom_1") ~= nil
		and zone:FindFirstChild("Warden") ~= nil,
	zone and #zone:GetChildren()
)
check(
	"realm: simpul Frozen tidak tersisa",
	zone ~= nil and zone:FindFirstChild("rime_blossom_1") == nil,
	nil
)
for _, d in { d1, d2 } do
	d.realm.tokens, d.realm.dayTokens = 0, 0
end
local e1, e2 = send(p1, "gate", nil), send(p2, "gate", nil)
local g1, g2 = e1(), e2()
check(
	"realm: kedua pemain masuk Ember (tingkat 3)",
	g1 and g1.ok and g2 and g2.ok and g1.name == "Ember Caldera",
	{ g1, g2 }
)
local k1, k2 = send(p1, "gather", "cinder_bloom_1"), send(p2, "gather", "cinder_bloom_1")
local r1, r2 = k1(), k2()
check(
	"realm: kedua pemain memanen simpul Ember (token >= 1)",
	r1 and r1.ok and r2 and r2.ok,
	{ r1, r2 }
)
check(
	"realm: token independen per pemain",
	d1.realm.tokens >= 1 and d1.realm.tokens <= 6 and d2.realm.tokens == d1.realm.tokens,
	{ d1.realm.tokens, d2.realm.tokens }
)
send(p1, "pos", nil, Vector3.new(0, 4, 9))()
send(p2, "pos", nil, Vector3.new(0, 4, 9))()
SecretRealm.debugShiftDays(0)
task.wait(2)
zone = Workspace.World:FindFirstChild("SecretRealm")
check(
	"realm: kembali ke Frozen Lotus (zona dibangun ulang)",
	SecretRealm.windowInfo().realm.id == "frozen_lotus_hollow"
		and zone ~= nil
		and zone:FindFirstChild("rime_blossom_1") ~= nil
		and zone:FindFirstChild("cinder_bloom_1") == nil,
	nil
)

-- D. Adegan terobosan p1: terlihat dari p2, gerbang realm menolak (busy), pemulihan ----------------------------------
d1.level = 10 -- tingkat 10 = siap terobosan bila Qi penuh
d1.qi = CultivationMath.cost(d1)
d1.pills[CultivationMath.BREAKTHROUGH_PILL] =
	math.max(d1.pills[CultivationMath.BREAKTHROUGH_PILL] or 0, 1)
Cultivation.refresh(p1)
send(p1, "pos", nil, Vector3.new(10.7, 3, -22))()
send(p2, "pos", nil, Vector3.new(14, 3, -22))()
task.wait(1.5)
local root1 = p1.Character.HumanoidRootPart
local baseY = root1.Position.Y
local watcher = send(p2, "watch", p1.Name)
task.wait(0.5)
local started1, why = Cultivation.attemptBreakthrough(p1)
check("terobosan: dimulai", started1 == true, why)
check("terobosan: Cultivation.isBusy true", Cultivation.isBusy(p1) == true, nil)
task.wait(2.5) -- adegan 7 dtk, naik penuh 1,5 dtk
local busyTry = send(p1, "gateHold", nil)()
check(
	"gerbang realm menolak saat adegan (busy)",
	busyTry and busyTry.ok == false and busyTry.reason == "busy",
	busyTry
)
check("terobosan: akar dijangkar server selama adegan", root1.Anchored == true, root1.Anchored)
local seen = watcher(30)
check(
	"terobosan: klien lain melihat p1 melayang >= 2,4 stud",
	seen and seen.hi - baseY >= 2.4,
	{ seen, baseY }
)
check(
	"terobosan: klien lain melihat p1 kembali ke tinggi awal",
	seen and math.abs(seen.final - baseY) < 1.2,
	{ seen and seen.final, baseY }
)
task.wait(1)
check(
	"terobosan: selesai (tidak busy, akar bebas, kecepatan pulih)",
	not Cultivation.isBusy(p1) and root1.Anchored == false and p1.Character.Humanoid.WalkSpeed > 0,
	{ Cultivation.isBusy(p1), root1.Anchored, p1.Character.Humanoid.WalkSpeed }
)
result.notes.breakthrough = { tier = d1.tier, level = d1.level }

StudioTestService:EndTest(result)
