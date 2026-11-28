--!strict
-- 12 herbal roh, 2 per kelangkaan. Angka masih awal dan akan diseimbangkan di M11.
-- Harga dalam Spirit Stone. `pillQi` = Qi yang dihasilkan bila diracik di tungku (ukuran Normal).

local Herbs = {}

export type Herb = {
	id: string,
	name: string,
	rarity: number, -- id di Rarities
	seedPrice: number,
	growSeconds: number,
	sellValue: number, -- harga jual ukuran Normal tanpa mutasi
	pillQi: number,
}

Herbs.List = {
	{
		id = "moonleaf",
		name = "Moonleaf",
		rarity = 1,
		seedPrice = 10,
		growSeconds = 45,
		sellValue = 16,
		pillQi = 20,
	},
	{
		id = "dewgrass",
		name = "Dewgrass",
		rarity = 1,
		seedPrice = 15,
		growSeconds = 60,
		sellValue = 24,
		pillQi = 30,
	},
	{
		id = "jade_bamboo",
		name = "Jade Bamboo",
		rarity = 2,
		seedPrice = 60,
		growSeconds = 180,
		sellValue = 100,
		pillQi = 130,
	},
	{
		id = "ember_root",
		name = "Ember Root",
		rarity = 2,
		seedPrice = 90,
		growSeconds = 240,
		sellValue = 145,
		pillQi = 200,
	},
	{
		id = "frost_lotus",
		name = "Frost Lotus",
		rarity = 3,
		seedPrice = 400,
		growSeconds = 600,
		sellValue = 650,
		pillQi = 900,
	},
	{
		id = "thunder_ginseng",
		name = "Thunder Ginseng",
		rarity = 3,
		seedPrice = 600,
		growSeconds = 900,
		sellValue = 960,
		pillQi = 1400,
	},
	{
		id = "azure_orchid",
		name = "Azure Orchid",
		rarity = 4,
		seedPrice = 2500,
		growSeconds = 1800,
		sellValue = 4000,
		pillQi = 5500,
	},
	{
		id = "blood_vine",
		name = "Blood Vine",
		rarity = 4,
		seedPrice = 4000,
		growSeconds = 2700,
		sellValue = 6400,
		pillQi = 9000,
	},
	{
		id = "golden_lingzhi",
		name = "Golden Lingzhi",
		rarity = 5,
		seedPrice = 20000,
		growSeconds = 5400,
		sellValue = 32000,
		pillQi = 48000,
	},
	{
		id = "star_fruit",
		name = "Star Fruit",
		rarity = 5,
		seedPrice = 32000,
		growSeconds = 8100,
		sellValue = 52000,
		pillQi = 80000,
	},
	{
		id = "phoenix_blossom",
		name = "Phoenix Blossom",
		rarity = 6,
		seedPrice = 150000,
		growSeconds = 21600,
		sellValue = 260000,
		pillQi = 400000,
	},
	{
		id = "void_peach",
		name = "Void Peach",
		rarity = 6,
		seedPrice = 250000,
		growSeconds = 32400,
		sellValue = 430000,
		pillQi = 650000,
	},
} :: { Herb }

Herbs.ById = {} :: { [string]: Herb }
for _, herb in Herbs.List do
	Herbs.ById[herb.id] = herb
end

function Herbs.get(id: string): Herb
	local herb = Herbs.ById[id]
	assert(herb, `Herbs.get: herbal '{id}' tidak ada`)
	return herb
end

function Herbs.byRarity(rarityId: number): { Herb }
	local result = {}
	for _, herb in Herbs.List do
		if herb.rarity == rarityId then
			table.insert(result, herb)
		end
	end
	return result
end

return Herbs
