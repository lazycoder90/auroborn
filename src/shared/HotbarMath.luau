--!strict
-- Hotbar 10 slot (M16, tinjauan pemilik): isi tas yang bisa dipakai langsung dengan tombol 1-9,0.
-- Murni: menyusun urutan slot dari data profil; klien hanya menggambar dan mengirim niat
-- (pilih bibit, UsePill, EatHerb, AttemptBreakthrough). Server tetap memeriksa semuanya.

local FurnaceMath = require(script.Parent.FurnaceMath)
local GardenMath = require(script.Parent.GardenMath)
local Herbs = require(script.Parent.Data.Herbs)
local ItemKey = require(script.Parent.ItemKey)
local Rarities = require(script.Parent.Data.Rarities)
local Sizes = require(script.Parent.Data.Sizes)

local HotbarMath = {}

HotbarMath.MaxSlots = 10

-- kind: "seed" | "pill_break" | "pill_qi" | "herb" (string: penyelesai lama melebarkan literal).
export type Slot = {
	kind: string,
	key: string, -- id herbal (seed), kunci pil ("breakthrough" / "qi|N"), atau kunci item herbal
	label: string,
	count: number,
	color: string, -- hex, dikonversi klien
	selected: boolean,
}

-- Warna slot yang bukan dari kelangkaan.
HotbarMath.Colors = {
	pill_break = "#C77DFF",
	pill_qi = "#7DC4FF",
}

-- Nama tombol angka -> indeks slot (One..Nine = 1..9, Zero = 10); nil bila bukan tombol angka.
local KEY_INDEX: { [string]: number } = {
	One = 1,
	Two = 2,
	Three = 3,
	Four = 4,
	Five = 5,
	Six = 6,
	Seven = 7,
	Eight = 8,
	Nine = 9,
	Zero = 10,
}

function HotbarMath.keyToIndex(keyName: unknown): number?
	if type(keyName) ~= "string" then
		return nil
	end
	return KEY_INDEX[keyName]
end

local function positiveInt(n: unknown): number
	if type(n) ~= "number" or n ~= n or n < 1 then
		return 0
	end
	return math.floor(n)
end

-- Urutan: Pil Terobosan -> bibit (kelangkaan naik, lalu urutan Herbs.List) -> Pil Qi (Qi naik)
-- -> herbal mentah (nilai jual turun) hanya bila tingkat masih boleh makan mentah. Maks MaxSlots.
function HotbarMath.build(
	seeds: { [string]: number },
	herbs: { [string]: number },
	pills: { [string]: number },
	tier: number,
	selectedSeed: string?
): { Slot }
	local slots: { Slot } = {}
	local function push(slot: Slot): boolean
		if #slots >= HotbarMath.MaxSlots then
			return false
		end
		table.insert(slots, slot)
		return true
	end

	local breakCount = positiveInt(pills[FurnaceMath.BREAKTHROUGH_KEY])
	if breakCount > 0 then
		push({
			kind = "pill_break",
			key = FurnaceMath.BREAKTHROUGH_KEY,
			label = "Breakthrough Pill",
			count = breakCount,
			color = HotbarMath.Colors.pill_break,
			selected = false,
		})
	end

	local seedList: { { herb: Herbs.Herb, count: number, order: number } } = {}
	for order, herb in Herbs.List do
		local count = positiveInt(seeds[herb.id])
		if count > 0 then
			table.insert(seedList, { herb = herb, count = count, order = order })
		end
	end
	table.sort(seedList, function(a, b)
		if a.herb.rarity ~= b.herb.rarity then
			return a.herb.rarity < b.herb.rarity
		end
		return a.order < b.order
	end)
	for _, entry in seedList do
		push({
			kind = "seed",
			key = entry.herb.id,
			label = `{entry.herb.name} seed`,
			count = entry.count,
			color = Rarities.get(entry.herb.rarity).color,
			selected = entry.herb.id == selectedSeed,
		})
	end

	local qiPills: { { key: string, qi: number, count: number } } = {}
	for key, count in pills do
		local info = FurnaceMath.parsePillKey(key)
		local n = positiveInt(count)
		if info and info.kind == "qi" and n > 0 then
			table.insert(qiPills, { key = key, qi = info.qi :: number, count = n })
		end
	end
	table.sort(qiPills, function(a, b)
		return a.qi < b.qi
	end)
	for _, pill in qiPills do
		push({
			kind = "pill_qi",
			key = pill.key,
			label = `Qi Pill +{pill.qi}`,
			count = pill.count,
			color = HotbarMath.Colors.pill_qi,
			selected = false,
		})
	end

	if FurnaceMath.canEatRaw(tier) then
		local herbList: { { key: string, parsed: ItemKey.Parsed, count: number, value: number } } =
			{}
		for key, count in herbs do
			local parsed = ItemKey.parse(key)
			local n = positiveInt(count)
			if parsed and n > 0 then
				table.insert(herbList, {
					key = key,
					parsed = parsed,
					count = n,
					value = GardenMath.sellValue(parsed.herbId, parsed.sizeId, parsed.mutationId),
				})
			end
		end
		table.sort(herbList, function(a, b)
			if a.value ~= b.value then
				return a.value > b.value
			end
			return a.key < b.key
		end)
		for _, entry in herbList do
			local herb = Herbs.get(entry.parsed.herbId)
			push({
				kind = "herb",
				key = entry.key,
				label = `{herb.name} ({Sizes.get(entry.parsed.sizeId).name})`,
				count = entry.count,
				color = Rarities.get(herb.rarity).color,
				selected = false,
			})
		end
	end

	return slots
end

return HotbarMath
