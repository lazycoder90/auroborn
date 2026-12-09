--!strict
-- Properti dunia dari primitif (M16): kios bibit, lapak jual, tungku pil, altar tetas, patung King pengganti.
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
local POST = { 60, 40, 30 }
local IRON = { 58, 56, 62 }
local GOLD = { 235, 185, 60 }
local EMBER = { 255, 110, 40 }

local function roofTiers(color: { number }, y: number): { Part }
	return {
		{
			name = "RoofLower",
			size = { 15, 0.5, 8 },
			offset = { 0, y, 0 },
			color = color,
			material = "Fabric",
		},
		{
			name = "RoofMid",
			size = { 11.5, 0.5, 6.2 },
			offset = { 0, y + 0.8, 0 },
			color = color,
			material = "Fabric",
		},
		{
			name = "RoofTop",
			size = { 8, 0.5, 4.4 },
			offset = { 0, y + 1.6, 0 },
			color = color,
			material = "Fabric",
		},
		{
			name = "Ridge",
			size = { 8.4, 0.3, 0.6 },
			offset = { 0, y + 2.0, 0 },
			color = GOLD,
			material = "Metal",
		},
	}
end

local function posts(z: number): { Part }
	return {
		{
			name = "PostL",
			size = { 0.8, 7, 0.8 },
			offset = { -6.5, 3.5, z },
			color = POST,
			material = "Wood",
		},
		{
			name = "PostR",
			size = { 0.8, 7, 0.8 },
			offset = { 6.5, 3.5, z },
			color = POST,
			material = "Wood",
		},
	}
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
	}, posts(-3), roofTiers({ 96, 52, 120 }, 7.5)),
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
	}, posts(3), roofTiers({ 190, 150, 60 }, 7.5)),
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

-- Altar tetas di pulau: undakan, altar batu, tiga pilar marmer, cawan emas, permata Neon.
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
			name = "Pillar1",
			size = { 0.8, 4.6, 0.8 },
			offset = { -2.4, 5.3, -2.4 },
			color = P.kingPedestal,
			material = "Marble",
		},
		{
			name = "Pillar2",
			size = { 0.8, 4.6, 0.8 },
			offset = { 2.4, 5.3, -2.4 },
			color = P.kingPedestal,
			material = "Marble",
		},
		{
			name = "Pillar3",
			size = { 0.8, 4.6, 0.8 },
			offset = { 0, 5.3, 2.6 },
			color = P.kingPedestal,
			material = "Marble",
		},
		{
			name = "Cap1",
			size = { 1.2, 0.3, 1.2 },
			offset = { -2.4, 7.75, -2.4 },
			color = GOLD,
			material = "Metal",
		},
		{
			name = "Cap2",
			size = { 1.2, 0.3, 1.2 },
			offset = { 2.4, 7.75, -2.4 },
			color = GOLD,
			material = "Metal",
		},
		{
			name = "Cap3",
			size = { 1.2, 0.3, 1.2 },
			offset = { 0, 7.75, 2.6 },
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

-- Panggung event (M21; hub sudut 0, menghadap pusat hub = +z): lantai kayu, undakan, tirai latar, dua tiang, balok, panji.
Props.EventStage = {
	main = "EventStage",
	parts = {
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
			name = "PostL",
			size = { 0.8, 11, 0.8 },
			offset = { -11.6, 6.7, -5.5 },
			color = POST,
			material = "Wood",
		},
		{
			name = "PostR",
			size = { 0.8, 11, 0.8 },
			offset = { 11.6, 6.7, -5.5 },
			color = POST,
			material = "Wood",
		},
		{
			name = "Beam",
			size = { 26, 0.8, 1.2 },
			offset = { 0, 12, -5.5 },
			color = P.torii,
			material = "Wood",
		},
		{
			name = "LanternL",
			shape = "Ball",
			size = { 1.2, 1.2, 1.2 },
			offset = { -11.6, 12.9, -5.5 },
			color = EMBER,
			material = "Neon",
		},
		{
			name = "LanternR",
			shape = "Ball",
			size = { 1.2, 1.2, 1.2 },
			offset = { 11.6, 12.9, -5.5 },
			color = EMBER,
			material = "Neon",
		},
	},
} :: Prop

-- Papan pengumuman (M21): papan kayu di dua tiang, atap kecil, tiga lembar kertas, alas batu.
Props.NoticeBoard = {
	main = "NoticeBoard",
	parts = {
		{
			name = "NoticeBoard",
			size = { 8, 5, 0.5 },
			offset = { 0, 4.2, 0 },
			color = { 132, 78, 46 },
			material = "Wood",
			collide = true,
		},
		{
			name = "PostL",
			size = { 0.6, 6.6, 0.6 },
			offset = { -3.8, 3.3, -0.1 },
			color = POST,
			material = "Wood",
		},
		{
			name = "PostR",
			size = { 0.6, 6.6, 0.6 },
			offset = { 3.8, 3.3, -0.1 },
			color = POST,
			material = "Wood",
		},
		{
			name = "Roof",
			size = { 9.6, 0.5, 2.2 },
			offset = { 0, 7.1, 0.3 },
			color = P.pavilionRoof,
			material = "Fabric",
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
	},
} :: Prop

-- Lapak festival (M21): konter kayu, empat tiang, kanopi kain miring, kain latar, peti, lampion.
Props.FestivalStall = {
	main = "FestivalStall",
	parts = {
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
			size = { 0.5, 5.6, 0.5 },
			offset = { -3.1, 2.8, 1.3 },
			color = POST,
			material = "Wood",
		},
		{
			name = "PostFR",
			size = { 0.5, 5.6, 0.5 },
			offset = { 3.1, 2.8, 1.3 },
			color = POST,
			material = "Wood",
		},
		{
			name = "PostBL",
			size = { 0.5, 5.6, 0.5 },
			offset = { -3.1, 2.8, -1.3 },
			color = POST,
			material = "Wood",
		},
		{
			name = "PostBR",
			size = { 0.5, 5.6, 0.5 },
			offset = { 3.1, 2.8, -1.3 },
			color = POST,
			material = "Wood",
		},
		{
			name = "Awning",
			size = { 7.6, 0.4, 4.2 },
			offset = { 0, 5.8, 0 },
			rot = { -8, 0, 0 },
			color = P.torii,
			material = "Fabric",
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
	},
} :: Prop

-- Kuil jalan peziarah (M21): alas batu, undakan, tiang marmer dengan permata emas, dua lentera batu.
-- Berdiri di alas Terrain bundar (WorldMath.terrainOps); ritual datang di M22.
Props.Shrine = {
	main = "Shrine",
	parts = {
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
			name = "Pillar",
			size = { 1.6, 4, 1.6 },
			offset = { 0, 4.2, 0 },
			color = P.pavilionFloor,
			material = "Marble",
		},
		{
			name = "ShrineGem",
			shape = "Ball",
			size = { 1.8, 1.8, 1.8 },
			offset = { 0, 6.9, 0 },
			color = GOLD,
			material = "Neon",
		},
		{
			name = "LanternL",
			size = { 1, 2.2, 1 },
			offset = { -3.2, 1.9, 3.2 },
			color = P.furnaceChimney,
			material = "Slate",
		},
		{
			name = "LanternR",
			size = { 1, 2.2, 1 },
			offset = { 3.2, 1.9, 3.2 },
			color = P.furnaceChimney,
			material = "Slate",
		},
		{
			name = "FlameL",
			shape = "Ball",
			size = { 0.6, 0.6, 0.6 },
			offset = { -3.2, 3.2, 3.2 },
			color = EMBER,
			material = "Neon",
		},
		{
			name = "FlameR",
			shape = "Ball",
			size = { 0.6, 0.6, 0.6 },
			offset = { 3.2, 3.2, 3.2 },
			color = EMBER,
			material = "Neon",
		},
	},
} :: Prop

-- Paifang Tangga Agung (gerbang 4 tiang, 3 atap; sumbu lintasan = z, lebar di x). Bukaan tengah 9, samping 5,5.
local ROOF = P.pavilionRoof
local STONE = P.pavilionFloor
local function gatePost(name: string, x: number, height: number): { Part }
	return {
		{
			name = name,
			size = { 1.4, height, 1.4 },
			offset = { x, height / 2, 0 },
			color = P.torii,
			material = "Wood",
			collide = true,
		},
		{
			name = name .. "Base",
			size = { 2.4, 1.6, 2.4 },
			offset = { x, 0.8, 0 },
			color = STONE,
			material = "Marble",
			collide = true,
		},
	}
end
local function gateRoof(name: string, x: number, y: number, width: number): { Part }
	return {
		{
			name = name .. "Eave",
			size = { width, 0.6, 5.4 },
			offset = { x, y, 0 },
			color = ROOF,
			material = "Fabric",
		},
		{
			name = name .. "Upper",
			size = { width * 0.72, 0.6, 3.4 },
			offset = { x, y + 0.8, 0 },
			color = ROOF,
			material = "Fabric",
		},
		{
			name = name .. "Ridge",
			size = { width * 0.76, 0.35, 0.7 },
			offset = { x, y + 1.3, 0 },
			color = GOLD,
			material = "Metal",
		},
	}
end

Props.Paifang = {
	main = "Paifang",
	parts = concat(
		gatePost("Paifang", -4.5, 14),
		gatePost("PostInnerR", 4.5, 14),
		gatePost("PostOuterL", -10.8, 10.5),
		gatePost("PostOuterR", 10.8, 10.5),
		{
			{
				name = "BeamCenter",
				size = { 10.4, 1.1, 1 },
				offset = { 0, 12.6, 0 },
				color = P.torii,
				material = "Wood",
			},
			{
				name = "BeamCenterLow",
				size = { 10.4, 0.7, 0.8 },
				offset = { 0, 10.4, 0 },
				color = { 40, 70, 120 },
				material = "Wood",
			},
			{
				name = "Plaque",
				size = { 5, 1.5, 0.5 },
				offset = { 0, 11.5, 0 },
				color = { 26, 34, 64 },
				material = "SmoothPlastic",
			},
			{
				name = "PlaqueFrame",
				size = { 5.4, 1.9, 0.3 },
				offset = { 0, 11.5, 0 },
				color = GOLD,
				material = "Metal",
			},
			{
				name = "BeamL",
				size = { 6.3, 0.9, 0.9 },
				offset = { -7.65, 9.4, 0 },
				color = P.torii,
				material = "Wood",
			},
			{
				name = "BeamR",
				size = { 6.3, 0.9, 0.9 },
				offset = { 7.65, 9.4, 0 },
				color = P.torii,
				material = "Wood",
			},
		},
		gateRoof("RoofCenter", 0, 14.3, 13),
		gateRoof("RoofL", -8.6, 10.8, 8),
		gateRoof("RoofR", 8.6, 10.8, 8),
		{
			{
				name = "Finial",
				shape = "Ball",
				size = { 1.2, 1.2, 1.2 },
				offset = { 0, 16.3, 0 },
				color = P.finial,
				material = "Neon",
			},
		}
	),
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
			color = { 128, 96, 52 },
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
}

function Props.get(id: string): Prop
	local prop = (Props :: any)[id]
	assert(type(prop) == "table" and prop.parts, `Props.get: properti '{id}' tidak ada`)
	return prop
end

return Props
