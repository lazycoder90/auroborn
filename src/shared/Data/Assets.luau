--!strict
-- Slot tekstur partikel dan ikon UI buatan sendiri (M23). Sumber gambar: `tools/textures/gen.py`
-- (keluaran di assets/textures/<file>). `id` kosong = belum diunggah ke Roblox: tekstur memakai `fallback`
-- (bawaan Roblox, atau "" bila tidak ada padanannya) dan ikon digantikan teks oleh UI.
-- Semua slot diunggah 2026-12-08. Gambar baru: unggah, lalu isi `id` dengan "rbxassetid://<angka>".

local Assets = {}

export type Texture = { file: string, id: string, fallback: string }
export type Icon = { file: string, id: string }

local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"

Assets.Textures = {
	soft_dot = {
		file = "particles/soft_dot.png",
		id = "rbxassetid://77285865337579",
		fallback = SPARKLE,
	},
	spark = {
		file = "particles/spark.png",
		id = "rbxassetid://126205325440435",
		fallback = SPARKLE,
	},
	star = { file = "particles/star.png", id = "rbxassetid://105671246905440", fallback = SPARKLE },
	mist = { file = "particles/mist.png", id = "rbxassetid://95368589464319", fallback = SMOKE },
	flame_flip = {
		file = "particles/flame_flip.png",
		id = "rbxassetid://114379891705581",
		fallback = FIRE,
	}, -- flipbook 4x4
	ring = { file = "particles/ring.png", id = "rbxassetid://120646474923978", fallback = "" },
	ring_thin = {
		file = "particles/ring_thin.png",
		id = "rbxassetid://130932829836337",
		fallback = "",
	},
	petal = { file = "particles/petal.png", id = "rbxassetid://119851801545908", fallback = "" },
	feather = { file = "particles/feather.png", id = "rbxassetid://74939002795535", fallback = "" },
	bolt = { file = "particles/bolt.png", id = "rbxassetid://117767859736070", fallback = "" },
	beam = { file = "particles/beam.png", id = "rbxassetid://110769179673764", fallback = "" },
	chevron = { file = "particles/chevron.png", id = "rbxassetid://78160266528622", fallback = "" }, -- panah petunjuk tutorial
	crack = { file = "particles/crack.png", id = "rbxassetid://86605498949325", fallback = "" },
	rune_ring = {
		file = "particles/rune_ring.png",
		id = "rbxassetid://76651260081327",
		fallback = "",
	},
	rune_core = {
		file = "particles/rune_core.png",
		id = "rbxassetid://138878822698508",
		fallback = "",
	},
	lotus = { file = "particles/lotus.png", id = "rbxassetid://91127119981905", fallback = "" },
	sword = { file = "particles/sword.png", id = "rbxassetid://74276407047343", fallback = "" },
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

-- Id ikon yang sudah diunggah (2026-12-08, akun pemilik), per nama.
local ICON_IDS: { [string]: string } = {
	bag = "rbxassetid://74827667228997",
	quests = "rbxassetid://89322000104495",
	store = "rbxassetid://138432285389752",
	ranking = "rbxassetid://101522206809436",
	realm = "rbxassetid://123751626210535",
	season = "rbxassetid://109753087266517",
	elder = "rbxassetid://127282680172552",
	train = "rbxassetid://86285387218030",
	album = "rbxassetid://75484097490950",
	settings = "rbxassetid://122246115039747",
	stone = "rbxassetid://75493473652202",
	token = "rbxassetid://79722758862581",
	merit = "rbxassetid://132516365151771",
	meditate = "rbxassetid://125235673125734",
	fly = "rbxassetid://92026844270221",
	harvest = "rbxassetid://72342084852399",
	qi = "rbxassetid://127017139182936",
	lock = "rbxassetid://87877698767972",
	check = "rbxassetid://94685694266620",
	close = "rbxassetid://95490068065970",
	plus = "rbxassetid://121504773553803",
	clock = "rbxassetid://106316392501684",
	gift = "rbxassetid://117206057375290",
	egg = "rbxassetid://82192125020958",
	furnace = "rbxassetid://107831954683130",
	tier_1 = "rbxassetid://94767369873168",
	tier_2 = "rbxassetid://96958214083495",
	tier_3 = "rbxassetid://75760582184724",
	tier_4 = "rbxassetid://80027730891444",
	tier_5 = "rbxassetid://77969648101510",
	tier_6 = "rbxassetid://86865681780561",
	tier_7 = "rbxassetid://96909218653440",
	tier_8 = "rbxassetid://108802742243579",
}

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
