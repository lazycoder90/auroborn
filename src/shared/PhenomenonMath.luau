--!strict
-- Logika murni fenomena langit dan mutasi herbal (tanpa layanan Roblox, teruji di Lune).
-- Fenomena ditentukan per slot waktu (os.time // PhenomenonSlotSeconds) dengan PRNG deterministik,
-- jadi semua server menampilkan fenomena yang sama pada detik yang sama.

local Config = require(script.Parent.Config)
local GardenMath = require(script.Parent.GardenMath)
local Mutations = require(script.Parent.Data.Mutations)
local Phenomena = require(script.Parent.Data.Phenomena)
local SeededRandom = require(script.Parent.Util.SeededRandom)
local ShopMath = require(script.Parent.ShopMath)
local WeightedRandom = require(script.Parent.Util.WeightedRandom)

local PhenomenonMath = {}

local SALT = 7 -- membedakan urutan fenomena dari stok toko yang memakai seed yang sama

export type Plot = GardenMath.Plot

export type Current = {
	id: string,
	slot: number,
	startedAt: number,
	endsAt: number, -- kapan fenomena ini berakhir (lalu "clear" sampai slot berikutnya)
}

function PhenomenonMath.slotOf(now: number): number
	return ShopMath.slotIndex(now, Config.PhenomenonSlotSeconds)
end

function PhenomenonMath.idForSlot(slot: number): string
	local rng = SeededRandom.new(ShopMath.seedForSlot(slot, SALT))
	return WeightedRandom.pick(Phenomena.weightedEntries(), rng)
end

-- Fenomena yang aktif pada `now`. Setelah durasinya habis (dalam slot yang sama), id = "clear".
function PhenomenonMath.current(now: number): Current
	local slot = PhenomenonMath.slotOf(now)
	local slotStart = slot * Config.PhenomenonSlotSeconds
	local id = PhenomenonMath.idForSlot(slot)
	local endsAt = slotStart
		+ math.min(Phenomena.get(id).durationSeconds, Config.PhenomenonSlotSeconds)
	if now >= endsAt then
		return {
			id = "clear",
			slot = slot,
			startedAt = endsAt,
			endsAt = slotStart + Config.PhenomenonSlotSeconds,
		}
	end
	return { id = id, slot = slot, startedAt = slotStart, endsAt = endsAt }
end

-- Satu undian mutasi untuk satu petak. Hanya petak yang sedang tumbuh dan belum bermutasi yang bisa bermutasi.
-- Mengembalikan true bila petak bermutasi. `rng` menghasilkan 0 <= x < 1.
function PhenomenonMath.rollPlot(
	plot: Plot,
	phenomenonId: string,
	now: number,
	rng: () -> number,
	chanceMult: number?
): boolean
	local phenomenon = Phenomena.ById[phenomenonId]
	if phenomenon == nil or phenomenon.mutationId == nil or phenomenon.mutationChance <= 0 then
		return false
	end
	if plot.mutationId ~= nil or now >= plot.readyAt then
		return false
	end
	if Mutations.ById[phenomenon.mutationId] == nil then
		return false
	end
	-- `chanceMult` (ramuan hoki) menaikkan peluang, tetap dibatasi 100%.
	if rng() < math.min(1, phenomenon.mutationChance * (chanceMult or 1)) then
		plot.mutationId = phenomenon.mutationId
		return true
	end
	return false
end

-- Mengundi semua petak; mengembalikan jumlah yang bermutasi.
function PhenomenonMath.rollAll(
	plots: { [string]: Plot },
	phenomenonId: string,
	now: number,
	rng: () -> number,
	chanceMult: number?
): number
	local count = 0
	for _, plot in plots do
		if PhenomenonMath.rollPlot(plot, phenomenonId, now, rng, chanceMult) then
			count += 1
		end
	end
	return count
end

return PhenomenonMath
