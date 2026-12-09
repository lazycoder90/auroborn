--!strict
-- Memperbaiki data ekonomi/inventori saat dimuat: tidak pernah melempar galat, mengembalikan daftar
-- yang diperbaiki. NaN, tak hingga, negatif, ID asing, dan kunci rusak dibuang atau dibatasi.
-- Mencegah data lama/rusak/diedit memuat angka sampah, dan mencegah NaN tersimpan.

local BlessingData = require(script.Parent.Data.Blessing)
local BlessingMath = require(script.Parent.BlessingMath)
local AlbumData = require(script.Parent.Data.Album)
local AlbumMath = require(script.Parent.AlbumMath)
local Config = require(script.Parent.Config)
local EggMath = require(script.Parent.EggMath)
local Missions = require(script.Parent.Data.Missions)
local Nest = require(script.Parent.Data.Nest)
local Monetization = require(script.Parent.Data.Monetization)
local ProductMath = require(script.Parent.ProductMath)
local Products = require(script.Parent.Data.Products)
local Realms = require(script.Parent.Data.Realms)
local RoutineActions = require(script.Parent.RoutineActions)
local RoutineMath = require(script.Parent.RoutineMath)
local SecretRealmMath = require(script.Parent.SecretRealmMath)
local SeasonData = require(script.Parent.Data.Season)
local SeasonMath = require(script.Parent.SeasonMath)
local TrainingData = require(script.Parent.Data.Training)
local CodesMath = require(script.Parent.CodesMath)
local SettingsMath = require(script.Parent.SettingsMath)
local UpgradeMath = require(script.Parent.UpgradeMath)
local Upgrades = require(script.Parent.Data.Upgrades)
local TrainingMath = require(script.Parent.TrainingMath)
local SecretRealms = require(script.Parent.Data.SecretRealms)
local Furnace = require(script.Parent.Data.Furnace)
local FurnaceMath = require(script.Parent.FurnaceMath)
local Herbs = require(script.Parent.Data.Herbs)
local ItemKey = require(script.Parent.ItemKey)
local Mutations = require(script.Parent.Data.Mutations)
local Sizes = require(script.Parent.Data.Sizes)

local InventorySanitize = {}

-- Angka valid >= 0, bulat, dibatasi `max`. Selain itu 0.
function InventorySanitize.amount(value: unknown, max: number): number
	if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
		return 0
	end
	return math.clamp(math.floor(value), 0, max)
end

local function sanitizeCountMap(
	map: unknown,
	isValidKey: (string) -> boolean,
	label: string,
	repairs: { string }
): { [string]: number }
	local out: { [string]: number } = {}
	if type(map) ~= "table" then
		if map ~= nil then
			table.insert(repairs, `{label}: bukan tabel, dikosongkan`)
		end
		return out
	end
	for key, value in map :: { [any]: any } do
		if type(key) ~= "string" or not isValidKey(key) then
			table.insert(repairs, `{label}: kunci tidak valid dibuang`)
		else
			local count = InventorySanitize.amount(value, Config.MaxItemCount)
			if count ~= value then
				table.insert(repairs, `{label}.{key}: jumlah diperbaiki`)
			end
			if count > 0 then
				out[key] = count
			end
		end
	end
	return out
end

local function validPlot(plot: any): boolean
	if type(plot) ~= "table" then
		return false
	end
	if Herbs.ById[plot.herbId] == nil then
		return false
	end
	if type(plot.sizeId) ~= "number" or Sizes.List[plot.sizeId] == nil then
		return false
	end
	for _, field in { "plantedAt", "readyAt" } do
		local v = plot[field]
		if type(v) ~= "number" or v ~= v or v == math.huge or v == -math.huge then
			return false
		end
	end
	if plot.mutationId ~= nil and Mutations.ById[plot.mutationId] == nil then
		return false
	end
	return true
end

local function validBrew(brew: any): boolean
	if type(brew) ~= "table" or (brew.kind ~= "qi" and brew.kind ~= "breakthrough") then
		return false
	end
	for _, field in { "startedAt", "readyAt" } do
		local v = brew[field]
		if type(v) ~= "number" or v ~= v or v == math.huge or v == -math.huge then
			return false
		end
	end
	local info = FurnaceMath.parsePillKey(brew.output)
	if info == nil or info.kind ~= brew.kind then
		return false
	end
	-- Borongan (M22): count hanya untuk pil Qi, bilangan bulat 2..batas tertinggi tungku.
	local count = brew.count
	if count ~= nil then
		local levels = Upgrades.get("furnace").levels
		local maxBatch = levels[#levels].batch or 1
		if
			brew.kind ~= "qi"
			or type(count) ~= "number"
			or count ~= math.floor(count)
			or count < 2
			or count > maxBatch
		then
			return false
		end
	end
	return true
end

-- Memperbaiki `data` di tempat. Mengembalikan daftar perbaikan (kosong bila data sudah bersih).
function InventorySanitize.repair(data: { [string]: any }): { string }
	local repairs: { string } = {}

	-- Field inti profil (audit M14): nilai korup (tier di luar rentang, Qi negatif/tak hingga, waktu jauh di masa depan) bisa membuat
	-- Realms.getTier atau CultivationMath melempar galat di loop server. Hanya field yang ADA diperiksa (reconcile mengisi yang hilang).
	local function clampField(
		container: { [string]: any },
		key: string,
		lo: number,
		hi: number,
		integer: boolean
	)
		local v = container[key]
		if v == nil then
			return
		end
		local fixed: number
		if type(v) ~= "number" or v ~= v then
			fixed = lo
		else
			fixed = math.clamp(v, lo, hi)
			if integer then
				fixed = math.floor(fixed)
			end
		end
		if fixed ~= v then
			table.insert(repairs, `{key} diperbaiki`)
			container[key] = fixed
		end
	end
	local nowTs = os.time()
	clampField(data, "tier", 1, Realms.TierCount, true)
	clampField(data, "level", 1, Realms.LevelsPerTier, true)
	clampField(data, "qi", 0, 1e12, false)
	clampField(data, "createdAt", 0, nowTs, true)
	clampField(data, "lastSeen", 0, nowTs, true)
	clampField(data, "lastBreakthroughAt", 0, nowTs, true)
	clampField(data, "breakthroughReadyAt", 0, nowTs + 30 * 86400, true)
	if type(data.stats) == "table" then
		clampField(data.stats, "qiGainedTotal", 0, 1e15, false)
		clampField(data.stats, "qiGainedMonth", 0, 1e15, false)
	end

	local stones = InventorySanitize.amount(data.spiritStones, Config.MaxStones)
	if stones ~= data.spiritStones then
		table.insert(repairs, "spiritStones diperbaiki")
	end
	data.spiritStones = stones

	data.seeds = sanitizeCountMap(data.seeds, function(k)
		return Herbs.ById[k] ~= nil
	end, "seeds", repairs)
	data.herbs = sanitizeCountMap(data.herbs, function(k)
		return ItemKey.parse(k) ~= nil
	end, "herbs", repairs)

	-- Level upgrade stasiun (M22): bilangan bulat 1..MaxLevel per stasiun; bentuk rusak -> level setara kapasitas lama.
	if data.upgrades ~= nil then
		local legacy =
			UpgradeMath.legacyLevels(if type(data.tier) == "number" then data.tier else 1)
		if type(data.upgrades) ~= "table" then
			data.upgrades = legacy
			table.insert(repairs, "upgrades: bukan tabel, diganti level bawaan")
		else
			for _, kind in Upgrades.Kinds do
				local v = data.upgrades[kind]
				local fixed = if type(v) == "number" and v == v
					then math.clamp(math.floor(v), 1, Upgrades.MaxLevel)
					else legacy[kind]
				if fixed ~= v then
					data.upgrades[kind] = fixed
					table.insert(repairs, `upgrades.{kind}: level tidak valid diperbaiki`)
				end
			end
		end
	end

	local plots: { [string]: any } = {}
	if type(data.plots) == "table" then
		for key, plot in data.plots :: { [any]: any } do
			local index = tonumber(key)
			if
				type(key) == "string"
				and index ~= nil
				and index == math.floor(index)
				and index >= 1
				and index <= Config.PlotsPerIsland
				and key == tostring(index) -- hanya bentuk kanonik ("1".."6"); "1.0", "0x2", " 2 " dibuang
				and validPlot(plot)
			then
				plots[key] = plot
			else
				table.insert(repairs, `plots.{tostring(key)}: petak tidak valid dibuang`)
			end
		end
	elseif data.plots ~= nil then
		table.insert(repairs, "plots: bukan tabel, dikosongkan")
	end
	data.plots = plots

	-- Pil: hanya kunci kanonik ("qi|N", "breakthrough"); Pil Terobosan maksimal 1.
	data.pills = sanitizeCountMap(data.pills, function(k)
		return FurnaceMath.parsePillKey(k) ~= nil
	end, "pills", repairs)
	if (data.pills[FurnaceMath.BREAKTHROUGH_KEY] or 0) > 1 then
		data.pills[FurnaceMath.BREAKTHROUGH_KEY] = 1
		table.insert(repairs, "pills.breakthrough: dibatasi 1")
	end

	-- Tungku: slot "1".."MaxSlots", seduhan lengkap dan konsisten.
	local furnace: { [string]: any } = {}
	if type(data.furnace) == "table" then
		for key, brew in data.furnace :: { [any]: any } do
			local index = tonumber(key)
			if
				type(key) == "string"
				and index ~= nil
				and index == math.floor(index)
				and index >= 1
				and index <= Furnace.MaxSlots
				and key == tostring(index)
				and validBrew(brew)
			then
				furnace[key] = brew
			else
				table.insert(repairs, `furnace.{tostring(key)}: seduhan tidak valid dibuang`)
			end
		end
	elseif data.furnace ~= nil then
		table.insert(repairs, "furnace: bukan tabel, dikosongkan")
	end
	data.furnace = furnace

	-- Telur, binatang, dan altar tetas (M5): hanya entri valid dan dalam batas (telur tidak punya identitas, jadi tidak ada cek lintas tempat).
	local eggs: { any } = {}
	if type(data.eggs) == "table" then
		for _, egg in data.eggs :: { any } do
			if EggMath.isValidEgg(egg) and #eggs < Nest.MaxEggs then
				table.insert(
					eggs,
					{ beastId = egg.beastId, rarity = egg.rarity, sizeId = egg.sizeId }
				)
			else
				table.insert(repairs, "eggs: telur tidak valid / melebihi batas dibuang")
			end
		end
	elseif data.eggs ~= nil then
		table.insert(repairs, "eggs: bukan tabel, dikosongkan")
	end
	data.eggs = eggs

	local beasts: { any } = {}
	if type(data.beasts) == "table" then
		for _, b in data.beasts :: { any } do
			if EggMath.isValidEgg(b) and #beasts < Nest.MaxBeasts then
				local hatchedAt = if type(b.hatchedAt) == "number"
						and b.hatchedAt == b.hatchedAt
					then b.hatchedAt
					else 0
				table.insert(beasts, {
					beastId = b.beastId,
					rarity = b.rarity,
					sizeId = b.sizeId,
					hatchedAt = hatchedAt,
				})
			else
				table.insert(repairs, "beasts: binatang tidak valid / melebihi batas dibuang")
			end
		end
	elseif data.beasts ~= nil then
		table.insert(repairs, "beasts: bukan tabel, dikosongkan")
	end
	data.beasts = beasts

	-- Pendamping (M15): indeks bulat 0..#beasts; selain itu 0 (tanpa pendamping).
	local companion = data.companion
	if companion == nil then
		data.companion = 0
	elseif
		type(companion) ~= "number"
		or companion ~= companion
		or companion ~= math.floor(companion)
		or companion < 0
		or companion > #beasts
	then
		data.companion = 0
		table.insert(repairs, "companion: indeks tidak valid, dilepas")
	end

	local hatchery: { [string]: any } = {}
	if type(data.hatchery) == "table" then
		for key, inc in data.hatchery :: { [any]: any } do
			local index = tonumber(key)
			if
				type(key) == "string"
				and index ~= nil
				and index == math.floor(index)
				and index >= 1
				and index <= Nest.HatchSlotsMax
				and key == tostring(index)
				and type(inc) == "table"
				and EggMath.isValidEgg(inc.egg)
				and type(inc.startedAt) == "number"
				and type(inc.readyAt) == "number"
				and inc.startedAt == inc.startedAt
				and inc.readyAt == inc.readyAt
				and inc.readyAt >= inc.startedAt
				and inc.readyAt < math.huge
				and inc.startedAt > -math.huge
			then
				hatchery[key] = {
					egg = {
						beastId = inc.egg.beastId,
						rarity = inc.egg.rarity,
						sizeId = inc.egg.sizeId,
					},
					startedAt = inc.startedAt,
					readyAt = inc.readyAt,
				}
			else
				table.insert(repairs, `hatchery.{tostring(key)}: inkubasi tidak valid dibuang`)
			end
		end
	elseif data.hatchery ~= nil then
		table.insert(repairs, "hatchery: bukan tabel, dikosongkan")
	end
	data.hatchery = hatchery

	-- Monetisasi (M8): tanda terima, pass, boost, jimat.
	local rawMon: any = data.monetization
	local mon = ProductMath.newState()
	if type(rawMon) == "table" then
		if type(rawMon.receipts) == "table" then
			local kept = 0
			for id, t in rawMon.receipts :: { [any]: any } do
				if
					type(id) == "string"
					and #id <= 64
					and type(t) == "number"
					and t == t
					and kept < Monetization.ReceiptKeep
				then
					mon.receipts[id] = t
					kept += 1
				end
			end
		end
		if type(rawMon.passes) == "table" then
			for key, owned in rawMon.passes :: { [any]: any } do
				local product = if type(key) == "string" then Products.ByKey[key] else nil
				if product and product.kind == "gamepass" and owned == true then
					mon.passes[key] = true
				end
			end
		end
		if type(rawMon.boosts) == "table" then
			-- Waktu berakhir di masa depan jauh (data rusak) dijepit ke 30 hari dari sekarang (pembelian bertumpuk sah tetap muat).
			local horizon = os.time() + 30 * 86400
			for _, name in { "doubleQiUntil", "luckUntil", "runUntil" } do
				local v = rawMon.boosts[name]
				if type(v) == "number" and v == v and v ~= math.huge then
					mon.boosts[name] = math.clamp(v, 0, horizon)
				end
			end
		end
		if type(rawMon.talismans) == "table" then
			mon.talismans.protect =
				InventorySanitize.amount(rawMon.talismans.protect, Config.MaxItemCount)
			mon.talismans.antiFail =
				InventorySanitize.amount(rawMon.talismans.antiFail, Config.MaxItemCount)
		end
		if type(rawMon.cosmetics) == "table" then
			local rawOwned = rawMon.cosmetics.owned
			if type(rawOwned) == "table" then
				for key, owned in rawOwned :: { [any]: any } do
					if type(key) == "string" and owned == true and #key <= 40 then
						-- Bentuk "aura:id" / "title:id" saja; id yang kelak dihapus dari katalog TETAP disimpan
						-- (barang berbayar tidak boleh hilang diam-diam).
						local kind, id = string.match(key, "^(%a+):([%w_]+)$")
						if id ~= nil and (kind == "aura" or kind == "title" or kind == "sword") then
							mon.cosmetics.owned[key] = true
						end
					end
				end
			end
			local aura, title = rawMon.cosmetics.aura, rawMon.cosmetics.title
			if type(aura) == "string" and mon.cosmetics.owned["aura:" .. aura] then
				mon.cosmetics.aura = aura
			end
			if type(title) == "string" and mon.cosmetics.owned["title:" .. title] then
				mon.cosmetics.title = title
			end
			local sword = rawMon.cosmetics.sword
			if type(sword) == "string" and mon.cosmetics.owned["sword:" .. sword] then
				mon.cosmetics.sword = sword
			end
		end
		if type(rawMon.credits) == "table" then
			for _, name in { "finish", "finishAll", "retry", "call" } do
				(mon.credits :: any)[name] =
					InventorySanitize.amount(rawMon.credits[name], Config.MaxItemCount)
			end
		end
	elseif rawMon ~= nil then
		table.insert(repairs, "monetization: bukan tabel, direset")
	end
	data.monetization = mon

	-- King (M10): periode hadiah yang sudah diambil dan lencana Former King.
	local rawKing: any = data.king
	local claimed: { [string]: boolean } = {}
	local formerKing = false
	if type(rawKing) == "table" then
		formerKing = rawKing.formerKing == true
		if type(rawKing.claimed) == "table" then
			local keys: { string } = {}
			for key, v in rawKing.claimed :: { [any]: any } do
				if type(key) == "string" and #key <= 16 and v == true then
					table.insert(keys, key)
				end
			end
			-- Dipotong ke 48 TERBARU (kunci periode terurut leksikografis), bukan acak.
			table.sort(keys, function(a, b)
				return a > b
			end)
			for i = 1, math.min(48, #keys) do
				claimed[keys[i]] = true
			end
		end
	elseif rawKing ~= nil then
		table.insert(repairs, "king: bukan tabel, direset")
	end
	data.king = { claimed = claimed, formerKing = formerKing }

	-- Rutinitas (M7): login beruntun, misi harian/mingguan, langkah tutorial.
	local function intField(source: any, key: string): number
		return InventorySanitize.amount(if type(source) == "table" then source[key] else nil, 1e9)
	end
	local function cleanSet(
		raw: any,
		pool: { Missions.Mission },
		max: number
	): RoutineActions.MissionSet
		local set = RoutineActions.newSet()
		if type(raw) ~= "table" or type(raw.ids) ~= "table" then
			return set
		end
		set.levelCost = InventorySanitize.amount(raw.levelCost, 1e9)
		local allowed: { [string]: boolean } = {}
		for _, mission in pool do
			allowed[mission.id] = true
		end
		for _, id in raw.ids :: { any } do
			if
				type(id) == "string"
				and allowed[id]
				and table.find(set.ids, id) == nil
				and #set.ids < max
			then
				table.insert(set.ids, id)
				local target = Missions.ById[id].target
				local progress = if type(raw.progress) == "table" then raw.progress[id] else nil
				set.progress[id] = if type(progress) == "number" and progress == progress
					then math.clamp(progress, 0, target)
					else 0
				set.claimed[id] = type(raw.claimed) == "table" and raw.claimed[id] == true
			end
		end
		return set
	end
	local rawRoutine: any = data.routine
	if type(rawRoutine) ~= "table" then
		if rawRoutine ~= nil then
			table.insert(repairs, "routine: bukan tabel, direset")
		end
		data.routine = RoutineActions.newRoutine()
	else
		data.routine = {
			-- Hari/pekan di masa depan (data rusak, jam salah) akan mengunci pergantian misi dan hadiah login: dijepit ke sekarang.
			lastLoginDay = math.min(
				intField(rawRoutine, "lastLoginDay"),
				RoutineMath.dayOf(os.time())
			),
			streak = intField(rawRoutine, "streak"),
			dailyDay = math.min(intField(rawRoutine, "dailyDay"), RoutineMath.dayOf(os.time())),
			daily = cleanSet(rawRoutine.daily, Missions.Daily, Missions.DailyCount),
			weeklyWeek = math.min(
				intField(rawRoutine, "weeklyWeek"),
				RoutineMath.weekOf(os.time())
			),
			weekly = cleanSet(rawRoutine.weekly, Missions.Weekly, Missions.WeeklyCount),
			-- M12: jatah offline bergulir dan penghitung meditasi harian (waktu masa depan dijepit ke sekarang).
			offlineCredit = math.min(intField(rawRoutine, "offlineCredit"), 2 * 86400),
			offlineCreditAt = math.min(
				InventorySanitize.amount(rawRoutine.offlineCreditAt, 4e9), -- cap intField 1e9 < epoch sekarang
				os.time()
			),
			meditateDay = math.min(
				intField(rawRoutine, "meditateDay"),
				RoutineMath.dayOf(os.time())
			),
			meditateSeconds = math.min(intField(rawRoutine, "meditateSeconds"), 86400),
		}
	end
	-- Secret Realm (M12): token/hari tidak boleh negatif atau melebihi batas; hadiah yang diklaim hanya id yang dikenal.
	do
		local rawRealm: any = data.realm
		local clean = SecretRealmMath.newState()
		if type(rawRealm) == "table" then
			clean.windowNo = math.min(
				InventorySanitize.amount(rawRealm.windowNo, 1e6),
				math.max(
					0,
					math.floor((os.time() - SecretRealms.EpochSeconds) / SecretRealms.WindowSeconds)
						+ 1
				)
			)
			clean.tokens = InventorySanitize.amount(rawRealm.tokens, 1e6)
			clean.day =
				math.min(InventorySanitize.amount(rawRealm.day, 1e6), RoutineMath.dayOf(os.time()))
			clean.dayTokens = InventorySanitize.amount(rawRealm.dayTokens, 1e4)
			if type(rawRealm.claimed) == "table" then
				for _, realm in SecretRealms.List do
					for _, reward in realm.rewards do
						if rawRealm.claimed[reward.id] == true then
							clean.claimed[reward.id] = true
						end
					end
				end
			end
		end
		data.realm = clean
	end
	-- Season Pass (M12): poin dibatasi total musim; hanya tingkat 1..TierCount yang dikenal.
	do
		local rawSeason: any = data.season
		local clean = SeasonMath.newState()
		if type(rawSeason) == "table" then
			clean.seasonNo = math.min(
				InventorySanitize.amount(rawSeason.seasonNo, 1e6),
				math.max(
					0,
					math.floor((os.time() - SeasonData.EpochSeconds) / SeasonData.WindowSeconds) + 1
				)
			)
			clean.points = math.min(
				InventorySanitize.amount(rawSeason.points, 1e6),
				SeasonData.TierCount * SeasonData.PointsPerTier
			)
			for _, name in { "free", "premium" } do
				local source = rawSeason[name]
				if type(source) == "table" then
					for tier = 1, SeasonData.TierCount do
						if source[tostring(tier)] == true then
							(clean :: any)[name][tostring(tier)] = true
						end
					end
				end
			end
		end
		data.season = clean
	end
	-- Lintasan latihan (M15): waktu terbaik dan peringkat dijepit ke rentang sah; peringkat harus konsisten dengan waktu terbaik.
	do
		local rawTraining: any = data.training
		local clean = TrainingMath.newState()
		if type(rawTraining) == "table" then
			local best = rawTraining.best
			if
				type(best) == "number"
				and best == best
				and best >= TrainingData.MinRunSeconds
				and best <= TrainingData.MaxRunSeconds
			then
				clean.best = best
			end
			clean.runs = math.min(InventorySanitize.amount(rawTraining.runs, 1e9), 1e9)
			local rank = InventorySanitize.amount(rawTraining.rank, TrainingData.MaxRank)
			clean.rank = math.min(math.floor(rank), TrainingMath.rankFor(clean.best))
		end
		data.training = clean
	end
	-- Kode tebus (M19): hanya id string pendek yang tersimpan, maksimal 500 (sampah dibuang).
	do
		local raw: any = data.codes
		local clean = CodesMath.newState()
		if type(raw) == "table" and type(raw.used) == "table" then
			local count = 0
			for id, flag in raw.used do
				if type(id) == "string" and #id <= 64 and flag == true and count < 500 then
					clean.used[id] = true
					count += 1
				end
			end
		end
		data.codes = clean
	end
	-- Pengaturan pemain (M19): kunci asing dibuang, nilai tak sah diganti bawaan.
	data.settings = SettingsMath.sanitize(data.settings)
	-- Berkah senior (M15): Merit dijepit; hadiah hanya yang sah dan konsisten dengan Merit (kosmetik yang sudah dimiliki tidak dicabut).
	do
		local raw: any = data.blessing
		local clean = BlessingMath.newState()
		if type(raw) == "table" then
			clean.merit = math.floor(InventorySanitize.amount(raw.merit, BlessingData.MaxMerit))
			clean.day = math.min(
				math.floor(InventorySanitize.amount(raw.day, 1e9)),
				RoutineMath.dayOf(os.time())
			)
			clean.dayMerit =
				math.floor(InventorySanitize.amount(raw.dayMerit, BlessingData.DailyMeritCap))
			if type(raw.rewards) == "table" then
				for _, reward in BlessingData.Rewards do
					if raw.rewards[reward.id] == true and clean.merit >= reward.merit then
						clean.rewards[reward.id] = true
					end
				end
			end
		end
		data.blessing = clean
	end
	-- Album koleksi (M15): hanya entri dan tonggak yang ada di katalog; lalu diisi dari inventaris yang ada (profil lama).
	do
		local rawAlbum: any = data.album
		local clean = AlbumMath.newState()
		local holder: any = { album = clean } -- noteHerb/noteBeast menerima pembungkus data
		if type(rawAlbum) == "table" then
			if type(rawAlbum.herbs) == "table" then
				for herbId, variants in rawAlbum.herbs do
					if type(herbId) == "string" and type(variants) == "table" then
						for variant, flag in variants do
							if flag == true and type(variant) == "string" then
								AlbumMath.noteHerb(
									holder,
									herbId,
									if variant == "normal" then nil else variant
								)
							end
						end
					end
				end
			end
			if type(rawAlbum.beasts) == "table" then
				for beastId, rarities in rawAlbum.beasts do
					if type(beastId) == "string" and type(rarities) == "table" then
						for rarity, flag in rarities do
							local n = if type(rarity) == "string" then tonumber(rarity) else nil
							if flag == true and n ~= nil then
								AlbumMath.noteBeast(holder, beastId, n)
							end
						end
					end
				end
			end
			if type(rawAlbum.claimed) == "table" then
				for _, milestone in AlbumData.Milestones do
					if rawAlbum.claimed[milestone.id] == true then
						clean.claimed[milestone.id] = true
					end
				end
			end
		end
		data.album = clean
		AlbumMath.backfill(data :: any)
	end
	local rawTutorial: any = data.tutorial
	local step = if type(rawTutorial) == "table" then rawTutorial.step else nil
	if
		type(step) ~= "number"
		or step ~= step
		or step ~= math.floor(step)
		or step < 1
		or step > 6
	then
		if rawTutorial ~= nil then
			table.insert(repairs, "tutorial: langkah tidak valid, direset")
		end
		step = 1
	end
	data.tutorial = { step = step }

	return repairs
end

return InventorySanitize
