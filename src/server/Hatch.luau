--!strict
-- Altar tetas di pulau pemain + Qi pasif dari binatang. Perubahan data dilakukan fungsi murni di
-- shared/EggActions (teruji di Lune); modul ini membungkusnya dengan validasi, jarak, laju.
--
-- Kontrak remote:
--   EggPlace(eggIndex: number, slot: number)   taruh telur dari tas ke altar (dekat altar pulau sendiri)
--   HatchCollect(slot: number)                 0 = ambil semua yang menetas (dekat altar)
--   SetCompanion(index: number)                binatang di tas yang mengikuti pemain; 0 = lepas (M15, dari mana saja)
-- Binatang memberi Qi tiap NestData.BeastTickSeconds lewat Cultivation.grantQi (hanya saat pemain online;
-- Qi offline ditangani M7).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local EggActions = require(Shared.EggActions)
local EggMath = require(Shared.EggMath)
local NestData = require(Shared.Data.Nest)
local UpgradeMath = require(Shared.UpgradeMath)
local Remotes = require(Shared.Remotes)
local Cultivation = require(script.Parent.Cultivation)
local Limiter = require(script.Parent.Limiter)
local PlayerData = require(script.Parent.PlayerData)
local ProductMath = require(Shared.ProductMath)
local Routine = require(script.Parent.Routine)
local World = require(script.Parent.World)

local Hatch = {}

local function notify(player: Player, payload: { [string]: any })
	Remotes.event("ActionResult"):FireClient(player, payload)
end

local function isInteger(value: unknown): boolean
	return type(value) == "number" and value == value and value == math.floor(value)
end

-- Atribut Player "Companion" = kunci binatang pendamping (M15); nil bila tidak ada. Ditulis hanya saat berubah.
local function syncCompanion(player: Player, data: PlayerData.Data)
	local beast = EggActions.companionBeast(data)
	local key: string? = if beast then EggMath.companionKey(beast) else nil
	if player:GetAttribute("Companion") ~= key then
		player:SetAttribute("Companion", key)
	end
end

local function sync(player: Player, data: PlayerData.Data)
	World.syncAltar(
		player,
		data.hatchery,
		EggMath.hatchSlots(
			UpgradeMath.level(data, "altar"),
			ProductMath.hasPass(data.monetization, "ExtraSlots")
		)
	)
	player:SetAttribute("BeastQiPerSecond", EggActions.totalQiPerSecond(data))
	syncCompanion(player, data)
end

-- Kontrak remote: SetCompanion(index: number). Urutan: laju -> bentuk -> data -> aturan murni -> terapkan.
local function onSetCompanion(player: Player, index: unknown)
	if not Limiter.consume(player, 1) then
		return
	end
	local function fail(reason: string)
		notify(player, { action = "companion", ok = false, reason = reason })
	end
	if type(index) ~= "number" then
		return fail("bad_request")
	end
	local data = PlayerData.get(player)
	if data == nil then
		return fail("no_data")
	end
	local ok, reason = EggActions.setCompanion(data, index)
	if not ok then
		return fail(reason or "denied")
	end
	syncCompanion(player, data)
	PlayerData.replicate(player)
	notify(player, { action = "companion", ok = true, active = data.companion ~= 0 })
end

local function onPlace(player: Player, eggIndex: unknown, slot: unknown)
	if not Limiter.consume(player, 1) then
		return
	end
	local function fail(reason: string)
		notify(player, { action = "hatch_place", ok = false, reason = reason })
	end
	if not isInteger(eggIndex) or not isInteger(slot) then
		return fail("bad_request")
	end
	local data = PlayerData.get(player)
	if data == nil then
		return fail("no_data")
	end
	if not World.isNear(player, World.altarPosition(player), Config.AltarInteractDistance) then
		return fail("too_far")
	end
	local ok, reason = EggActions.place(
		data,
		eggIndex :: number,
		slot :: number,
		os.time(),
		ProductMath.timerSpeed(data.monetization) * UpgradeMath.speed(data, "altar")
	)
	if not ok then
		return fail(reason or "denied")
	end
	sync(player, data)
	PlayerData.replicate(player)
	local inc = data.hatchery[tostring(slot :: number)]
	notify(player, { action = "hatch_place", ok = true, seconds = inc.readyAt - inc.startedAt })
end

local function onCollect(player: Player, slot: unknown)
	if not Limiter.consume(player, 1) then
		return
	end
	local function fail(reason: string)
		notify(player, { action = "hatch_collect", ok = false, reason = reason })
	end
	if not isInteger(slot) or (slot :: number) < 0 or (slot :: number) > NestData.HatchSlotsMax then
		return fail("bad_request")
	end
	local data = PlayerData.get(player)
	if data == nil then
		return fail("no_data")
	end
	if not World.isNear(player, World.altarPosition(player), Config.AltarInteractDistance) then
		return fail("too_far")
	end
	local now = os.time()
	local count, firstReason = 0, nil
	local last: EggActions.BeastItem? = nil
	local first, lastSlot = slot :: number, slot :: number
	if slot == 0 then
		first, lastSlot = 1, NestData.HatchSlotsMax
	end
	for s = first, lastSlot do
		local beast, reason = EggActions.collect(data, s, now)
		if beast then
			count += 1
			last = beast
		elseif firstReason == nil or reason == "beasts_full" then
			firstReason = reason
		end
	end
	if count == 0 then
		return fail(
			if slot == 0 and firstReason == "empty"
				then "nothing_ready"
				else firstReason or "denied"
		)
	end
	sync(player, data)
	PlayerData.replicate(player)
	local beast = last :: EggActions.BeastItem
	Routine.record(player, "hatch", count)
	notify(player, {
		action = "hatch_collect",
		ok = true,
		count = count,
		beastId = beast.beastId,
		rarity = beast.rarity,
		sizeId = beast.sizeId,
	})
end

local function onLoaded(player: Player)
	local data = PlayerData.get(player)
	if data == nil then
		return
	end
	sync(player, data)
	player:GetAttributeChangedSignal("Tier"):Connect(function()
		local current = PlayerData.get(player)
		if current then
			sync(player, current)
		end
	end)
end

-- Dipakai DebugCommands setelah data diubah langsung.
function Hatch.refresh(player: Player)
	local data = PlayerData.get(player)
	if data then
		sync(player, data)
		PlayerData.replicate(player)
	end
end

function Hatch.start()
	Remotes.event("EggPlace").OnServerEvent:Connect(onPlace)
	Remotes.event("HatchCollect").OnServerEvent:Connect(onCollect)
	Remotes.event("SetCompanion").OnServerEvent:Connect(onSetCompanion)
	PlayerData.Loaded:Connect(onLoaded)
	for _, player in Players:GetPlayers() do
		onLoaded(player)
	end

	task.spawn(function()
		while true do
			task.wait(NestData.BeastTickSeconds)
			for _, player in Players:GetPlayers() do
				local data = PlayerData.get(player)
				if data then
					local qps = EggActions.totalQiPerSecond(data)
					if qps > 0 then
						Cultivation.grantQi(player, qps * NestData.BeastTickSeconds, "beast")
					end
				end
			end
		end
	end)
end

return Hatch
