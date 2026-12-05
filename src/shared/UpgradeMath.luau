--!strict
-- Upgrade stasiun murni (M22): level, cek, beli (tanpa yield, tanpa layanan Roblox; teruji di Lune).
-- Server membungkusnya (server/Upgrades) dengan laju, bentuk, jarak, dan sinkron dunia.

local Upgrades = require(script.Parent.Data.Upgrades)

local UpgradeMath = {}

-- Holder: cukup untuk membaca level/efek; Data: untuk cek dan beli (butuh Stone).
export type Holder = { tier: number, upgrades: { [string]: number }? }
export type Data = { tier: number, spiritStones: number, upgrades: { [string]: number }? }

local function isKind(kind: unknown): boolean
	return type(kind) == "string" and Upgrades.Stations[kind :: string] ~= nil
end
UpgradeMath.isKind = isKind

-- Level setara kapasitas lama sebelum M22 (tier >= 4 membuka 6 petak, 2 slot tungku, 2 slot tetas). Dipakai migrasi
-- profil v1 -> v2 dan sebagai nilai bawaan bila data belum punya `upgrades` (mis. fixture lama).
function UpgradeMath.legacyLevels(tier: number): { [string]: number }
	local old = if type(tier) == "number" and tier >= 4 then 2 else 1
	return { garden = old, furnace = old, altar = old }
end

-- Level stasiun (1..MaxLevel). Nilai rusak dijepit; tanpa `upgrades` -> level setara kapasitas lama.
function UpgradeMath.level(data: Holder, kind: string): number
	local levels = data.upgrades
	local value = if levels then levels[kind] else nil
	if type(value) ~= "number" or value ~= value then
		value = UpgradeMath.legacyLevels(data.tier)[kind] or 1
	end
	return math.clamp(math.floor(value :: number), 1, Upgrades.MaxLevel)
end

function UpgradeMath.effect(data: Holder, kind: string): Upgrades.Level
	return Upgrades.get(kind).levels[UpgradeMath.level(data, kind)]
end

-- Herbal sejenis per seduhan di tungku (>= 1) dan pengali kecepatan tungku / altar (>= 1).
function UpgradeMath.furnaceBatch(data: Holder): number
	return UpgradeMath.effect(data, "furnace").batch or 1
end
function UpgradeMath.speed(data: Holder, kind: string): number
	return UpgradeMath.effect(data, kind).speed or 1
end

-- Level berikutnya atau nil bila sudah maksimum.
function UpgradeMath.nextLevel(data: Holder, kind: string): (number?, Upgrades.Level?)
	local level = UpgradeMath.level(data, kind)
	if level >= Upgrades.MaxLevel then
		return nil, nil
	end
	return level + 1, Upgrades.get(kind).levels[level + 1]
end

-- Teks efek satu level untuk antarmuka (bahasa Inggris, seperti UI lain): "6 plots", "3 slots, brew 3 herbs at once".
function UpgradeMath.effectText(kind: string, level: number): string
	local levels = Upgrades.get(kind).levels
	local lv = levels[math.clamp(math.floor(level), 1, #levels)]
	local parts = { `{lv.capacity} {if kind == "garden" then "plots" else "slots"}` }
	if lv.batch ~= nil and lv.batch > 1 then
		table.insert(parts, `brew {lv.batch} herbs per slot`)
	end
	if lv.speed ~= nil and lv.speed > 1 then
		table.insert(parts, `{math.floor((lv.speed - 1) * 100 + 0.5)}% faster`)
	end
	return table.concat(parts, ", ")
end

-- Bisa dibeli? `nearShrineId` = id kuil yang sedang didekati pemain (dihitung server dari posisi), nil = tidak dekat.
-- Alasan: bad_kind, max_level, tier_too_low, wrong_shrine, not_enough_stones.
function UpgradeMath.check(data: Data, kind: string, nearShrineId: number?): (boolean, string?)
	if not isKind(kind) then
		return false, "bad_kind"
	end
	local _, nextLevel = UpgradeMath.nextLevel(data, kind)
	if nextLevel == nil then
		return false, "max_level"
	end
	if data.tier < nextLevel.minTier then
		return false, "tier_too_low"
	end
	if nextLevel.shrine ~= nil and nearShrineId ~= nextLevel.shrine then
		return false, "wrong_shrine"
	end
	if data.spiritStones ~= data.spiritStones or data.spiritStones < nextLevel.cost then
		return false, "not_enough_stones"
	end
	return true, nil
end

-- Cek + terapkan (tanpa yield): kurangi Stone, naikkan level. Mengembalikan (berhasil, alasan, level baru).
function UpgradeMath.purchase(
	data: Data,
	kind: string,
	nearShrineId: number?
): (boolean, string?, number?)
	local ok, reason = UpgradeMath.check(data, kind, nearShrineId)
	if not ok then
		return false, reason, nil
	end
	local nextIndex, nextLevel = UpgradeMath.nextLevel(data, kind)
	data.spiritStones -= (nextLevel :: Upgrades.Level).cost
	if data.upgrades == nil then
		data.upgrades = UpgradeMath.legacyLevels(data.tier)
	end
	(data.upgrades :: { [string]: number })[kind] = nextIndex :: number
	return true, nil, nextIndex
end

return UpgradeMath
