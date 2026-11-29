--!strict
-- Gelar Cultivation King bulanan: skor Qi periode ke papan lintas-server, penentuan pemenang saat periode berganti,
-- konfirmasi admin (atau sah otomatis setelah jendela), hadiah, lencana, dan tampilan plaza.
--
-- Aturan penting:
--  * Skor = Qi DASAR yang dihitung server (Cultivation: bantuan Elder dan pengali tidak dihitung). Admin terdaftar tidak ikut peringkat
--    (tidak mengirim skor dan disaring saat membaca).
--  * Pemenang baru berstatus "pending" sampai admin mengonfirmasi atau ConfirmWindow lewat; admin bisa mendiskualifikasi
--    (peringkat berikutnya naik) selama masih pending.
--  * Semua penulisan dokumen riwayat atomik (UpdateAsync): server mana pun yang lebih dulu menentukan periode menang; yang lain tidak menduplikasi.
--
-- Kontrak remote:  GetKingBoard() -> ringkasan papan/riwayat untuk panel klien.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local KingData = require(Shared.Data.King)
local KingMath = require(Shared.KingMath)
local NumberFormat = require(Shared.Util.NumberFormat)
local Remotes = require(Shared.Remotes)
local Admin = require(script.Parent.Admin)
local KingPlaza = require(script.Parent.KingPlaza)
local KingStore = require(script.Parent.KingStore)
local Limiter = require(script.Parent.Limiter)
local PlayerData = require(script.Parent.PlayerData)
local ServerConfig = require(script.Parent.ServerConfig)

local King = {}

local RECORDS_KEY = "records"

local records: { KingMath.Record } = {}
local top: { KingMath.Entry } = {}
local lastSubmitted: { [Player]: number } = {}
local skippedFinalize: { [string]: boolean } = {}
local announced: { [string]: boolean } = {}
local firstRead = true
local nameCache: { [number]: string } = {}
local nameFailed: { [number]: boolean } = {}
local lastPlazaSignature = ""

local function now(): number
	return os.time()
end

local function periodKey(): string
	return KingMath.periodKey(now(), ServerConfig.KingPeriodSeconds)
end

local function adminMap(): { [number]: boolean }
	local map: { [number]: boolean } = {}
	for _, id in ServerConfig.AdminUserIds do
		map[id] = true
	end
	return map
end

local function nameOf(userId: number): string
	local cached = nameCache[userId]
	if cached then
		return cached
	end
	local player = Players:GetPlayerByUserId(userId)
	if player then
		nameCache[userId] = player.DisplayName
		return player.DisplayName
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	if ok and type(name) == "string" then
		nameCache[userId] = name
		return name
	end
	-- Kegagalan TIDAK di-cache (dicoba lagi nanti); pemanggil boleh menunda keputusan permanen (finalisasi).
	nameFailed[userId] = true
	return `Player{userId}`
end

local function notify(player: Player, payload: { [string]: any })
	if player.Parent ~= nil then
		Remotes.event("ActionResult"):FireClient(player, payload)
	end
end

local function announce(text: string)
	Remotes.event("ActionResult"):FireAllClients({ action = "announce", ok = true, text = text })
end

-- Daftar peringkat (dengan nama) dari skor mentah periode; admin disaring.
local function rankedFor(period: string): ({ KingMath.Entry }?, boolean)
	local raw = KingStore.top(period, KingData.BoardSize + #ServerConfig.AdminUserIds + 2)
	if raw == nil then
		return nil, false
	end
	local ranked = KingMath.rank(raw, adminMap(), KingData.BoardSize, nil)
	local fallback = false
	for _, entry in ranked do
		entry.name = nameOf(entry.userId)
		if nameFailed[entry.userId] then
			fallback = true
		end
	end
	return ranked, fallback
end

-- Di produksi hanya periode bulan kalender yang sah ("YYYY_MM"); kunci uji "T<n>" hanya di Studio.
local function periodAcceptable(period: string): boolean
	return RunService:IsStudio() or string.match(period, "^%d%d%d%d_%d%d$") ~= nil
end

local function readRecords(): boolean
	local ok, doc = KingStore.get(RECORDS_KEY)
	if not ok then
		return false
	end
	local list: { KingMath.Record } = {}
	if type(doc) == "table" then
		for _, raw in doc :: { any } do
			local record = KingMath.sanitizeRecord(raw)
			if record and periodAcceptable(record.period) then
				KingMath.addRecord(list, record)
			end
		end
	end
	records = list
	return true
end

-- Menerapkan keadaan riwayat ke dunia dan pemain: atribut, hadiah, plaza, upacara.
local function applyState()
	local latest = KingMath.latestConfirmed(records)

	-- Upacara: catatan yang baru saja menjadi sah (bukan saat server baru mulai membaca riwayat lama).
	for _, record in records do
		if record.status == "confirmed" and not announced[record.period] then
			announced[record.period] = true
			local winner = KingMath.winnerOf(record)
			if winner and not firstRead then
				announce(
					`The new Cultivation King of {KingMath.periodLabel(record.period)} is {winner.name} with {NumberFormat.compact(
						winner.qi
					)} Qi!`
				)
				KingPlaza.celebrate()
			end
		end
	end

	firstRead = false -- hanya setelah SATU pembacaan riwayat berhasil (applyState dipanggil hanya bila baca sukses)

	-- Pemain: gelar bulanan, lencana, hadiah peringkat.
	for _, player in Players:GetPlayers() do
		local data = PlayerData.get(player)
		if data then
			local rank = if latest then KingMath.rankOf(latest, player.UserId) else nil
			player:SetAttribute("KingRank", rank)
			player:SetAttribute(
				"KingTitle",
				if latest and rank then KingMath.titleFor(latest, rank) else nil
			)
			local changed = false
			for _, record in records do
				if record.status == "confirmed" then
					local r = KingMath.rankOf(record, player.UserId)
					if r then
						if r == 1 and not data.king.formerKing then
							data.king.formerKing = true
							changed = true
						end
						if not data.king.claimed[record.period] then
							data.king.claimed[record.period] = true
							changed = true
							local stones = KingMath.rewardStones(r)
							if stones > 0 then
								data.spiritStones =
									math.min(Config.MaxStones, data.spiritStones + stones)
							end
							notify(player, {
								action = "king_reward",
								ok = true,
								rank = r,
								stones = stones,
								label = KingMath.periodLabel(record.period),
							})
						end
					end
				end
			end
			player:SetAttribute("FormerKing", data.king.formerKing)
			if changed then
				PlayerData.replicate(player)
			end
		end
	end

	-- Plaza: patung King (1), peringkat 2-3, papan bulan ini, Hall of Kings.
	local standing = if latest then KingMath.standing(latest) else {}
	local lines = { `Top cultivators - {KingMath.periodLabel(periodKey())}` }
	for i, entry in top do
		table.insert(lines, `{i}. {entry.name} - {NumberFormat.compact(entry.qi)} Qi`)
	end
	if #top == 0 then
		table.insert(lines, "No scores yet. Cultivate to claim the crown!")
	end
	local hall = { "Hall of Kings" }
	local shown = 0
	for i = #records, 1, -1 do
		local record = records[i]
		local winner = if record.status == "confirmed" then KingMath.winnerOf(record) else nil
		if winner and shown < 10 then
			table.insert(
				hall,
				`{KingMath.periodLabel(record.period)}: {winner.name} ({NumberFormat.compact(
					winner.qi
				)} Qi)`
			)
			shown += 1
		end
	end
	if shown == 0 then
		table.insert(hall, "No King has been crowned yet.")
	end
	local signature = table.concat(lines, "|")
		.. "#"
		.. table.concat(hall, "|")
		.. (if standing[1] then standing[1].userId else 0)
		.. ":"
		.. (if standing[2] then standing[2].userId else 0)
		.. ":"
		.. (if standing[3] then standing[3].userId else 0)
	if signature ~= lastPlazaSignature then
		lastPlazaSignature = signature
		KingPlaza.setBoard(table.concat(lines, "\n"))
		KingPlaza.setHall(table.concat(hall, "\n"))
	end
	-- Patung dipasang ulang tiap putaran (murah bila sudah ada): pembuatan model yang gagal sebelumnya dicoba lagi.
	local label = if latest then KingMath.periodLabel(latest.period) else ""
	for slot = 1, 3 do
		local entry = standing[slot]
		if entry then
			local caption = if slot == 1
				then `Cultivation King - {label}\n{entry.name}`
				else `#{slot} - {label}\n{entry.name}`
			KingPlaza.setStatue(slot, entry.userId, caption)
		else
			KingPlaza.setStatue(slot, nil, if slot == 1 then "The throne awaits a King" else "")
		end
	end
end

local function updateRecords(transform: (list: { KingMath.Record }) -> boolean): boolean
	local ok = KingStore.update(RECORDS_KEY, function(old)
		local list: { KingMath.Record } = {}
		if type(old) == "table" then
			for _, raw in old :: { any } do
				local record = KingMath.sanitizeRecord(raw)
				if record and periodAcceptable(record.period) then
					KingMath.addRecord(list, record)
				end
			end
		end
		if transform(list) then
			return list
		end
		return nil -- tidak ada perubahan
	end)
	return ok
end

-- Satu putaran: kirim skor, baca papan, tentukan periode yang baru berakhir, sahkan yang jatuh tempo, terapkan keadaan.
-- Mengirim skor satu pemain (bukan admin) untuk periode ini bila berubah. Dipanggil tiap putaran dan saat pemain keluar.
local function submitPlayer(player: Player)
	local data = PlayerData.get(player)
	if data == nil or Admin.isListed(player.UserId) then
		return
	end
	local current = periodKey()
	if data.stats.monthKey ~= current then
		return
	end
	local qi = math.floor(data.stats.qiGainedMonth)
	if qi > 0 and qi ~= lastSubmitted[player] then
		if KingStore.submit(current, player.UserId, qi) then
			lastSubmitted[player] = qi
		end
	end
end

-- Satu putaran: kirim skor, baca papan, tentukan periode yang baru berakhir (juga yang terlewat), sahkan yang jatuh tempo, terapkan keadaan.
-- Di produksi tanpa DataStore yang sah (mode baca-saja) tidak melakukan apa pun, supaya tidak ada pemenang/hadiah dari skor lokal.
local tickBody: () -> ()
local ticking = false -- cegah putaran bersamaan (tiap pemain masuk memicu tick; DataStore terbatas)

function King.tick()
	if ticking or not KingStore.ensure() then
		return
	end
	ticking = true
	local ok, err = pcall(tickBody :: any)
	ticking = false
	if not ok then
		warn(`[King] tick gagal: {err}`)
	end
end

tickBody = function()
	for _, player in Players:GetPlayers() do
		submitPlayer(player)
	end
	-- Papan periode ini.
	local ranked = rankedFor(periodKey())
	if ranked then
		top = ranked
	end
	if not readRecords() then
		return -- riwayat tidak terbaca: jangan menimpa atau mengumumkan apa pun pada putaran ini
	end

	-- Periode yang baru berakhir (dan sampai CatchUpPeriods sebelumnya, bila server tadi mati saat pergantian) ditentukan pemenangnya
	-- bila belum ada catatan (atomik; server pertama menang). Periode TERBARU menunggu masa tenggang agar skor terakhir semua server masuk.
	local ps = ServerConfig.KingPeriodSeconds
	local keys = KingMath.previousKeys(now(), ps, KingData.CatchUpPeriods)
	local grace = math.min(KingData.FinalizeGraceSeconds, if ps then ps / 4 else math.huge)
	local sincePeriodStart = now() - KingMath.periodStartsAt(now(), ps)
	local wrote = false
	for index, key in keys do
		local isLatest = index == #keys
		if
			KingMath.findRecord(records, key) == nil
			and not skippedFinalize[key]
			and periodAcceptable(key)
		then
			if not isLatest or sincePeriodStart >= grace then
				local prevRanked, fallbackNames = rankedFor(key)
				if prevRanked ~= nil and not fallbackNames then -- nama belum bisa dibaca -> tunda (jangan membekukan nama cadangan)
					if #prevRanked == 0 then
						skippedFinalize[key] = true
					else
						local decidedAt = now()
						if
							updateRecords(function(list)
								return KingMath.addRecord(
									list,
									KingMath.finalize(key, prevRanked, decidedAt)
								)
							end)
						then
							wrote = true
						end
					end
				end
			end
		end
	end
	if wrote and not readRecords() then
		return
	end

	-- Sahkan otomatis yang melewati jendela konfirmasi.
	local due = false
	for _, record in records do
		if KingMath.autoConfirmDue(record, now(), ServerConfig.KingConfirmWindowSeconds) then
			due = true
		end
	end
	if due then
		updateRecords(function(list)
			local changed = false
			for _, record in list do
				if
					KingMath.autoConfirmDue(record, now(), ServerConfig.KingConfirmWindowSeconds)
				then
					KingMath.confirm(record, now())
					changed = true
				end
			end
			return changed
		end)
		if not readRecords() then
			return
		end
	end
	applyState()
end

-- Admin: sahkan pemenang periode yang masih pending. Mengembalikan (berhasil, teks).
function King.confirmPending(): (boolean, string)
	local confirmed: string? = nil
	local ok = updateRecords(function(list)
		local pending = KingMath.latestPending(list)
		if pending == nil then
			return false
		end
		if KingMath.winnerOf(pending) == nil then
			return false
		end
		KingMath.confirm(pending, now())
		confirmed = pending.period
		return true
	end)
	readRecords()
	applyState()
	if not ok then
		return false, "store_failed"
	end
	if confirmed == nil then
		local pending = KingMath.latestPending(records)
		if pending ~= nil and KingMath.winnerOf(pending) == nil then
			return false, "no_eligible_winner" -- semua kandidat didiskualifikasi
		end
		return false, "nothing_pending"
	end
	return true, `Confirmed {KingMath.periodLabel(confirmed)}`
end

-- Admin: diskualifikasi pemain dari periode pending terbaru (peringkat berikutnya naik).
function King.disqualify(userId: number): (boolean, string)
	local result: string? = nil
	local ok = updateRecords(function(list)
		local pending = KingMath.latestPending(list)
		if pending == nil then
			result = "nothing_pending"
			return false
		end
		local done, why = KingMath.disqualify(pending, userId)
		if not done then
			result = why or "denied"
			return false
		end
		result = "ok"
		return true
	end)
	readRecords()
	applyState()
	if not ok then
		return false, "store_failed"
	end
	if result ~= "ok" then
		return false, result or "denied"
	end
	return true, `Disqualified {nameOf(userId)}`
end

-- Ringkasan untuk panel klien.
local function snapshotFor(player: Player): { [string]: any }
	local data = PlayerData.get(player)
	local latest = KingMath.latestConfirmed(records)
	local winner = if latest then KingMath.winnerOf(latest) else nil
	local current = periodKey()
	local myRank: number? = nil
	for i, entry in top do
		if entry.userId == player.UserId then
			myRank = i
		end
	end
	local hall = {}
	for i = #records, 1, -1 do
		local record = records[i]
		local w = if record.status == "confirmed" then KingMath.winnerOf(record) else nil
		if w and #hall < 12 then
			table.insert(
				hall,
				{ label = KingMath.periodLabel(record.period), name = w.name, qi = w.qi }
			)
		end
	end
	local pendingInfo: { [string]: any }? = nil
	if Admin.isAdmin(player) then
		local pending = KingMath.latestPending(records)
		if pending then
			local list = {}
			for _, entry in KingMath.standing(pending) do
				table.insert(list, { userId = entry.userId, name = entry.name, qi = entry.qi })
			end
			pendingInfo = {
				label = KingMath.periodLabel(pending.period),
				confirmsAt = pending.decidedAt
					+ (ServerConfig.KingConfirmWindowSeconds or KingData.ConfirmWindowSeconds),
				standing = list,
			}
		end
	end
	return {
		label = KingMath.periodLabel(current),
		endsAt = KingMath.periodEndsAt(now(), ServerConfig.KingPeriodSeconds),
		top = top,
		mineQi = if data and data.stats.monthKey == current
			then math.floor(data.stats.qiGainedMonth)
			else 0,
		mineRank = myRank,
		excluded = Admin.isListed(player.UserId),
		king = if winner and latest
			then { name = winner.name, qi = winner.qi, label = KingMath.periodLabel(latest.period) }
			else nil,
		hall = hall,
		pending = pendingInfo,
		persistent = KingStore.persistent,
	}
end

-- Dipakai DebugCommands (Studio).
function King.debugSetScore(userId: number, qi: number)
	KingStore.debugSet(periodKey(), userId, qi)
end

function King.debugReset()
	table.clear(skippedFinalize)
	lastPlazaSignature = ""
end

function King.start()
	KingStore.init()
	KingPlaza.build()
	Remotes.func("GetKingBoard").OnServerInvoke = function(player: Player)
		if not Limiter.consume(player, 2) then
			return nil
		end
		return snapshotFor(player)
	end
	-- Skor terakhir dikirim sebelum data pemain dilepas (agar Qi menjelang batas bulan tidak hilang): lewat hook PlayerData,
	-- karena handler PlayerRemoving King berjalan SETELAH sesi dilepas (PlayerData.start lebih dulu).
	PlayerData.onBeforeRelease(submitPlayer)
	Players.PlayerRemoving:Connect(function(player)
		task.delay(5, function()
			lastSubmitted[player] = nil
		end)
	end)
	PlayerData.Loaded:Connect(function(_player: Player)
		task.defer(King.tick)
	end)
	task.spawn(function()
		while true do
			local ok, err = pcall(King.tick :: any)
			if not ok then
				warn(`[King] tick gagal: {err}`)
			end
			task.wait(KingData.PollSeconds)
		end
	end)
end

return King
