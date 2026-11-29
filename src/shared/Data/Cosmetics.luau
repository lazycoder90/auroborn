--!strict
-- Kosmetik berbayar (M9): warna aura dan gelar teks. Murni gaya: tidak mengubah kekuatan atau kecepatan.
-- Dibeli lewat produk Robux sekali pakai (jalur M8), kepemilikan permanen di profil. Bentuk pedang menunggu aset model.

local Cosmetics = {}

export type AuraColor = { id: string, name: string, color: string, productKey: string }
export type Title = { id: string, text: string, productKey: string }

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
} :: { AuraColor }

Cosmetics.Titles = {
	{ id = "seeker", text = "Seeker of the Dao", productKey = "CosmeticTitleSeeker" },
	{ id = "herbalist", text = "Master Herbalist", productKey = "CosmeticTitleHerbalist" },
	{ id = "beastmaster", text = "Beast Tamer", productKey = "CosmeticTitleBeastTamer" },
	{ id = "sword_saint", text = "Sword Saint", productKey = "CosmeticTitleSwordSaint" },
} :: { Title }

-- productKey -> { kind = "aura" | "title", id }
Cosmetics.ByProductKey = {} :: { [string]: { kind: string, id: string } }
Cosmetics.AuraById = {} :: { [string]: AuraColor }
Cosmetics.TitleById = {} :: { [string]: Title }
for _, aura in Cosmetics.AuraColors do
	Cosmetics.AuraById[aura.id] = aura
	Cosmetics.ByProductKey[aura.productKey] = { kind = "aura", id = aura.id }
end
for _, title in Cosmetics.Titles do
	Cosmetics.TitleById[title.id] = title
	Cosmetics.ByProductKey[title.productKey] = { kind = "title", id = title.id }
end

return Cosmetics
