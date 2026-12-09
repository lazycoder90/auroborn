--!nocheck
-- Simulasi pacing (M11): satu pemain teladan memainkan beberapa hari memakai data permainan yang SAMA (stok toko, harga, timer,
-- tungku, binatang, meditasi, offline). Menghitung hari untuk mencapai tiap tingkat dibanding target. Perkiraan arah, bukan prediksi pasti.
-- Jalankan dari akar proyek:  lune run tools/simulate.luau [jam_main_per_hari] [hari_maks]

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local SHARED = "src/shared"

local cache = {}

-- Daftar berkas dipindai sekali di awal (fs tidak boleh dipanggil di dalam metamethod).
local files = {}
local function scan(dir: string)
	for _, name in fs.readDir(dir) do
		local path = `{dir}/{name}`
		if fs.isDir(path) then
			scan(path)
		else
			files[path] = true
		end
	end
end
scan("src")

-- Membuat objek tiruan `script` untuk berkas di `path`: .Parent mengarah ke folder, nama anak ke modul.
local function makeNode(path: string)
	return setmetatable({ __path = path }, {
		__index = function(_, name)
			-- Modul init.luau = folder: anaknya ada di folder itu, induknya folder di atasnya (seperti Rojo).
			local isInit = string.sub(path, -10) == "/init.luau"
			local base = if isInit then string.sub(path, 1, -11) else path
			if name == "Parent" then
				return makeNode((string.gsub(base, "/[^/]+$", "")))
			end
			local asFile = `{base}/{name}.luau`
			local asInit = `{base}/{name}/init.luau`
			if files[asFile] then
				return makeNode(asFile)
			elseif files[asInit] then
				return makeNode(asInit)
			end
			return makeNode(`{base}/{name}`)
		end,
	})
end

local function load(path: string)
	if cache[path] ~= nil then
		return cache[path]
	end
	local source = fs.readFile(path)
	local env = {
		script = makeNode(path),
		require = function(node)
			return load(node.__path)
		end,
	}
	setmetatable(env, { __index = _G })
	local chunk = luau.load(luau.compile(source), { debugName = path, environment = env })
	local result = chunk()
	cache[path] = result
	return result
end

local function shared(name: string)
	return load(`{SHARED}/{name}.luau`)
end

local process = require("@lune/process")
local Realms = shared("Data/Realms")
local Herbs = shared("Data/Herbs")
local Sizes = shared("Data/Sizes")
local Beasts = shared("Data/Beasts")
local NestData = shared("Data/Nest")
local FurnaceData = shared("Data/Furnace")
local Config = shared("Config")
local GardenMath = shared("GardenMath")
local FurnaceMath = shared("FurnaceMath")
local FurnaceActions = shared("FurnaceActions")
local CultivationMath = shared("CultivationMath")
local EggMath = shared("EggMath")
local RoutineMath = shared("RoutineMath")
local MissionsData = shared("Data/Missions")
local ShopMath = shared("ShopMath")
local UpgradeMath = shared("UpgradeMath")
local SeededRandom = shared("Util/SeededRandom")

local args = process.args
-- Pengali percobaan (tanpa mengubah berkas data): contoh  lune run tools/simulate.luau 2.5 120 med=0.4 off=0.75 pill=1.5 beast=1.5 cap=0.35
local overrides = {}
for i = 3, #args do
	local k, v = string.match(args[i], "^(%w+)=([%d%.]+)$")
	if k then
		overrides[k] = tonumber(v)
	end
end
if overrides.med then
	Config.MeditateQiFraction = overrides.med
end
if overrides.off then
	Config.OfflineEfficiency = overrides.off
end
if overrides.refill then
	Config.OfflineCreditRefillSeconds = overrides.refill -- refill=60 meniru TANPA jatah (kembali berulang bebas)
end
if overrides.cap then
	Config.OfflineTierCapFraction = overrides.cap
end
if overrides.pill then
	for _, herb in Herbs.List do
		herb.pillQi *= overrides.pill
	end
end
if overrides.beast then
	for _, beast in Beasts.List do
		beast.baseQiPerSecond *= overrides.beast
	end
end
local HOURS = tonumber(args[1]) or 2.5
local MAX_DAYS = tonumber(args[2]) or 120
local TICK = 60 -- detik; panen/tanam ulang bisa terjadi beberapa kali per rotasi toko (5 menit)
local MEDITATE_SHARE = 0.3 -- sebagian waktu aktif dipakai bermeditasi
local SEED = overrides.seed or 12345 -- bisa diganti dengan seed=N

local rng = SeededRandom.new(SEED)

local function pickSize()
	local total = 0
	for _, s in Sizes.List do
		total += s.weight
	end
	local r = rng() * total
	local acc = 0
	for _, s in Sizes.List do
		acc += s.weight
		if r < acc then
			return s.id
		end
	end
	return 3
end

local function newState()
	return {
		t = 0,
		stones = Config.StartingSpiritStones,
		tier = 1,
		level = 1,
		qi = 0,
		pills = { breakthrough = 1 },
		plots = {}, -- [i] = { herbId, sizeId, readyAt }
		herbs = {}, -- key -> n (ItemKey sederhana: herbId|sizeId)
		furnace = {}, -- [slot] = { kind, readyAt, qi, herb? }
		upgrades = { garden = 1, furnace = 1, altar = 1 }, -- level stasiun (M22); dibeli secepat mungkin bila up~=0
		upgradeLog = {}, -- { kind, level, day }
		eggs = 0,
		beasts = {}, -- { qps }
		hatch = {}, -- [slot] = { readyAt, beast }
		bt = { cooldownUntil = 0 },
		tierDone = {}, -- tier -> hari tercapai (masuk tingkat berikutnya)
		bought = {}, -- per rotasi: herbId -> n
		boughtSlot = -1,
	}
end

local function costOfLevel(st)
	return Realms.qiForLevel(st.tier, st.level)
end

local function addQi(st, amount, source)
	local state = { tier = st.tier, level = st.level, qi = st.qi }
	local _, applied = CultivationMath.addQi(state, amount)
	st.level, st.qi = state.level, state.qi
	st.bySource = st.bySource or {}
	local bucket = st.bySource[st.tier] or {}
	st.bySource[st.tier] = bucket
	bucket[source] = (bucket[source] or 0) + applied
end

local function qiRoom(st)
	-- Qi yang masih muat sampai level 10 penuh
	local sim = { tier = st.tier, level = st.level, qi = st.qi }
	local room = 0
	while true do
		room += CultivationMath.cost(sim) - sim.qi
		if sim.level >= Realms.LevelsPerTier then
			break
		end
		sim.level += 1
		sim.qi = 0
	end
	return room
end

local function ready(st)
	return st.level == Realms.LevelsPerTier and st.qi >= costOfLevel(st)
end

local function herbQiValue(herbId, sizeId)
	return FurnaceMath.qiPillValue(herbId, sizeId, nil)
end

-- Sederhana: stok toko nyata menurut slot; jumlah dibeli dilacak per pemain per rotasi.
local function stockFor(slot)
	local list = ShopMath.generateStock(slot)
	local map = {}
	for _, e in list do
		map[e.herbId] = e
	end
	return map
end

local function sellValue(herbId, sizeId)
	return GardenMath.sellValue(herbId, sizeId, nil)
end

-- Simulasi satu hari penuh; kembali bila Immortal level 10.
local st = newState()
local BASE = 1700000000 -- epoch awal sembarang (hanya untuk menentukan slot toko)
local ticksPerDay = 86400 / TICK
local activeTicksPerDay = math.floor(HOURS * 3600 / TICK + 0.5)
local beastQpsTotal = 0
local eggsBag = 0
local report = {}
local lastDay = -1

local function inFurnaceTierOK()
	return st.tier >= FurnaceData.UnlockTier
end

for tick = 0, MAX_DAYS * ticksPerDay do
	local now = tick * TICK
	local day = math.floor(now / 86400)
	local tickInDay = tick % ticksPerDay
	local active = tickInDay < activeTicksPerDay
	local slot = ShopMath.slotIndex(BASE + now, Config.ShopRotationSeconds)
	if st.boughtSlot ~= slot then
		st.bought, st.boughtSlot = {}, slot
	end

	-- Aksi hanya saat aktif (di luar itu hanya timer berjalan dan Qi offline saat kembali)
	if active then
		-- 0. Upgrade stasiun (M22): pemain teladan membeli secepat Stone dan tier mengizinkan (peziarahan ke kuil dianggap instan).
		if overrides.up ~= 0 then
			local view = { tier = st.tier, spiritStones = st.stones, upgrades = st.upgrades }
			for _, kind in { "garden", "furnace", "altar" } do
				local _, nextLevel = UpgradeMath.nextLevel(view, kind)
				-- ug=0 / uf=0 / ua=0 mematikan satu stasiun (untuk melihat sumbangan tiap stasiun pada pacing).
				if nextLevel and overrides["u" .. string.sub(kind, 1, 1)] ~= 0 then
					local ok, _, level = UpgradeMath.purchase(view, kind, nextLevel.shrine)
					if ok then
						st.stones = view.spiritStones
						table.insert(
							st.upgradeLog,
							{ kind = kind, level = level, day = now / 86400 }
						)
					end
				end
			end
		end
		local plotsCap = GardenMath.plotCapacity(st.upgrades.garden)
		-- 1. Panen yang siap
		for i = 1, plotsCap do
			local plot = st.plots[i]
			if plot and now >= plot.readyAt then
				local key = plot.herbId .. "|" .. plot.sizeId
				st.herbs[key] = (st.herbs[key] or 0) + 1
				st.plots[i] = nil
			end
		end
		-- 2. Koleksi tungku
		for slotIndex, brew in st.furnace do
			if now >= brew.readyAt then
				if brew.kind == "breakthrough" then
					st.pills.breakthrough = 1
				else
					st.pills.qi = (st.pills.qi or 0) + brew.qi
				end
				st.furnace[slotIndex] = nil
			end
		end
		-- 3. Pakai pil Qi / makan mentah (Mortal)
		if st.pills.qi and st.pills.qi > 0 and qiRoom(st) > 0 then
			local use = math.min(st.pills.qi, qiRoom(st))
			addQi(st, use, "pill")
			st.pills.qi -= use
		end
		if st.tier <= FurnaceData.RawHerbMaxTier then
			for key, n in st.herbs do
				local herbId, sizeId = string.match(key, "^(.-)|(%d+)$")
				local per = FurnaceMath.rawQiValue(herbId, tonumber(sizeId), nil)
				while n > 0 and qiRoom(st) > 0 do
					addQi(st, per, "raw")
					n -= 1
				end
				st.herbs[key] = n
			end
		end
		-- 4. Terobosan bila siap dan ada pil (dan jeda lewat)
		if
			ready(st)
			and (st.pills.breakthrough or 0) > 0
			and now >= st.bt.cooldownUntil
			and (st.lastBtAt == nil or now - st.lastBtAt >= Realms.getTier(st.tier).minGapSeconds) -- jarak minimum, seperti CultivationMath.checkBreakthrough
			and not Realms.isMaxTier(st.tier)
		then
			local tierData = Realms.getTier(st.tier)
			st.pills.breakthrough -= 1
			st.btTries = st.btTries or {}
			st.btTries[st.tier] = (st.btTries[st.tier] or 0) + 1
			if rng() < tierData.breakthroughChance then
				st.tierDone[st.tier] = day + (tickInDay / ticksPerDay)
				st.tier += 1
				st.level, st.qi = 1, 0
				st.lastBtAt = now
			else
				st.bt.cooldownUntil = now + tierData.failCooldownSeconds
			end
		end
		-- 5. Pil Terobosan: seduh bila tiba di level 10 dan belum punya
		local recipe = FurnaceMath.breakthroughRecipe(st.tier)
		if recipe and inFurnaceTierOK() and (st.pills.breakthrough or 0) == 0 then
			local brewing = false
			for _, b in st.furnace do
				if b.kind == "breakthrough" then
					brewing = true
				end
			end
			if not brewing then
				-- kumpulkan herbal dengan kelangkaan resep
				local need = recipe.count
				local picked = {}
				for key, n in st.herbs do
					local herbId = string.match(key, "^(.-)|")
					if Herbs.get(herbId).rarity == recipe.rarity then
						for _ = 1, n do
							if need > 0 then
								table.insert(picked, key)
								need -= 1
							end
						end
					end
				end
				local freeSlot
				for si = 1, FurnaceMath.slotCapacity(st.tier, st.upgrades.furnace) do
					if st.furnace[si] == nil then
						freeSlot = si
						break
					end
				end
				if need == 0 and freeSlot then
					for _, key in picked do
						st.herbs[key] -= 1
					end
					st.furnace[freeSlot] =
						{ kind = "breakthrough", readyAt = now + recipe.brewSeconds }
				end
			end
		end
		-- Qi sudah penuh dan belum punya Pil Terobosan: fokus mendanai resep (jangan meracik Pil Qi yang tak terpakai)
		local needBT = ready(st) and (st.pills.breakthrough or 0) == 0
		-- 6. Seduh Pil Qi dari herbal bernilai tertinggi ke slot kosong (tungku terbuka)
		if inFurnaceTierOK() and not needBT then
			for si = 1, FurnaceMath.slotCapacity(st.tier, st.upgrades.furnace) do
				if st.furnace[si] == nil then
					local bestKey, bestVal = nil, 0
					for key, n in st.herbs do
						if n > 0 then
							local herbId, sizeId = string.match(key, "^(.-)|(%d+)$")
							-- sisakan herbal untuk resep terobosan tingkat ini
							local keep = false
							local rec = FurnaceMath.breakthroughRecipe(st.tier)
							if
								rec
								and Herbs.get(herbId).rarity == rec.rarity
								and (st.pills.breakthrough or 0) == 0
							then
								keep = true
							end
							local v = herbQiValue(herbId, tonumber(sizeId))
							if not keep and v > bestVal then
								bestKey, bestVal = key, v
							end
						end
					end
					if bestKey then
						local herbId, sizeId = string.match(bestKey, "^(.-)|(%d+)$")
						st.herbs[bestKey] -= 1
						st.furnace[si] = {
							kind = "qi",
							readyAt = now + FurnaceMath.brewSeconds(
								herbId,
								tonumber(sizeId),
								UpgradeMath.speed(
									{ tier = st.tier, upgrades = st.upgrades },
									"furnace"
								)
							),
							qi = bestVal,
						}
					end
				end
			end
		end
		-- 7. Jual herbal sisa (kecuali yang dicadangkan untuk resep) untuk mendanai bibit
		for key, n in st.herbs do
			if n > 0 then
				local herbId, sizeId = string.match(key, "^(.-)|(%d+)$")
				local rec = FurnaceMath.breakthroughRecipe(st.tier)
				local reserve = (
					rec
					and Herbs.get(herbId).rarity == rec.rarity
					and (st.pills.breakthrough or 0) == 0
				)
						and rec.count
					or 0
				-- Tingkat >=2: sisakan herbal untuk diracik bila ada slot tungku kosong; sisanya jual
				local sell = n - reserve
				if inFurnaceTierOK() and not needBT then
					sell = math.max(0, sell - 2)
				end
				if st.tier <= FurnaceData.RawHerbMaxTier then
					sell = 0 -- Mortal makan mentah
				end
				if sell > 0 then
					st.stones += sellValue(herbId, tonumber(sizeId)) * sell
					st.herbs[key] = n - sell
				end
			end
		end
		-- Darurat: tak mampu bibit termurah dan tak ada tanaman tumbuh -> jual semua herbal (termasuk cadangan resep)
		do
			local growing = false
			for _, _p in st.plots do
				growing = true
			end
			if st.stones < 10 and not growing then
				for key, n in st.herbs do
					if n > 0 then
						local herbId, sizeId = string.match(key, "^(.-)|(%d+)$")
						st.stones += sellValue(herbId, tonumber(sizeId)) * n
						st.herbs[key] = 0
					end
				end
			end
		end
		-- 8. Beli bibit dan tanam di petak kosong: herbal Qi/(detik tumbuh) tertinggi yang terjangkau dan masih bisa dibeli
		local stock = stockFor(slot)
		local candidates = {}
		for _, herb in Herbs.List do
			local entry = stock[herb.id]
			if entry then
				local bought = st.bought[herb.id] or 0
				local capLeft = math.min(entry.perPlayerCap - bought, entry.stock)
				if capLeft > 0 and st.stones >= entry.price then
					table.insert(candidates, {
						herb = herb,
						entry = entry,
						value = herbQiValue(herb.id, 3) / (herb.growSeconds * 0.95),
						capLeft = capLeft,
					})
				end
			end
		end
		table.sort(candidates, function(a, b)
			return a.value > b.value
		end)
		-- Prioritas resep Pil Terobosan: bila belum punya pil, pastikan cukup herbal kelangkaan resep (dimiliki + sedang tumbuh)
		local recipeNow = FurnaceMath.breakthroughRecipe(st.tier)
		local recipeHave = 0
		if recipeNow and (st.pills.breakthrough or 0) == 0 then
			for key, n in st.herbs do
				if Herbs.get(string.match(key, "^(.-)|")).rarity == recipeNow.rarity then
					recipeHave += n
				end
			end
			for _, p in st.plots do
				if Herbs.get(p.herbId).rarity == recipeNow.rarity then
					recipeHave += 1
				end
			end
			for _, b in st.furnace do
				if b.kind == "breakthrough" then
					recipeHave = recipeNow.count -- sudah diseduh
				end
			end
		end
		local recipeCandidates = {}
		if recipeNow and recipeHave < recipeNow.count then
			for _, c in candidates do
				if c.herb.rarity == recipeNow.rarity then
					table.insert(recipeCandidates, c)
				end
			end
			table.sort(recipeCandidates, function(a, b)
				return a.entry.price < b.entry.price
			end)
		end
		for i = 1, plotsCap do
			if st.plots[i] == nil then
				local chosen
				if recipeHave < (recipeNow and recipeNow.count or 0) then
					for _, c in recipeCandidates do
						local bought = st.bought[c.herb.id] or 0
						if bought < c.entry.perPlayerCap and st.stones >= c.entry.price then
							chosen = c
							recipeHave += 1
							break
						end
					end
				end
				for _, c in candidates do
					if chosen then
						break
					end
					local bought = st.bought[c.herb.id] or 0
					if bought < c.entry.perPlayerCap and st.stones >= c.entry.price then
						chosen = c
						break
					end
				end
				if chosen == nil then
					break
				end
				st.stones -= chosen.entry.price
				st.bought[chosen.herb.id] = (st.bought[chosen.herb.id] or 0) + 1
				local sizeId = pickSize()
				st.plots[i] = {
					herbId = chosen.herb.id,
					sizeId = sizeId,
					readyAt = now + GardenMath.growSeconds(chosen.herb.id, sizeId, 1),
				}
			end
		end
		-- Bantuan darurat bila buntu
		local hasAny = false
		for _, n in st.herbs do
			if n > 0 then
				hasAny = true
			end
		end
		for _, p in st.plots do
			hasAny = true
		end
		if st.stones < 10 and not hasAny then
			st.stones += 10
		end
		-- 9. Binatang: curi 1 telur tiap 5 menit (maks 12 binatang), taruh ke altar bila ada slot
		if tick % 5 == 0 and st.eggs < NestData.MaxEggs then
			-- kelangkaan rata-rata sarang terbaik yang terbuka
			local bestBeast
			for _, b in Beasts.List do
				if EggMath.nestUnlocked(b.id, st.tier) then
					bestBeast = b
				end
			end
			if bestBeast and #st.beasts + st.eggs + #st.hatch < NestData.MaxBeasts then
				st.eggs += 1
				st.eggBeast = bestBeast
			end
		end
		for si = 1, EggMath.hatchSlots(st.upgrades.altar) do
			if st.hatch[si] == nil and st.eggs > 0 and st.eggBeast then
				local weights = NestData.RarityWeights[st.eggBeast.id]
				local sum, tot = 0, 0
				for _, w in weights do
					sum += w.weight * shared("Data/Rarities").get(w.rarity).beastQiMult
					tot += w.weight
				end
				local sizeId = pickSize()
				local qps = st.eggBeast.baseQiPerSecond
					* (sum / tot)
					* Sizes.get(sizeId).beastQiMult
				st.eggs -= 1
				st.hatch[si] = {
					readyAt = now + EggMath.hatchSeconds({
						beastId = st.eggBeast.id,
						rarity = 1,
						sizeId = sizeId,
					}, UpgradeMath.speed({ tier = st.tier, upgrades = st.upgrades }, "altar")),
					qps = qps,
				}
			end
		end
		-- Penetasan selesai
		for si, h in st.hatch do
			if now >= h.readyAt then
				table.insert(st.beasts, h.qps)
				st.hatch[si] = nil
			end
		end
		-- 10. Qi aktif: meditasi dan binatang selama putaran ini
		addQi(st, RoutineMath.meditationQiPerSecond(st.tier) * TICK * MEDITATE_SHARE, "meditasi")
		local qps = 0
		for _, q in st.beasts do
			qps += q
		end
		addQi(st, EggMath.capQiPerSecond(qps, st.tier) * TICK, "binatang")
	else
		-- Offline: timer tetap berjalan; Qi offline dibayar sekali saat kembali (dihitung di awal sesi berikutnya)
		-- Tetapi hanya sekali per kembali; tick pertama sesi berikutnya (tickInDay == 0) menghitungnya.
	end

	-- Misi dan login (M13, `missions=1`): pemain aktif mengklaim 3 misi harian tiap hari, 3 mingguan tiap 7 hari, dan hadiah login.
	-- Qi hadiah = pecahan x biaya level SAAT klaim (seperti RoutineActions.applyReward); `mscale=` mengalikan pecahan (uji nilai lama).
	if overrides.missions == 1 and active and tickInDay == 0 then
		local function avgFraction(pool)
			local sum, n = 0, 0
			for _, m in pool do
				if m.minTier <= st.tier then
					sum += m.reward.qiFraction
					n += 1
				end
			end
			return if n > 0 then sum / n else 0
		end
		local scale = overrides.mscale or 1
		local cost = CultivationMath.cost({ tier = st.tier, level = st.level, qi = st.qi })
		local login = MissionsData.Login[(day % 7) + 1].qiFraction
		local fraction = MissionsData.DailyCount * avgFraction(MissionsData.Daily) + login
		if day % 7 == 0 then
			fraction += MissionsData.WeeklyCount * avgFraction(MissionsData.Weekly)
		end
		addQi(st, fraction * scale * cost, "misi")
	end

	-- Kembali dari offline (M12): `sessions=N` kembali per hari (N-1 login singkat di tengah jendela offline), tunduk jatah bergulir.
	local offTicks = ticksPerDay - activeTicksPerDay
	local sessions = math.max(1, math.floor(overrides.sessions or 1))
	local returnNow = tick > 0 and tickInDay == 0
	if not returnNow and not active and sessions > 1 then
		local sinceOff = tickInDay - activeTicksPerDay
		for k = 1, sessions - 1 do
			if sinceOff == math.floor(k * offTicks / sessions) then
				returnNow = true
			end
		end
	end
	if returnNow then
		local qps = 0
		for _, q in st.beasts do
			qps += q
		end
		qps = EggMath.capQiPerSecond(qps, st.tier)
		local awaySeconds = offTicks / sessions * TICK
		local nowS = BASE + now
		local paid, credit =
			RoutineMath.offlineAllowance(st.offCredit or 0, st.offCreditAt or 0, nowS, awaySeconds)
		if paid > 0 then
			st.offCredit, st.offCreditAt = credit, nowS
			addQi(st, RoutineMath.offlineQi(st.tier, qps, paid), "offline")
		end
	end

	if args[3] == "debug" and tick % 10 == 0 and tick >= 100 and tick < 190 then
		local hs = {}
		for k, n in st.herbs do
			if n > 0 then
				table.insert(hs, k .. "=" .. n)
			end
		end
		local ps = {}
		for _, p in st.plots do
			table.insert(ps, p.herbId)
		end
		print(
			`tick {tick} T{st.tier} L{st.level} qi {string.format("%.0f", st.qi)} stones {st.stones} bt {st.pills.breakthrough} qiPills {st.pills.qi} herbs [{table.concat(
				hs,
				","
			)}] plots [{table.concat(ps, ",")}] furnace {#st.furnace} active {tostring(active)}`
		)
	end
	if st.tier == Realms.TierCount and ready(st) then
		report.finishedDay = day
		break
	end
	lastDay = day
end

print(
	`Simulasi: {HOURS} jam main/hari (dari {MAX_DAYS} hari maks). Target kumulatif dari rencana dalam kurung.`
)
local cumulative = 0
for tierId = 1, Realms.TierCount do
	local target = Realms.getTier(tierId).targetDays
	cumulative += target
	local reached = st.tierDone[tierId]
	print(
		string.format(
			"  Selesai %-22s hari %8s   (target kumulatif %6.2f)",
			Realms.getTier(tierId).name,
			if reached then string.format("%.2f", reached) else "belum",
			cumulative
		)
	)
end
print(
	string.format(
		"  Akhir simulasi: hari %d, tingkat %d level %d, stone %.0f, binatang %d",
		lastDay,
		st.tier,
		st.level,
		st.stones,
		#st.beasts
	)
)
local upgradeText = {}
for _, entry in st.upgradeLog do
	table.insert(upgradeText, string.format("%s L%d @%.1f", entry.kind, entry.level, entry.day))
end
print(
	"  Upgrade stasiun (hari): "
		.. (if #upgradeText > 0 then table.concat(upgradeText, ", ") else "tidak ada")
)

print("")
print("Qi per sumber (hanya Qi yang terpakai) per tingkat:")
for tierId = 1, Realms.TierCount do
	local b = st.bySource and st.bySource[tierId]
	if b then
		local total = 0
		for _, v in b do
			total += v
		end
		local parts = {}
		for _, name in { "pill", "raw", "meditasi", "binatang", "offline" } do
			if b[name] and total > 0 then
				table.insert(parts, string.format("%s %.0f%%", name, b[name] / total * 100))
			end
		end
		print(
			string.format(
				"  T%d %-22s total %12.0f   %s",
				tierId,
				Realms.getTier(tierId).name,
				total,
				table.concat(parts, "  ")
			)
		)
	end
end

local days = {}
for tierId = 1, Realms.TierCount do
	local d = st.tierDone[tierId]
	if tierId == Realms.TierCount and report.finishedDay then
		d = report.finishedDay
	end
	table.insert(days, if d then string.format("%.2f", d) else "-")
end
print("DAYS " .. table.concat(days, ","))

print("")
print("Percobaan terobosan per tingkat (gagal memakai Pil Terobosan dan jeda):")
for tierId = 1, Realms.TierCount - 1 do
	local tries = st.btTries and st.btTries[tierId] or 0
	if tries > 0 then
		print(
			string.format(
				"  T%d -> T%d: %d percobaan (peluang sukses %.0f%%, jeda gagal %d dtk, jarak minimum %d dtk)",
				tierId,
				tierId + 1,
				tries,
				Realms.getTier(tierId).breakthroughChance * 100,
				Realms.getTier(tierId).failCooldownSeconds,
				Realms.getTier(tierId).minGapSeconds
			)
		)
	end
end
