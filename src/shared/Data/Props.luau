--!strict
-- Properti dunia dari primitif (M16): kios bibit, lapak jual, tungku pil, altar tetas, patung King pengganti.
-- Gaya Tiongkok (cabang gaya-tiongkok): atap genteng dengan tepi dan sudut terangkat (`chineseRoof`), tiang merah
-- beralas batu; pembangkit `Props.gate` (pailou), `Props.pavilion`, `Props.lantern` dipakai server/World.
-- Dirakit `World.buildProp(def, cframe, parent)`: bagian pertama = bagian utama (nama, atribut Kind, dan
-- prompt tidak berubah dari M15: "ShopKiosk", "SellStand", "Furnace", "Altar"). offset relatif titik tanah
-- properti (x kanan, y atas, z depan negatif); rot derajat; shape "Block" | "Ball" | "Cylinder" | "Wedge"
-- (sumbu silinder = X; rot z 90 menegakkannya). collide default false kecuali bagian utama.

local WorldTheme = require(script.Parent.WorldTheme)

local Props = {}

export type Part = {
	name: string,
	shape: string?,
	size: { number },
	offset: { number },
	rot: { number }?,
	color: { number },
	material: string,
	collide: boolean?,
	transparency: number?,
}
export type Prop = { main: string, parts: { Part } }

local P = WorldTheme.Palette
local IRON = { 58, 56, 62 }
local GOLD = { 235, 185, 60 }
local EMBER = { 255, 110, 40 }
local BRONZE = { 128, 96, 52 }
local RED = P.torii
local ROOF = P.pavilionRoof
local STONE = P.pavilionFloor
local TILE = "ClayRoofTiles"

-- Gaya Tiongkok: tepi atap miring ke atas, ujung sudut terangkat lebih curam.
local EAVE_TILT = 18
local TIP_TILT = 30

-- Pengali ketebalan atap menurut kedalamannya (atap papan pengumuman tipis, atap gazebo tebal).
local function roofScale(depth: number): number
	return math.clamp(depth / 6, 0.6, 2.5)
end

-- Tinggi puncak atap di atas `y` (untuk menaruh mustaka).
local function roofTop(depth: number, compact: boolean?): number
	return roofScale(depth) * (if compact then 0.6 else 1.3)
end

-- Atap Tiongkok dari primitif, berpusat di (x, y, z), lebar di x dan dalam di z: badan + 4 bilah tepi yang miring ke
-- atas + 4 ujung sudut terangkat + bubungan emas. Atap penuh menambah tingkat atas dan 2 hiasan ujung bubungan
-- (13 part); `compact` = 10 part untuk atap kecil.
local function chineseRoof(
	name: string,
	x: number,
	y: number,
	z: number,
	width: number,
	depth: number,
	color: { number },
	compact: boolean?
): { Part }
	local k = roofScale(depth)
	local thick = 0.5 * k
	local eave = math.clamp(depth * 0.16, 0.7, 2.5)
	local tip = eave * 1.3
	local c, s = math.cos(math.rad(EAVE_TILT)), math.sin(math.rad(EAVE_TILT))
	local parts: { Part } = {
		{
			name = name,
			size = { width, thick, depth },
			offset = { x, y, z },
			color = color,
			material = TILE,
		},
	}
	for _, side in { -1, 1 } do
		table.insert(parts, {
			name = name .. (if side < 0 then "EaveN" else "EaveS"),
			size = { width, thick * 0.7, eave },
			offset = { x, y + eave / 2 * s, z + side * (depth / 2 + eave / 2 * c) },
			rot = { -side * EAVE_TILT, 0, 0 },
			color = color,
			material = TILE,
		})
		table.insert(parts, {
			name = name .. (if side < 0 then "EaveW" else "EaveE"),
			size = { eave, thick * 0.7, depth },
			offset = { x + side * (width / 2 + eave / 2 * c), y + eave / 2 * s, z },
			rot = { 0, 0, side * EAVE_TILT },
			color = color,
			material = TILE,
		})
		for _, sz in { -1, 1 } do
			table.insert(parts, {
				name = name .. "Tip" .. (if sz < 0 then "N" else "S") .. (if side < 0
					then "W"
					else "E"),
				size = { tip, thick * 0.7, tip },
				offset = {
					x + side * (width / 2 + tip / 2 * c),
					y + tip * 0.45,
					z + sz * (depth / 2 + tip / 2 * c),
				},
				rot = { -sz * TIP_TILT, 0, side * TIP_TILT },
				color = color,
				material = TILE,
			})
		end
	end
	local ridgeY = y + thick / 2 + 0.15 * k
	local ridgeWidth = width * 0.8
	if not compact then
		local lift = 0.7 * k
		table.insert(parts, {
			name = name .. "Upper",
			size = { width * 0.68, thick, depth * 0.6 },
			offset = { x, y + lift, z },
			color = color,
			material = TILE,
		})
		ridgeY += lift
		ridgeWidth = width * 0.7
		for _, side in { -1, 1 } do
			table.insert(parts, {
				name = name .. (if side < 0 then "RidgeEndW" else "RidgeEndE"),
				size = { 0.5 * k, 0.9 * k, 0.6 * k },
				offset = { x + side * ridgeWidth / 2, ridgeY + 0.3 * k, z },
				rot = { 0, 0, -side * 25 },
				color = GOLD,
				material = "Metal",
			})
		end
	end
	table.insert(parts, {
		name = name .. "Ridge",
		size = { ridgeWidth, 0.35 * k, 0.6 * k },
		offset = { x, ridgeY, z },
		color = GOLD,
		material = "Metal",
	})
	return parts
end

-- Sepasang tiang merah beralas batu di x = +-halfSpan pada z.
local function redPosts(halfSpan: number, height: number, z: number, thick: number): { Part }
	local parts: { Part } = {}
	for _, side in { -1, 1 } do
		local tag = if side < 0 then "L" else "R"
		table.insert(parts, {
			name = "Post" .. tag,
			size = { thick, height, thick },
			offset = { side * halfSpan, height / 2, z },
			color = RED,
			material = "Wood",
		})
		table.insert(parts, {
			name = "PostBase" .. tag,
			size = { thick + 0.6, 0.6, thick + 0.6 },
			offset = { side * halfSpan, 0.3, z },
			color = STONE,
			material = "Marble",
		})
	end
	return parts
end

local function concat(...: { Part }): { Part }
	local out = {}
	for _, list in { ... } do
		for _, part in list do
			table.insert(out, part)
		end
	end
	return out
end

-- Kios bibit (utara hub; menghadap pusat hub = +z, jadi tiang di belakang = -z).
Props.ShopKiosk = {
	main = "ShopKiosk",
	parts = concat({
		{
			name = "ShopKiosk",
			size = { 12, 4, 4 },
			offset = { 0, 2, 0 },
			color = { 132, 78, 46 },
			material = "Wood",
			collide = true,
		},
		{
			name = "Counter",
			size = { 12.6, 0.3, 4.6 },
			offset = { 0, 4.15, 0 },
			color = { 168, 118, 76 },
			material = "WoodPlanks",
			collide = true,
		},
		{
			name = "Apron",
			size = { 12, 1.2, 0.2 },
			offset = { 0, 3.2, 2.05 },
			color = { 96, 52, 120 },
			material = "Fabric",
		},
		{
			name = "Jar1",
			shape = "Cylinder",
			size = { 1.1, 1.0, 1.0 },
			offset = { -4, 4.85, 0 },
			rot = { 0, 0, 90 },
			color = { 120, 150, 110 },
			material = "Ceramic",
		},
		{
			name = "Jar2",
			shape = "Cylinder",
			size = { 1.3, 1.2, 1.2 },
			offset = { 0, 4.95, 0 },
			rot = { 0, 0, 90 },
			color = { 96, 128, 170 },
			material = "Ceramic",
		},
		{
			name = "Jar3",
			shape = "Cylinder",
			size = { 1.1, 1.0, 1.0 },
			offset = { 4, 4.85, 0 },
			rot = { 0, 0, 90 },
			color = { 170, 120, 90 },
			material = "Ceramic",
		},
		{
			name = "Sprout1",
			size = { 0.15, 0.7, 0.15 },
			offset = { -4, 5.7, 0 },
			color = P.treeCanopy,
			material = "Grass",
		},
		{
			name = "Sprout2",
			size = { 0.15, 0.9, 0.15 },
			offset = { 0, 5.95, 0 },
			color = P.treeCanopy,
			material = "Grass",
		},
		{
			name = "Sprout3",
			size = { 0.15, 0.7, 0.15 },
			offset = { 4, 5.7, 0 },
			color = P.treeCanopy,
			material = "Grass",
		},
	}, redPosts(6.5, 7, -3, 0.8), chineseRoof("Roof", 0, 7.4, 0, 14, 7.5, { 96, 52, 120 })),
} :: Prop

-- Lapak jual herbal (selatan hub; menghadap pusat = -z, tiang di belakang = +z).
Props.SellStand = {
	main = "SellStand",
	parts = concat({
		{
			name = "SellStand",
			size = { 12, 4, 4 },
			offset = { 0, 2, 0 },
			color = { 60, 96, 96 },
			material = "Wood",
			collide = true,
		},
		{
			name = "Counter",
			size = { 12.6, 0.3, 4.6 },
			offset = { 0, 4.15, 0 },
			color = { 168, 118, 76 },
			material = "WoodPlanks",
			collide = true,
		},
		{
			name = "Apron",
			size = { 12, 1.2, 0.2 },
			offset = { 0, 3.2, -2.05 },
			color = { 190, 150, 60 },
			material = "Fabric",
		},
		{
			name = "ScaleBase",
			size = { 1.8, 0.2, 1.4 },
			offset = { -3.5, 4.4, 0 },
			color = IRON,
			material = "Metal",
		},
		{
			name = "ScalePost",
			size = { 0.2, 1.5, 0.2 },
			offset = { -3.5, 5.25, 0 },
			color = IRON,
			material = "Metal",
		},
		{
			name = "ScaleArm",
			size = { 2.6, 0.12, 0.2 },
			offset = { -3.5, 6.0, 0 },
			rot = { 0, 0, 6 },
			color = GOLD,
			material = "Metal",
		},
		{
			name = "PanL",
			shape = "Cylinder",
			size = { 0.12, 0.9, 0.9 },
			offset = { -4.7, 5.2, 0 },
			rot = { 0, 0, 90 },
			color = GOLD,
			material = "Metal",
		},
		{
			name = "PanR",
			shape = "Cylinder",
			size = { 0.12, 0.9, 0.9 },
			offset = { -2.3, 5.5, 0 },
			rot = { 0, 0, 90 },
			color = GOLD,
			material = "Metal",
		},
		{
			name = "HerbPile",
			shape = "Ball",
			size = { 1.6, 0.8, 1.4 },
			offset = { 0.5, 4.6, 0 },
			color = P.treeCanopy,
			material = "Grass",
		},
		{
			name = "Coin1",
			shape = "Cylinder",
			size = { 0.12, 0.8, 0.8 },
			offset = { 3.4, 4.36, 0.4 },
			rot = { 0, 0, 90 },
			color = GOLD,
			material = "Metal",
		},
		{
			name = "Coin2",
			shape = "Cylinder",
			size = { 0.12, 0.8, 0.8 },
			offset = { 3.9, 4.36, -0.3 },
			rot = { 0, 0, 90 },
			color = GOLD,
			material = "Metal",
		},
		{
			name = "Coin3",
			shape = "Cylinder",
			size = { 0.12, 0.8, 0.8 },
			offset = { 3.6, 4.48, 0.1 },
			rot = { 0, 20, 90 },
			color = GOLD,
			material = "Metal",
		},
	}, redPosts(6.5, 7, 3, 0.8), chineseRoof("Roof", 0, 7.4, 0, 14, 7.5, { 190, 150, 60 })),
} :: Prop

-- Tungku pil di pulau: kuali besi di atas tripod batu, bara Neon, tutup dan kenop emas. Mulut menghadap -z.
Props.Furnace = {
	main = "Furnace",
	parts = {
		{
			name = "Furnace",
			shape = "Cylinder",
			size = { 3.4, 5.6, 5.6 },
			offset = { 0, 3.5, 0 },
			rot = { 0, 0, 90 },
			color = IRON,
			material = "Metal",
			collide = true,
		},
		{
			name = "Hearth",
			shape = "Cylinder",
			size = { 0.6, 7, 7 },
			offset = { 0, 0.3, 0 },
			rot = { 0, 0, 90 },
			color = P.furnaceStone,
			material = "Cobblestone",
			collide = true,
		},
		{
			name = "Leg1",
			size = { 0.7, 2.2, 0.7 },
			offset = { 0, 1.5, -2.3 },
			color = P.furnaceChimney,
			material = "Slate",
		},
		{
			name = "Leg2",
			size = { 0.7, 2.2, 0.7 },
			offset = { -2.0, 1.5, 1.15 },
			color = P.furnaceChimney,
			material = "Slate",
		},
		{
			name = "Leg3",
			size = { 0.7, 2.2, 0.7 },
			offset = { 2.0, 1.5, 1.15 },
			color = P.furnaceChimney,
			material = "Slate",
		},
		{
			name = "Ember",
			shape = "Cylinder",
			size = { 0.5, 3.2, 3.2 },
			offset = { 0, 1.6, 0 },
			rot = { 0, 0, 90 },
			color = EMBER,
			material = "Neon",
		},
		{
			name = "Lid",
			shape = "Cylinder",
			size = { 0.5, 4.4, 4.4 },
			offset = { 0, 5.45, 0 },
			rot = { 0, 0, 90 },
			color = { 78, 74, 80 },
			material = "Metal",
		},
		{
			name = "Knob",
			shape = "Ball",
			size = { 0.9, 0.9, 0.9 },
			offset = { 0, 5.95, 0 },
			color = GOLD,
			material = "Metal",
		},
		{
			name = "FurnaceMouth",
			size = { 2, 1.2, 0.4 },
			offset = { 0, 2.7, -2.75 },
			color = EMBER,
			material = "Neon",
		},
		{
			name = "Band",
			shape = "Cylinder",
			size = { 0.4, 5.8, 5.8 },
			offset = { 0, 3.5, 0 },
			rot = { 0, 0, 90 },
			color = GOLD,
			material = "Metal",
		},
	},
} :: Prop

-- Altar tetas di halaman: alas batu bertingkat, altar, sepasang pedupaan perunggu, prasasti batu, cawan emas,
-- permata Neon.
Props.Altar = {
	main = "Altar",
	parts = {
		{
			name = "Altar",
			size = { 6, 3, 6 },
			offset = { 0, 1.5, 0 },
			color = P.altarStone,
			material = "Slate",
			collide = true,
		},
		{
			name = "Step",
			size = { 8.4, 0.6, 8.4 },
			offset = { 0, 0.3, 0 },
			color = P.islandRim,
			material = "Slate",
			collide = true,
		},
		{
			name = "Tier",
			size = { 7.2, 0.6, 7.2 },
			offset = { 0, 0.9, 0 },
			color = STONE,
			material = "Marble",
			collide = true,
		},
		{
			name = "CenserL",
			shape = "Cylinder",
			size = { 1.1, 1.1, 1.1 },
			offset = { -2.4, 3.55, -2.4 },
			rot = { 0, 0, 90 },
			color = BRONZE,
			material = "Metal",
		},
		{
			name = "CenserR",
			shape = "Cylinder",
			size = { 1.1, 1.1, 1.1 },
			offset = { 2.4, 3.55, -2.4 },
			rot = { 0, 0, 90 },
			color = BRONZE,
			material = "Metal",
		},
		{
			name = "EmberL",
			shape = "Ball",
			size = { 0.5, 0.5, 0.5 },
			offset = { -2.4, 4.2, -2.4 },
			color = EMBER,
			material = "Neon",
		},
		{
			name = "EmberR",
			shape = "Ball",
			size = { 0.5, 0.5, 0.5 },
			offset = { 2.4, 4.2, -2.4 },
			color = EMBER,
			material = "Neon",
		},
		{
			name = "Stele",
			size = { 2.6, 3.4, 0.6 },
			offset = { 0, 4.7, 2.6 },
			color = P.kingPedestal,
			material = "Marble",
		},
		{
			name = "SteleCap",
			size = { 3.2, 0.4, 1 },
			offset = { 0, 6.6, 2.6 },
			color = GOLD,
			material = "Metal",
		},
		{
			name = "Bowl",
			shape = "Cylinder",
			size = { 0.6, 3.2, 3.2 },
			offset = { 0, 3.3, 0 },
			rot = { 0, 0, 90 },
			color = GOLD,
			material = "Metal",
		},
		{
			name = "RuneRing",
			shape = "Cylinder",
			size = { 0.1, 5.2, 5.2 },
			offset = { 0, 3.06, 0 },
			rot = { 0, 0, 90 },
			color = { 150, 220, 255 },
			material = "Neon",
			transparency = 0.5,
		},
		{
			name = "AltarGem",
			size = { 1.8, 1.8, 1.8 },
			offset = { 0, 4.9, 0 },
			rot = { 45, 45, 0 },
			color = { 150, 220, 255 },
			material = "Neon",
		},
	},
} :: Prop

-- Patung King pengganti (M16): kultivator duduk bersila dengan pedang di pangkuan, emas; dipasang KingPlaza
-- pada alas King selama belum ada King (atau avatar pemenang gagal dimuat).
Props.KingPlaceholder = {
	main = "KingPlaceholder",
	parts = {
		{
			name = "KingPlaceholder",
			size = { 2.4, 1.0, 2.2 },
			offset = { 0, 0.5, 0 },
			color = GOLD,
			material = "Metal",
		},
		{
			name = "ShinL",
			size = { 2.3, 0.7, 0.8 },
			offset = { -0.35, 0.35, -0.95 },
			rot = { 0, 20, 0 },
			color = GOLD,
			material = "Metal",
		},
		{
			name = "ShinR",
			size = { 2.3, 0.7, 0.8 },
			offset = { 0.35, 0.35, -0.95 },
			rot = { 0, -20, 0 },
			color = GOLD,
			material = "Metal",
		},
		{
			name = "Torso",
			size = { 1.8, 2.2, 1.0 },
			offset = { 0, 2.1, 0 },
			color = GOLD,
			material = "Metal",
		},
		{
			name = "ArmL",
			size = { 0.5, 1.9, 0.5 },
			offset = { -1.1, 1.95, -0.2 },
			rot = { -20, 0, 15 },
			color = GOLD,
			material = "Metal",
		},
		{
			name = "ArmR",
			size = { 0.5, 1.9, 0.5 },
			offset = { 1.1, 1.95, -0.2 },
			rot = { -20, 0, -15 },
			color = GOLD,
			material = "Metal",
		},
		{
			name = "HandL",
			shape = "Ball",
			size = { 0.5, 0.5, 0.5 },
			offset = { -0.7, 1.15, -0.95 },
			color = GOLD,
			material = "Metal",
		},
		{
			name = "HandR",
			shape = "Ball",
			size = { 0.5, 0.5, 0.5 },
			offset = { 0.7, 1.15, -0.95 },
			color = GOLD,
			material = "Metal",
		},
		{
			name = "Head",
			shape = "Ball",
			size = { 1.1, 1.1, 1.1 },
			offset = { 0, 3.8, 0 },
			color = GOLD,
			material = "Metal",
		},
		{
			name = "Topknot",
			shape = "Ball",
			size = { 0.5, 0.5, 0.5 },
			offset = { 0, 4.5, 0 },
			color = GOLD,
			material = "Metal",
		},
		{
			name = "Sword",
			size = { 3.0, 0.15, 0.4 },
			offset = { 0, 1.2, -0.95 },
			color = { 250, 240, 200 },
			material = "Metal",
		},
		{
			name = "Hilt",
			size = { 0.6, 0.3, 0.5 },
			offset = { 1.6, 1.2, -0.95 },
			color = { 120, 40, 40 },
			material = "Fabric",
		},
	},
} :: Prop

-- Panggung event (M21; menghadap pusat hub = +z): lantai kayu, undakan, tirai latar, rangka gerbang bertiang merah
-- dengan atap genteng, dua lampion gantung.
Props.EventStage = {
	main = "EventStage",
	parts = concat({
		{
			name = "EventStage",
			size = { 24, 1.2, 12 },
			offset = { 0, 0.6, 0 },
			color = { 168, 118, 76 },
			material = "WoodPlanks",
			collide = true,
		},
		{
			name = "Step",
			size = { 10, 0.6, 2 },
			offset = { 0, 0.3, 7 },
			color = { 132, 78, 46 },
			material = "WoodPlanks",
			collide = true,
		},
		{
			name = "Backdrop",
			size = { 23, 9, 0.5 },
			offset = { 0, 5.7, -5.7 },
			color = { 96, 52, 120 },
			material = "Fabric",
		},
		{
			name = "Emblem",
			size = { 7, 5, 0.2 },
			offset = { 0, 6.4, -5.35 },
			color = P.banner,
			material = "Fabric",
		},
		{
			name = "Beam",
			size = { 26, 0.9, 1.2 },
			offset = { 0, 11.7, -5.5 },
			color = RED,
			material = "Wood",
		},
		{
			name = "LanternL",
			shape = "Ball",
			size = { 1.3, 1.5, 1.3 },
			offset = { -9.6, 10.4, -5.1 },
			color = EMBER,
			material = "Neon",
		},
		{
			name = "LanternR",
			shape = "Ball",
			size = { 1.3, 1.5, 1.3 },
			offset = { 9.6, 10.4, -5.1 },
			color = EMBER,
			material = "Neon",
		},
	}, redPosts(11.6, 12.2, -5.5, 1.1), chineseRoof("Roof", 0, 12.6, -5.5, 27, 4.6, ROOF)),
} :: Prop

-- Papan pengumuman (M21): papan kayu di dua tiang merah, atap genteng kecil, tiga lembar kertas, alas batu.
Props.NoticeBoard = {
	main = "NoticeBoard",
	parts = concat({
		{
			name = "NoticeBoard",
			size = { 8, 5, 0.5 },
			offset = { 0, 4.2, 0 },
			color = { 132, 78, 46 },
			material = "Wood",
			collide = true,
		},
		{
			name = "PaperA",
			size = { 2.2, 2.8, 0.1 },
			offset = { -2.2, 4.6, 0.3 },
			color = { 240, 232, 210 },
			material = "Fabric",
		},
		{
			name = "PaperB",
			size = { 2.2, 1.8, 0.1 },
			offset = { 0.3, 4.1, 0.3 },
			color = { 250, 244, 224 },
			material = "Fabric",
		},
		{
			name = "PaperC",
			size = { 1.6, 2.2, 0.1 },
			offset = { 2.6, 4.4, 0.3 },
			color = { 236, 214, 170 },
			material = "Fabric",
		},
		{
			name = "Base",
			size = { 9, 0.4, 2.4 },
			offset = { 0, 0.2, 0 },
			color = P.altarStone,
			material = "Cobblestone",
		},
	}, redPosts(3.8, 7, -0.1, 0.6), chineseRoof("Roof", 0, 7.2, 0, 9.2, 2.4, ROOF, true)),
} :: Prop

-- Lapak festival (M21): konter kayu, empat tiang merah, atap genteng kecil, kain latar, peti, lampion.
Props.FestivalStall = {
	main = "FestivalStall",
	parts = concat({
		{
			name = "FestivalStall",
			size = { 6, 2.6, 2.4 },
			offset = { 0, 1.3, 0 },
			color = { 132, 78, 46 },
			material = "Wood",
			collide = true,
		},
		{
			name = "CounterTop",
			size = { 6.6, 0.25, 3 },
			offset = { 0, 2.7, 0 },
			color = { 168, 118, 76 },
			material = "WoodPlanks",
		},
		{
			name = "PostFL",
			size = { 0.5, 5.8, 0.5 },
			offset = { -3.1, 2.9, 1.3 },
			color = RED,
			material = "Wood",
		},
		{
			name = "PostFR",
			size = { 0.5, 5.8, 0.5 },
			offset = { 3.1, 2.9, 1.3 },
			color = RED,
			material = "Wood",
		},
		{
			name = "PostBL",
			size = { 0.5, 5.8, 0.5 },
			offset = { -3.1, 2.9, -1.3 },
			color = RED,
			material = "Wood",
		},
		{
			name = "PostBR",
			size = { 0.5, 5.8, 0.5 },
			offset = { 3.1, 2.9, -1.3 },
			color = RED,
			material = "Wood",
		},
		{
			name = "BackCloth",
			size = { 6, 2.6, 0.15 },
			offset = { 0, 4.3, -1.35 },
			color = P.banner,
			material = "Fabric",
		},
		{
			name = "Crate",
			size = { 1.4, 1.4, 1.4 },
			offset = { -2, 3.5, 0 },
			color = { 150, 104, 66 },
			material = "Wood",
		},
		{
			name = "LanternStall",
			shape = "Ball",
			size = { 0.9, 0.9, 0.9 },
			offset = { 2.2, 3.3, 0.4 },
			color = EMBER,
			material = "Neon",
		},
	}, chineseRoof("Roof", 0, 6, 0, 7, 3.4, ROOF, true)),
} :: Prop

-- Kuil jalan peziarah (M21): rumah kuil kecil. Alas batu, umpak, permata emas di bawah atap genteng bertiang
-- merah, dua lentera batu di depan. Berdiri di alas Terrain bundar (WorldMath.terrainOps).
local function shrinePosts(): { Part }
	local parts: { Part } = {}
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			table.insert(parts, {
				name = "Post" .. (if sz < 0 then "N" else "S") .. (if sx < 0 then "W" else "E"),
				size = { 0.6, 4.8, 0.6 },
				offset = { sx * 2.6, 3.2, sz * 2.6 },
				color = RED,
				material = "Wood",
			})
		end
	end
	return parts
end

Props.Shrine = {
	main = "Shrine",
	parts = concat({
		{
			name = "Shrine",
			size = { 9, 0.8, 9 },
			offset = { 0, 0.4, 0 },
			color = P.altarStone,
			material = "Cobblestone",
			collide = true,
		},
		{
			name = "Plinth",
			size = { 3, 1.4, 3 },
			offset = { 0, 1.5, 0 },
			color = P.furnaceStone,
			material = "Slate",
			collide = true,
		},
		{
			name = "ShrineGem",
			shape = "Ball",
			size = { 1.8, 1.8, 1.8 },
			offset = { 0, 3.4, 0 },
			color = GOLD,
			material = "Neon",
		},
		{
			name = "LanternL",
			size = { 1, 2.2, 1 },
			offset = { -3.9, 1.9, 3.9 },
			color = P.furnaceChimney,
			material = "Slate",
		},
		{
			name = "LanternR",
			size = { 1, 2.2, 1 },
			offset = { 3.9, 1.9, 3.9 },
			color = P.furnaceChimney,
			material = "Slate",
		},
		{
			name = "FlameL",
			shape = "Ball",
			size = { 0.6, 0.6, 0.6 },
			offset = { -3.9, 3.2, 3.9 },
			color = EMBER,
			material = "Neon",
		},
		{
			name = "FlameR",
			shape = "Ball",
			size = { 0.6, 0.6, 0.6 },
			offset = { 3.9, 3.2, 3.9 },
			color = EMBER,
			material = "Neon",
		},
		{
			name = "Finial",
			shape = "Ball",
			size = { 0.8, 0.8, 0.8 },
			offset = { 0, 5.8 + roofTop(6.6) + 0.3, 0 },
			color = P.finial,
			material = "Neon",
		},
	}, shrinePosts(), chineseRoof("Roof", 0, 5.8, 0, 6.6, 6.6, ROOF)),
} :: Prop

-- Gerbang pailou (4 tiang, 3 atap; sumbu lintasan = z, lebar di x). `height` = tinggi tiang tengah (semua ukuran lain
-- mengikuti height / 14), `innerHalf` = jarak tiang tengah dari sumbu. Dipakai Paifang Tangga Agung dan gerbang
-- agung di awal jalan peziarah.
local GATE_BASE = 2.4 -- lebar alas batu tiang pada skala 1

local function gatePost(name: string, x: number, height: number, s: number): { Part }
	return {
		{
			name = name,
			size = { 1.4 * s, height, 1.4 * s },
			offset = { x, height / 2, 0 },
			color = RED,
			material = "Wood",
			collide = true,
		},
		{
			name = name .. "Base",
			size = { GATE_BASE * s, 1.6 * s, GATE_BASE * s },
			offset = { x, 0.8 * s, 0 },
			color = STONE,
			material = "Marble",
			collide = true,
		},
	}
end

-- Lebar bersih bukaan tengah (di antara alas tiang).
function Props.gateOpening(height: number, innerHalf: number): number
	return innerHalf * 2 - GATE_BASE * height / 14
end

function Props.gate(height: number, innerHalf: number): { Part }
	local s = height / 14
	local outer = innerHalf + 6.3 * s
	local sideX = innerHalf + 3.15 * s
	local roofDepth = 5.4 * s
	local centerSpan = innerHalf * 2 + 1.4 * s
	return concat(
		gatePost("Paifang", -innerHalf, height, s),
		gatePost("PostInnerR", innerHalf, height, s),
		gatePost("PostOuterL", -outer, 10.5 * s, s),
		gatePost("PostOuterR", outer, 10.5 * s, s),
		{
			{
				name = "BeamCenter",
				size = { centerSpan, 1.1 * s, 1 * s },
				offset = { 0, 12.6 * s, 0 },
				color = RED,
				material = "Wood",
			},
			{
				name = "BeamCenterLow",
				size = { centerSpan, 0.7 * s, 0.8 * s },
				offset = { 0, 10.4 * s, 0 },
				color = { 40, 70, 120 },
				material = "Wood",
			},
			{
				name = "Plaque",
				size = { 5 * s, 1.5 * s, 0.5 * s },
				offset = { 0, 11.5 * s, 0 },
				color = { 26, 34, 64 },
				material = "SmoothPlastic",
			},
			{
				name = "PlaqueFrame",
				size = { 5.4 * s, 1.9 * s, 0.3 * s },
				offset = { 0, 11.5 * s, 0 },
				color = GOLD,
				material = "Metal",
			},
			{
				name = "BeamL",
				size = { 6.3 * s, 0.9 * s, 0.9 * s },
				offset = { -sideX, 9.4 * s, 0 },
				color = RED,
				material = "Wood",
			},
			{
				name = "BeamR",
				size = { 6.3 * s, 0.9 * s, 0.9 * s },
				offset = { sideX, 9.4 * s, 0 },
				color = RED,
				material = "Wood",
			},
		},
		chineseRoof("RoofCenter", 0, 14.3 * s, 0, innerHalf * 2 + 4 * s, roofDepth, ROOF),
		chineseRoof("RoofL", -(innerHalf + 4.1 * s), 10.8 * s, 0, 8 * s, roofDepth, ROOF, true),
		chineseRoof("RoofR", innerHalf + 4.1 * s, 10.8 * s, 0, 8 * s, roofDepth, ROOF, true),
		{
			{
				name = "Finial",
				shape = "Ball",
				size = { 1.2 * s, 1.2 * s, 1.2 * s },
				offset = { 0, 14.3 * s + roofTop(roofDepth) + 0.5 * s, 0 },
				color = P.finial,
				material = "Neon",
			},
		}
	)
end

-- Paifang Tangga Agung: tiang tengah 14, sumbu tiang tengah berjarak 9 (bukaan bersih antar-alas 6,6).
Props.Paifang = { main = "Paifang", parts = Props.gate(14, 4.5) } :: Prop

-- Paviliun (gazebo King, Puncak, bordes tangga): lantai marmer, 4 tiang merah beralas batu di diagonal, balok
-- keliling, atap genteng dua tingkat, mustaka. `radius` = jarak tiang dari pusat.
function Props.pavilion(radius: number, postHeight: number): { Part }
	local a = radius * math.sqrt(0.5)
	local parts: { Part } = {
		{
			name = "Floor",
			shape = "Cylinder",
			size = { 0.4, radius * 2.2, radius * 2.2 },
			offset = { 0, 0.2, 0 },
			rot = { 0, 0, 90 },
			color = STONE,
			material = "Marble",
		},
	}
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local tag = (if sz < 0 then "N" else "S") .. (if sx < 0 then "W" else "E")
			table.insert(parts, {
				name = "Post" .. tag,
				size = { 1, postHeight, 1 },
				offset = { sx * a, postHeight / 2, sz * a },
				color = P.pavilionPost,
				material = "Wood",
				collide = true,
			})
			table.insert(parts, {
				name = "PostBase" .. tag,
				size = { 1.7, 0.8, 1.7 },
				offset = { sx * a, 0.4, sz * a },
				color = STONE,
				material = "Marble",
				collide = true,
			})
		end
	end
	for _, side in { -1, 1 } do
		table.insert(parts, {
			name = "Beam" .. (if side < 0 then "N" else "S"),
			size = { a * 2, 0.6, 0.6 },
			offset = { 0, postHeight - 0.5, side * a },
			color = RED,
			material = "Wood",
		})
		table.insert(parts, {
			name = "Beam" .. (if side < 0 then "W" else "E"),
			size = { 0.6, 0.6, a * 2 },
			offset = { side * a, postHeight - 0.5, 0 },
			color = RED,
			material = "Wood",
		})
	end
	local lower, upper = radius * 2.2, radius * 1.3
	local lowerY = postHeight + 0.25
	local upperY = lowerY + roofTop(lower) + 1.2
	table.insert(parts, {
		name = "RoofDrum",
		size = { upper * 0.7, upperY - lowerY, upper * 0.7 },
		offset = { 0, (lowerY + upperY) / 2, 0 },
		color = P.pavilionPost,
		material = "Wood",
	})
	table.insert(parts, {
		name = "Finial",
		shape = "Ball",
		size = { 1.4, 1.4, 1.4 },
		offset = { 0, upperY + roofTop(upper, true) + 0.6, 0 },
		color = P.finial,
		material = "Neon",
	})
	return concat(
		parts,
		chineseRoof("RoofLower", 0, lowerY, 0, lower, lower, ROOF),
		chineseRoof("RoofUpper", 0, upperY, 0, upper, upper, ROOF, true)
	)
end

-- Lentera tiang: bagian pertama = rumah lentera (World.lamp menaruh PointLight di situ), tiang merah beralas batu,
-- atap genteng kecil, mustaka emas.
function Props.lantern(): { Part }
	return {
		{
			name = "LampBulb",
			size = { 1.5, 1.7, 1.5 },
			offset = { 0, 6.25, 0 },
			color = WorldTheme.Lamp.bulbColor,
			material = "Neon",
		},
		{
			name = "LampPost",
			size = { 0.7, 5.1, 0.7 },
			offset = { 0, 2.85, 0 },
			color = WorldTheme.Lamp.postColor,
			material = "Wood",
			collide = true,
		},
		{
			name = "LampBase",
			size = { 1.6, 0.6, 1.6 },
			offset = { 0, 0.3, 0 },
			color = STONE,
			material = "Marble",
			collide = true,
		},
		{
			name = "LampCap",
			size = { 2.5, 0.35, 2.5 },
			offset = { 0, 7.28, 0 },
			color = ROOF,
			material = TILE,
		},
		{
			name = "LampTip",
			shape = "Ball",
			size = { 0.6, 0.6, 0.6 },
			offset = { 0, 7.7, 0 },
			color = GOLD,
			material = "Metal",
		},
	}
end

-- Bingkai gerbang Alam Rahasia di hub: dua tiang batu beralas, balok merah, atap genteng. Lempeng portal Neon
-- (8 x 11) dibangun server/SecretRealm di tengah bingkai. Tiang di +-5,8: lentera hub di sudut 150 berdiri 3,7 stud
-- dari pusat gerbang (tumpang-tindih lama dengan lempeng portal), jadi bingkai harus lebih lebar dari itu.
Props.RealmGateFrame = {
	main = "RealmGateFrame",
	parts = concat({
		{
			name = "RealmGateFrame",
			size = { 1.6, 12, 1.6 },
			offset = { -5.8, 6, 0 },
			color = P.altarStone,
			material = "Slate",
			collide = true,
		},
		{
			name = "PillarR",
			size = { 1.6, 12, 1.6 },
			offset = { 5.8, 6, 0 },
			color = P.altarStone,
			material = "Slate",
			collide = true,
		},
		{
			name = "PillarBaseL",
			size = { 2.6, 1.2, 2.6 },
			offset = { -5.8, 0.6, 0 },
			color = STONE,
			material = "Marble",
			collide = true,
		},
		{
			name = "PillarBaseR",
			size = { 2.6, 1.2, 2.6 },
			offset = { 5.8, 0.6, 0 },
			color = STONE,
			material = "Marble",
			collide = true,
		},
		{
			name = "Lintel",
			size = { 14, 0.9, 1.2 },
			offset = { 0, 12.2, 0 },
			color = RED,
			material = "Wood",
		},
	}, chineseRoof("Roof", 0, 13.1, 0, 15, 4, ROOF, true)),
} :: Prop

-- Singa batu penjaga kaki tangga (primitif; +z = depan).
Props.StoneLion = {
	main = "StoneLion",
	parts = {
		{
			name = "StoneLion",
			size = { 3.4, 1.6, 4.4 },
			offset = { 0, 0.8, 0 },
			color = STONE,
			material = "Marble",
			collide = true,
		},
		{
			name = "Body",
			size = { 2.2, 2.6, 3 },
			offset = { 0, 2.9, -0.3 },
			rot = { -18, 0, 0 },
			color = { 176, 172, 164 },
			material = "Slate",
			collide = true,
		},
		{
			name = "Head",
			shape = "Ball",
			size = { 2.4, 2.4, 2.4 },
			offset = { 0, 4.9, 0.7 },
			color = { 176, 172, 164 },
			material = "Slate",
		},
		{
			name = "Mane",
			shape = "Ball",
			size = { 2.9, 2.6, 2 },
			offset = { 0, 4.8, 0 },
			color = { 150, 146, 138 },
			material = "Slate",
		},
		{
			name = "Tail",
			shape = "Ball",
			size = { 1, 1.4, 1 },
			offset = { 0, 2.6, -1.9 },
			color = { 150, 146, 138 },
			material = "Slate",
		},
		{
			name = "Orb",
			shape = "Ball",
			size = { 1, 1, 1 },
			offset = { 0.7, 2.1, 1.6 },
			color = GOLD,
			material = "Metal",
		},
	},
} :: Prop

-- Pembakar dupa perunggu di plaza kaki tangga.
Props.IncenseBurner = {
	main = "IncenseBurner",
	parts = {
		{
			name = "IncenseBurner",
			shape = "Cylinder",
			size = { 2.2, 2.6, 2.6 },
			offset = { 0, 1.9, 0 },
			rot = { 0, 0, 90 },
			color = BRONZE,
			material = "Metal",
			collide = true,
		},
		{
			name = "Foot",
			shape = "Cylinder",
			size = { 0.8, 1.6, 1.6 },
			offset = { 0, 0.4, 0 },
			rot = { 0, 0, 90 },
			color = IRON,
			material = "Metal",
			collide = true,
		},
		{
			name = "HandleL",
			size = { 0.4, 1.4, 0.4 },
			offset = { -1.5, 3.2, 0 },
			color = GOLD,
			material = "Metal",
		},
		{
			name = "HandleR",
			size = { 0.4, 1.4, 0.4 },
			offset = { 1.5, 3.2, 0 },
			color = GOLD,
			material = "Metal",
		},
		{
			name = "Lid",
			size = { 3.2, 0.3, 3.2 },
			offset = { 0, 3.15, 0 },
			color = GOLD,
			material = "Metal",
		},
		{
			name = "Ember",
			shape = "Ball",
			size = { 0.9, 0.9, 0.9 },
			offset = { 0, 3.6, 0 },
			color = EMBER,
			material = "Neon",
		},
	},
} :: Prop

Props.List = {
	"ShopKiosk",
	"SellStand",
	"Furnace",
	"Altar",
	"KingPlaceholder",
	"EventStage",
	"NoticeBoard",
	"FestivalStall",
	"Shrine",
	"Paifang",
	"StoneLion",
	"IncenseBurner",
	"RealmGateFrame",
}

function Props.get(id: string): Prop
	local prop = (Props :: any)[id]
	assert(type(prop) == "table" and prop.parts, `Props.get: properti '{id}' tidak ada`)
	return prop
end

return Props
