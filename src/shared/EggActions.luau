--!strict
-- Perubahan data telur / altar / binatang sebagai fungsi murni (teruji di Lune); handler server hanya membungkus.
-- Tidak ada yield, jadi cek-lalu-terapkan tidak bisa disela.

local AlbumMath = require(script.Parent.AlbumMath)
local EggMath = require(script.Parent.EggMath)
local Nest = require(script.Parent.Data.Nest)
local ProductMath = require(script.Parent.ProductMath)
local UpgradeMath = require(script.Parent.UpgradeMath)

local EggActions = {}

export type Egg = EggMath.Egg
export type BeastItem = {
	beastId: string,
	rarity: number,
	sizeId: number,
	hatchedAt: number,
}
export type Incubation = {
	egg: Egg,
	startedAt: number,
	readyAt: number,
}
export type Data = {
	album: AlbumMath.State?, -- album koleksi (M15)
	tier: number,
	upgrades: { [string]: number }?,
	monetization: ProductMath.State?,
	eggs: { Egg },
	beasts: { BeastItem },
	hatchery: { [string]: Incubation },
	companion: number?, -- indeks di beasts yang mengikuti pemain; 0/nil = tidak ada (M15)
}

-- Memilih pendamping: indeks 1..#beasts mengaktifkan (indeks yang sama = melepas), 0 = melepas.
-- Alasan: bad_index (bukan bilangan bulat / di luar daftar).
function EggActions.setCompanion(data: Data, index: unknown): (boolean, string?)
	if type(index) ~= "number" or index ~= index or index ~= math.floor(index) then
		return false, "bad_index"
	end
	if index < 0 or index > #data.beasts then
		return false, "bad_index"
	end
	data.companion = if index == 0 or data.companion == index then 0 else index
	return true, nil
end

-- Binatang pendamping aktif (nil bila tidak ada / indeks tidak valid).
function EggActions.companionBeast(data: Data): BeastItem?
	local index = data.companion
	if type(index) ~= "number" then
		return nil
	end
	return data.beasts[index]
end

-- Memasukkan telur ke tas. Mengembalikan (berhasil, alasan).
function EggActions.addEgg(data: Data, egg: Egg): (boolean, string?)
	if not EggMath.isValidEgg(egg) then
		return false, "bad_egg"
	end
	if #data.eggs >= Nest.MaxEggs then
		return false, "eggs_full"
	end
	table.insert(data.eggs, { beastId = egg.beastId, rarity = egg.rarity, sizeId = egg.sizeId })
	return true, nil
end

-- Menaruh telur dari tas (indeks) ke slot altar. Alasan: bad_slot, bad_egg, occupied.
function EggActions.place(
	data: Data,
	eggIndex: number,
	slot: number,
	now: number,
	speed: number?
): (boolean, string?)
	if type(slot) ~= "number" or slot ~= slot or slot ~= math.floor(slot) then
		return false, "bad_slot"
	end
	if
		slot < 1
		or slot
			> EggMath.hatchSlots(
				UpgradeMath.level(data, "altar"),
				ProductMath.hasPass(data.monetization, "ExtraSlots")
			)
	then
		return false, "bad_slot"
	end
	if
		type(eggIndex) ~= "number"
		or eggIndex ~= eggIndex
		or eggIndex ~= math.floor(eggIndex)
		or data.eggs[eggIndex] == nil
	then
		return false, "bad_egg"
	end
	local key = tostring(slot)
	if data.hatchery[key] ~= nil then
		return false, "occupied"
	end
	local egg = table.remove(data.eggs, eggIndex) :: Egg
	data.hatchery[key] = {
		egg = egg,
		startedAt = now,
		readyAt = now + EggMath.hatchSeconds(egg, speed),
	}
	return true, nil
end

-- Mengambil binatang yang sudah menetas dari slot. Mengembalikan (binatang?, alasan).
-- Alasan: bad_slot, empty, not_ready, beasts_full (telur tetap di altar, tidak hilang).
function EggActions.collect(data: Data, slot: number, now: number): (BeastItem?, string?)
	if type(slot) ~= "number" or slot ~= slot or slot ~= math.floor(slot) then
		return nil, "bad_slot"
	end
	local key = tostring(slot)
	local inc = data.hatchery[key]
	if inc == nil then
		return nil,
			if slot >= 1
					and slot
						<= EggMath.hatchSlots(
							UpgradeMath.level(data, "altar"),
							ProductMath.hasPass(data.monetization, "ExtraSlots")
						)
				then "empty"
				else "bad_slot"
	end
	if now < inc.readyAt then
		return nil, "not_ready"
	end
	if #data.beasts >= Nest.MaxBeasts then
		return nil, "beasts_full"
	end
	local beast: BeastItem = {
		beastId = inc.egg.beastId,
		rarity = inc.egg.rarity,
		sizeId = inc.egg.sizeId,
		hatchedAt = now,
	}
	data.hatchery[key] = nil
	table.insert(data.beasts, beast)
	AlbumMath.noteBeast(data, beast.beastId, beast.rarity)
	return beast, nil
end

-- Jumlah Qi per detik dari semua binatang yang dimiliki, dibatasi EggMath.capQiPerSecond (M12).
function EggActions.totalQiPerSecond(data: Data): number
	local total = 0
	for _, beast in data.beasts do
		total += EggMath.qiPerSecond(beast)
	end
	return EggMath.capQiPerSecond(total, data.tier)
end

-- Sarang: daftar telur yang tersedia. Murni; waktu diteruskan dari luar.
export type NestState = {
	beastId: string,
	eggs: { Egg },
	lastRefillAt: number,
}

function EggActions.refillNest(nest: NestState, now: number, rng: (() -> number)?)
	nest.eggs = {}
	for _ = 1, Nest.EggsPerNest do
		table.insert(nest.eggs, EggMath.rollEgg(nest.beastId, rng))
	end
	nest.lastRefillAt = now
end

-- Waktunya isi ulang? (jam mundur dianggap belum waktunya)
function EggActions.refillDue(nest: NestState, now: number): boolean
	return now - nest.lastRefillAt >= Nest.RefillSeconds
end

-- Mengambil satu telur dari sarang (yang pertama). nil bila kosong.
function EggActions.takeFromNest(nest: NestState): Egg?
	return table.remove(nest.eggs, 1)
end

-- Mengembalikan telur ke sarang (pembawa tertangkap); tidak melebihi jumlah isi ulang.
-- Mengembalikan true bila telur benar-benar masuk (false bila sarang sudah penuh karena isi ulang).
function EggActions.returnToNest(nest: NestState, egg: Egg): boolean
	if #nest.eggs < Nest.EggsPerNest and EggMath.isValidEgg(egg) then
		table.insert(nest.eggs, egg)
		return true
	end
	return false
end

return EggActions
