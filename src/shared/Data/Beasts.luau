--!strict
-- 4 binatang roh saat rilis. Model yang sama dipakai untuk induk penjaga (besar) dan peliharaan (kecil).
-- Qi/detik akhir = baseQiPerSecond x Rarities.beastQiMult x Sizes.beastQiMult.

local Beasts = {}

-- Visual (M15, diperkaya M16): primitif per bagian pada skala 1 (penjaga x GuardianScale; pendamping
-- x CompanionScale x Sizes.scale). Dirakit oleh `BeastRig` (server + klien), digerakkan `BeastAnimator` (klien).
--  shape : "Block" | "Ball" | "Cylinder" (sumbu silinder = X; pakai rot untuk menegakkannya)
--  offset: pusat bagian relatif pusat tubuh (x kanan, y atas, z depan NEGATIF, seperti CFrame.LookVector)
--  rot   : orientasi diam dalam derajat (x, y, z); nil = tanpa putaran
--  color : "body" | "accent" | "dark" (body digelapkan) | "eye" (warna mata, Neon)
--  role  : sendi animasi: "leg" (ayun di pangkal atas), "wing" (kepak di pangkal dekat tubuh),
--          "tail" (goyang di pangkal depan), "head" (angguk di pangkal leher); nil = diam
--  phase : geser fase 0..1 (kaki kiri/kanan berlawanan: 0 dan 0.5)
-- Aturan (dijaga tes): nama unik per binatang, ada "Body", tail/head/leg/wing berbentuk Block atau Ball
-- (panjang ekor = size z, tinggi kaki = size y, lebar sayap = size x), tiap binatang punya >= 1 leg atau wing.
export type VisualPart = {
	name: string,
	shape: string,
	size: { number },
	offset: { number },
	rot: { number }?,
	color: string,
	role: string?,
	phase: number?,
}
export type Visual = {
	body: { number }, -- RGB
	accent: { number }, -- RGB; Neon + cahaya pada kelangkaan >= GlowRarity
	eye: { number }, -- RGB mata (Neon)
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
Beasts.GuardianScale = 1.6 -- induk penjaga sarang (M16): lebih besar dari skala 1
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
			eye = { 40, 30, 30 },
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
					role = "head",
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
				{
					name = "Wattle",
					shape = "Ball",
					size = { 0.35, 0.5, 0.35 },
					offset = { 0, 0.7, -1.5 },
					color = "accent",
				},
				{
					name = "EyeL",
					shape = "Ball",
					size = { 0.25, 0.25, 0.25 },
					offset = { -0.4, 1.35, -1.5 },
					color = "eye",
				},
				{
					name = "EyeR",
					shape = "Ball",
					size = { 0.25, 0.25, 0.25 },
					offset = { 0.4, 1.35, -1.5 },
					color = "eye",
				},
				{
					name = "WingL",
					shape = "Block",
					size = { 0.3, 1.0, 1.4 },
					offset = { -1.15, 0.1, 0 },
					color = "body",
					role = "wing",
				},
				{
					name = "WingR",
					shape = "Block",
					size = { 0.3, 1.0, 1.4 },
					offset = { 1.15, 0.1, 0 },
					color = "body",
					role = "wing",
				},
				{
					name = "LegL",
					shape = "Block",
					size = { 0.3, 1.1, 0.3 },
					offset = { -0.45, -1.35, 0 },
					color = "accent",
					role = "leg",
					phase = 0,
				},
				{
					name = "LegR",
					shape = "Block",
					size = { 0.3, 1.1, 0.3 },
					offset = { 0.45, -1.35, 0 },
					color = "accent",
					role = "leg",
					phase = 0.5,
				},
				{
					name = "Tail",
					shape = "Block",
					size = { 0.6, 0.8, 0.6 },
					offset = { 0, 0.6, 1.2 },
					rot = { -35, 0, 0 },
					color = "dark",
					role = "tail",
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
			eye = { 120, 220, 255 },
			parts = {
				{
					name = "Body",
					shape = "Block",
					size = { 1.6, 1.4, 3.2 },
					offset = { 0, 0, 0 },
					color = "body",
				},
				{
					name = "Chest",
					shape = "Block",
					size = { 1.3, 1.0, 1.2 },
					offset = { 0, -0.35, -1.2 },
					color = "dark",
				},
				{
					name = "Head",
					shape = "Block",
					size = { 1.3, 1.2, 1.5 },
					offset = { 0, 0.9, -2 },
					color = "body",
					role = "head",
				},
				{
					name = "Snout",
					shape = "Block",
					size = { 0.7, 0.6, 0.8 },
					offset = { 0, 0.65, -3.0 },
					color = "dark",
				},
				{
					name = "Nose",
					shape = "Ball",
					size = { 0.3, 0.3, 0.3 },
					offset = { 0, 0.8, -3.4 },
					color = "eye",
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
					name = "EyeL",
					shape = "Ball",
					size = { 0.25, 0.25, 0.25 },
					offset = { -0.35, 1.15, -2.76 },
					color = "eye",
				},
				{
					name = "EyeR",
					shape = "Ball",
					size = { 0.25, 0.25, 0.25 },
					offset = { 0.35, 1.15, -2.76 },
					color = "eye",
				},
				{
					name = "LegFL",
					shape = "Block",
					size = { 0.45, 1.6, 0.5 },
					offset = { -0.55, -1.3, -1.1 },
					color = "body",
					role = "leg",
					phase = 0,
				},
				{
					name = "LegFR",
					shape = "Block",
					size = { 0.45, 1.6, 0.5 },
					offset = { 0.55, -1.3, -1.1 },
					color = "body",
					role = "leg",
					phase = 0.5,
				},
				{
					name = "LegBL",
					shape = "Block",
					size = { 0.45, 1.6, 0.5 },
					offset = { -0.55, -1.3, 1.1 },
					color = "body",
					role = "leg",
					phase = 0.5,
				},
				{
					name = "LegBR",
					shape = "Block",
					size = { 0.45, 1.6, 0.5 },
					offset = { 0.55, -1.3, 1.1 },
					color = "body",
					role = "leg",
					phase = 0,
				},
				{
					name = "Tail",
					shape = "Block",
					size = { 0.4, 0.4, 1.6 },
					offset = { 0, 0.6, 2.3 },
					rot = { 20, 0, 0 },
					color = "accent",
					role = "tail",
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
			eye = { 30, 30, 40 },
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
					shape = "Block",
					size = { 0.35, 2.2, 0.35 },
					offset = { 0, 1.2, -1.2 },
					rot = { -20, 0, 0 },
					color = "body",
				},
				{
					name = "Head",
					shape = "Ball",
					size = { 0.8, 0.8, 0.8 },
					offset = { 0, 2.3, -1.6 },
					color = "body",
					role = "head",
				},
				{
					name = "Crest",
					shape = "Ball",
					size = { 0.4, 0.4, 0.4 },
					offset = { 0, 2.65, -1.4 },
					color = "accent",
				},
				{
					name = "Beak",
					shape = "Block",
					size = { 0.2, 0.2, 1.0 },
					offset = { 0, 2.25, -2.4 },
					color = "accent",
				},
				{
					name = "EyeL",
					shape = "Ball",
					size = { 0.18, 0.18, 0.18 },
					offset = { -0.28, 2.4, -1.85 },
					color = "eye",
				},
				{
					name = "EyeR",
					shape = "Ball",
					size = { 0.18, 0.18, 0.18 },
					offset = { 0.28, 2.4, -1.85 },
					color = "eye",
				},
				{
					name = "WingL",
					shape = "Block",
					size = { 2.4, 0.15, 1.4 },
					offset = { -1.9, 0.4, 0 },
					color = "body",
					role = "wing",
				},
				{
					name = "WingR",
					shape = "Block",
					size = { 2.4, 0.15, 1.4 },
					offset = { 1.9, 0.4, 0 },
					color = "body",
					role = "wing",
				},
				{
					name = "WingTipL",
					shape = "Block",
					size = { 0.6, 0.12, 1.2 },
					offset = { -3.3, 0.4, 0 },
					color = "dark",
				},
				{
					name = "WingTipR",
					shape = "Block",
					size = { 0.6, 0.12, 1.2 },
					offset = { 3.3, 0.4, 0 },
					color = "dark",
				},
				{
					name = "LegL",
					shape = "Block",
					size = { 0.2, 1.8, 0.2 },
					offset = { -0.4, -1.6, 0.2 },
					color = "dark",
					role = "leg",
					phase = 0,
				},
				{
					name = "LegR",
					shape = "Block",
					size = { 0.2, 1.8, 0.2 },
					offset = { 0.4, -1.6, 0.2 },
					color = "dark",
					role = "leg",
					phase = 0.5,
				},
				{
					name = "Tail",
					shape = "Block",
					size = { 0.8, 0.2, 1.0 },
					offset = { 0, 0.3, 1.6 },
					rot = { 15, 0, 0 },
					color = "accent",
					role = "tail",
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
			eye = { 255, 220, 120 },
			parts = {
				{
					name = "Body",
					shape = "Block",
					size = { 1.8, 1.5, 3.8 },
					offset = { 0, 0, 0 },
					color = "body",
				},
				{
					name = "Belly",
					shape = "Block",
					size = { 1.5, 0.5, 3.4 },
					offset = { 0, -0.6, 0 },
					color = "accent",
				},
				{
					name = "Spine1",
					shape = "Block",
					size = { 0.3, 0.6, 0.4 },
					offset = { 0, 1.0, -0.9 },
					color = "accent",
				},
				{
					name = "Spine2",
					shape = "Block",
					size = { 0.3, 0.7, 0.4 },
					offset = { 0, 1.05, 0.1 },
					color = "accent",
				},
				{
					name = "Spine3",
					shape = "Block",
					size = { 0.3, 0.6, 0.4 },
					offset = { 0, 1.0, 1.1 },
					color = "accent",
				},
				{
					name = "Head",
					shape = "Block",
					size = { 1.3, 1.1, 1.8 },
					offset = { 0, 0.9, -2.6 },
					color = "body",
					role = "head",
				},
				{
					name = "Snout",
					shape = "Block",
					size = { 0.9, 0.6, 1.0 },
					offset = { 0, 0.65, -3.9 },
					color = "dark",
				},
				{
					name = "HornL",
					shape = "Block",
					size = { 0.25, 0.9, 0.25 },
					offset = { -0.4, 1.7, -2.3 },
					rot = { -25, 0, 0 },
					color = "accent",
				},
				{
					name = "HornR",
					shape = "Block",
					size = { 0.25, 0.9, 0.25 },
					offset = { 0.4, 1.7, -2.3 },
					rot = { -25, 0, 0 },
					color = "accent",
				},
				{
					name = "EyeL",
					shape = "Ball",
					size = { 0.3, 0.3, 0.3 },
					offset = { -0.45, 1.1, -3.4 },
					color = "eye",
				},
				{
					name = "EyeR",
					shape = "Ball",
					size = { 0.3, 0.3, 0.3 },
					offset = { 0.45, 1.1, -3.4 },
					color = "eye",
				},
				{
					name = "WingL",
					shape = "Block",
					size = { 2.8, 0.15, 2.0 },
					offset = { -2.3, 0.9, 0 },
					color = "accent",
					role = "wing",
				},
				{
					name = "WingR",
					shape = "Block",
					size = { 2.8, 0.15, 2.0 },
					offset = { 2.3, 0.9, 0 },
					color = "accent",
					role = "wing",
				},
				{
					name = "LegFL",
					shape = "Block",
					size = { 0.55, 1.5, 0.6 },
					offset = { -0.7, -1.3, -1.2 },
					color = "body",
					role = "leg",
					phase = 0,
				},
				{
					name = "LegFR",
					shape = "Block",
					size = { 0.55, 1.5, 0.6 },
					offset = { 0.7, -1.3, -1.2 },
					color = "body",
					role = "leg",
					phase = 0.5,
				},
				{
					name = "LegBL",
					shape = "Block",
					size = { 0.55, 1.5, 0.6 },
					offset = { -0.7, -1.3, 1.2 },
					color = "body",
					role = "leg",
					phase = 0.5,
				},
				{
					name = "LegBR",
					shape = "Block",
					size = { 0.55, 1.5, 0.6 },
					offset = { 0.7, -1.3, 1.2 },
					color = "body",
					role = "leg",
					phase = 0,
				},
				{
					name = "Tail1",
					shape = "Block",
					size = { 0.7, 0.7, 1.8 },
					offset = { 0, 0.2, 2.8 },
					color = "body",
					role = "tail",
				},
				{
					name = "Tail2",
					shape = "Block",
					size = { 0.45, 0.45, 1.6 },
					offset = { 0, 0.3, 4.4 },
					color = "accent",
					role = "tail",
					phase = 0.15,
				},
				{
					name = "TailTip",
					shape = "Block",
					size = { 0.5, 0.6, 0.6 },
					offset = { 0, 0.4, 5.5 },
					color = "accent",
					role = "tail",
					phase = 0.3,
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
