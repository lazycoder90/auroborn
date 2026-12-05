--!strict
-- Upgrade stasiun (M22): petak kebun, tungku pil, altar tetas. Server memegang semua keadaan; klien hanya mengirim niat.
-- Perubahan data dilakukan `UpgradeMath.purchase` (murni, teruji di Lune); modul ini menambah laju, bentuk, jarak,
-- dan sinkron dunia.
--
-- Kontrak remote (RemoteFunction):
--   StationUpgrade(kind: "garden" | "furnace" | "altar") -> { ok, reason?, kind?, level?, stones? }
--   garden: dekat bedeng pulau sendiri; furnace: dekat tungku sendiri; altar: dekat KUIL yang tepat (ritual).
-- Urutan validasi: laju -> bentuk -> data -> jarak -> aturan (UpgradeMath) -> terapkan (tanpa yield).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local EggMath = require(Shared.EggMath)
local FurnaceMath = require(Shared.FurnaceMath)
local GardenMath = require(Shared.GardenMath)
local ProductMath = require(Shared.ProductMath)
local Remotes = require(Shared.Remotes)
local UpgradeMath = require(Shared.UpgradeMath)
local WorldLayout = require(Shared.Data.WorldLayout)
local Limiter = require(script.Parent.Limiter)
local PlayerData = require(script.Parent.PlayerData)
local World = require(script.Parent.World)

local Upgrades = {}

-- Kuil yang sedang didekati pemain (jarak ke alasnya <= ShrineInteractDistance), nil bila tidak ada.
local function nearShrine(player: Player): number?
	for _, shrine in WorldLayout.pilgrimRoad.shrines do
		if World.isNear(player, World.shrinePosition(shrine.id), Config.ShrineInteractDistance) then
			return shrine.id
		end
	end
	return nil
end

-- Jarak yang diwajibkan per jenis. Mengembalikan (dekat?, id kuil terdekat untuk altar).
local function isNearStation(player: Player, kind: string): (boolean, number?)
	if kind == "garden" then
		local island = World.islandOf(player)
		return island ~= nil and World.isNear(
			player,
			island.bed.Position,
			Config.UpgradeBedDistance
		),
			nil
	elseif kind == "furnace" then
		return World.isNear(player, World.furnacePosition(player), Config.FurnaceInteractDistance),
			nil
	end
	local id = nearShrine(player)
	return id ~= nil, id
end

function Upgrades.start()
	Remotes.func("StationUpgrade").OnServerInvoke = function(player: Player, kind: unknown)
		if not Limiter.consume(player, 2) then
			return { ok = false, reason = "rate" }
		end
		if type(kind) ~= "string" or not UpgradeMath.isKind(kind) then
			return { ok = false, reason = "bad_request" }
		end
		local data = PlayerData.get(player)
		if data == nil then
			return { ok = false, reason = "no_data" }
		end
		local near, shrineId = isNearStation(player, kind)
		if not near then
			return { ok = false, reason = "too_far" }
		end
		local ok, reason, level = UpgradeMath.purchase(data, kind, shrineId)
		if not ok then
			return { ok = false, reason = reason }
		end
		-- Dunia ikut berubah: bedeng melebar, slot tungku dan altar bertambah.
		local pass = ProductMath.hasPass(data.monetization, "ExtraSlots")
		World.syncPlots(
			player,
			data.plots,
			GardenMath.plotCapacity(UpgradeMath.level(data, "garden"), pass)
		)
		World.syncFurnace(
			player,
			data.furnace,
			FurnaceMath.slotCapacity(data.tier, UpgradeMath.level(data, "furnace"), pass)
		)
		World.syncAltar(
			player,
			data.hatchery,
			EggMath.hatchSlots(UpgradeMath.level(data, "altar"), pass)
		)
		PlayerData.replicate(player)
		return { ok = true, kind = kind, level = level, stones = data.spiritStones }
	end
end

return Upgrades
