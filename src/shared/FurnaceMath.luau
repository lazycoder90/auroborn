--!strict
-- Rumus tungku murni: kapasitas slot, nilai dan waktu seduh pil, kunci pil, resep terobosan.

local Furnace = require(script.Parent.Data.Furnace)
local Herbs = require(script.Parent.Data.Herbs)
local Mutations = require(script.Parent.Data.Mutations)
local Sizes = require(script.Parent.Data.Sizes)
local Upgrades = require(script.Parent.Data.Upgrades)

local FurnaceMath = {}

FurnaceMath.BREAKTHROUGH_KEY = "breakthrough" -- sama dengan CultivationMath.BREAKTHROUGH_PILL

export type PillInfo = { kind: "qi" | "breakthrough", qi: number? }

-- Jumlah slot tungku: 0 sebelum tungku terbuka (tier), lalu menurut level upgrade tungku (M22) + bonus game pass.
function FurnaceMath.slotCapacity(tier: number, furnaceLevel: number, extraSlots: boolean?): number
	if tier < Furnace.UnlockTier then
		return 0
	end
	local levels = Upgrades.get("furnace").levels
	local slots = levels[math.clamp(math.floor(furnaceLevel), 1, #levels)].capacity
	if extraSlots == true then
		slots += Upgrades.PassBonus.furnace
	end
	return math.min(slots, Furnace.MaxSlots)
end

-- Qi satu pil dari satu herbal (bulat >= 1).
function FurnaceMath.qiPillValue(herbId: string, sizeId: number, mutationId: string?): number
	local value = Herbs.get(herbId).pillQi * Sizes.get(sizeId).valueMult
	if mutationId ~= nil then
		value *= Mutations.get(mutationId).valueMult
	end
	return math.max(1, math.floor(value))
end

-- Qi dari memakan herbal mentah (hanya tingkat <= RawHerbMaxTier).
function FurnaceMath.rawQiValue(herbId: string, sizeId: number, mutationId: string?): number
	return math.max(
		1,
		math.floor(FurnaceMath.qiPillValue(herbId, sizeId, mutationId) * Furnace.RawHerbEfficiency)
	)
end

function FurnaceMath.canEatRaw(tier: number): boolean
	return tier <= Furnace.RawHerbMaxTier
end

-- Lama seduh pil Qi (detik, bulat >= 1). `speedMultiplier` > 1 mempercepat (game pass, M8).
function FurnaceMath.brewSeconds(
	herbId: string,
	sizeId: number,
	speedMultiplier: number?,
	batch: number?
): number
	local speed = speedMultiplier or 1
	if speed ~= speed or speed <= 0 then
		speed = 1
	end
	local base = Herbs.get(herbId).growSeconds * Furnace.QiBrewFactor * Sizes.get(sizeId).timeMult
	-- Borongan (M22): waktu x jumlah herbal, jadi tungku tidak menciptakan Qi baru (hanya mengurangi bolak-balik).
	return math.max(1, math.floor(base * math.max(1, batch or 1) / speed))
end

function FurnaceMath.breakthroughRecipe(fromTier: number): Furnace.Recipe?
	return Furnace.BreakthroughRecipes[fromTier]
end

function FurnaceMath.qiPillKey(qi: number): string
	return `qi|{qi}`
end

-- Mengurai kunci pil dan memvalidasi bentuk KANONIK ("qi|18", "breakthrough"). nil bila tidak valid.
function FurnaceMath.parsePillKey(key: unknown): PillInfo?
	if type(key) ~= "string" or #key > 32 then
		return nil
	end
	if key == FurnaceMath.BREAKTHROUGH_KEY then
		return { kind = "breakthrough", qi = nil }
	end
	local amountText = string.match(key, "^qi|(%d+)$")
	if amountText == nil then
		return nil
	end
	local amount = tonumber(amountText)
	if
		amount == nil
		or amount < 1
		or amount ~= math.floor(amount)
		or FurnaceMath.qiPillKey(amount) ~= key
	then
		return nil
	end
	return { kind = "qi", qi = amount }
end

return FurnaceMath
