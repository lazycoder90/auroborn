--!strict
-- Tungku pil: seduh Pil Qi dan Pil Terobosan, ambil hasil, pakai pil, dan makan herbal mentah (tingkat awal).
-- Server memegang semua keadaan; klien hanya mengirim niat. Perubahan data dilakukan fungsi murni di
-- shared/FurnaceActions (teruji di Lune); modul ini membungkusnya dengan validasi, jarak, laju, dan Qi.
--
-- Kontrak remote:
--   FurnaceBrew(slot: number, kind: "qi" | "breakthrough", itemKey: string?, count: number?)   (dekat tungku pulau sendiri)
--     count = herbal sejenis per slot (borongan, M22; nil = 1, batas dari level tungku)
--   FurnaceCollect(slot: number)                  0 = ambil semua yang siap   (dekat tungku)
--   UsePill(key: string, count: number?)          Pil Qi -> Cultivation.grantQi (di mana saja)
--   EatHerb(itemKey: string, count: number?)      makan mentah, hanya tingkat awal (di mana saja)
-- Urutan validasi: laju -> bentuk -> data -> jarak -> aturan -> terapkan (tanpa yield).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local CultivationMath = require(Shared.CultivationMath)
local FurnaceActions = require(Shared.FurnaceActions)
local FurnaceData = require(Shared.Data.Furnace)
local FurnaceMath = require(Shared.FurnaceMath)
local Remotes = require(Shared.Remotes)
local UpgradeMath = require(Shared.UpgradeMath)
local Cultivation = require(script.Parent.Cultivation)
local Limiter = require(script.Parent.Limiter)
local PlayerData = require(script.Parent.PlayerData)
local ProductMath = require(Shared.ProductMath)
local Routine = require(script.Parent.Routine)
local World = require(script.Parent.World)

local Furnace = {}

type Data = PlayerData.Data

local function notify(player: Player, payload: { [string]: any })
	Remotes.event("ActionResult"):FireClient(player, payload)
end

local function isInteger(value: unknown): boolean
	return type(value) == "number" and value == value and value == math.floor(value)
end

local function sync(player: Player, data: Data)
	World.syncFurnace(
		player,
		data.furnace,
		FurnaceMath.slotCapacity(
			data.tier,
			UpgradeMath.level(data, "furnace"),
			ProductMath.hasPass(data.monetization, "ExtraSlots")
		)
	)
end

local function onBrew(
	player: Player,
	slot: unknown,
	kind: unknown,
	itemKey: unknown,
	count: unknown
)
	if not Limiter.consume(player, 1) then
		return
	end
	local function fail(reason: string)
		notify(player, { action = "brew", ok = false, reason = reason })
	end

	if not isInteger(slot) or (slot :: number) < 1 or (slot :: number) > FurnaceData.MaxSlots then
		return fail("bad_request")
	end
	if kind ~= "qi" and kind ~= "breakthrough" then
		return fail("bad_request")
	end
	if kind == "qi" and type(itemKey) ~= "string" then
		return fail("bad_request")
	end
	if
		count ~= nil and (not isInteger(count) or (count :: number) < 1 or (count :: number) > 99)
	then
		return fail("bad_request")
	end
	local data = PlayerData.get(player)
	if data == nil then
		return fail("no_data")
	end
	if not World.isNear(player, World.furnacePosition(player), Config.FurnaceInteractDistance) then
		return fail("too_far")
	end

	local now = os.time()
	local ok, reason
	if kind == "qi" then
		ok, reason = FurnaceActions.brewQi(
			data,
			slot :: number,
			itemKey :: string,
			now,
			ProductMath.timerSpeed(data.monetization) * UpgradeMath.speed(data, "furnace"),
			count :: number?
		)
	else
		ok, reason = FurnaceActions.brewBreakthrough(data, slot :: number, now)
	end
	if not ok then
		return fail(reason or "denied")
	end
	sync(player, data)
	PlayerData.replicate(player)
	local brew = data.furnace[tostring(slot)]
	Routine.record(player, "brew", 1)
	notify(
		player,
		{ action = "brew", ok = true, kind = kind, seconds = brew.readyAt - brew.startedAt }
	)
end

local function onCollect(player: Player, slot: unknown)
	if not Limiter.consume(player, 1) then
		return
	end
	local function fail(reason: string)
		notify(player, { action = "collect", ok = false, reason = reason })
	end

	if not isInteger(slot) or (slot :: number) < 0 or (slot :: number) > FurnaceData.MaxSlots then
		return fail("bad_request")
	end
	local data = PlayerData.get(player)
	if data == nil then
		return fail("no_data")
	end
	if not World.isNear(player, World.furnacePosition(player), Config.FurnaceInteractDistance) then
		return fail("too_far")
	end

	local now = os.time()
	local pillsBefore = 0
	for _, n in data.pills do
		pillsBefore += n
	end
	local collected, output = 0, nil
	if (slot :: number) == 0 then
		collected = FurnaceActions.collectAll(data, now)
	else
		output = FurnaceActions.collect(data, slot :: number, now)
		collected = if output then 1 else 0
	end
	if collected == 0 then
		return fail("nothing_ready")
	end
	sync(player, data)
	PlayerData.replicate(player)
	-- count = jumlah PIL yang masuk (seduhan borongan menghasilkan beberapa pil per slot), bukan jumlah slot.
	local pillsAfter = 0
	for _, n in data.pills do
		pillsAfter += n
	end
	notify(player, {
		action = "collect",
		ok = true,
		count = math.max(collected, pillsAfter - pillsBefore),
		output = output,
	})
end

local function onUsePill(player: Player, key: unknown, count: unknown)
	if not Limiter.consume(player, 1) then
		return
	end
	local function fail(reason: string)
		notify(player, { action = "usepill", ok = false, reason = reason })
	end

	if
		type(key) ~= "string"
		or (count ~= nil and not isInteger(count))
		or (count ~= nil and (count :: number) < 1)
	then
		return fail("bad_request")
	end
	local info = FurnaceMath.parsePillKey(key)
	if info == nil then
		return fail("bad_item")
	end
	if info.kind ~= "qi" then
		return fail("not_usable")
	end
	local data = PlayerData.get(player)
	if data == nil then
		return fail("no_data")
	end
	-- Qi di level 10 penuh terpotong; jangan menghabiskan pil untuk Qi yang terbuang.
	if CultivationMath.isReady(data) then
		return fail("qi_full")
	end

	local qi, used = FurnaceActions.usePill(data, key, if count then count :: number else 1)
	if used == 0 then
		return fail("no_pill")
	end
	local levels = Cultivation.grantQi(player, qi, "pill")
	PlayerData.replicate(player)
	notify(player, { action = "usepill", ok = true, count = used, qi = qi, levels = levels })
end

local function onEat(player: Player, itemKey: unknown, count: unknown)
	if not Limiter.consume(player, 1) then
		return
	end
	local function fail(reason: string)
		notify(player, { action = "eat", ok = false, reason = reason })
	end

	if
		type(itemKey) ~= "string"
		or (count ~= nil and not isInteger(count))
		or (count ~= nil and (count :: number) < 1)
	then
		return fail("bad_request")
	end
	local data = PlayerData.get(player)
	if data == nil then
		return fail("no_data")
	end
	if CultivationMath.isReady(data) then
		return fail("qi_full")
	end

	local qi, eaten, reason =
		FurnaceActions.eatRaw(data, itemKey, if count then count :: number else 1)
	if eaten == 0 then
		return fail(reason or "denied")
	end
	local levels = Cultivation.grantQi(player, qi, "raw_herb")
	PlayerData.replicate(player)
	Routine.tutorialEvent(player, "eat")
	notify(player, { action = "eat", ok = true, count = eaten, qi = qi, levels = levels })
end

local function onLoaded(player: Player)
	local data = PlayerData.get(player)
	if data == nil then
		return
	end
	sync(player, data)
	-- Tingkat naik membuka tungku / slot kedua.
	player:GetAttributeChangedSignal("Tier"):Connect(function()
		local current = PlayerData.get(player)
		if current then
			sync(player, current)
		end
	end)
end

-- Dipakai DebugCommands setelah data diubah langsung.
function Furnace.refresh(player: Player)
	local data = PlayerData.get(player)
	if data then
		sync(player, data)
		PlayerData.replicate(player)
	end
end

function Furnace.start()
	Remotes.event("FurnaceBrew").OnServerEvent:Connect(onBrew)
	Remotes.event("FurnaceCollect").OnServerEvent:Connect(onCollect)
	Remotes.event("UsePill").OnServerEvent:Connect(onUsePill)
	Remotes.event("EatHerb").OnServerEvent:Connect(onEat)
	PlayerData.Loaded:Connect(onLoaded)
	for _, player in Players:GetPlayers() do
		onLoaded(player)
	end
end

return Furnace
