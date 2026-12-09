--!strict
-- Penyimpanan data pemain: DataStore + kunci sesi + autosave.
--
-- Aturan pakai:
--   * Data hanya diubah di server, langsung pada tabel yang dikembalikan `get`.
--   * Setelah mengubah data yang perlu dilihat klien, panggil `replicate(player)`.
--   * Kunci sesi mencegah dua server menulis profil yang sama (duplikasi item).
--
-- Di Studio tanpa akses API (place belum dipublikasikan), data hanya disimpan di memori
-- dan tidak bertahan setelah sesi uji selesai. Di server sungguhan, kegagalan memuat
-- berarti pemain di-kick dan tidak ada yang disimpan (agar data lama tidak tertimpa).

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local InventorySanitize = require(ReplicatedStorage.Shared.InventorySanitize)
local Policy = require(script.Parent.Policy)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local TableUtil = require(ReplicatedStorage.Shared.Util.TableUtil)
local UpgradeMath = require(ReplicatedStorage.Shared.UpgradeMath)
local Template = require(script.Template)

export type Data = Template.Data

type Lock = { id: string, t: number }
type Record = { data: Data?, lock: Lock? }

type Session = {
	data: Data,
	persistent: boolean, -- false = hanya memori (Studio tanpa API)
	saving: boolean,
}

local SESSION_ID = HttpService:GenerateGUID(false)
local CURRENT_VERSION = Template.dataVersion

local store: DataStore? = nil
local storeOk, storeErr = pcall(function()
	-- Studio memakai store terpisah: uji di Studio (API aktif) tidak boleh menimpa profil produksi (audit M14).
	store = DataStoreService:GetDataStore(
		(if RunService:IsStudio() then "Studio_" else "") .. Config.DataStoreName
	)
end)
if not storeOk then
	warn(`[PlayerData] DataStore tidak tersedia: {storeErr}`)
end

local sessions: { [Player]: Session } = {}
local inFlightSaves = 0 -- jumlah penyimpanan yang sedang berjalan (ditunggu saat server mati)
local releasing: { [number]: boolean } = {} -- UserId yang kuncinya sedang dilepas (tahan load ulang)
local removing: { [Player]: boolean } = setmetatable({}, { __mode = "k" }) :: any -- sudah lewat PlayerRemoving
local loadedEvent = Instance.new("BindableEvent")

local PlayerData = {}
-- Terpicu (player: Player) saat data pemain siap. Ambil datanya lewat PlayerData.get:
-- BindableEvent menyalin tabel, jadi data tidak dikirim lewat sinyal ini.
PlayerData.Loaded = loadedEvent.Event :: RBXScriptSignal

local function keyFor(player: Player): string
	return `Player_{player.UserId}`
end

local function lockIsFresh(lock: Lock?): boolean
	return lock ~= nil and (os.time() - lock.t) < Config.SessionLockTimeoutSeconds
end

-- Migrasi bertahap: tambahkan `if data.dataVersion < N then ... end` saat bentuk data berubah.
local function migrate(data: Data)
	-- v1 -> v2 (M22): level upgrade stasiun. Profil lama diberi level setara kapasitas lama (tier >= 4: 6 petak, 2 slot
	-- tungku, 2 slot tetas) supaya tidak ada yang kehilangan slot. `reconcile` sudah mengisi {1,1,1}; di sini ditimpa
	-- hanya bila profil memang v1 (idempoten: menjalankan dua kali = hasil sama).
	if data.dataVersion < 2 then
		data.upgrades = UpgradeMath.legacyLevels(data.tier) :: any
	end
	-- Jangan menurunkan versi bila data ditulis server yang lebih baru (rollback).
	data.dataVersion = math.max(data.dataVersion, CURRENT_VERSION)
end

local function prepare(raw: Data?): Data
	local data: Data
	if raw == nil then
		data = TableUtil.deepCopy(Template)
		data.createdAt = os.time()
	else
		data = raw
		TableUtil.reconcile(data :: any, Template :: any)
		migrate(data)
	end
	-- Perbaiki angka sampah / ID asing; tidak pernah melempar galat. NaN tidak boleh sampai tersimpan.
	local repairs = InventorySanitize.repair(data :: any)
	if #repairs > 0 then
		warn(
			`[PlayerData] {#repairs} perbaikan data saat dimuat: {table.concat(
				repairs,
				"; ",
				1,
				math.min(#repairs, 5)
			)}`
		)
	end
	return data
end

-- Mencoba memuat profil. Mengembalikan (status, data):
--   "ok"      -> data siap (nil = pemain baru)
--   "locked"  -> sesi lain masih memegang kunci
--   "error"   -> DataStore gagal
local function tryLoad(player: Player): ("ok" | "locked" | "error", Data?, string?)
	local ds = store
	if ds == nil then
		return "error", nil, "DataStore tidak tersedia"
	end

	local status: "ok" | "locked" = "ok"
	local loaded: Data? = nil
	local success, err = pcall(function()
		ds:UpdateAsync(keyFor(player), function(old: Record?)
			if
				old ~= nil
				and old.lock ~= nil
				and old.lock.id ~= SESSION_ID
				and lockIsFresh(old.lock)
			then
				status = "locked"
				return nil -- batalkan: jangan menulis apa pun
			end
			status = "ok"
			loaded = if old then old.data else nil
			return { data = loaded, lock = { id = SESSION_ID, t = os.time() } } :: Record
		end)
	end)

	if not success then
		return "error", nil, tostring(err)
	end
	return status, loaded, nil
end

-- Menyimpan profil. `release` = true saat pemain keluar (melepas kunci). Mengembalikan berhasil/tidak.
local function save(player: Player, session: Session, release: boolean): boolean
	if not session.persistent then
		return true
	end
	if session.saving then
		if not release then
			return true -- autosave tidak perlu menumpuk
		end
		while session.saving do -- melepas kunci harus menunggu simpanan yang sedang berjalan
			task.wait(0.1)
		end
	end
	local ds = store
	if ds == nil then
		return false
	end

	session.saving = true
	inFlightSaves += 1
	session.data.lastSeen = os.time()
	local snapshot = TableUtil.deepCopy(session.data)

	-- Penyimpanan saat keluar adalah kesempatan terakhir, jadi diulang bila gagal.
	local attempts = if release then Config.ReleaseSaveRetries else 1
	local ownsLock = true
	local success, err = false, nil :: any
	for attempt = 1, attempts do
		ownsLock = true
		success, err = pcall(function()
			ds:UpdateAsync(keyFor(player), function(old: Record?)
				if
					old ~= nil
					and old.lock ~= nil
					and old.lock.id ~= SESSION_ID
					and lockIsFresh(old.lock)
				then
					ownsLock = false
					return nil -- kunci direbut sesi lain: jangan menimpa
				end
				return {
					data = snapshot,
					lock = if release then nil else { id = SESSION_ID, t = os.time() },
				} :: Record
			end)
		end)
		if success then
			break
		end
		warn(`[PlayerData] simpan {player.Name} gagal (percobaan {attempt}/{attempts}): {err}`)
		if attempt < attempts then
			task.wait(Config.ReleaseSaveRetryDelaySeconds)
		end
	end
	session.saving = false
	inFlightSaves -= 1

	if not success then
		warn(`[PlayerData] gagal menyimpan {player.Name}: {err}`)
		return false
	end
	if not ownsLock then
		warn(`[PlayerData] kunci sesi {player.Name} hilang; penyimpanan dibatalkan`)
		-- Server lain memegang kunci (mis. DataStore lama mati lebih dari SessionLockTimeoutSeconds): kemajuan sesi ini tidak akan
		-- tersimpan, jadi pemain dikeluarkan alih-alih bermain diam-diam tanpa menyimpan (keputusan pemilik, M14). Penyimpanan saat
		-- keluar (release) tidak menendang: pemain sudah pergi.
		if not release and player.Parent ~= nil then
			player:Kick("Your session was taken over by another server. Please rejoin.")
		end
		return false
	end
	return true
end

local function onPlayerAdded(player: Player)
	-- Pemain yang keluar lalu masuk lagi ke server yang sama: tunggu penyimpanan terakhirnya
	-- selesai, kalau tidak data lama yang dimuat dan data baru tertimpa.
	while releasing[player.UserId] do
		task.wait(0.1)
	end

	local data: Data? = nil
	local persistent = true

	for attempt = 1, Config.LoadRetries do
		local status, loaded, err = tryLoad(player)
		if status == "ok" then
			local okPrepare, prepared = pcall(prepare, loaded)
			if okPrepare then
				data = prepared
				break
			end
			-- Data tak terduga membuat prepare melempar galat: jangan matikan thread (pemain tanpa sesi); perlakukan sebagai gagal muat.
			status, err = "error", `prepare gagal: {prepared}`
		end

		warn(
			`[PlayerData] memuat {player.Name} gagal ({status}, percobaan {attempt}/{Config.LoadRetries}): {err or ""}`
		)
		if status == "error" and RunService:IsStudio() then
			break -- Studio tanpa akses API: jangan menunggu retry, langsung pakai data memori
		end
		if not player.Parent then
			return
		end
		task.wait(Config.LoadRetryDelaySeconds)
		if not player.Parent then
			return
		end
	end

	-- Di Studio, kegagalan memuat (tanpa akses API, place belum dipublikasikan, atau kunci sisa
	-- dari sesi uji yang dihentikan paksa) tidak boleh menghalangi pengujian: pakai data memori.
	-- Data ini tidak pernah ditulis ke DataStore, jadi tidak bisa menimpa data sungguhan.
	if data == nil and RunService:IsStudio() and player.Parent ~= nil then
		warn(`[PlayerData] Studio: data {player.Name} hanya di memori (tidak tersimpan)`)
		data = prepare(nil)
		persistent = false
	end

	if player.Parent == nil or removing[player] then
		-- Pemain keluar saat memuat: lepaskan kunci bila sudah sempat dipegang.
		if data ~= nil and persistent then
			save(player, { data = data, persistent = true, saving = false }, true)
		end
		return
	end

	if data == nil then
		player:Kick("Your data could not be loaded. Please rejoin in a moment.")
		return
	end

	sessions[player] = { data = data, persistent = persistent, saving = false }
	loadedEvent:Fire(player)
	PlayerData.replicate(player)
end

-- Pemanggil luar (mis. King) yang butuh data pemain SEBELUM sesi dilepas saat keluar (audit M14: handler PlayerRemoving mereka berjalan setelah ini).
local beforeRelease: { (Player) -> () } = {}
function PlayerData.onBeforeRelease(callback: (Player) -> ())
	table.insert(beforeRelease, callback)
end

local function onPlayerRemoving(player: Player)
	removing[player] = true
	local session = sessions[player]
	if session ~= nil then
		for _, callback in beforeRelease do
			task.spawn(callback, player) -- sinkron sampai yield pertama: callback sempat membaca PlayerData.get(player)
		end
	end
	if session == nil then
		return
	end
	sessions[player] = nil
	releasing[player.UserId] = true
	save(player, session, true)
	releasing[player.UserId] = nil
end

-- Data pemain, atau nil bila belum selesai dimuat / sudah keluar.
function PlayerData.get(player: Player): Data?
	local session = sessions[player]
	return if session then session.data else nil
end

-- Menunggu sampai data pemain siap. Mengembalikan nil bila pemain keluar sebelum itu.
function PlayerData.waitFor(player: Player): Data?
	while player.Parent ~= nil do
		local session = sessions[player]
		if session then
			return session.data
		end
		task.wait(0.1)
	end
	return nil
end

-- Mengirim salinan data terbaru ke klien pemain itu.
-- Salinan untuk klien: data profil + kebijakan paid-random pemain itu (tidak disimpan; kanal per pemain, bukan atribut yang terlihat semua klien).
local function clientCopy(player: Player, data: Data): any
	local copy = TableUtil.deepCopy(data) :: any
	copy.paidRandomRestricted = Policy.isRestricted(player)
	return copy
end

function PlayerData.replicate(player: Player)
	local session = sessions[player]
	if session then
		Remotes.event("DataUpdated"):FireClient(player, clientCopy(player, session.data))
	end
end

-- Menyimpan satu pemain sekarang (dipakai setelah pembelian Robux). Mengembalikan true bila tersimpan
-- (atau Studio tanpa DataStore). Menunggu (yield).
function PlayerData.saveNow(player: Player): boolean
	local session = sessions[player]
	if session == nil then
		return false
	end
	-- Simpanan yang sedang berjalan mengambil snapshot SEBELUM perubahan terbaru: tunggu selesai, lalu simpan ulang
	-- (kalau tidak, save() mengembalikan true tanpa menyimpan data terbaru).
	local deadline = os.clock() + 30
	while session.saving and os.clock() < deadline do
		task.wait(0.1)
	end
	if session.saving then
		return false
	end
	return save(player, session, false)
end

-- Menyimpan semua pemain segera (dipakai saat server mati).
function PlayerData.saveAll(release: boolean)
	local pending = 0
	for player, session in sessions do
		pending += 1
		task.spawn(function()
			save(player, session, release)
			pending -= 1
		end)
	end
	local deadline = os.clock() + 25
	while (pending > 0 or inFlightSaves > 0) and os.clock() < deadline do
		task.wait(0.1)
	end
end

function PlayerData.start()
	local lastGetData: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
	Remotes.func("GetData").OnServerInvoke = function(player: Player)
		local now = os.clock()
		if now - (lastGetData[player] or -math.huge) < Config.GetDataCooldownSeconds then
			return nil -- batasi spam dari klien
		end
		lastGetData[player] = now
		local data = PlayerData.waitFor(player)
		return if data then clientCopy(player, data) else nil
	end

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end

	-- Autosave berkala (juga memperbarui waktu kunci sesi).
	task.spawn(function()
		while true do
			task.wait(Config.AutosaveSeconds)
			for player, session in sessions do
				task.spawn(save, player, session, false)
			end
		end
	end)

	game:BindToClose(function()
		-- Pemain yang masih ada akan dilepas kuncinya sekali di sini.
		PlayerData.saveAll(true)
		table.clear(sessions)
	end)
end

return PlayerData
