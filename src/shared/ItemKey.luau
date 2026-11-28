--!strict
-- Kunci item herbal hasil panen di inventori: "herbId|sizeId|mutationId" (mutasi "none" bila tidak ada).
-- Satu kunci = satu jenis nilai; jumlahnya disimpan di data.herbs[kunci].

local Herbs = require(script.Parent.Data.Herbs)
local Mutations = require(script.Parent.Data.Mutations)
local Sizes = require(script.Parent.Data.Sizes)

local ItemKey = {}

export type Parsed = {
	herbId: string,
	sizeId: number,
	mutationId: string?,
}

local NONE = "none"

function ItemKey.make(herbId: string, sizeId: number, mutationId: string?): string
	return `{herbId}|{sizeId}|{mutationId or NONE}`
end

-- Mengurai dan MEMVALIDASI kunci. Mengembalikan nil bila bentuknya salah atau merujuk data yang tidak ada.
function ItemKey.parse(key: unknown): Parsed?
	if type(key) ~= "string" or #key > 64 then
		return nil
	end
	local parts = string.split(key, "|")
	if #parts ~= 3 then
		return nil
	end
	local herbId, sizeText, mutationText = parts[1], parts[2], parts[3]
	if Herbs.ById[herbId] == nil then
		return nil
	end
	local sizeId = tonumber(sizeText)
	if sizeId == nil or sizeId ~= math.floor(sizeId) or Sizes.List[sizeId] == nil then
		return nil
	end
	if mutationText ~= NONE and Mutations.ById[mutationText] == nil then
		return nil
	end
	local parsed: Parsed = {
		herbId = herbId,
		sizeId = sizeId,
		mutationId = if mutationText == NONE then nil else mutationText,
	}
	-- Hanya bentuk kanonik yang diterima: "0x3", "3.0", "03", " 3 " dan "+3" bisa lolos tonumber tetapi
	-- akan menjadi tumpukan terpisah dari kunci yang sama secara makna.
	if ItemKey.make(herbId, sizeId, parsed.mutationId) ~= key then
		return nil
	end
	return parsed
end

return ItemKey
