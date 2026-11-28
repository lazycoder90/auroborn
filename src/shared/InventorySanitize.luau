--!strict
-- Memperbaiki data ekonomi/inventori saat dimuat: tidak pernah melempar galat, mengembalikan daftar
-- yang diperbaiki. NaN, tak hingga, negatif, ID asing, dan kunci rusak dibuang atau dibatasi.
-- Mencegah data lama/rusak/diedit memuat angka sampah, dan mencegah NaN tersimpan.

local Config = require(script.Parent.Config)
local Herbs = require(script.Parent.Data.Herbs)
local ItemKey = require(script.Parent.ItemKey)
local Mutations = require(script.Parent.Data.Mutations)
local Sizes = require(script.Parent.Data.Sizes)

local InventorySanitize = {}

-- Angka valid >= 0, bulat, dibatasi `max`. Selain itu 0.
function InventorySanitize.amount(value: unknown, max: number): number
	if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
		return 0
	end
	return math.clamp(math.floor(value), 0, max)
end

local function sanitizeCountMap(
	map: unknown,
	isValidKey: (string) -> boolean,
	label: string,
	repairs: { string }
): { [string]: number }
	local out: { [string]: number } = {}
	if type(map) ~= "table" then
		if map ~= nil then
			table.insert(repairs, `{label}: bukan tabel, dikosongkan`)
		end
		return out
	end
	for key, value in map :: { [any]: any } do
		if type(key) ~= "string" or not isValidKey(key) then
			table.insert(repairs, `{label}: kunci tidak valid dibuang`)
		else
			local count = InventorySanitize.amount(value, Config.MaxItemCount)
			if count ~= value then
				table.insert(repairs, `{label}.{key}: jumlah diperbaiki`)
			end
			if count > 0 then
				out[key] = count
			end
		end
	end
	return out
end

local function validPlot(plot: any): boolean
	if type(plot) ~= "table" then
		return false
	end
	if Herbs.ById[plot.herbId] == nil then
		return false
	end
	if type(plot.sizeId) ~= "number" or Sizes.List[plot.sizeId] == nil then
		return false
	end
	for _, field in { "plantedAt", "readyAt" } do
		local v = plot[field]
		if type(v) ~= "number" or v ~= v or v == math.huge or v == -math.huge then
			return false
		end
	end
	if plot.mutationId ~= nil and Mutations.ById[plot.mutationId] == nil then
		return false
	end
	return true
end

-- Memperbaiki `data` di tempat. Mengembalikan daftar perbaikan (kosong bila data sudah bersih).
function InventorySanitize.repair(data: { [string]: any }): { string }
	local repairs: { string } = {}

	local stones = InventorySanitize.amount(data.spiritStones, Config.MaxStones)
	if stones ~= data.spiritStones then
		table.insert(repairs, "spiritStones diperbaiki")
	end
	data.spiritStones = stones

	data.seeds = sanitizeCountMap(data.seeds, function(k)
		return Herbs.ById[k] ~= nil
	end, "seeds", repairs)
	data.herbs = sanitizeCountMap(data.herbs, function(k)
		return ItemKey.parse(k) ~= nil
	end, "herbs", repairs)

	local plots: { [string]: any } = {}
	if type(data.plots) == "table" then
		for key, plot in data.plots :: { [any]: any } do
			local index = tonumber(key)
			if
				type(key) == "string"
				and index ~= nil
				and index == math.floor(index)
				and index >= 1
				and index <= Config.PlotsPerIsland
				and key == tostring(index) -- hanya bentuk kanonik ("1".."6"); "1.0", "0x2", " 2 " dibuang
				and validPlot(plot)
			then
				plots[key] = plot
			else
				table.insert(repairs, `plots.{tostring(key)}: petak tidak valid dibuang`)
			end
		end
	elseif data.plots ~= nil then
		table.insert(repairs, "plots: bukan tabel, dikosongkan")
	end
	data.plots = plots

	return repairs
end

return InventorySanitize
