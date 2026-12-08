--!strict
-- Slot tekstur partikel dan ikon UI buatan sendiri (M23). Sumber gambar: `tools/textures/gen.py`
-- (keluaran di assets/textures/<file>). `id` kosong = belum diunggah ke Roblox: tekstur memakai `fallback`
-- (bawaan Roblox, atau "" bila tidak ada padanannya) dan ikon digantikan teks oleh UI.
-- Isi `id` dengan "rbxassetid://<angka>" setelah pemilik mengunggah; kode lain tidak perlu berubah.

local Assets = {}

export type Texture = { file: string, id: string, fallback: string }
export type Icon = { file: string, id: string }

local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"

Assets.Textures = {
	soft_dot = { file = "particles/soft_dot.png", id = "", fallback = SPARKLE },
	spark = { file = "particles/spark.png", id = "", fallback = SPARKLE },
	star = { file = "particles/star.png", id = "", fallback = SPARKLE },
	mist = { file = "particles/mist.png", id = "", fallback = SMOKE },
	flame_flip = { file = "particles/flame_flip.png", id = "", fallback = FIRE }, -- flipbook 4x4
	ring = { file = "particles/ring.png", id = "", fallback = "" },
	ring_thin = { file = "particles/ring_thin.png", id = "", fallback = "" },
	petal = { file = "particles/petal.png", id = "", fallback = "" },
	feather = { file = "particles/feather.png", id = "", fallback = "" },
	bolt = { file = "particles/bolt.png", id = "", fallback = "" },
	beam = { file = "particles/beam.png", id = "", fallback = "" },
	crack = { file = "particles/crack.png", id = "", fallback = "" },
	rune_ring = { file = "particles/rune_ring.png", id = "", fallback = "" },
	rune_core = { file = "particles/rune_core.png", id = "", fallback = "" },
	lotus = { file = "particles/lotus.png", id = "", fallback = "" },
	sword = { file = "particles/sword.png", id = "", fallback = "" },
} :: { [string]: Texture }

local ICON_NAMES = {
	"bag",
	"quests",
	"store",
	"ranking",
	"realm",
	"season",
	"elder",
	"train",
	"album",
	"settings",
	"stone",
	"token",
	"merit",
	"meditate",
	"fly",
	"harvest",
	"qi",
	"lock",
	"check",
	"close",
	"plus",
	"clock",
	"gift",
	"egg",
	"furnace",
	"tier_1",
	"tier_2",
	"tier_3",
	"tier_4",
	"tier_5",
	"tier_6",
	"tier_7",
	"tier_8",
}

-- Id ikon yang sudah diunggah, per nama. Kosong sampai unggahan disetujui pemilik.
local ICON_IDS: { [string]: string } = {}

Assets.Icons = {} :: { [string]: Icon }
for _, name in ICON_NAMES do
	Assets.Icons[name] = { file = `icons/{name}.png`, id = ICON_IDS[name] or "" }
end

-- Tekstur untuk ParticleEmitter/Beam/Trail/Decal. "" = tidak ada gambar: pemanggil melewati efeknya.
function Assets.texture(name: string): string
	local slot = Assets.Textures[name]
	assert(slot, `[Assets] tekstur '{name}' tidak dikenal`)
	return if slot.id ~= "" then slot.id else slot.fallback
end

-- Ikon UI; "" = belum diunggah, UI menampilkan teks pengganti.
function Assets.icon(name: string): string
	local slot = Assets.Icons[name]
	assert(slot, `[Assets] ikon '{name}' tidak dikenal`)
	return slot.id
end

return Assets
