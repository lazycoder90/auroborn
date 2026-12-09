--!strict
-- Rumus murni telur dan binatang (tanpa layanan Roblox, teruji di Lune).

local Beasts = require(script.Parent.Data.Beasts)
local Config = require(script.Parent.Config)
local Nest = require(script.Parent.Data.Nest)
local Rarities = require(script.Parent.Data.Rarities)
local Realms = require(script.Parent.Data.Realms)
local Sizes = require(script.Parent.Data.Sizes)
local Upgrades = require(script.Parent.Data.Upgrades)
local WeightedRandom = require(script.Parent.Util.WeightedRandom)

local EggMath = {}

export type Egg = {
	beastId: string,
	rarity: number,
	sizeId: number,
}

-- Undi telur untuk sarang `beastId`. `rng` menghasilkan 0 <= x < 1 (bawaan math.random).
function EggMath.rollEgg(beastId: string, rng: (() -> number)?): Egg
	local weights = Nest.RarityWeights[beastId]
	assert(weights, `EggMath.rollEgg: sarang '{beastId}' tidak ada`)
	local entries = {}
	for _, w in weights do
		table.insert(entries, { item = w.rarity, weight = w.weight })
	end
	local rarity = WeightedRandom.pick(entries, rng)
	local sizeId = WeightedRandom.pick(Sizes.weightedEntries(), rng)
	return { beastId = beastId, rarity = rarity, sizeId = sizeId }
end

-- Bentuk telur valid? (dipakai sanitasi dan validasi server). LONGGAR terhadap kelangkaan: binatang dan kelangkaan harus
-- dikenal, tetapi kelangkaan tidak harus yang kini dijatuhkan sarangnya, supaya penyetelan bobot sarang (M11) tidak
-- menghapus telur/binatang yang sah milik pemain.
function EggMath.isValidEgg(value: unknown): boolean
	if type(value) ~= "table" then
		return false
	end
	local egg = value :: any
	return type(egg.beastId) == "string"
		and Beasts.ById[egg.beastId] ~= nil
		and Nest.RarityWeights[egg.beastId] ~= nil
		and type(egg.rarity) == "number"
		and Rarities.List[egg.rarity] ~= nil
		and egg.rarity == math.floor(egg.rarity)
		and type(egg.sizeId) == "number"
		and Sizes.List[egg.sizeId] ~= nil
		and egg.sizeId == math.floor(egg.sizeId)
end

-- Telur yang BISA dijatuhkan sarang binatangnya (kelangkaan ada di bobot sarang). Dipakai untuk MEMBUAT telur baru
-- (hadiah Elder), bukan untuk memeriksa telur yang sudah dimiliki.
function EggMath.isDroppableEgg(value: unknown): boolean
	if not EggMath.isValidEgg(value) then
		return false
	end
	local egg = value :: any
	for _, w in Nest.RarityWeights[egg.beastId] do
		if w.rarity == egg.rarity then
			return true
		end
	end
	return false
end

-- Sarang terbuka mulai tingkat kultivasi tertentu (Beasts.unlockTier).
function EggMath.nestUnlocked(beastId: string, tier: number): boolean
	local beast = Beasts.ById[beastId]
	return beast ~= nil and Nest.RarityWeights[beastId] ~= nil and tier >= beast.unlockTier
end

-- Jumlah slot altar tetas menurut level upgrade altar (M22) + bonus game pass.
function EggMath.hatchSlots(altarLevel: number, extraSlots: boolean?): number
	local levels = Upgrades.get("altar").levels
	local slots = levels[math.clamp(math.floor(altarLevel), 1, #levels)].capacity
	if extraSlots == true then
		slots += Upgrades.PassBonus.altar
	end
	return math.min(slots, Nest.HatchSlotsMax)
end

-- Lama tetas (detik, bulat >= 1): baseHatchSeconds x size.timeMult / kecepatan.
function EggMath.hatchSeconds(egg: Egg, speedMultiplier: number?): number
	local speed = speedMultiplier or 1
	if speed ~= speed or speed <= 0 then
		speed = 1
	end
	local beast = Beasts.get(egg.beastId)
	return math.max(1, math.floor(beast.baseHatchSeconds * Sizes.get(egg.sizeId).timeMult / speed))
end

-- Qi per detik satu binatang: base x kelangkaan x ukuran.
function EggMath.qiPerSecond(item: Egg): number
	local beast = Beasts.get(item.beastId)
	return beast.baseQiPerSecond
		* Rarities.get(item.rarity).beastQiMult
		* Sizes.get(item.sizeId).beastQiMult
end

-- Batas Qi/detik total semua binatang bagi pemain di `tier` (BeastQiCapFraction x laju Qi/jam target tingkat itu).
function EggMath.capQiPerSecond(total: number, tier: number): number
	if total ~= total or total < 0 then
		return 0
	end
	local cap = Realms.expectedQiPerHour(math.clamp(math.floor(tier), 1, Realms.TierCount))
		* Config.BeastQiCapFraction
		/ 3600
	return math.min(total, cap)
end

-- Kunci atribut Player "Companion" (M15): "beastId:rarity:sizeId". Klien menggambar pendamping dari kunci ini.
function EggMath.companionKey(egg: Egg): string
	return `{egg.beastId}:{egg.rarity}:{egg.sizeId}`
end

-- Membaca kunci pendamping; nil bila bentuknya salah atau isinya bukan telur/binatang valid.
function EggMath.parseCompanionKey(key: unknown): Egg?
	if type(key) ~= "string" then
		return nil
	end
	local beastId, rarity, sizeId = string.match(key, "^([%w_]+):(%d+):(%d+)$")
	if beastId == nil then
		return nil
	end
	local egg = { beastId = beastId, rarity = tonumber(rarity), sizeId = tonumber(sizeId) }
	return if EggMath.isValidEgg(egg) then (egg :: any) :: Egg else nil
end

return EggMath
