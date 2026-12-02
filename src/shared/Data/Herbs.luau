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

-- Visual tanaman (M15): tiga tahap tumbuh (tunas, muda, dewasa) dari bentuk primitif. Ambang kemajuan
-- (GardenMath.progress 0..1) yang memisahkan tahap; batas inklusif: progress >= ambang masuk tahap berikutnya.
Herbs.StageThresholds = { 0.34, 0.67 }

export type VisualPart = {
	shape: string, -- "Block" | "Ball" | "Cylinder"
	size: { number }, -- x, y, z pada skala 1 (dikali Sizes.scale)
	offset: { number }, -- relatif pusat dasar petak (y ke atas)
	color: string, -- "main" | "leaf"
}
export type Visual = {
	main: { number }, -- RGB warna utama (bunga/buah/batang)
	leaf: { number }, -- RGB daun
	form: string, -- kunci Herbs.Forms
}

-- Bentuk bersama per "form"; tiap form punya tepat 3 tahap, tiap tahap >= 1 bagian.
Herbs.Forms = {
	-- Rumpun daun rendah (moonleaf, dewgrass).
	tuft = {
		{ { shape = "Ball", size = { 0.5, 0.5, 0.5 }, offset = { 0, 0.25, 0 }, color = "leaf" } },
		{
			{ shape = "Ball", size = { 1.1, 0.8, 1.1 }, offset = { 0, 0.4, 0 }, color = "leaf" },
			{ shape = "Ball", size = { 0.5, 0.5, 0.5 }, offset = { 0, 0.9, 0 }, color = "main" },
		},
		{
			{ shape = "Ball", size = { 1.6, 1, 1.6 }, offset = { 0, 0.5, 0 }, color = "leaf" },
			{ shape = "Ball", size = { 0.7, 0.7, 0.7 }, offset = { 0, 1.3, 0 }, color = "main" },
			{ shape = "Ball", size = { 0.4, 0.4, 0.4 }, offset = { 0.5, 1, 0.3 }, color = "main" },
		},
	},
	-- Batang tegak (jade_bamboo, thunder_ginseng).
	stalk = {
		{
			{
				shape = "Cylinder",
				size = { 0.6, 0.25, 0.25 },
				offset = { 0, 0.3, 0 },
				color = "leaf",
			},
		},
		{
			{
				shape = "Cylinder",
				size = { 1.6, 0.3, 0.3 },
				offset = { 0, 0.8, 0 },
				color = "main",
			},
			{ shape = "Block", size = { 0.8, 0.1, 0.3 }, offset = { 0.4, 1.2, 0 }, color = "leaf" },
		},
		{
			{
				shape = "Cylinder",
				size = { 2.6, 0.35, 0.35 },
				offset = { 0, 1.3, 0 },
				color = "main",
			},
			{ shape = "Block", size = { 1, 0.1, 0.35 }, offset = { 0.5, 1.6, 0 }, color = "leaf" },
			{
				shape = "Block",
				size = { 1, 0.1, 0.35 },
				offset = { -0.5, 2.1, 0.1 },
				color = "leaf",
			},
		},
	},
	-- Semak berakar/menjalar (ember_root, blood_vine).
	bush = {
		{ { shape = "Block", size = { 0.5, 0.4, 0.5 }, offset = { 0, 0.2, 0 }, color = "leaf" } },
		{
			{ shape = "Block", size = { 1.2, 0.8, 1.2 }, offset = { 0, 0.4, 0 }, color = "leaf" },
			{
				shape = "Cylinder",
				size = { 0.9, 0.2, 0.2 },
				offset = { 0.4, 0.3, 0.4 },
				color = "main",
			},
		},
		{
			{ shape = "Block", size = { 1.8, 1.1, 1.8 }, offset = { 0, 0.55, 0 }, color = "leaf" },
			{
				shape = "Cylinder",
				size = { 1.4, 0.25, 0.25 },
				offset = { 0.6, 0.4, 0.6 },
				color = "main",
			},
			{
				shape = "Cylinder",
				size = { 1.4, 0.25, 0.25 },
				offset = { -0.6, 0.4, -0.5 },
				color = "main",
			},
			{ shape = "Ball", size = { 0.5, 0.5, 0.5 }, offset = { 0, 1.3, 0 }, color = "main" },
		},
	},
	-- Bunga di atas tangkai (frost_lotus, azure_orchid, phoenix_blossom).
	flower = {
		{
			{
				shape = "Cylinder",
				size = { 0.5, 0.15, 0.15 },
				offset = { 0, 0.25, 0 },
				color = "leaf",
			},
		},
		{
			{
				shape = "Cylinder",
				size = { 1.2, 0.18, 0.18 },
				offset = { 0, 0.6, 0 },
				color = "leaf",
			},
			{ shape = "Ball", size = { 0.5, 0.5, 0.5 }, offset = { 0, 1.3, 0 }, color = "main" },
		},
		{
			{
				shape = "Cylinder",
				size = { 1.8, 0.2, 0.2 },
				offset = { 0, 0.9, 0 },
				color = "leaf",
			},
			{ shape = "Ball", size = { 1.1, 0.6, 1.1 }, offset = { 0, 1.9, 0 }, color = "main" },
			{ shape = "Ball", size = { 0.4, 0.4, 0.4 }, offset = { 0, 2.2, 0 }, color = "leaf" },
			{
				shape = "Block",
				size = { 0.9, 0.08, 0.4 },
				offset = { 0.4, 0.5, 0 },
				color = "leaf",
			},
		},
	},
	-- Jamur/lingzhi dan buah di tangkai pendek (golden_lingzhi, star_fruit, void_peach).
	cap = {
		{
			{
				shape = "Cylinder",
				size = { 0.4, 0.3, 0.3 },
				offset = { 0, 0.2, 0 },
				color = "leaf",
			},
		},
		{
			{
				shape = "Cylinder",
				size = { 0.9, 0.35, 0.35 },
				offset = { 0, 0.45, 0 },
				color = "leaf",
			},
			{ shape = "Ball", size = { 0.9, 0.5, 0.9 }, offset = { 0, 1, 0 }, color = "main" },
		},
		{
			{
				shape = "Cylinder",
				size = { 1.3, 0.4, 0.4 },
				offset = { 0, 0.65, 0 },
				color = "leaf",
			},
			{ shape = "Ball", size = { 1.6, 0.7, 1.6 }, offset = { 0, 1.5, 0 }, color = "main" },
			{
				shape = "Ball",
				size = { 0.6, 0.6, 0.6 },
				offset = { 0.6, 0.8, 0.4 },
				color = "main",
			},
		},
	},
} :: { [string]: { { VisualPart } } }

-- Visual per herbal (kunci = id). Warna dari kelangkaan tidak dipakai lagi untuk tanaman: tiap herbal punya rupa sendiri.
Herbs.Visuals = {
	moonleaf = { main = { 220, 230, 255 }, leaf = { 120, 190, 120 }, form = "tuft" },
	dewgrass = { main = { 150, 220, 255 }, leaf = { 100, 200, 110 }, form = "tuft" },
	jade_bamboo = { main = { 90, 190, 120 }, leaf = { 60, 150, 80 }, form = "stalk" },
	ember_root = { main = { 240, 110, 50 }, leaf = { 130, 90, 50 }, form = "bush" },
	frost_lotus = { main = { 190, 230, 255 }, leaf = { 90, 160, 170 }, form = "flower" },
	thunder_ginseng = { main = { 250, 230, 120 }, leaf = { 110, 140, 90 }, form = "stalk" },
	azure_orchid = { main = { 80, 140, 255 }, leaf = { 70, 150, 110 }, form = "flower" },
	blood_vine = { main = { 190, 40, 60 }, leaf = { 90, 60, 70 }, form = "bush" },
	golden_lingzhi = { main = { 240, 190, 60 }, leaf = { 150, 120, 70 }, form = "cap" },
	star_fruit = { main = { 255, 220, 100 }, leaf = { 90, 170, 100 }, form = "cap" },
	phoenix_blossom = { main = { 255, 120, 60 }, leaf = { 200, 90, 50 }, form = "flower" },
	void_peach = { main = { 150, 80, 200 }, leaf = { 60, 40, 90 }, form = "cap" },
} :: { [string]: Visual }

function Herbs.visual(herbId: string): Visual
	local visual = Herbs.Visuals[herbId]
	assert(visual, `Herbs.visual: herbal '{herbId}' tidak punya visual`)
	return visual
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
