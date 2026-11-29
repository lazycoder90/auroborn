--!strict
-- Penyimpanan lintas-server gelar King: papan skor per periode (OrderedDataStore) dan dokumen riwayat (DataStore).
-- Di Studio tanpa akses API (place belum dipublikasikan) otomatis memakai memori (hanya hidup selama sesi uji), sama seperti
-- PlayerData. Semua panggilan DataStore dibungkus pcall dan boleh gagal: pemanggil menerima nil/false, tidak pernah galat.

local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")

local KingStore = {}

KingStore.persistent = false
-- usable: boleh membaca/menulis hasil yang SAH. Di produksi, probe DataStore yang gagal => false (mode baca-saja: tidak ada
-- finalisasi dan hadiah dari skor memori lokal). Di Studio tanpa API: memori diperbolehkan (uji).
KingStore.usable = false
local IS_STUDIO = RunService:IsStudio()
-- Studio memakai DataStore TERPISAH agar uji (skor palsu, konfirmasi) tidak mengotori data produksi.
local PREFIX = if IS_STUDIO then "Studio_" else ""

local historyStore: DataStore? = nil
local boardStores: { [string]: OrderedDataStore } = {}

-- Memori (cadangan)
local memBoard: { [string]: { [number]: number } } = {}
local memDocs: { [string]: string } = {} -- JSON, agar perilakunya sama dengan DataStore (salinan, bukan referensi)

local function boardName(period: string): string
	return `{PREFIX}KingBoard_{period}`
end

local function boardStore(period: string): OrderedDataStore?
	local existing = boardStores[period]
	if existing then
		return existing
	end
	local ok, store = pcall(function()
		return DataStoreService:GetOrderedDataStore(boardName(period))
	end)
	if ok then
		boardStores[period] = store
		return store
	end
	return nil
end

local function probe(): boolean
	return (
		pcall(function()
			local store = DataStoreService:GetDataStore(`{PREFIX}KingHistory_v1`)
			-- Panggilan nyata: gagal bila API tidak aktif.
			store:GetAsync("probe")
			historyStore = store
		end)
	)
end

-- Dipanggil sekali saat mulai (boleh yield). Produksi: mencoba ulang; gagal terus -> mode baca-saja (usable = false).
function KingStore.init()
	local ok = false
	for attempt = 1, if IS_STUDIO then 1 else 4 do
		ok = probe()
		if ok then
			break
		end
		task.wait(1.5 * attempt)
	end
	KingStore.persistent = ok
	if ok then
		KingStore.usable = true
	elseif IS_STUDIO then
		KingStore.usable = true -- uji: memori
		historyStore = nil
		warn(
			"[KingStore] DataStore tidak tersedia (Studio): papan dan riwayat King hanya di memori (tidak bertahan)"
		)
	else
		KingStore.usable = false
		historyStore = nil
		warn(
			"[KingStore] DataStore tidak tersedia di server nyata: King mode baca-saja (dicoba ulang tiap putaran)"
		)
	end
end

-- Dipanggil tiap putaran: di produksi mencoba memulihkan DataStore yang tadi gagal.
function KingStore.ensure(): boolean
	if KingStore.usable then
		return true
	end
	if not IS_STUDIO and probe() then
		KingStore.persistent = true
		KingStore.usable = true
		warn("[KingStore] DataStore pulih; King aktif kembali")
	end
	return KingStore.usable
end

-- Mengirim skor pemain untuk periode (hanya bila lebih besar dari yang tersimpan; skor tidak turun). Mengembalikan berhasil.
function KingStore.submit(period: string, userId: number, qi: number): boolean
	local value = math.floor(qi)
	if value <= 0 then
		return true
	end
	if not KingStore.persistent then
		local board = memBoard[period] or {}
		memBoard[period] = board
		if (board[userId] or 0) < value then
			board[userId] = value
		end
		return true
	end
	local store = boardStore(period)
	if store == nil then
		return false
	end
	local ok = pcall(function()
		store:UpdateAsync(
			tostring(userId),
			(
					function(old: number?): any
						if old ~= nil and old >= value then
							return nil -- tidak berubah
						end
						return value
					end
				) :: any
		)
	end)
	return ok
end

-- `n` skor tertinggi periode (urut turun). nil bila gagal dibaca.
function KingStore.top(period: string, n: number): { { userId: number, qi: number } }?
	if not KingStore.persistent then
		local out = {}
		local board = memBoard[period]
		if board then
			for userId, qi in board do
				table.insert(out, { userId = userId, qi = qi })
			end
		end
		table.sort(out, function(a, b)
			if a.qi ~= b.qi then
				return a.qi > b.qi
			end
			return a.userId < b.userId
		end)
		while #out > n do
			table.remove(out)
		end
		return out
	end
	local store = boardStore(period)
	if store == nil then
		return nil
	end
	local ok, pages = pcall(function()
		return store:GetSortedAsync(false, n)
	end)
	if not ok then
		return nil
	end
	local ok2, current = pcall(function()
		return pages:GetCurrentPage()
	end)
	if not ok2 then
		return nil
	end
	local out = {}
	for _, row in current :: { { key: string, value: number } } do
		local userId = tonumber(row.key)
		if userId and type(row.value) == "number" then
			table.insert(out, { userId = userId, qi = row.value })
		end
	end
	return out
end

-- Membaca dokumen (tabel) atau nil. Kedua nilai kembali: (berhasil dibaca, nilai).
function KingStore.get(key: string): (boolean, any)
	if not KingStore.persistent then
		local raw = memDocs[key]
		return true, if raw then HttpService:JSONDecode(raw) else nil
	end
	local store = historyStore
	if store == nil then
		return false, nil
	end
	local ok, value = pcall(function()
		return store:GetAsync(key)
	end)
	return ok, if ok then value else nil
end

-- Pembaruan atomik dokumen: `transform(old)` mengembalikan nilai baru, atau nil untuk membiarkan. Mengembalikan (berhasil, nilai baru).
function KingStore.update(key: string, transform: (any) -> any): (boolean, any)
	if not KingStore.persistent then
		local old = if memDocs[key] then HttpService:JSONDecode(memDocs[key]) else nil
		local new = transform(old)
		if new ~= nil then
			memDocs[key] = HttpService:JSONEncode(new)
			return true, new
		end
		return true, old
	end
	local store = historyStore
	if store == nil then
		return false, nil
	end
	local result: any = nil
	local ok = pcall(function()
		result = store:UpdateAsync(key, function(old)
			return transform(old)
		end)
	end)
	return ok, result
end

-- Dipakai uji Studio: memasukkan skor langsung (tanpa syarat "hanya naik"), mis. pemain palsu.
function KingStore.debugSet(period: string, userId: number, qi: number)
	if not KingStore.persistent then
		local board = memBoard[period] or {}
		memBoard[period] = board
		board[userId] = math.floor(qi)
	else
		KingStore.submit(period, userId, qi)
	end
end

return KingStore
