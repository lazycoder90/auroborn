--!strict
-- Ukuran acak untuk herbal dan telur. Makin besar makin jarang, makin bernilai.

local Sizes = {}

export type Size = {
	id: number,
	key: string,
	name: string,
	weight: number, -- peluang relatif (jumlah 100)
	valueMult: number, -- pengali harga jual dan Qi pil
	scale: number, -- skala model
	timeMult: number, -- pengali durasi tumbuh / tetas
	beastQiMult: number, -- pengali Qi/detik binatang yang menetas dari telur ukuran ini
}

Sizes.List = {
	{
		id = 1,
		key = "runt",
		name = "Runt",
		weight = 40,
		valueMult = 0.6,
		scale = 0.7,
		timeMult = 0.8,
		beastQiMult = 0.7,
	},
	{
		id = 2,
		key = "small",
		name = "Small",
		weight = 30,
		valueMult = 0.85,
		scale = 0.85,
		timeMult = 0.9,
		beastQiMult = 0.9,
	},
	{
		id = 3,
		key = "normal",
		name = "Normal",
		weight = 18,
		valueMult = 1,
		scale = 1,
		timeMult = 1,
		beastQiMult = 1,
	},
	{
		id = 4,
		key = "large",
		name = "Large",
		weight = 8,
		valueMult = 1.5,
		scale = 1.3,
		timeMult = 1.3,
		beastQiMult = 1.6,
	},
	{
		id = 5,
		key = "huge",
		name = "Huge",
		weight = 3.5,
		valueMult = 2.5,
		scale = 1.7,
		timeMult = 1.7,
		beastQiMult = 2.8,
	},
	{
		id = 6,
		key = "giant",
		name = "Giant",
		weight = 0.5,
		valueMult = 5,
		scale = 2.4,
		timeMult = 2.5,
		beastQiMult = 6,
	},
} :: { Size }

function Sizes.get(id: number): Size
	local size = Sizes.List[id]
	assert(size, `Sizes.get: ukuran {id} tidak ada`)
	return size
end

-- Daftar berbobot untuk WeightedRandom.pick. `luckBoost` (>= 1) menggeser bobot ke ukuran besar.
function Sizes.weightedEntries(luckBoost: number?): { { item: number, weight: number } }
	local boost = luckBoost or 1
	local entries = {}
	for _, size in Sizes.List do
		local w = size.weight
		if size.id >= 4 then
			w *= boost
		end
		table.insert(entries, { item = size.id, weight = w })
	end
	return entries
end

return Sizes
