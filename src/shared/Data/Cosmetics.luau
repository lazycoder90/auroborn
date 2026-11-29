--!strict
-- Kosmetik berbayar (M9): warna aura dan gelar teks. Murni gaya: tidak mengubah kekuatan atau kecepatan.
-- Dibeli lewat produk Robux sekali pakai (jalur M8), kepemilikan permanen di profil. Bentuk pedang menunggu aset model.

local Cosmetics = {}

-- `productKey` kosong = kosmetik hadiah realm (tidak dijual).
export type AuraColor = { id: string, name: string, color: string, productKey: string? }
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
	{ id = "collector", text = "Collector" }, -- hadiah tonggak Album (M15)
	{ id = "mentor", text = "Senior Mentor" }, -- hadiah Merit 2000 (berkah senior)
} :: { Title }

-- productKey -> { kind = "aura" | "title", id }
Cosmetics.ByProductKey = {} :: { [string]: { kind: string, id: string } }
Cosmetics.AuraById = {} :: { [string]: AuraColor }
Cosmetics.TitleById = {} :: { [string]: Title }
for _, aura in Cosmetics.AuraColors do
	Cosmetics.AuraById[aura.id] = aura
	if aura.productKey then
		Cosmetics.ByProductKey[aura.productKey] = { kind = "aura", id = aura.id }
	end
end
for _, title in Cosmetics.Titles do
	Cosmetics.TitleById[title.id] = title
	if title.productKey then
		Cosmetics.ByProductKey[title.productKey] = { kind = "title", id = title.id }
	end
end

return Cosmetics
