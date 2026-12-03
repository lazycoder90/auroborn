--!strict
-- Kultivasi di sisi server: Qi, level, meditasi, dan terobosan.
-- Semua sistem lain yang memberi Qi harus lewat `Cultivation.grantQi`.
--
-- Tingkat dan level pemain dipublikasikan sebagai atribut Player ("Tier", "Level", "Meditating")
-- sehingga seluruh klien bisa menggambar aura pemain lain tanpa remote tambahan.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Blessing = require(script.Parent.Blessing)
local Config = require(Shared.Config)
local CultivationMath = require(Shared.CultivationMath)
local Realms = require(Shared.Data.Realms)
local Remotes = require(Shared.Remotes)
local Limiter = require(script.Parent.Limiter)
local PlayerData = require(script.Parent.PlayerData)
local KingMath = require(Shared.KingMath)
local ProductMath = require(Shared.ProductMath)
local ServerConfig = require(script.Parent.ServerConfig)
local Routine = require(script.Parent.Routine)
local Season = require(script.Parent.Season)
local Telemetry = require(script.Parent.Telemetry)
local RoutineActions = require(Shared.RoutineActions)
local RoutineMath = require(Shared.RoutineMath)
local SpiritVein = require(script.Parent.SpiritVein)
local Peak = require(script.Parent.Peak)
local Flight = require(script.Parent.Flight)
local MeditationPose = require(Shared.Data.MeditationPose)
local MeditationPoseMath = require(Shared.MeditationPoseMath)

local Cultivation = {}

local meditating: { [Player]: boolean } = {}
local breakingThrough: { [Player]: boolean } = {}

local function currentMonthKey(): string
	return KingMath.periodKey(os.time(), ServerConfig.KingPeriodSeconds)
end

local function snapshot(data: PlayerData.Data)
	local tier = Realms.getTier(data.tier)
	return {
		tier = data.tier,
		level = data.level,
		qi = data.qi,
		cost = CultivationMath.cost(data),
		ready = CultivationMath.isReady(data),
		maxTier = Realms.isMaxTier(data.tier),
		readyAt = data.breakthroughReadyAt, -- jeda setelah gagal
		restUntil = if data.lastBreakthroughAt > 0
			then data.lastBreakthroughAt + tier.minGapSeconds
			else 0,
		pills = data.pills[CultivationMath.BREAKTHROUGH_PILL] or 0,
	}
end

-- Hasil aksi (toast) ke pemilik; pola yang sama dengan Garden/Nest.
local function notify(player: Player, payload: { [string]: any })
	Remotes.event("ActionResult"):FireClient(player, payload)
end

-- Menyalin keadaan ke atribut Player (dilihat semua klien) dan mengirim ringkasan ke pemilik.
local function publish(player: Player, data: PlayerData.Data)
	player:SetAttribute("Tier", data.tier)
	player:SetAttribute("Level", data.level)
	if CultivationMath.isReady(data) then
		Routine.tutorialEvent(player, "ready")
	end
	Remotes.event("CultivationUpdated"):FireClient(player, snapshot(data))
end

-- Pose duduk: server menurunkan HipHeight (root benar-benar turun, jadi aura/nameplate/kamera ikut); klien melipat sendi.
type Seated = { humanoid: Humanoid, standing: number, seated: number }
local seatedHeight: { [Player]: Seated } = {}
local meditateStartedAt: { [Player]: number } = {}

local function lowerBody(player: Player)
	if seatedHeight[player] then
		return -- sudah duduk: jangan menyimpan tinggi duduk sebagai tinggi berdiri
	end
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil or humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		return -- pose hanya untuk R15 (avatar game ini R15)
	end
	local standing = humanoid.HipHeight
	local seated =
		MeditationPoseMath.seatedHipHeight(standing, MeditationPose.SeatedHipHeightFraction)
	seatedHeight[player] = { humanoid = humanoid, standing = standing, seated = seated }
	humanoid.HipHeight = seated
end

local function raiseBody(player: Player)
	local entry = seatedHeight[player]
	seatedHeight[player] = nil
	-- Humanoid lama (respawn) sudah hilang; dan bila sistem lain mengubah HipHeight sementara itu, jangan ditimpa.
	if
		entry
		and entry.humanoid.Parent ~= nil
		and math.abs(entry.humanoid.HipHeight - entry.seated) < 0.001
	then
		entry.humanoid.HipHeight = entry.standing
	end
end

-- Bergerak atau melompat mengakhiri meditasi seketika (tanpa menunggu tick 1 detik; masa tenggang tidak berlaku).
local stopConnections: { [Player]: { RBXScriptConnection } } = {}
local setMeditating: (Player, boolean) -> ()

-- Atribut "Resonating" = jumlah meditator lain dalam radius (hanya bila mencapai ambang), selain itu nil (M15).
local function setResonating(player: Player, others: number)
	local value: number? = if others >= Config.ResonanceMinOthers then others else nil
	if player:GetAttribute("Resonating") ~= value then
		player:SetAttribute("Resonating", value)
	end
end

local function watchMovement(player: Player)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil then
		return
	end
	local function stop()
		if meditating[player] then
			setMeditating(player, false)
		end
	end
	stopConnections[player] = {
		humanoid:GetPropertyChangedSignal("MoveDirection"):Connect(function()
			if humanoid.MoveDirection.Magnitude >= 0.05 then
				stop()
			end
		end),
		humanoid.StateChanged:Connect(function(_, new)
			if new == Enum.HumanoidStateType.Jumping then
				stop()
			end
		end),
	}
end

local function unwatchMovement(player: Player)
	local connections = stopConnections[player]
	stopConnections[player] = nil
	if connections then
		for _, connection in connections do
			connection:Disconnect()
		end
	end
end

function setMeditating(player: Player, value: boolean)
	if value then
		if not meditating[player] then
			meditateStartedAt[player] = os.clock()
			watchMovement(player)
		end
		meditating[player] = true
		lowerBody(player)
	else
		meditating[player] = nil
		meditateStartedAt[player] = nil
		unwatchMovement(player)
		raiseBody(player)
		player:SetAttribute("MeditateReduced", false) -- label "tiring" hanya tampil saat sedang bermeditasi
		setResonating(player, 0)
		Peak.clear(player)
	end
	player:SetAttribute("Meditating", value)
end

-- Pengali Qi dari penguat/pass. Belum ada penguat di M2; titik sambung untuk M8.
-- Sumber Qi yang TIDAK ikut pengali pemula: hadiah/offline sudah dibatasi pecahan tingkat (batas 35% tidak boleh
-- digandakan), dan hadiah harian tidak perlu digandakan.
local UNMULTIPLIED_SOURCES: { [string]: boolean } = {
	offline = true,
	login = true,
	mission = true,
	breakthrough_witness = true, -- bonus saksi tetap 5% biaya level (tidak digandakan)
	elder = true, -- bantuan admin: jumlah persis seperti yang diberikan
}

local function qiMultiplier(player: Player, source: string?): number
	if source and UNMULTIPLIED_SOURCES[source] then
		return 1
	end
	local data = PlayerData.get(player)
	local boost = if data then ProductMath.qiBoost(data.monetization, os.time()) else 1
	return Routine.newbieMultiplier(player) * boost
end

-- Memberi Qi. Mengembalikan jumlah level yang naik (0 bila data belum siap).
function Cultivation.grantQi(player: Player, amount: number, source: string?): number
	if type(amount) ~= "number" or amount ~= amount or amount <= 0 or amount == math.huge then
		return 0
	end
	local data = PlayerData.get(player)
	if data == nil then
		return 0
	end

	local multiplier = qiMultiplier(player, source)
	local gained, applied = CultivationMath.addQi(data, amount * multiplier)

	-- Statistik: hanya Qi yang benar-benar terpakai.
	local stats = data.stats
	local monthKey = currentMonthKey()
	if stats.monthKey ~= monthKey then
		stats.monthKey = monthKey
		stats.qiGainedMonth = 0
	end
	-- Statistik memakai Qi DASAR (tanpa pengali pemula/penguat) agar peringkat adil bagi pemain lama.
	-- Qi bantuan Elder tidak dihitung di peringkat (admin tidak boleh mengangkat pemain lewat peringkat).
	if source ~= "elder" then
		local base = applied / multiplier
		stats.qiGainedTotal += base
		-- Skor bulanan King hanya dari Qi aktivitas (daftar putih), bukan misi/login/offline/saksi/debug.
		if KingMath.countsForScore(source) then
			stats.qiGainedMonth += base
		end
	end

	publish(player, data)
	return gained
end

-- Qi per detik dari meditasi: bagian tetap dari laju yang diharapkan di tingkat pemain.
local function meditationQiPerSecond(tierId: number): number
	return RoutineMath.meditationQiPerSecond(tierId)
end

local function isStill(player: Player): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil or humanoid.Health <= 0 then
		return false
	end
	if humanoid.MoveDirection.Magnitude >= 0.05 then
		return false
	end
	-- Saat HipHeight diturunkan, badan jatuh sebentar (FloorMaterial = Air): jangan batalkan meditasi di masa tenggang.
	local grace = MeditationPoseMath.inGrace(
		meditateStartedAt[player],
		os.clock(),
		MeditationPose.StartGraceSeconds
	)
	return grace or humanoid.FloorMaterial ~= Enum.Material.Air
end

local stillTicks: { [Player]: number } = {}
local autoSuppressed: { [Player]: boolean } = {} -- pemain mematikan meditasi sendiri: jangan dinyalakan lagi sampai bergerak
local AUTO_MEDITATE_STILL_TICKS = 3

-- Game pass Auto Meditate: diam 3 detik berturut-turut -> mulai bermeditasi sendiri.
local function autoMeditateTick()
	for _, player in Players:GetPlayers() do
		local data = PlayerData.get(player)
		if
			data
			and data.monetization.passes.AutoMeditate == true
			and not meditating[player]
			and not breakingThrough[player]
			and not autoSuppressed[player]
			and not Flight.isFlying(player)
			and isStill(player)
		then
			stillTicks[player] = (stillTicks[player] or 0) + 1
			if stillTicks[player] >= AUTO_MEDITATE_STILL_TICKS then
				stillTicks[player] = nil
				setMeditating(player, true)
			end
		else
			stillTicks[player] = nil
			if not isStill(player) then
				autoSuppressed[player] = nil -- bergerak: auto-meditasi boleh aktif lagi saat diam berikutnya
			end
		end
	end
end

-- Posisi mendatar semua meditator hidup (satu kali per tick) untuk resonansi (M15).
local function meditatorPoints(): ({ CultivationMath.Point }, { [Player]: number })
	local points: { CultivationMath.Point } = {}
	local indexOf: { [Player]: number } = {}
	for player in meditating do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			table.insert(points, { x = root.Position.X, z = root.Position.Z })
			indexOf[player] = #points
		end
	end
	return points, indexOf
end

local function meditationTick()
	autoMeditateTick()
	local points, indexOf = meditatorPoints()
	-- Berkah senior (M15): daftar meditator sah detik ini, lalu pemula yang diberkahi mendapat bonus (di bawah).
	local valid: { Player } = {}
	for player in meditating do
		local data = PlayerData.get(player)
		local seated = seatedHeight[player]
		-- Karakter diganti tanpa mati (mis. LoadCharacter): karakter baru berdiri, jadi meditasi lama diakhiri.
		local characterChanged = seated ~= nil
			and (player.Character == nil or seated.humanoid.Parent ~= player.Character)
		if data == nil or breakingThrough[player] or characterChanged or not isStill(player) then
			setMeditating(player, false)
		else
			table.insert(valid, player)
		end
	end
	Blessing.update(valid)
	for _, player in valid do
		local data = PlayerData.get(player)
		if data == nil then
			continue
		end
		if not CultivationMath.isReady(data) then
			-- Qi penuh (level 10): tidak ada yang bisa ditambah, jadi tidak ada Qi/misi/lalu lintas replikasi.
			-- M12: setelah MeditateFullSecondsPerDay detik meditasi dalam sehari UTC, hasil turun (pulih tiap hari).
			local factor =
				RoutineActions.meditationFactor(data.routine, RoutineMath.dayOf(os.time()), 1)
			player:SetAttribute("MeditateReduced", factor < 1)
			-- M15: resonansi (meditator lain dalam radius) dan Paviliun Puncak (tingkat 8) menggandakan meditasi.
			local index = indexOf[player]
			local others = if index
				then CultivationMath.neighboursWithin(points, index, Config.ResonanceRadius)
				else 0
			setResonating(player, others)
			local resonance = CultivationMath.resonanceMultiplier(
				others,
				Config.ResonanceMinOthers,
				Config.ResonanceMultiplier
			)
			local multiplier = CultivationMath.meditationMultiplier(
				SpiritVein.multiplier(player),
				Peak.multiplier(player),
				resonance,
				factor
			)
			Cultivation.grantQi(player, meditationQiPerSecond(data.tier) * multiplier, "meditation")
			local bonus = Blessing.noviceBonus(player)
			if bonus > 0 then
				-- Bonus berkah: 25% Qi meditasi dasar, tetap ikut pengali pemula/penguat seperti meditasinya (tanpa pengali Urat); sumber
				-- "blessing" tidak masuk skor King.
				Cultivation.grantQi(
					player,
					meditationQiPerSecond(data.tier) * factor * bonus,
					"blessing"
				)
			end
			Routine.record(player, "meditate", 1)
		end
	end
end

-- Terobosan ---------------------------------------------------------------------------------

-- Membekukan karakter selama adegan dan (M16, keputusan pemilik) membuatnya melayang: akar dijangkar
-- di server, naik BreakthroughLiftStuds dalam BreakthroughLiftSeconds, lalu berputar pelan dan
-- berayun sampai hasil. Fungsi balik memulihkan kecepatan, jangkar, dan posisi semula.
local function freezeCharacter(player: Player): (() -> ())?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid == nil or root == nil or not root:IsA("BasePart") then
		return nil
	end
	local speed, jump = humanoid.WalkSpeed, humanoid.JumpPower
	humanoid.WalkSpeed = 0
	humanoid.JumpPower = 0

	local origin = root.CFrame
	root.Anchored = true
	humanoid.PlatformStand = true -- akar dijangkar: tanpa ini Humanoid jatuh bebas dan memutar animasi jatuh
	local levitating = true
	task.spawn(function()
		local t = 0
		while levitating and root.Parent ~= nil do
			t += RunService.Heartbeat:Wait()
			local rise = math.clamp(t / Config.BreakthroughLiftSeconds, 0, 1)
			local eased = 1 - (1 - rise) * (1 - rise)
			local bob = math.sin(t * 2) * 0.25 * eased
			root.CFrame = origin
				* CFrame.new(0, Config.BreakthroughLiftStuds * eased + bob, 0)
				* CFrame.Angles(0, t * 0.5, 0)
		end
	end)

	return function()
		levitating = false
		if root.Parent then
			root.CFrame = origin
			root.Anchored = false
		end
		if humanoid.Parent then
			humanoid.PlatformStand = false
			humanoid.WalkSpeed = speed
			humanoid.JumpPower = jump
		end
	end
end

local function grantNearbyBonus(player: Player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return
	end
	for _, other in Players:GetPlayers() do
		local otherData = PlayerData.get(other)
		local otherRoot = other.Character and other.Character:FindFirstChild("HumanoidRootPart")
		if
			other ~= player
			and otherData ~= nil
			and otherRoot ~= nil
			and otherRoot:IsA("BasePart")
			and (otherRoot.Position - root.Position).Magnitude <= Config.BreakthroughBonusRadius
		then
			Cultivation.grantQi(
				other,
				CultivationMath.cost(otherData) * Config.BreakthroughBonusFraction,
				"breakthrough_witness"
			)
		end
	end
end

local function resolveBreakthrough(player: Player, tierFrom: number, unfreeze: (() -> ())?)
	breakingThrough[player] = nil
	if unfreeze then
		unfreeze()
	end

	local data = PlayerData.get(player)
	if data == nil then
		return -- pemain sudah keluar
	end

	-- Keadaan bisa berubah selama adegan (mis. perintah admin); periksa ulang sebelum menjatuhkan hasil.
	local now = os.time()
	local ok = CultivationMath.checkBreakthrough(data, now)
	local success = false
	if ok then
		-- Jimat anti-gagal: bila terobosan gagal, tanpa biaya (pil kembali, tanpa jeda) dan jimat terpakai.
		local protected = data.monetization.talismans.antiFail > 0
		success = CultivationMath.resolveBreakthrough(data, now, math.random(), protected)
		if not success and protected then
			data.monetization.talismans.antiFail -= 1
		end
	end

	publish(player, data)
	PlayerData.replicate(player)
	Remotes.event("BreakthroughResult"):FireAllClients({
		userId = player.UserId,
		name = player.DisplayName,
		success = success,
		cancelled = not ok,
		tierFrom = tierFrom,
		tier = data.tier,
		readyAt = data.breakthroughReadyAt,
	})

	if ok then -- terobosan yang dibatalkan bukan "gagal"
		Telemetry.breakthrough(player, tierFrom, success)
	end
	if success then
		Season.award(player, "breakthrough")
		Routine.tutorialEvent(player, "breakthrough")
		grantNearbyBonus(player)
	end
end

-- Memulai terobosan. Mengembalikan (dimulai, alasan bila tidak). Hasil datang lewat BreakthroughResult.
-- Adegan terobosan sedang berjalan (dipakai Flight lewat Main.server).
function Cultivation.isBusy(player: Player): boolean
	return breakingThrough[player] == true
end

function Cultivation.attemptBreakthrough(player: Player): (boolean, string?)
	local data = PlayerData.get(player)
	if data == nil then
		return false, "no_data"
	end
	if breakingThrough[player] then
		return false, "busy"
	end
	-- Pingsan (disambar penjaga) membekukan WalkSpeed; terobosan di tengah pingsan membuat kecepatan pemain macet di 0.
	if player:GetAttribute("Stunned") == true then
		return false, "stunned"
	end
	if Flight.isFlying(player) then
		return false, "flying" -- M15: mendarat dulu (adegan membekukan karakter)
	end
	local ok, reason = CultivationMath.checkBreakthrough(data, os.time())
	if not ok then
		return false, reason
	end

	breakingThrough[player] = true
	setMeditating(player, false)
	local unfreeze = freezeCharacter(player)
	local tierFrom = data.tier
	Remotes.event("BreakthroughStarted"):FireAllClients(player.UserId, tierFrom)

	task.delay(Config.BreakthroughSceneSeconds, resolveBreakthrough, player, tierFrom, unfreeze)
	return true, nil
end

-- Siklus hidup --------------------------------------------------------------------------------

local function onLoaded(player: Player)
	local data = PlayerData.get(player)
	if data == nil then
		return
	end
	-- Satu Pil Terobosan sekali seumur profil, supaya terobosan pertama bisa langsung dicoba.
	if not data.starterPillGranted then
		data.starterPillGranted = true
		local key = CultivationMath.BREAKTHROUGH_PILL
		-- Maksimal 1 dipegang (profil lama bisa sudah memegang satu).
		data.pills[key] = math.max(data.pills[key] or 0, 1)
	end
	player:SetAttribute("Meditating", false)
	publish(player, data)
end

function Cultivation.start()
	PlayerData.Loaded:Connect(onLoaded)
	for _, player in Players:GetPlayers() do
		onLoaded(player)
	end

	Players.PlayerRemoving:Connect(function(player)
		meditating[player] = nil
		meditateStartedAt[player] = nil
		unwatchMovement(player)
		seatedHeight[player] = nil
		stillTicks[player] = nil
		autoSuppressed[player] = nil
		-- breakingThrough dibersihkan oleh resolveBreakthrough saat adegan selesai.
	end)

	Remotes.event("SetMeditating").OnServerEvent:Connect(function(player: Player, value: unknown)
		if type(value) ~= "boolean" or not Limiter.consume(player, 1) then
			return -- laju dibatasi: SetMeditating bolak-balik mereplikasi atribut ke semua klien (audit M14)
		end
		local data = PlayerData.get(player)
		if data == nil then
			return
		end
		if breakingThrough[player] then
			notify(player, { action = "meditate", ok = false, reason = "busy" })
			return
		end
		if value and Flight.isFlying(player) then
			notify(player, { action = "meditate", ok = false, reason = "flying" })
			return
		end
		if value and not isStill(player) then
			notify(player, { action = "meditate", ok = false, reason = "moving" })
			return
		end
		if value == false and data.monetization.passes.AutoMeditate == true then
			autoSuppressed[player] = true
		end
		setMeditating(player, value)
	end)

	Remotes.func("AttemptBreakthrough").OnServerInvoke = function(player: Player)
		if not Limiter.consume(player, 1) then
			return false, "busy"
		end
		return Cultivation.attemptBreakthrough(player)
	end

	-- Klien meminta ringkasan awal sendiri karena event pertama bisa terkirim sebelum HUD siap.
	Remotes.func("GetCultivation").OnServerInvoke = function(player: Player)
		if not Limiter.consume(player, 1) then
			return nil
		end
		local data = PlayerData.waitFor(player)
		return if data then snapshot(data) else nil
	end

	task.spawn(function()
		while true do
			task.wait(1)
			meditationTick()
		end
	end)
end

-- Dipakai DebugCommands untuk memaksa tampilan menyegarkan diri setelah data diubah langsung.
function Cultivation.refresh(player: Player)
	local data = PlayerData.get(player)
	if data then
		publish(player, data)
		PlayerData.replicate(player)
	end
end

return Cultivation
