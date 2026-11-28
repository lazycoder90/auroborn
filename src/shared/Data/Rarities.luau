--!strict
-- Enam kelangkaan, dipakai bersama oleh bibit, telur, dan binatang roh.

local Rarities = {}

export type Rarity = {
	id: number,
	key: string,
	name: string,
	color: string, -- hex, dikonversi di sisi klien
	shopWeight: number, -- bobot muncul di stok toko
	beastQiMult: number, -- pengali Qi/detik binatang dari telur kelangkaan ini
}

-- Urutan = id. Harga bibit sudah mencerminkan kelangkaan di Herbs.
Rarities.List = {
	{
		id = 1,
		key = "common",
		name = "Common",
		color = "#B8B8B8",
		shopWeight = 600,
		beastQiMult = 1,
	},
	{
		id = 2,
		key = "uncommon",
		name = "Uncommon",
		color = "#5FD068",
		shopWeight = 250,
		beastQiMult = 1.5,
	},
	{ id = 3, key = "rare", name = "Rare", color = "#4C9BFF", shopWeight = 100, beastQiMult = 2.5 },
	{ id = 4, key = "epic", name = "Epic", color = "#B15CFF", shopWeight = 35, beastQiMult = 4 },
	{
		id = 5,
		key = "legendary",
		name = "Legendary",
		color = "#FFB02E",
		shopWeight = 12,
		beastQiMult = 7,
	},
	{
		id = 6,
		key = "mythic",
		name = "Mythic",
		color = "#FF4E6A",
		shopWeight = 3,
		beastQiMult = 12,
	},
} :: { Rarity }

function Rarities.get(id: number): Rarity
	local rarity = Rarities.List[id]
	assert(rarity, `Rarities.get: kelangkaan {id} tidak ada`)
	return rarity
end

return Rarities
