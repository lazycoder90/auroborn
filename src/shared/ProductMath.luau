--!strict
-- Logika murni produk Robux (tanpa layanan Roblox, teruji di Lune): keadaan boost/pass/jimat, pengali, dan pemberian
-- produk yang hanya mengubah data pemain. Efek global (restock toko, isi ulang sarang, panggil fenomena) ditangani server.

local Config = require(script.Parent.Config)
local Cosmetics = require(script.Parent.Data.Cosmetics)
local EggMath = require(script.Parent.EggMath)
local FurnaceMath = require(script.Parent.FurnaceMath)
local GardenMath = require(script.Parent.GardenMath)
local Monetization = require(script.Parent.Data.Monetization)
local Products = require(script.Parent.Data.Products)
local UpgradeMath = require(script.Parent.UpgradeMath)

local ProductMath = {}

export type State = {
	receipts: { [string]: number }, -- PurchaseId -> waktu (anti pembelian ganda)
	passes: { [string]: boolean }, -- cache kepemilikan game pass (diverifikasi ulang server saat masuk)
	boosts: { doubleQiUntil: number, luckUntil: number, runUntil: number },
	talismans: { protect: number, antiFail: number },
	-- Kredit: pembelian berbayar yang efeknya sudah tidak bermakna saat tanda terima diproses (mis. timer selesai alami
	-- selagi dialog beli terbuka). Pemain tidak dirugikan: kredit dipakai gratis nanti (lihat grantOrCredit/useCredit).
	credits: { finish: number, finishAll: number, retry: number, call: number },
	cosmetics: { owned: { [string]: boolean }, aura: string?, title: string?, sword: string? }, -- kunci kepemilikan "aura:gold", "title:seeker"
}

export type Data = {
	tier: number,
	spiritStones: number,
	plots: { [string]: { readyAt: number } },
	furnace: { [string]: { readyAt: number, count: number? } },
	hatchery: { [string]: { readyAt: number } },
	breakthroughReadyAt: number,
	monetization: State,
	upgrades: { [string]: number }?,
}

function ProductMath.newState(): State
	return {
		receipts = {},
		passes = {},
		boosts = { doubleQiUntil = 0, luckUntil = 0, runUntil = 0 },
		talismans = { protect = 0, antiFail = 0 },
		credits = { finish = 0, finishAll = 0, retry = 0, call = 0 },
		cosmetics = { owned = {}, aura = nil, title = nil, sword = nil },
	}
end

local function active(untilTime: number, now: number): boolean
	return untilTime > now
end

function ProductMath.hasPass(state: State?, key: string): boolean
	return state ~= nil and state.passes[key] == true
end

-- Pengali Qi dari penguat (Double Qi). Pemula 2x dihitung terpisah (RoutineMath).
function ProductMath.qiBoost(state: State?, now: number): number
	if state and active(state.boosts.doubleQiUntil, now) then
		return Monetization.DoubleQiMultiplier
	end
	return 1
end

-- Pengali kecepatan timer untuk timer yang baru dimulai.
function ProductMath.timerSpeed(state: State?): number
	return if ProductMath.hasPass(state, "FasterTimers")
		then Monetization.FasterTimersMultiplier
		else 1
end

-- Pengali bobot ukuran besar (>= 1) dari ramuan dan pass hoki.
function ProductMath.luckBoost(state: State?, now: number): number
	local boost = 1
	if state and active(state.boosts.luckUntil, now) then
		boost *= Monetization.LuckPotionBoost
	end
	if ProductMath.hasPass(state, "LuckBoost") then
		boost *= Monetization.LuckPassBoost
	end
	return boost
end

-- Pengali peluang mutasi (hanya ramuan hoki).
function ProductMath.mutationLuck(state: State?, now: number): number
	if state and active(state.boosts.luckUntil, now) then
		return Monetization.LuckMutationMultiplier
	end
	return 1
end

-- Pengali kecepatan lari dari ramuan dan pass.
function ProductMath.runMultiplier(state: State?, now: number): number
	local mult = 1
	if state and active(state.boosts.runUntil, now) then
		mult *= Monetization.RunPotionMultiplier
	end
	if ProductMath.hasPass(state, "RunBoost") then
		mult *= Monetization.RunPassMultiplier
	end
	return mult
end

-- Batas Qi offline dalam detik.
function ProductMath.offlineCapSeconds(state: State?): number
	return if ProductMath.hasPass(state, "LongOffline")
		then Monetization.LongOfflineSeconds
		else Config.OfflineQiCapSeconds
end

-- Menambah/menyambung boost: durasi ditumpuk (membeli lagi saat aktif memperpanjang, tidak mengganti).
local function extend(current: number, seconds: number, now: number): number
	return math.max(current, now) + seconds
end

-- Daftar semua timer yang sedang berjalan (readyAt > now): { kind, slot, remaining }.
export type Timer = { kind: string, slot: string, remaining: number }
function ProductMath.runningTimers(data: Data, now: number): { Timer }
	local timers: { Timer } = {}
	local extra = ProductMath.hasPass(data.monetization, "ExtraSlots")
	-- Hanya slot yang TERLIHAT (terbuka menurut tingkat/pass): slot terkunci tidak boleh dipilih (Robux terbuang).
	local plotCap = GardenMath.plotCapacity(UpgradeMath.level(data, "garden"), extra)
	local furnaceCap =
		FurnaceMath.slotCapacity(data.tier, UpgradeMath.level(data, "furnace"), extra)
	local hatchCap = EggMath.hatchSlots(UpgradeMath.level(data, "altar"), extra)
	for key, plot in data.plots do
		if plot.readyAt > now and (tonumber(key) or 99) <= plotCap then
			table.insert(timers, { kind = "plot", slot = key, remaining = plot.readyAt - now })
		end
	end
	for key, brew in data.furnace do
		-- Seduhan borongan (M22) tidak bisa diselesaikan dengan Robux: satu pembelian akan menghasilkan sampai 5 pil.
		if
			brew.readyAt > now
			and (tonumber(key) or 99) <= furnaceCap
			and (brew.count or 1) <= 1
		then
			table.insert(timers, { kind = "furnace", slot = key, remaining = brew.readyAt - now })
		end
	end
	for key, inc in data.hatchery do
		if inc.readyAt > now and (tonumber(key) or 99) <= hatchCap then
			table.insert(timers, { kind = "hatch", slot = key, remaining = inc.readyAt - now })
		end
	end
	table.sort(timers, function(a, b)
		if a.remaining ~= b.remaining then
			return a.remaining > b.remaining
		end
		if a.kind ~= b.kind then
			return a.kind < b.kind
		end
		return a.slot < b.slot
	end)
	return timers
end

local function setReady(data: Data, timer: Timer, now: number)
	local source: { [string]: { readyAt: number } } = if timer.kind == "plot"
		then data.plots
		elseif timer.kind == "furnace" then data.furnace :: any
		else data.hatchery
	source[timer.slot].readyAt = now
end

-- Memeriksa bentuk parameter pembelian (dari klien). nil = bentuk valid atau tidak ada parameter.
-- FinishTimer: { kind: "plot"|"furnace"|"hatch", slot: integer 1..6 }. CallPhenomenon: id fenomena (string).
function ProductMath.validParam(key: string, param: unknown): boolean
	if key == "FinishTimer" then
		if param == nil then
			return true
		end
		if type(param) ~= "table" then
			return false
		end
		local p = param :: any
		return (p.kind == "plot" or p.kind == "furnace" or p.kind == "hatch")
			and type(p.slot) == "number"
			and p.slot == math.floor(p.slot)
			and p.slot >= 1
			and p.slot <= 6
	end
	if key == "CallPhenomenon" then
		return type(param) == "string" and #(param :: string) <= 24
	end
	return param == nil
end

-- Apakah pembelian ini masih bermakna saat ini? (dicek sebelum menampilkan permintaan beli, agar Robux tidak terbuang)
function ProductMath.canGrant(
	data: Data,
	key: string,
	param: unknown,
	now: number
): (boolean, string?)
	local product = Products.ByKey[key]
	if product == nil or product.kind ~= "product" then
		return false, "unknown_product"
	end
	if not ProductMath.validParam(key, param) then
		return false, "bad_param"
	end
	if key == "FinishTimer" then
		local p = param :: any
		if p ~= nil then
			for _, timer in ProductMath.runningTimers(data, now) do
				if timer.kind == p.kind and timer.slot == tostring(p.slot) then
					return true, nil
				end
			end
			if p.kind == "furnace" then
				local brew = data.furnace[tostring(p.slot)]
				if brew ~= nil and (brew.count or 1) > 1 and brew.readyAt > now then
					return false, "batch_brew"
				end
			end
			return false, "no_timer"
		end
		return #ProductMath.runningTimers(data, now) > 0, "no_timer"
	end
	if key == "FinishAllTimers" then
		return #ProductMath.runningTimers(data, now) > 0, "no_timer"
	end
	if key == "BreakthroughRetry" then
		return data.breakthroughReadyAt > now, "no_cooldown"
	end
	return true, nil
end

-- Memberi produk yang hanya mengubah data. Mengembalikan (berhasil, alasan). Produk global (RestockShop, RefillNest,
-- CallPhenomenon) tidak ditangani di sini (server). Tidak ada yield.
function ProductMath.grant(data: Data, key: string, param: unknown, now: number): (boolean, string?)
	local state = data.monetization
	local ok, reason = ProductMath.canGrant(data, key, param, now)
	if not ok then
		return false, reason or "denied"
	end
	if key == "FinishTimer" then
		local timers = ProductMath.runningTimers(data, now)
		local target = timers[1] -- tanpa parameter: yang paling lama
		local p = param :: any
		if p ~= nil then
			target = { kind = p.kind, slot = tostring(p.slot), remaining = 0 }
		end
		setReady(data, target, now)
	elseif key == "FinishAllTimers" then
		for _, timer in ProductMath.runningTimers(data, now) do
			setReady(data, timer, now)
		end
	elseif key == "BreakthroughRetry" then
		data.breakthroughReadyAt = 0
	elseif key == "DoubleQi" then
		state.boosts.doubleQiUntil =
			extend(state.boosts.doubleQiUntil, Monetization.DoubleQiSeconds, now)
	elseif key == "LuckPotion" then
		state.boosts.luckUntil = extend(state.boosts.luckUntil, Monetization.LuckSeconds, now)
	elseif key == "RunPotion" then
		state.boosts.runUntil = extend(state.boosts.runUntil, Monetization.RunSeconds, now)
	elseif key == "ProtectTalisman" then
		state.talismans.protect = math.min(Config.MaxItemCount, state.talismans.protect + 1)
	elseif key == "AntiFailTalisman" then
		state.talismans.antiFail = math.min(Config.MaxItemCount, state.talismans.antiFail + 1)
	elseif Cosmetics.ByProductKey[key] then
		-- Idempoten: sudah dimiliki = tetap sukses (pembelian ganda tidak boleh membuat tanda terima macet).
		local c = Cosmetics.ByProductKey[key]
		state.cosmetics.owned[`{c.kind}:{c.id}`] = true
	elseif Monetization.StonePacks[key] then
		data.spiritStones =
			math.min(Config.MaxStones, data.spiritStones + Monetization.StonePacks[key])
	else
		return false, "not_data_product"
	end
	return true, nil
end

local CREDIT_FIELD: { [string]: string } = {
	FinishTimer = "finish",
	FinishAllTimers = "finishAll",
	BreakthroughRetry = "retry",
	CallPhenomenon = "call",
}

function ProductMath.creditField(key: string): string?
	return CREDIT_FIELD[key]
end

-- Untuk tanda terima YANG SUDAH DIBAYAR: beri efek bila masih bermakna; bila tidak, simpan sebagai KREDIT (pembelian tidak
-- pernah macet atau hilang). Mengembalikan "applied" | "credited" | "failed", alasan.
function ProductMath.grantOrCredit(
	data: Data,
	key: string,
	param: unknown,
	now: number
): (string, string?)
	local ok, reason = ProductMath.grant(data, key, param, now)
	if ok then
		return "applied", nil
	end
	local field = CREDIT_FIELD[key]
	if field and (reason == "no_timer" or reason == "no_cooldown" or reason == "bad_param") then
		local credits = data.monetization.credits :: any
		credits[field] = math.min(Config.MaxItemCount, credits[field] + 1)
		return "credited", reason
	end
	return "failed", reason
end

-- Memakai satu kredit (gratis) bila efeknya sekarang bermakna. Mengembalikan (berhasil, alasan).
function ProductMath.useCredit(
	data: Data,
	key: string,
	param: unknown,
	now: number
): (boolean, string?)
	local field = CREDIT_FIELD[key]
	if field == nil or key == "CallPhenomenon" then
		return false, "no_credit"
	end
	local credits = data.monetization.credits :: any
	if credits[field] < 1 then
		return false, "no_credit"
	end
	local ok, reason = ProductMath.grant(data, key, param, now)
	if not ok then
		return false, reason
	end
	credits[field] -= 1
	return true, nil
end

-- Mencatat tanda terima (anti pembelian ganda); hanya `ReceiptKeep` terakhir yang diingat.
-- Mengembalikan false bila PurchaseId sudah pernah dicatat.
function ProductMath.recordReceipt(state: State, purchaseId: string, now: number): boolean
	if state.receipts[purchaseId] ~= nil then
		return false
	end
	state.receipts[purchaseId] = now
	local count = 0
	for _ in state.receipts do
		count += 1
	end
	while count > Monetization.ReceiptKeep do
		local oldestKey, oldestTime = nil, math.huge
		for key, t in state.receipts do
			if key ~= purchaseId and t < oldestTime then
				oldestKey, oldestTime = key, t
			end
		end
		if oldestKey == nil then
			break
		end
		state.receipts[oldestKey] = nil
		count -= 1
	end
	return true
end

-- Apakah kosmetik ini sudah dimiliki? (dipakai prompt agar tidak membeli dua kali)
function ProductMath.ownsCosmetic(state: State?, productKey: string): boolean
	local c = Cosmetics.ByProductKey[productKey]
	return c ~= nil and state ~= nil and state.cosmetics.owned[`{c.kind}:{c.id}`] == true
end

-- Memakai/melepas kosmetik yang dimiliki. `id` nil = lepas. Mengembalikan (berhasil, alasan): bad_kind, unknown_id, not_owned.
function ProductMath.equip(state: State, kind: string, id: string?): (boolean, string?)
	local catalog = Cosmetics.byKind(kind)
	if catalog == nil then
		return false, "bad_kind"
	end
	if id ~= nil then
		if catalog[id] == nil then
			return false, "unknown_id"
		end
		if state.cosmetics.owned[`{kind}:{id}`] ~= true then
			return false, "not_owned"
		end
	end
	if kind == "aura" then
		state.cosmetics.aura = id
	elseif kind == "title" then
		state.cosmetics.title = id
	else
		state.cosmetics.sword = id
	end
	return true, nil
end

-- Salah satu produk acak berbayar? (tunduk kebijakan)
function ProductMath.isPaidRandom(key: string): boolean
	return Monetization.PaidRandom[key] == true
end

return ProductMath
