--!strict
-- Kosmetik berbayar (M9): warna aura dan gelar teks. Murni gaya: tidak mengubah kekuatan atau kecepatan.
-- Dibeli lewat produk Robux sekali pakai (jalur M8), kepemilikan permanen di profil. Pedang terbang (M20) memakai bentuk balok bawaan.

local Cosmetics = {}

-- `productKey` kosong = kosmetik hadiah realm (tidak dijual).
export type AuraColor = { id: string, name: string, color: string, productKey: string? }
export type Sword = {
	id: string,
	name: string,
	bladeColor: { number }, -- RGB
	guardColor: { number },
	trailColor: { number },
	bladeSize: { number }?, -- x, y, z; bawaan Data/Flight.Sword.bladeSize
	productKey: string?,
}
export type Title = { id: string, text: string, productKey: string? }

Cosmetics.AuraColors = {
	{ id = "gold", name = "Golden Glow", color = "#FFC83C", productKey = "CosmeticAuraGold" },
	{
		id = "crimson",
		name = "Crimson Flame",
		color = "#FF4A5A",
		productKey = "CosmeticAuraCrimson",
	},
	{ id = "jade", name = "Jade Mist", color = "#4CD9A0", productKey = "CosmeticAuraJade" },
	{ id = "azure", name = "Azure Tide", color = "#5CB4FF", productKey = "CosmeticAuraAzure" },
	{ id = "violet", name = "Violet Storm", color = "#B47CFF", productKey = "CosmeticAuraViolet" },
	{ id = "frost", name = "Frostlotus Glow", color = "#9EE7FF" }, -- hadiah Secret Realm: Frozen Lotus Hollow
	{ id = "ember", name = "Embergold Glow", color = "#FF9A3C" }, -- hadiah premium Season 1 (tingkat 10)
	{ id = "moonstone", name = "Moonstone Halo", color = "#D6D2FF" }, -- hadiah premium Season 1 (tingkat 30)
	{ id = "emberheart", name = "Emberheart Glow", color = "#FF5A1F" }, -- hadiah Secret Realm: Ember Caldera
	{ id = "sunforge", name = "Sunforge Glow", color = "#FFD36B" }, -- hadiah premium Season 2 (tingkat 10)
	{ id = "ashveil", name = "Ashveil Halo", color = "#C9BFD1" }, -- hadiah premium Season 2 (tingkat 30)
	{ id = "stormveil", name = "Stormveil Halo", color = "#B8D8FF" }, -- hadiah premium Season 3 (tingkat 30)
	{ id = "mentor", name = "Mentor Halo", color = "#FFF0B8" }, -- hadiah Merit 500 (berkah senior)
} :: { AuraColor }

Cosmetics.Titles = {
	{ id = "seeker", text = "Seeker of the Dao", productKey = "CosmeticTitleSeeker" },
	{ id = "herbalist", text = "Master Herbalist", productKey = "CosmeticTitleHerbalist" },
	{ id = "beastmaster", text = "Beast Tamer", productKey = "CosmeticTitleBeastTamer" },
	{ id = "sword_saint", text = "Sword Saint", productKey = "CosmeticTitleSwordSaint" },
	{ id = "frost_wanderer", text = "Frostlotus Wanderer" }, -- hadiah Secret Realm: Frozen Lotus Hollow
	{ id = "season_vanguard", text = "Season One Vanguard" }, -- hadiah premium Season 1 (tingkat 20)
	{ id = "caldera_walker", text = "Caldera Walker" }, -- hadiah Secret Realm: Ember Caldera
	{ id = "season_ember_knight", text = "Ember Court Knight" }, -- hadiah premium Season 2 (tingkat 20)
	{ id = "spire_climber", text = "Spire Climber" }, -- hadiah Secret Realm: Rime Spire
	{ id = "season_storm_herald", text = "Storm Herald" }, -- hadiah premium Season 3 (tingkat 20)
	{ id = "collector", text = "Collector" }, -- hadiah tonggak Album (M15)
	{ id = "mentor", text = "Senior Mentor" }, -- hadiah Merit 2000 (berkah senior)
} :: { Title }

-- Bentuk dan warna pedang terbang (M20). Murni gaya: tidak mengubah kecepatan atau jangkauan terbang.
Cosmetics.Swords = {
	{
		id = "needle",
		name = "Needle Sword",
		bladeColor = { 225, 235, 245 },
		guardColor = { 120, 130, 150 },
		trailColor = { 200, 230, 255 },
		bladeSize = { 0.15, 0.1, 9 }, -- tipis dan panjang
		productKey = "CosmeticSwordNeedle",
	},
	{
		id = "broadsword",
		name = "Broadsword",
		bladeColor = { 170, 175, 190 },
		guardColor = { 200, 120, 60 },
		trailColor = { 255, 190, 120 },
		bladeSize = { 0.9, 0.2, 5.5 }, -- lebar dan pendek
		productKey = "CosmeticSwordBroad",
	},
	{
		id = "frostblade",
		name = "Frostblade",
		bladeColor = { 170, 230, 255 },
		guardColor = { 90, 140, 200 },
		trailColor = { 190, 240, 255 },
	}, -- hadiah Secret Realm 3
	{
		id = "emberedge",
		name = "Emberedge",
		bladeColor = { 255, 150, 80 },
		guardColor = { 90, 50, 40 },
		trailColor = { 255, 120, 50 },
	}, -- hadiah premium Season 3 (tingkat 10)
} :: { Sword }

-- productKey -> { kind = "aura" | "title", id }
Cosmetics.ByProductKey = {} :: { [string]: { kind: string, id: string } }
Cosmetics.AuraById = {} :: { [string]: AuraColor }
Cosmetics.TitleById = {} :: { [string]: Title }
Cosmetics.SwordById = {} :: { [string]: Sword }
for _, aura in Cosmetics.AuraColors do
	Cosmetics.AuraById[aura.id] = aura
	if aura.productKey then
		Cosmetics.ByProductKey[aura.productKey] = { kind = "aura", id = aura.id }
	end
end
for _, sword in Cosmetics.Swords do
	Cosmetics.SwordById[sword.id] = sword
	if sword.productKey then
		Cosmetics.ByProductKey[sword.productKey] = { kind = "sword", id = sword.id }
	end
end
for _, title in Cosmetics.Titles do
	Cosmetics.TitleById[title.id] = title
	if title.productKey then
		Cosmetics.ByProductKey[title.productKey] = { kind = "title", id = title.id }
	end
end

-- Tabel id -> definisi untuk satu jenis kosmetik ("aura" | "title" | "sword"); nil bila jenis tak dikenal.
function Cosmetics.byKind(kind: string): { [string]: any }?
	if kind == "aura" then
		return Cosmetics.AuraById
	elseif kind == "title" then
		return Cosmetics.TitleById
	elseif kind == "sword" then
		return Cosmetics.SwordById
	end
	return nil
end

return Cosmetics
