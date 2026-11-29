--!strict
-- Fenomena langit: berganti tiap slot waktu (deterministik, sama di semua server), memberi peluang mutasi pada
-- herbal yang SEDANG TUMBUH milik pemain online saat fenomena dimulai, dan pada tanaman yang ditanam selama
-- fenomena berlangsung (satu undian per petak per fenomena, jadi tidak bisa diulang dengan masuk-keluar).
-- Keadaan dipublikasikan sebagai atribut Workspace ("Phenomenon", "PhenomenonStartedAt", "PhenomenonEndsAt")
-- yang digambar klien (suasana, banner). Server tetap memegang undian dan data.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local PhenomenonMath = require(Shared.PhenomenonMath)
local Phenomena = require(Shared.Data.Phenomena)
local Remotes = require(Shared.Remotes)
local PlayerData = require(script.Parent.PlayerData)
local Policy = require(script.Parent.Policy)
local ProductMath = require(Shared.ProductMath)

local Phenomenon = {}

-- Diisi Main: dipanggil setelah petak pemain bermutasi (menyalin ke atribut dunia dan mereplikasi data).
Phenomenon.onRolled = function(_player: Player) end :: (Player) -> ()

local rng = Random.new()
local override: PhenomenonMath.Current? = nil -- dipaksa lewat debug
local lastKey: string? = nil

function Phenomenon.current(): PhenomenonMath.Current
	local now = os.time()
	local forced = override
	if forced and now < forced.endsAt then
		return forced
	end
	override = nil
	return PhenomenonMath.current(now)
end

-- Satu undian mutasi untuk petak yang baru ditanam, sesuai fenomena aktif.
function Phenomenon.rollNewPlot(
	plot: PhenomenonMath.Plot,
	now: number,
	chanceMult: number?
): boolean
	local current = Phenomenon.current()
	-- Pergantian belum diumumkan loop (jendela <= 1 dtk): announce akan mengundi petak ini, jangan undi dua kali.
	if `{current.id}@{current.startedAt}` ~= lastKey then
		return false
	end
	return PhenomenonMath.rollPlot(plot, current.id, now, function()
		return rng:NextNumber()
	end, chanceMult)
end

-- Debug: paksa fenomena `id` mulai sekarang (selama durasinya).
function Phenomenon.force(id: string): boolean
	local data = Phenomena.ById[id]
	if data == nil then
		return false
	end
	local now = os.time()
	override = {
		id = id,
		slot = PhenomenonMath.slotOf(now),
		startedAt = now,
		endsAt = now + data.durationSeconds,
	}
	return true
end

local function announce(current: PhenomenonMath.Current, rollNow: boolean)
	Workspace:SetAttribute("Phenomenon", current.id)
	Workspace:SetAttribute("PhenomenonStartedAt", current.startedAt)
	Workspace:SetAttribute("PhenomenonEndsAt", current.endsAt)
	if not rollNow then
		return
	end
	local data = Phenomena.get(current.id)
	if data.mutationId == nil then
		return
	end
	local now = os.time()
	for _, player in Players:GetPlayers() do
		local playerData = PlayerData.get(player)
		if playerData then
			local count = PhenomenonMath.rollAll(
				playerData.plots,
				current.id,
				now,
				function()
					return rng:NextNumber()
				end,
				if Policy.isRestricted(player)
					then 1
					else ProductMath.mutationLuck(playerData.monetization, now)
			)
			if count > 0 then
				Phenomenon.onRolled(player)
				Remotes.event("ActionResult"):FireClient(player, {
					action = "mutation",
					ok = true,
					count = count,
					mutationId = data.mutationId,
					phenomenonId = current.id,
				})
			end
		end
	end
end

function Phenomenon.start()
	task.spawn(function()
		while true do
			local current = Phenomenon.current()
			local key = `{current.id}@{current.startedAt}`
			if key ~= lastKey then
				-- Server yang baru mulai tidak mengundi ulang (mencegah mengulang undian dengan pindah server).
				announce(current, lastKey ~= nil)
				lastKey = key
			end
			task.wait(1)
		end
	end)
end

return Phenomenon
