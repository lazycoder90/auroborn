--!strict
-- Perintah uji. Hanya admin (ServerConfig.AdminUserIds) yang boleh memakainya di game sungguhan;
-- di Studio semua pemain boleh agar mudah menguji.
--
-- Perintah (diketik di chat):
--   /qi <jumlah>           beri Qi
--   /tier <tingkat> [lv]   atur tingkat dan level (Qi diisi 0)
--   /ready                 isi Qi penuh di level 10 (siap terobosan)
--   /pill [jumlah]         beri Pil Terobosan
--   /cooldown              hapus jeda terobosan
--   /resetme               kembalikan kultivasi ke awal
--   /stones <jumlah>       atur Spirit Stone
--   /seed <herbId> [n]     beri bibit (mis. /seed frost_lotus 3)
--   /grow                  semua tanaman langsung siap panen
--   /herb <herbId> [ukuran 1-6] [n]   beri herbal panen (mis. /herb jade_bamboo 3 3)
--   /brewdone              semua seduhan tungku langsung siap
--   /egg [beastId] [rarity 1-6] [size 1-6]   beri telur ke tas (mis. /egg spirit_wolf 3 4)
--   /hatchdone             semua telur di altar langsung menetas
--   /nestrefill            isi ulang semua sarang sekarang
--   /dayskip [week]        simulasikan hari (atau pekan) berikutnya: misi baru + hadiah login
--   /away <detik>          simulasikan kembali setelah offline selama itu (Qi offline)
--   /mission <jenis> <n>   catat kemajuan misi (plant|harvest|earn|buy|brew|steal|hatch|meditate)
--   /tutorial <1-6>        set langkah tutorial
--   /buy <key> [a] [b]     simulasikan pembelian produk (Studio): FinishTimer <plot|furnace|hatch> <slot>, CallPhenomenon <id>
--   /receipt <key> [param] proses tanda terima baru langsung (uji kredit / efek tak bermakna)
--   /buyagain <key>        ulangi tanda terima simulasi terakhir (uji anti pembelian ganda)
--   /pass <key> <on|off>   nyalakan/matikan game pass (Studio)
--   /kingperiod <detik|off> pendekkan "bulan" King (uji); /kingwindow <detik|off> jendela konfirmasi; /kingfake <userId> <qi> skor palsu
--   /kingtick  jalankan putaran King sekarang; /kingadmin <on|off> keluar/masuk daftar admin terdaftar (uji)
--   /season <hari> [poin]  Studio: geser jam Season Pass dan atur poin
--   /realm <hari>          Studio: geser jam jadwal Secret Realm (jendela pertama mulai 2026-11-30 UTC)
--   /realmtokens <n>       Studio: atur Realm Token (perlu realm terbuka)
--   /phenomenon <id>       paksa fenomena (clear|spirit_rain|blood_moon|aurora|thunderstorm|eclipse)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local RunService = game:GetService("RunService")
local Admin = require(script.Parent.Admin)
local Config = require(Shared.Config)
local CultivationMath = require(Shared.CultivationMath)
local Herbs = require(Shared.Data.Herbs)
local ItemKey = require(Shared.ItemKey)
local Realms = require(Shared.Data.Realms)
local Remotes = require(Shared.Remotes)
local Cultivation = require(script.Parent.Cultivation)
local Furnace = require(script.Parent.Furnace)
local EggActions = require(Shared.EggActions)
local EggMath = require(Shared.EggMath)
local Garden = require(script.Parent.Garden)
local Hatch = require(script.Parent.Hatch)
local Nest = require(script.Parent.Nest)
local Monetization = require(script.Parent.Monetization)
local King = require(script.Parent.King)
local Phenomenon = require(script.Parent.Phenomenon)
local ServerConfig = require(script.Parent.ServerConfig)
local Routine = require(script.Parent.Routine)
local SecretRealm = require(script.Parent.SecretRealm)
local Season = require(script.Parent.Season)
local PlayerData = require(script.Parent.PlayerData)

local DebugCommands = {}

local function isAllowed(player: Player): boolean
	return Admin.isAdmin(player)
end

local function toNumber(value: unknown): number?
	local n = if type(value) == "string"
		then tonumber(value)
		elseif type(value) == "number" then value
		else nil
	if n == nil or n ~= n or n == math.huge or n == -math.huge then
		return nil
	end
	return n
end

local handlers: { [string]: (Player, PlayerData.Data, { unknown }) -> string } = {
	qi = function(player, _data, args)
		local amount = toNumber(args[1])
		if amount == nil or amount <= 0 then
			return "usage: /qi <amount>"
		end
		local levels = Cultivation.grantQi(player, amount, "debug")
		return `+{amount} Qi (levels gained: {levels})`
	end,

	tier = function(player, data, args)
		local tier = toNumber(args[1])
		local level = toNumber(args[2]) or 1
		if tier == nil or tier < 1 or tier > Realms.TierCount or tier ~= math.floor(tier) then
			return `usage: /tier <1-{Realms.TierCount}> [level 1-{Realms.LevelsPerTier}]`
		end
		if level < 1 or level > Realms.LevelsPerTier or level ~= math.floor(level) then
			return `level must be 1-{Realms.LevelsPerTier}`
		end
		data.tier = tier
		data.level = level
		data.qi = 0
		Cultivation.refresh(player)
		return `tier {tier} ({Realms.getTier(tier).name}) level {level}`
	end,

	ready = function(player, data, _args)
		data.level = Realms.LevelsPerTier
		data.qi = CultivationMath.cost(data)
		Cultivation.refresh(player)
		return "Qi filled: ready to break through"
	end,

	pill = function(player, data, args)
		local count = toNumber(args[1]) or 1
		if count < 1 or count > 100 or count ~= math.floor(count) then
			return "usage: /pill [1-100]"
		end
		local key = CultivationMath.BREAKTHROUGH_PILL
		data.pills[key] = (data.pills[key] or 0) + count
		Cultivation.refresh(player)
		return `+{count} Breakthrough Pill(s)`
	end,

	cooldown = function(player, data, _args)
		data.breakthroughReadyAt = 0
		data.lastBreakthroughAt = 0
		Cultivation.refresh(player)
		return "breakthrough cooldowns cleared"
	end,

	stones = function(player, data, args)
		local amount = toNumber(args[1])
		if amount == nil or amount < 0 then
			return "usage: /stones <amount>"
		end
		data.spiritStones = math.min(Config.MaxStones, math.floor(amount))
		Garden.refresh(player)
		return `Spirit Stones = {data.spiritStones}`
	end,

	seed = function(player, data, args)
		local herbId = args[1]
		local count = toNumber(args[2]) or 1
		if type(herbId) ~= "string" or Herbs.ById[herbId] == nil then
			return "usage: /seed <herbId> [count]  (e.g. moonleaf, frost_lotus)"
		end
		if count < 1 or count > 100 or count ~= math.floor(count) then
			return "count must be 1-100"
		end
		data.seeds[herbId] = (data.seeds[herbId] or 0) + count
		Garden.refresh(player)
		return `+{count} {herbId} seed(s)`
	end,

	grow = function(player, data, _args)
		local now = os.time()
		local n = 0
		for _, plot in data.plots do
			plot.readyAt = now
			n += 1
		end
		Garden.refresh(player)
		return `{n} plant(s) ready`
	end,

	herb = function(player, data, args)
		local herbId = args[1]
		local sizeId = toNumber(args[2]) or 3
		local count = toNumber(args[3]) or 1
		if type(herbId) ~= "string" or Herbs.ById[herbId] == nil then
			return "usage: /herb <herbId> [size 1-6] [count]"
		end
		if
			sizeId < 1
			or sizeId > 6
			or sizeId ~= math.floor(sizeId)
			or count < 1
			or count > 100
			or count ~= math.floor(count)
		then
			return "size must be 1-6, count 1-100"
		end
		local key = ItemKey.make(herbId, sizeId, nil)
		data.herbs[key] = math.min(Config.MaxItemCount, (data.herbs[key] or 0) + count)
		Garden.refresh(player)
		return `+{count} {key}`
	end,

	brewdone = function(player, data, _args)
		local now = os.time()
		local n = 0
		for _, brew in data.furnace do
			brew.readyAt = now
			n += 1
		end
		Furnace.refresh(player)
		return `{n} brew(s) ready`
	end,

	egg = function(player, data, args)
		local first = args[1]
		local beastId: string = if type(first) == "string" then first else "spirit_chicken"
		local rarity = toNumber(args[2]) or 1
		local sizeId = toNumber(args[3]) or 3
		local egg = { beastId = beastId, rarity = rarity, sizeId = sizeId }
		if not EggMath.isValidEgg(egg) then
			return "usage: /egg [spirit_chicken|spirit_wolf|spirit_crane|young_dragon] [rarity 1-6] [size 1-6]"
		end
		local ok, reason = EggActions.addEgg(data, egg)
		Hatch.refresh(player)
		return if ok then `+1 egg {beastId} r{rarity} s{sizeId}` else `not added: {reason}`
	end,

	hatchdone = function(player, data, _args)
		local now = os.time()
		local n = 0
		for _, inc in data.hatchery do
			inc.readyAt = now
			n += 1
		end
		Hatch.refresh(player)
		return `{n} egg(s) ready to collect`
	end,

	nestrefill = function(_player, _data, _args)
		Nest.forceRefill()
		return "nests refilled"
	end,

	dayskip = function(player, data, args)
		local r = data.routine
		r.lastLoginDay = math.max(0, r.lastLoginDay - 1)
		r.dailyDay = math.max(0, r.dailyDay - 1)
		if args[1] == "week" then
			r.weeklyWeek = math.max(0, r.weeklyWeek - 1)
		end
		Routine.refresh(player)
		return `day advanced; streak {r.streak}`
	end,

	away = function(player, _data, args)
		local seconds = toNumber(args[1])
		if seconds == nil or seconds < 0 then
			return "usage: /away <seconds>"
		end
		Routine.simulateAway(player, seconds)
		return `simulated {seconds}s away`
	end,

	mission = function(player, _data, args)
		local kind, n = args[1], toNumber(args[2])
		if type(kind) ~= "string" or n == nil then
			return "usage: /mission <kind> <amount>"
		end
		Routine.record(player, kind, n)
		return `recorded {kind} +{n}`
	end,

	tutorial = function(player, data, args)
		local step = toNumber(args[1])
		if step == nil or step < 1 or step > 6 or step ~= math.floor(step) then
			return "usage: /tutorial <1-6>"
		end
		data.tutorial.step = step
		Routine.refresh(player)
		return `tutorial step {step}`
	end,

	buy = function(player, _data, args)
		if not RunService:IsStudio() then
			return "Studio only (entitlement)"
		end
		local key = args[1]
		if type(key) ~= "string" then
			return "usage: /buy <key> [a] [b]"
		end
		local param: unknown = nil
		if key == "FinishTimer" and args[2] ~= nil then
			param = { kind = args[2], slot = toNumber(args[3]) or 1 }
		elseif key == "CallPhenomenon" then
			param = args[2]
		end
		Monetization.prompt(player, key, param) -- jalur yang sama dengan tombol toko (hasil lewat ActionResult)
		return `purchase requested: {key}`
	end,

	receipt = function(player, _data, args)
		if not RunService:IsStudio() then
			return "Studio only (entitlement)"
		end
		local key = args[1]
		if type(key) ~= "string" then
			return "usage: /receipt <key> [param]"
		end
		local result, reason = Monetization.debugReceipt(player, key, args[2])
		return `receipt -> {result} {reason or ""}`
	end,

	buyagain = function(player, _data, args)
		if not RunService:IsStudio() then
			return "Studio only (entitlement)"
		end
		local key = args[1]
		if type(key) ~= "string" then
			return "usage: /buyagain <key>"
		end
		local result, reason = Monetization.replayLast(player, key, nil)
		return `replay -> {result} {reason or ""}`
	end,

	pass = function(player, _data, args)
		if not RunService:IsStudio() then
			return "Studio only (entitlement)"
		end
		local key, state = args[1], args[2]
		if type(key) ~= "string" or (state ~= "on" and state ~= "off") then
			return "usage: /pass <key> <on|off>"
		end
		Monetization.setPassDebug(player, key, state == "on")
		return `pass {key} {state}`
	end,

	realm = function(_player, _data, args)
		if not RunService:IsStudio() then
			return "Studio only"
		end
		local n = toNumber(args[1])
		if n == nil then
			return "usage: /realm <days-from-now> (0 = normal; the schedule starts at 2026-11-30 UTC)"
		end
		SecretRealm.debugShiftDays(n)
		local w = SecretRealm.windowInfo()
		return if w then `realm window {w.windowNo}: {w.realm.name}` else "no realm open"
	end,

	season = function(_player, data, args)
		if not RunService:IsStudio() then
			return "Studio only"
		end
		local days, points = toNumber(args[1]), toNumber(args[2])
		if days == nil then
			return "usage: /season <days-from-now> [points]  (the schedule starts at 2026-11-30 UTC)"
		end
		Season.debugShiftDays(days)
		if points ~= nil and points >= 0 and points <= 1800 then
			local SeasonMath = require(Shared.SeasonMath)
			local w = SeasonMath.current(os.time() + math.floor(days * 86400))
			if w then
				data.season.seasonNo, data.season.points = w.seasonNo, math.floor(points)
				PlayerData.replicate(_player)
			end
		end
		return `season shift {days}d, points {data.season.points}`
	end,

	realmtokens = function(_player, data, args)
		if not RunService:IsStudio() then
			return "Studio only"
		end
		local n = toNumber(args[1])
		local w = SecretRealm.windowInfo()
		if n == nil or n < 0 or n > 1e6 or w == nil then
			return "usage: /realmtokens <0..1000000> (needs an open realm; use /realm first)"
		end
		data.realm.windowNo, data.realm.tokens = w.windowNo, math.floor(n)
		PlayerData.replicate(_player)
		return `realm tokens = {data.realm.tokens}`
	end,

	kingperiod = function(_player, _data, args)
		if not RunService:IsStudio() then
			return "Studio only"
		end
		local v = args[1]
		if v == "off" then
			ServerConfig.KingPeriodSeconds = nil
		else
			local n = toNumber(v)
			if n == nil or n < 5 then
				return "usage: /kingperiod <seconds>=5 | off"
			end
			ServerConfig.KingPeriodSeconds = n
		end
		King.debugReset()
		return `king period = {tostring(ServerConfig.KingPeriodSeconds)}`
	end,

	kingwindow = function(_player, _data, args)
		if not RunService:IsStudio() then
			return "Studio only"
		end
		local v = args[1]
		if v == "off" then
			ServerConfig.KingConfirmWindowSeconds = nil
		else
			local n = toNumber(v)
			if n == nil or n < 1 then
				return "usage: /kingwindow <seconds> | off"
			end
			ServerConfig.KingConfirmWindowSeconds = n
		end
		return `confirm window = {tostring(ServerConfig.KingConfirmWindowSeconds)}`
	end,

	kingfake = function(_player, _data, args)
		if not RunService:IsStudio() then
			return "Studio only"
		end
		local id, qi = toNumber(args[1]), toNumber(args[2])
		if id == nil or qi == nil or id < 1 or qi < 1 then
			return "usage: /kingfake <userId> <qi>"
		end
		King.debugSetScore(id, qi)
		return `fake score {qi} for {id}`
	end,

	kingadmin = function(player, _data, args)
		if not RunService:IsStudio() then
			return "Studio only"
		end
		-- Uji: keluarkan/masukkan diri dari daftar admin terdaftar (agar bisa mengetes peringkat sebagai pemain biasa).
		local list = ServerConfig.AdminUserIds
		local index = table.find(list, player.UserId)
		if args[1] == "off" and index then
			table.remove(list, index)
		elseif args[1] == "on" and not index then
			table.insert(list, player.UserId)
		else
			return "usage: /kingadmin <on|off>"
		end
		return `listed admin = {tostring(table.find(list, player.UserId) ~= nil)}`
	end,

	kingtick = function(_player, _data, _args)
		if not RunService:IsStudio() then
			return "Studio only"
		end
		King.tick()
		return "king tick done"
	end,

	phenomenon = function(_player, _data, args)
		local id = args[1]
		if type(id) ~= "string" or not Phenomenon.force(id) then
			return "usage: /phenomenon <clear|spirit_rain|blood_moon|aurora|thunderstorm|eclipse>"
		end
		return `phenomenon {id} started`
	end,

	resetme = function(player, data, _args)
		data.tier = 1
		data.level = 1
		data.qi = 0
		data.breakthroughReadyAt = 0
		data.lastBreakthroughAt = 0
		data.firstBreakthroughDone = false
		Cultivation.refresh(player)
		return "cultivation reset"
	end,
}

function DebugCommands.start()
	Remotes.event("DebugCommand").OnServerEvent
		:Connect(function(player: Player, name: unknown, ...: unknown)
			if not isAllowed(player) or type(name) ~= "string" then
				return
			end
			local handler = handlers[name]
			local data = PlayerData.get(player)
			if handler == nil or data == nil then
				return
			end
			local message = handler(player, data, { ... })
			print(`[Debug] {player.Name}: /{name} -> {message}`)
		end)
end

return DebugCommands
