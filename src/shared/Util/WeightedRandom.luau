--!strict
-- Pemilihan acak berbobot. Memakai larik (urutan tetap) agar hasil bisa diuji dengan seed.

local WeightedRandom = {}

export type Entry<T> = { item: T, weight: number }

-- `rng` menghasilkan angka 0 <= x < 1. Bawaan: math.random.
function WeightedRandom.pick<T>(entries: { Entry<T> }, rng: (() -> number)?): T
	local roll: () -> number = rng or function()
		return math.random()
	end
	local total = 0
	for _, entry in entries do
		total += entry.weight
	end
	assert(total > 0, "WeightedRandom.pick: total bobot harus > 0")

	local target = roll() * total
	local running = 0
	for _, entry in entries do
		running += entry.weight
		if target < running then
			return entry.item
		end
	end
	return entries[#entries].item -- cadangan untuk pembulatan
end

return WeightedRandom
