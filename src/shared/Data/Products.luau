--!strict
-- Produk Robux. `robloxId = 0` berarti belum dibuat di Creator Dashboard; produk dengan id 0
-- dinonaktifkan oleh Monetization (M8). Isi id setelah produk dibuat.
-- Tingkat kultivasi TIDAK dijual. Robux hanya membeli waktu dan gaya.

local Products = {}

export type Product = {
	key: string,
	kind: "product" | "gamepass",
	robloxId: number,
	name: string,
	description: string,
}

Products.List = {
	-- Developer product (sekali pakai)
	{
		key = "FinishTimer",
		kind = "product",
		robloxId = 0,
		name = "Finish Now",
		description = "Finish one growing, brewing, or hatching timer.",
	},
	{
		key = "FinishAllTimers",
		kind = "product",
		robloxId = 0,
		name = "Finish All",
		description = "Finish every running timer.",
	},
	{
		key = "RestockShop",
		kind = "product",
		robloxId = 0,
		name = "Restock Shop",
		description = "Refresh the seed shop stock now.",
	},
	{
		key = "RefillNest",
		kind = "product",
		robloxId = 0,
		name = "Refill Nests",
		description = "Refill the nests for the whole server.",
	},
	{
		key = "ProtectTalisman",
		kind = "product",
		robloxId = 0,
		name = "Protection Talisman",
		description = "Survive one guardian catch.",
	},
	{
		key = "RunPotion",
		kind = "product",
		robloxId = 0,
		name = "Swift Potion",
		description = "Run faster for 10 minutes.",
	},
	{
		key = "CallPhenomenon",
		kind = "product",
		robloxId = 0,
		name = "Call Phenomenon",
		description = "Summon a chosen heavenly phenomenon for the server.",
	},
	{
		key = "BreakthroughRetry",
		kind = "product",
		robloxId = 0,
		name = "Retry Breakthrough",
		description = "Skip the cooldown after a failed breakthrough.",
	},
	{
		key = "AntiFailTalisman",
		kind = "product",
		robloxId = 0,
		name = "Anti-Fail Talisman",
		description = "A failed breakthrough costs nothing.",
	},
	{
		key = "DoubleQi",
		kind = "product",
		robloxId = 0,
		name = "Double Qi",
		description = "2x Qi for 15 minutes.",
	},
	{
		key = "LuckPotion",
		kind = "product",
		robloxId = 0,
		name = "Luck Potion",
		description = "Better size and mutation odds for 15 minutes.",
	},
	{
		key = "StonePackSmall",
		kind = "product",
		robloxId = 0,
		name = "Spirit Stones (Small)",
		description = "A small pack of Spirit Stones.",
	},
	{
		key = "StonePackMedium",
		kind = "product",
		robloxId = 0,
		name = "Spirit Stones (Medium)",
		description = "A medium pack of Spirit Stones.",
	},
	{
		key = "StonePackLarge",
		kind = "product",
		robloxId = 0,
		name = "Spirit Stones (Large)",
		description = "A large pack of Spirit Stones.",
	},

	-- Kosmetik (permanen, produk sekali beli; murni gaya)
	{
		key = "CosmeticSwordNeedle",
		kind = "product",
		robloxId = 0,
		name = "Flying Sword: Needle",
		description = "A thin, long flying sword.",
	},
	{
		key = "CosmeticSwordBroad",
		kind = "product",
		robloxId = 0,
		name = "Flying Sword: Broadsword",
		description = "A wide, short flying sword.",
	},
	{
		key = "CosmeticAuraGold",
		kind = "product",
		robloxId = 0,
		name = "Aura Color: Golden Glow",
		description = "Tint your aura gold.",
	},
	{
		key = "CosmeticAuraCrimson",
		kind = "product",
		robloxId = 0,
		name = "Aura Color: Crimson Flame",
		description = "Tint your aura crimson.",
	},
	{
		key = "CosmeticAuraJade",
		kind = "product",
		robloxId = 0,
		name = "Aura Color: Jade Mist",
		description = "Tint your aura jade.",
	},
	{
		key = "CosmeticAuraAzure",
		kind = "product",
		robloxId = 0,
		name = "Aura Color: Azure Tide",
		description = "Tint your aura azure.",
	},
	{
		key = "CosmeticAuraViolet",
		kind = "product",
		robloxId = 0,
		name = "Aura Color: Violet Storm",
		description = "Tint your aura violet.",
	},
	{
		key = "CosmeticTitleSeeker",
		kind = "product",
		robloxId = 0,
		name = "Title: Seeker of the Dao",
		description = "Show a title above your head.",
	},
	{
		key = "CosmeticTitleHerbalist",
		kind = "product",
		robloxId = 0,
		name = "Title: Master Herbalist",
		description = "Show a title above your head.",
	},
	{
		key = "CosmeticTitleBeastTamer",
		kind = "product",
		robloxId = 0,
		name = "Title: Beast Tamer",
		description = "Show a title above your head.",
	},
	{
		key = "CosmeticTitleSwordSaint",
		kind = "product",
		robloxId = 0,
		name = "Title: Sword Saint",
		description = "Show a title above your head.",
	},

	-- Game pass (permanen)
	{
		key = "ExtraSlots",
		kind = "gamepass",
		robloxId = 0,
		name = "Extra Slots",
		description = "Extra plots, furnace and hatch slots.",
	},
	{
		key = "FasterTimers",
		kind = "gamepass",
		robloxId = 0,
		name = "Faster Timers",
		description = "Timers run 25% faster.",
	},
	{
		key = "SeeNextStock",
		kind = "gamepass",
		robloxId = 0,
		name = "Shop Foresight",
		description = "See the next shop stock.",
	},
	{
		key = "CarryTwo",
		kind = "gamepass",
		robloxId = 0,
		name = "Carry Two",
		description = "Carry two eggs at once.",
	},
	{
		key = "RunBoost",
		kind = "gamepass",
		robloxId = 0,
		name = "Swift Feet",
		description = "+20% run speed.",
	},
	{
		key = "AutoMeditate",
		kind = "gamepass",
		robloxId = 0,
		name = "Auto Meditate",
		description = "Meditate automatically.",
	},
	{
		key = "LongOffline",
		kind = "gamepass",
		robloxId = 0,
		name = "Long Seclusion",
		description = "Offline Qi cap 8h to 16h.",
	},
	{
		key = "LuckBoost",
		kind = "gamepass",
		robloxId = 0,
		name = "Fortune",
		description = "Slightly better odds of larger herb sizes (10% heavier weight on large sizes).",
	},
	{
		key = "SeasonPremium",
		kind = "gamepass",
		robloxId = 0,
		name = "Season Pass Premium",
		description = "Premium season reward track: more Spirit Stones and exclusive season auras and title. Never sells cultivation progress.",
	},
} :: { Product }

Products.ByKey = {} :: { [string]: Product }
for _, product in Products.List do
	assert(Products.ByKey[product.key] == nil, `Products: key ganda '{product.key}'`)
	Products.ByKey[product.key] = product
end

function Products.get(key: string): Product
	local product = Products.ByKey[key]
	assert(product, `Products.get: produk '{key}' tidak ada`)
	return product
end

function Products.isEnabled(key: string): boolean
	return Products.get(key).robloxId ~= 0
end

return Products
