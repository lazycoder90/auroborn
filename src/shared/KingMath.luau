--!strict
-- Logika murni gelar King bulanan (tanpa layanan Roblox, teruji di Lune): kunci periode, peringkat, penentuan pemenang,
-- diskualifikasi, konfirmasi, dan hadiah. Penyimpanan lintas-server ada di server/KingStore.

local KingData = require(script.Parent.Data.King)

local KingMath = {}

export type Entry = { userId: number, name: string, qi: number }
export type Record = {
	period: string,
	status: string, -- "pending" | "confirmed"
	decidedAt: number,
	confirmedAt: number?,
	ranking: { Entry },
	disqualified: { [string]: boolean }, -- kunci = tostring(userId)
}

-- Hari sejak 1970-01-01 dari tanggal sipil (algoritma Howard Hinnant; murni aritmetika, tanpa zona waktu).
local function daysFromCivil(year: number, month: number, day: number): number
	local y = if month <= 2 then year - 1 else year
	local era = math.floor(y / 400)
	local yoe = y - era * 400
	local mp = (month + 9) % 12
	local doy = math.floor((153 * mp + 2) / 5) + day - 1
	local doe = yoe * 365 + math.floor(yoe / 4) - math.floor(yoe / 100) + doy
	return era * 146097 + doe - 719468
end

local function civilFromDays(z: number): (number, number, number)
	z += 719468
	local era = math.floor(z / 146097)
	local doe = z - era * 146097
	local yoe = math.floor(
		(doe - math.floor(doe / 1460) + math.floor(doe / 36524) - math.floor(doe / 146096)) / 365
	)
	local y = yoe + era * 400
	local doy = doe - (365 * yoe + math.floor(yoe / 4) - math.floor(yoe / 100))
	local mp = math.floor((5 * doy + 2) / 153)
	local d = doy - math.floor((153 * mp + 2) / 5) + 1
	local m = if mp < 10 then mp + 3 else mp - 9
	return (if m <= 2 then y + 1 else y), m, d
end

-- Kunci periode: bulan UTC "YYYY_MM"; atau "T<n>" bila `periodSeconds` diberikan (pemendekan untuk uji).
function KingMath.periodKey(now: number, periodSeconds: number?): string
	if periodSeconds then
		return `T{math.floor(now / periodSeconds)}`
	end
	local year, month = civilFromDays(math.floor(now / 86400))
	return string.format("%04d_%02d", year, month)
end

-- Kunci periode sebelumnya.
function KingMath.previousKey(now: number, periodSeconds: number?): string
	if periodSeconds then
		return `T{math.floor(now / periodSeconds) - 1}`
	end
	local year, month = civilFromDays(math.floor(now / 86400))
	month -= 1
	if month == 0 then
		month, year = 12, year - 1
	end
	return string.format("%04d_%02d", year, month)
end

-- Kunci `n` periode terakhir sebelum sekarang, dari yang TERTUA ke yang terbaru (untuk menyusul periode yang terlewat).
function KingMath.previousKeys(now: number, periodSeconds: number?, n: number): { string }
	local keys: { string } = {}
	local cursor = now
	for _ = 1, n do
		local key = KingMath.previousKey(cursor, periodSeconds)
		table.insert(keys, 1, key)
		-- mundur ke dalam periode sebelumnya
		cursor = if periodSeconds
			then (math.floor(cursor / periodSeconds) - 1) * periodSeconds
			else KingMath.periodEndsAt(cursor, nil)
				- 1
				- 40 * 86400 -- pasti di bulan sebelumnya (maks 31 hari)
	end
	return keys
end

-- Waktu (detik epoch) periode saat ini mulai.
function KingMath.periodStartsAt(now: number, periodSeconds: number?): number
	if periodSeconds then
		return math.floor(now / periodSeconds) * periodSeconds
	end
	local year, month = civilFromDays(math.floor(now / 86400))
	return daysFromCivil(year, month, 1) * 86400
end

-- Waktu (detik epoch) periode saat ini berakhir.
function KingMath.periodEndsAt(now: number, periodSeconds: number?): number
	if periodSeconds then
		return (math.floor(now / periodSeconds) + 1) * periodSeconds
	end
	local year, month = civilFromDays(math.floor(now / 86400))
	month += 1
	if month == 13 then
		month, year = 1, year + 1
	end
	return daysFromCivil(year, month, 1) * 86400
end

-- Nama bulan untuk tampilan ("Nov 2026"); kunci uji "T<n>" ditampilkan apa adanya.
function KingMath.periodLabel(key: string): string
	local year, month = string.match(key, "^(%d%d%d%d)_(%d%d)$")
	if year == nil or month == nil then
		return key
	end
	local names =
		{ "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }
	return `{names[tonumber(month) :: number] or month} {year}`
end

-- Peringkat dari kumpulan skor mentah: skor <= 0 dan pemain terkecuali (admin) dibuang; urut Qi turun lalu UserId naik
-- (seri deterministik); diambil `n` teratas. `names` memetakan UserId -> nama tampilan.
function KingMath.rank(
	raw: { { userId: number, qi: number } },
	excluded: { [number]: boolean },
	n: number,
	names: { [number]: string }?
): { Entry }
	local list: { Entry } = {}
	for _, row in raw do
		local qi = row.qi
		if
			type(row.userId) == "number"
			and type(qi) == "number"
			and qi == qi
			and qi > 0
			and qi < math.huge
			and not excluded[row.userId]
		then
			table.insert(list, {
				userId = row.userId,
				name = if names
					then (names[row.userId] or `Player{row.userId}`)
					else `Player{row.userId}`,
				qi = math.floor(qi),
			})
		end
	end
	table.sort(list, function(a, b)
		if a.qi ~= b.qi then
			return a.qi > b.qi
		end
		return a.userId < b.userId
	end)
	local top: { Entry } = {}
	for i = 1, math.min(n, #list) do
		top[i] = list[i]
	end
	return top
end

-- Catatan pemenang periode `period` yang baru ditutup; status awal "pending" (menunggu konfirmasi admin).
function KingMath.finalize(period: string, ranking: { Entry }, now: number): Record
	local copy: { Entry } = {}
	for i, entry in ranking do
		if i > KingData.BoardSize then
			break
		end
		copy[i] = { userId = entry.userId, name = entry.name, qi = entry.qi }
	end
	return {
		period = period,
		status = "pending",
		decidedAt = now,
		confirmedAt = nil,
		ranking = copy,
		disqualified = {},
	}
end

-- Daftar peringkat tanpa yang didiskualifikasi (peringkat dihitung ulang).
function KingMath.standing(record: Record): { Entry }
	local out: { Entry } = {}
	for _, entry in record.ranking do
		if record.disqualified[tostring(entry.userId)] ~= true then
			table.insert(out, entry)
		end
	end
	return out
end

function KingMath.winnerOf(record: Record): Entry?
	return KingMath.standing(record)[1]
end

-- Peringkat (1..) seorang pemain di catatan, atau nil.
function KingMath.rankOf(record: Record, userId: number): number?
	for i, entry in KingMath.standing(record) do
		if entry.userId == userId then
			return i
		end
	end
	return nil
end

-- Mendiskualifikasi pemain dari catatan yang masih "pending". Mengembalikan (berhasil, alasan): not_pending, not_listed.
function KingMath.disqualify(record: Record, userId: number): (boolean, string?)
	if record.status ~= "pending" then
		return false, "not_pending"
	end
	local found = false
	for _, entry in record.ranking do
		if entry.userId == userId then
			found = true
		end
	end
	if not found then
		return false, "not_listed"
	end
	record.disqualified[tostring(userId)] = true
	return true, nil
end

function KingMath.confirm(record: Record, now: number): (boolean, string?)
	if record.status ~= "pending" then
		return false, "not_pending"
	end
	record.status = "confirmed"
	record.confirmedAt = now
	return true, nil
end

-- Sah otomatis bila admin tidak bertindak dalam jendela konfirmasi.
function KingMath.autoConfirmDue(record: Record, now: number, windowSeconds: number?): boolean
	return record.status == "pending"
		and now - record.decidedAt >= (windowSeconds or KingData.ConfirmWindowSeconds)
end

-- Apakah Qi dari `source` dihitung ke skor bulanan King (daftar putih King.ScoreSources).
function KingMath.countsForScore(source: string?): boolean
	return source ~= nil and KingData.ScoreSources[source] == true
end

-- Stone hadiah peringkat (2..10); peringkat 1 dan di luar 10 besar = 0.
function KingMath.rewardStones(rank: number): number
	return KingData.RankStones[rank] or 0
end

-- Menambahkan catatan ke riwayat (urut periode masuk; satu catatan per periode; dipangkas HistoryKeep terakhir).
-- Mengembalikan false bila periode sudah ada.
function KingMath.addRecord(records: { Record }, record: Record): boolean
	for _, existing in records do
		if existing.period == record.period then
			return false
		end
	end
	table.insert(records, record)
	while #records > KingData.HistoryKeep do
		table.remove(records, 1)
	end
	return true
end

function KingMath.findRecord(records: { Record }, period: string): Record?
	for _, record in records do
		if record.period == period then
			return record
		end
	end
	return nil
end

function KingMath.latestConfirmed(records: { Record }): Record?
	for i = #records, 1, -1 do
		if records[i].status == "confirmed" and KingMath.winnerOf(records[i]) ~= nil then
			return records[i]
		end
	end
	return nil
end

function KingMath.latestPending(records: { Record }): Record?
	for i = #records, 1, -1 do
		if records[i].status == "pending" then
			return records[i]
		end
	end
	return nil
end

-- Judul pemain menurut peringkatnya di catatan terkonfirmasi terbaru (nil = tanpa gelar bulanan).
function KingMath.titleFor(record: Record, rank: number): string
	local label = KingMath.periodLabel(record.period)
	if rank == 1 then
		return `Cultivation King - {label}`
	end
	return `Top {rank} - {label}`
end

-- Sanitasi catatan dari penyimpanan (data rusak/diedit tidak boleh merusak server). nil bila tak bisa diselamatkan.
function KingMath.sanitizeRecord(raw: unknown): Record?
	if type(raw) ~= "table" then
		return nil
	end
	local r = raw :: any
	if
		type(r.period) ~= "string"
		or #r.period > 16
		or (r.status ~= "pending" and r.status ~= "confirmed")
	then
		return nil
	end
	if type(r.decidedAt) ~= "number" or r.decidedAt ~= r.decidedAt then
		return nil
	end
	local ranking: { Entry } = {}
	local seenUsers: { [number]: boolean } = {}
	if type(r.ranking) == "table" then
		for _, e in r.ranking :: { any } do
			if
				type(e) == "table"
				and type(e.userId) == "number"
				and e.userId == math.floor(e.userId)
				and e.userId > 0
				and type(e.qi) == "number"
				and e.qi == e.qi
				and e.qi >= 0
				and e.qi < math.huge
				and not seenUsers[e.userId]
				and #ranking < KingData.BoardSize
			then
				local name = if type(e.name) == "string" and #e.name <= 40
					then e.name
					else `Player{e.userId}`
				seenUsers[e.userId] = true
				table.insert(ranking, { userId = e.userId, name = name, qi = math.floor(e.qi) })
			end
		end
	end
	local disqualified: { [string]: boolean } = {}
	if type(r.disqualified) == "table" then
		for key, v in r.disqualified :: { [any]: any } do
			if type(key) == "string" and v == true and tonumber(key) ~= nil then
				disqualified[key] = true
			end
		end
	end
	local confirmedAt = if type(r.confirmedAt) == "number"
			and r.confirmedAt == r.confirmedAt
		then r.confirmedAt
		else nil
	local status: string = r.status
	local result: Record = {
		period = r.period,
		status = status,
		decidedAt = r.decidedAt,
		confirmedAt = confirmedAt,
		ranking = ranking,
		disqualified = disqualified,
	}
	return result
end

return KingMath
