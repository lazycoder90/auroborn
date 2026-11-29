--!strict
-- Validasi MURNI perintah panel Elder (tanpa layanan Roblox, teruji di Lune). Mengubah masukan klien yang tidak tepercaya
-- menjadi perintah ternormalisasi, atau menolaknya dengan alasan. Siapa yang BOLEH memakainya diputuskan server (Admin).

local EggMath = require(script.Parent.EggMath)
local Herbs = require(script.Parent.Data.Herbs)
local Phenomena = require(script.Parent.Data.Phenomena)

local ElderMath = {}

ElderMath.MaxQi = 1e6
ElderMath.MaxStones = 1e6
ElderMath.MaxSeeds = 100
ElderMath.MaxAnnounce = 120
ElderMath.MaxReason = 80

export type Command = {
	action: string,
	userId: number?,
	amount: number?,
	id: string?,
	text: string?,
	egg: { beastId: string, rarity: number, sizeId: number }?,
}

local function isInt(v: unknown, min: number, max: number): boolean
	return type(v) == "number" and v == v and v == math.floor(v) and v >= min and v <= max
end

-- Membuang karakter kontrol, merapikan spasi tepi. nil bila kosong setelah dirapikan atau terlalu panjang.
function ElderMath.cleanText(value: unknown, maxLength: number): string?
	if type(value) ~= "string" or #value > maxLength * 4 then
		return nil
	end
	local cleaned = string.gsub(value, "[%c]", "")
	cleaned = string.match(cleaned, "^%s*(.-)%s*$") or ""
	if cleaned == "" or utf8.len(cleaned) == nil or (utf8.len(cleaned) :: number) > maxLength then
		return nil
	end
	return cleaned
end

local function make(fields: Command): (Command?, string?)
	return fields, nil
end

-- Mengembalikan (perintah ternormalisasi, nil) atau (nil, alasan).
function ElderMath.validate(action: unknown, args: unknown): (Command?, string?)
	if type(action) ~= "string" then
		return nil, "bad_request"
	end
	local name: string = action
	local a: { [string]: unknown } = if type(args) == "table" then args :: any else {}
	if args ~= nil and type(args) ~= "table" then
		return nil, "bad_request"
	end

	if action == "refillNests" or action == "restockShop" or action == "kingConfirm" then
		return make({ action = name })
	elseif action == "phenomenon" then
		local id = a.id
		if type(id) ~= "string" or Phenomena.ById[id] == nil then
			return nil, "bad_param"
		end
		return make({ action = name, id = id })
	elseif action == "announce" then
		local text = ElderMath.cleanText(a.text, ElderMath.MaxAnnounce)
		if text == nil then
			return nil, "bad_param"
		end
		return make({ action = name, text = text })
	end

	-- Aksi yang menarget satu pemain
	if not isInt(a.userId, 1, 1e12) then
		return nil, "bad_param"
	end
	local userId = a.userId :: number
	if action == "kingDisqualify" then
		return make({ action = name, userId = userId })
	end
	if action == "giveQi" then
		if not isInt(a.amount, 1, ElderMath.MaxQi) then
			return nil, "bad_param"
		end
		return make({ action = name, userId = userId, amount = a.amount :: number })
	elseif action == "giveStones" then
		if not isInt(a.amount, 1, ElderMath.MaxStones) then
			return nil, "bad_param"
		end
		return make({ action = name, userId = userId, amount = a.amount :: number })
	elseif action == "giveSeed" then
		local herbId = a.id
		if
			type(herbId) ~= "string"
			or Herbs.ById[herbId] == nil
			or not isInt(a.amount, 1, ElderMath.MaxSeeds)
		then
			return nil, "bad_param"
		end
		return make({ action = name, userId = userId, id = herbId, amount = a.amount :: number })
	elseif action == "giveEgg" then
		local egg = { beastId = a.beastId, rarity = a.rarity, sizeId = a.sizeId }
		if not EggMath.isDroppableEgg(egg) then
			return nil, "bad_param"
		end
		return make({
			action = name,
			userId = userId,
			egg = {
				beastId = egg.beastId :: string,
				rarity = egg.rarity :: number,
				sizeId = egg.sizeId :: number,
			},
		})
	elseif action == "kick" then
		local reason = "Removed by an Elder"
		if a.text ~= nil then
			local cleaned = ElderMath.cleanText(a.text, ElderMath.MaxReason)
			if cleaned == nil then
				return nil, "bad_param"
			end
			reason = cleaned
		end
		return make({ action = name, userId = userId, text = reason })
	end
	return nil, "unknown_action"
end

return ElderMath
