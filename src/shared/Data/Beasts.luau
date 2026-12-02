--!strict
-- 4 binatang roh saat rilis. Model yang sama dipakai untuk induk penjaga (besar) dan peliharaan (kecil).
-- Qi/detik akhir = baseQiPerSecond x Rarities.beastQiMult x Sizes.beastQiMult.

local Beasts = {}

-- Visual pendamping (M15): primitif per bagian, ukuran pada skala 1 (dikali CompanionScale x Sizes.scale).
-- shape: "Block" | "Ball" | "Cylinder"; offset relatif pusat tubuh; color "body" / "accent" = warna binatang.
export type VisualPart = {
	name: string,
	shape: string,
	size: { number },
	offset: { number },
	color: string,
}
export type Visual = {
	body: { number }, -- RGB
	accent: { number }, -- RGB; Neon + cahaya pada kelangkaan >= GlowRarity
	parts: { VisualPart },
}

export type Beast = {
	id: string,
	name: string,
	unlockTier: number, -- tingkat kultivasi yang membuka sarangnya
	baseQiPerSecond: number,
	baseHatchSeconds: number, -- dikali Sizes.timeMult
	visual: Visual,
}

Beasts.CompanionScale = 0.45 -- pendamping = anak binatang: skala dasar sebelum Sizes.scale
Beasts.GlowRarity = 4 -- mulai kelangkaan ini aksen Neon + PointLight (LOD "full"/"lite"; "none" disembunyikan)
Beasts.FollowOffset = { 2.6, 1.2, 2.2 } -- di belakang-kanan pemilik (x kanan, y atas, z belakang)
Beasts.FollowLerp = 6 -- kecepatan susul (per detik)
Beasts.BobHeight = 0.35 -- ayunan naik-turun (stud)

Beasts.List = {
	{
		id = "spirit_chicken",
		name = "Spirit Chicken",
		unlockTier = 1,
		baseQiPerSecond = 0.06,
		baseHatchSeconds = 120,
		visual = {
			body = { 245, 235, 200 },
			accent = { 230, 80, 60 },
			parts = {
				{
					name = "Body",
					shape = "Ball",
					size = { 2.2, 2.2, 2.2 },
					offset = { 0, 0, 0 },
					color = "body",
				},
				{
					name = "Head",
					shape = "Ball",
					size = { 1.3, 1.3, 1.3 },
					offset = { 0, 1.2, -1 },
					color = "body",
				},
				{
					name = "Comb",
					shape = "Block",
					size = { 0.3, 0.6, 0.8 },
					offset = { 0, 1.95, -1 },
					color = "accent",
				},
				{
					name = "Beak",
					shape = "Block",
					size = { 0.4, 0.3, 0.6 },
					offset = { 0, 1.1, -1.8 },
					color = "accent",
				},
			},
		},
	},
	{
		id = "spirit_wolf",
		name = "Spirit Wolf",
		unlockTier = 3,
		baseQiPerSecond = 0.3,
		baseHatchSeconds = 600,
		visual = {
			body = { 120, 125, 140 },
			accent = { 120, 200, 255 },
			parts = {
				{
					name = "Body",
					shape = "Block",
					size = { 1.6, 1.4, 3.2 },
					offset = { 0, 0, 0 },
					color = "body",
				},
				{
					name = "Head",
					shape = "Block",
					size = { 1.3, 1.2, 1.5 },
					offset = { 0, 0.9, -2 },
					color = "body",
				},
				{
					name = "EarL",
					shape = "Block",
					size = { 0.35, 0.6, 0.3 },
					offset = { -0.4, 1.7, -1.9 },
					color = "accent",
				},
				{
					name = "EarR",
					shape = "Block",
					size = { 0.35, 0.6, 0.3 },
					offset = { 0.4, 1.7, -1.9 },
					color = "accent",
				},
				{
					name = "Tail",
					shape = "Cylinder",
					size = { 1.6, 0.4, 0.4 },
					offset = { 0, 0.6, 2.2 },
					color = "accent",
				},
			},
		},
	},
	{
		id = "spirit_crane",
		name = "Spirit Crane",
		unlockTier = 5,
		baseQiPerSecond = 1.2,
		baseHatchSeconds = 3600,
		visual = {
			body = { 240, 245, 250 },
			accent = { 220, 60, 80 },
			parts = {
				{
					name = "Body",
					shape = "Ball",
					size = { 1.8, 1.6, 2.6 },
					offset = { 0, 0, 0 },
					color = "body",
				},
				{
					name = "Neck",
					shape = "Cylinder",
					size = { 2.2, 0.35, 0.35 },
					offset = { 0, 1.2, -1.2 },
					color = "body",
				},
				{
					name = "Head",
					shape = "Ball",
					size = { 0.8, 0.8, 0.8 },
					offset = { 0, 2.3, -1.6 },
					color = "body",
				},
				{
					name = "Crest",
					shape = "Ball",
					size = { 0.4, 0.4, 0.4 },
					offset = { 0, 2.6, -1.4 },
					color = "accent",
				},
				{
					name = "WingL",
					shape = "Block",
					size = { 2.4, 0.15, 1.4 },
					offset = { -1.6, 0.4, 0 },
					color = "accent",
				},
				{
					name = "WingR",
					shape = "Block",
					size = { 2.4, 0.15, 1.4 },
					offset = { 1.6, 0.4, 0 },
					color = "accent",
				},
			},
		},
	},
	{
		id = "young_dragon",
		name = "Young Dragon",
		unlockTier = 7,
		baseQiPerSecond = 4.4,
		baseHatchSeconds = 21600,
		visual = {
			body = { 70, 140, 110 },
			accent = { 255, 200, 90 },
			parts = {
				{
					name = "Body",
					shape = "Cylinder",
					size = { 3.6, 1.6, 1.6 },
					offset = { 0, 0, 0 },
					color = "body",
				},
				{
					name = "Head",
					shape = "Block",
					size = { 1.3, 1.1, 1.8 },
					offset = { 0, 0.9, -2.4 },
					color = "body",
				},
				{
					name = "HornL",
					shape = "Cylinder",
					size = { 0.9, 0.25, 0.25 },
					offset = { -0.4, 1.6, -2.4 },
					color = "accent",
				},
				{
					name = "HornR",
					shape = "Cylinder",
					size = { 0.9, 0.25, 0.25 },
					offset = { 0.4, 1.6, -2.4 },
					color = "accent",
				},
				{
					name = "WingL",
					shape = "Block",
					size = { 2.6, 0.15, 1.8 },
					offset = { -1.8, 0.8, 0 },
					color = "accent",
				},
				{
					name = "WingR",
					shape = "Block",
					size = { 2.6, 0.15, 1.8 },
					offset = { 1.8, 0.8, 0 },
					color = "accent",
				},
				{
					name = "Tail",
					shape = "Cylinder",
					size = { 2.4, 0.5, 0.5 },
					offset = { 0, 0.2, 2.8 },
					color = "accent",
				},
			},
		},
	},
} :: { Beast }

Beasts.ById = {} :: { [string]: Beast }
for _, beast in Beasts.List do
	Beasts.ById[beast.id] = beast
end

function Beasts.get(id: string): Beast
	local beast = Beasts.ById[id]
	assert(beast, `Beasts.get: binatang '{id}' tidak ada`)
	return beast
end

return Beasts
