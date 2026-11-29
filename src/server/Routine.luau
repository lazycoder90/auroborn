--!strict
-- Rutinitas pemain: Qi offline, login beruntun, misi harian/mingguan, dan alur 5 menit pertama (tutorial).
-- Semua perubahan data lewat fungsi murni di shared (RoutineActions, RoutineMath, TutorialMath; teruji di Lune);
-- modul ini membungkusnya dengan validasi, laju, dan pengiriman hasil. Qi hanya diberikan lewat `Routine.grantQi`
-- (diisi Main dengan Cultivation.grantQi; diinjeksi untuk menghindari require melingkar).
--
-- Kontrak remote:  ClaimMission(scope: "daily" | "weekly", id: string)
-- Hasil lewat ActionResult: login, offline, claim, tutorial. Kemajuan misi dikirim ke klien lewat snapshot data
-- (digabung tiap 2 detik supaya meditasi tiap detik tidak membanjiri replikasi).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local CultivationMath = require(Shared.CultivationMath)
local EggActions = require(Shared.EggActions)
local Missions = require(Shared.Data.Missions)
local Remotes = require(Shared.Remotes)
local RoutineActions = require(Shared.RoutineActions)
local RoutineMath = require(Shared.RoutineMath)
local TutorialMath = require(Shared.TutorialMath)
local Limiter = require(script.Parent.Limiter)
local PlayerData = require(script.Parent.PlayerData)
local Season = require(script.Parent.Season)
local ProductMath = require(Shared.ProductMath)
local Telemetry = require(script.Parent.Telemetry)

local Routine = {}

-- Diisi Main: memberi Qi (dengan semua pengali). Sebelum diisi, Qi hadiah tidak diberikan.
Routine.grantQi = function(_player: Player, _amount: number, _source: string?): number
	return 0
end :: (Player, number, string?) -> number

local dirty: { [Player]: boolean } = {}

local function notify(player: Player, payload: { [string]: any })
	if player.Parent ~= nil then
		Remotes.event("ActionResult"):FireClient(player, payload)
	end
end

-- Mencatat kemajuan misi (jenis dari Missions.Kinds). Replikasi digabung (dirty).
function Routine.record(player: Player, kind: string, amount: number)
	local data = PlayerData.get(player)
	if data == nil then
		return
	end
	RoutineActions.record(data.routine, kind, amount)
	dirty[player] = true
end

-- Kejadian tutorial: "plant" | "harvest" | "eat" | "ready" | "breakthrough".
function Routine.tutorialEvent(player: Player, event: string)
	local data = PlayerData.get(player)
	if data == nil then
		return
	end
	local step = data.tutorial.step
	if step >= TutorialMath.DONE then
		return
	end
	local advanced = TutorialMath.advance(step, event)
	advanced = TutorialMath.sync(advanced, data.tier, CultivationMath.isReady(data))
	if advanced ~= step then
		data.tutorial.step = advanced
		Telemetry.tutorialStep(player, advanced)
		dirty[player] = true
		notify(player, { action = "tutorial", ok = true, step = advanced })
	end
end

-- Pengali Qi pemula (dipakai Cultivation.grantQi).
function Routine.newbieMultiplier(player: Player): number
	local data = PlayerData.get(player)
	return if data then RoutineMath.newbieMultiplier(data.createdAt, os.time()) else 1
end

local function levelCostOf(data: PlayerData.Data): number
	return CultivationMath.cost(data)
end

-- Hari baru: ganti misi, hitung streak, beri hadiah login. `silent` = jangan kirim pemberitahuan.
-- Mengembalikan true bila ada yang berubah (misi diganti atau hadiah login diberikan).
local function dailyUpdate(player: Player, data: PlayerData.Data): boolean
	local now = os.time()
	local dailyNew, weeklyNew =
		RoutineActions.rollover(data.routine, now, data.tier, player.UserId, levelCostOf(data))

	local streak, isNewDay = RoutineMath.updateStreak(
		data.routine.lastLoginDay,
		data.routine.streak,
		RoutineMath.dayOf(now)
	)
	if not isNewDay then
		return dailyNew or weeklyNew
	end
	data.routine.streak = streak
	data.routine.lastLoginDay = RoutineMath.dayOf(now)
	local reward = RoutineMath.loginReward(streak)
	Season.award(player, "login")
	local qi = RoutineActions.applyReward(data, reward, levelCostOf(data))
	if qi > 0 then
		Routine.grantQi(player, qi, "login")
	end
	task.delay(3, function() -- beri klien waktu menyambungkan pendengar
		notify(player, {
			action = "login",
			ok = true,
			streak = streak,
			cycleDay = (streak - 1) % 7 + 1,
			stones = reward.stones,
			qi = qi,
			egg = reward.egg ~= nil,
		})
	end)
	return true
end

-- Qi offline sejak terakhir terlihat. `away` detik (diteruskan agar bisa disimulasikan).
local function offlineGrant(player: Player, data: PlayerData.Data, away: number)
	local capSeconds = ProductMath.offlineCapSeconds(data.monetization)
	-- Jatah bergulir (M12): kembali berulang tidak menggandakan Qi offline.
	local now = os.time()
	local paid, credit = RoutineMath.offlineAllowance(
		data.routine.offlineCredit,
		data.routine.offlineCreditAt,
		now,
		away,
		capSeconds
	)
	if paid <= 0 then
		return
	end
	local qi = RoutineMath.offlineQi(data.tier, EggActions.totalQiPerSecond(data), paid, capSeconds)
	data.routine.offlineCredit, data.routine.offlineCreditAt = credit, now
	if qi <= 0 then
		return
	end
	Routine.grantQi(player, qi, "offline")
	task.delay(3, function()
		notify(player, {
			action = "offline",
			ok = true,
			seconds = paid,
			qi = qi,
		})
	end)
end

local function onLoaded(player: Player)
	local data = PlayerData.get(player)
	if data == nil then
		return
	end
	data.tutorial.step =
		TutorialMath.sync(data.tutorial.step, data.tier, CultivationMath.isReady(data))
	if data.tutorial.step == 1 then
		Telemetry.tutorialStep(player, 1) -- baris dasar corong: pemain yang memuat tutorial di langkah 1
	end

	local now = os.time()
	if data.lastSeen > 0 and now > data.lastSeen then
		offlineGrant(player, data, now - data.lastSeen)
	end
	data.lastSeen = now -- jangan menghitung ulang bila Loaded terpicu lagi
	dailyUpdate(player, data)
	PlayerData.replicate(player)
end

local function onClaim(player: Player, scope: unknown, id: unknown)
	if not Limiter.consume(player, 1) then
		return
	end
	local function fail(reason: string)
		notify(player, { action = "claim", ok = false, reason = reason })
	end
	if type(scope) ~= "string" or type(id) ~= "string" or #id > 32 then
		return fail("bad_request")
	end
	local data = PlayerData.get(player)
	if data == nil then
		return fail("no_data")
	end
	local reward, reason, pickedCost = RoutineActions.claim(data.routine, scope, id)
	if reward == nil then
		return fail(reason or "denied")
	end
	-- Hadiah Qi dihitung dari biaya level saat misi DIPILIH (bukan saat klaim): menunda klaim sampai level tinggi tidak menguntungkan.
	local cost = if pickedCost ~= nil and pickedCost > 0 then pickedCost else levelCostOf(data)
	local qi = RoutineActions.applyReward(data, reward, cost)
	if qi > 0 then
		Routine.grantQi(player, qi, "mission")
	end
	PlayerData.replicate(player)
	Season.award(player, if scope == "weekly" then "mission_weekly" else "mission_daily")
	notify(player, {
		action = "claim",
		ok = true,
		id = id,
		stones = reward.stones,
		qi = qi,
		egg = reward.egg ~= nil,
	})
end

-- Dipakai DebugCommands: jalankan ulang pergantian hari/login (tanpa Qi offline).
function Routine.refresh(player: Player)
	local data = PlayerData.get(player)
	if data then
		dailyUpdate(player, data)
		PlayerData.replicate(player)
	end
end

-- Dipakai DebugCommands: simulasikan pemain kembali setelah `away` detik.
function Routine.simulateAway(player: Player, away: number)
	local data = PlayerData.get(player)
	if data then
		offlineGrant(player, data, away)
		PlayerData.replicate(player)
	end
end

function Routine.start()
	Remotes.event("ClaimMission").OnServerEvent:Connect(onClaim)
	PlayerData.Loaded:Connect(onLoaded)
	for _, player in Players:GetPlayers() do
		onLoaded(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		dirty[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(2)
			-- Pergantian hari/pekan saat pemain online: misi baru + hadiah login tanpa harus masuk ulang.
			for _, player in Players:GetPlayers() do
				local data = PlayerData.get(player)
				if data and dailyUpdate(player, data) then
					dirty[player] = true
				end
			end
			for player in dirty do
				dirty[player] = nil
				if player.Parent ~= nil then
					PlayerData.replicate(player)
				end
			end
		end
	end)
end

-- Missions dipakai klien/uji; diekspor agar modul ini tidak dianggap tak terpakai oleh lint.
Routine.Missions = Missions

return Routine
