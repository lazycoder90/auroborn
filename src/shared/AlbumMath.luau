--!strict
-- Hitungan murni album koleksi (M15): pencatatan penemuan, persentase halaman, klaim tonggak. Tanpa layanan Roblox.

local AlbumData = require(script.Parent.Data.Album)
local Config = require(script.Parent.Config)
local Cosmetics = require(script.Parent.Data.Cosmetics)
local Herbs = require(script.Parent.Data.Herbs)
local ItemKey = require(script.Parent.ItemKey)
local Mutations = require(script.Parent.Data.Mutations)
local Nest = require(script.Parent.Data.Nest)

local AlbumMath = {}

export type State = {
	herbs: { [string]: { [string]: boolean } }, -- herbId -> { ["normal"|mutationId] = true }
	beasts: { [string]: { [string]: boolean } }, -- beastId -> { [tostring(kelangkaan)] = true }
	claimed: { [string]: boolean },
}

-- Bentuk data pemain yang disentuh album (subset profil).
export type Data = {
	album: State?,
	spiritStones: number,
	herbs: { [string]: number }?,
	beasts: { { beastId: string, rarity: number } }?,
	monetization: { cosmetics: { owned: { [string]: boolean } } }?,
}

function AlbumMath.newState(): State
	return { herbs = {}, beasts = {}, claimed = {} }
end

local function herbVariant(mutationId: string?): string
	return if mutationId == nil then "normal" else mutationId
end

local function validHerbVariant(herbId: string, variant: string): boolean
	return Herbs.ById[herbId] ~= nil and (variant == "normal" or Mutations.ById[variant] ~= nil)
end

local function validBeastRarity(beastId: string, rarity: number): boolean
	local list = Nest.RarityWeights[beastId]
	if list == nil then
		return false
	end
	for _, entry in list do
		if entry.rarity == rarity then
			return true
		end
	end
	return false
end

-- Mencatat herbal yang dipanen (idempotent). Aman bila `album` belum ada (data uji lama).
function AlbumMath.noteHerb(data: { album: State? }, herbId: string, mutationId: string?)
	local album = data.album
	local variant = herbVariant(mutationId)
	if album == nil or not validHerbVariant(herbId, variant) then
		return
	end
	local page = album.herbs[herbId]
	if page == nil then
		page = {}
		album.herbs[herbId] = page
	end
	(page :: any)[variant] = true
end

function AlbumMath.noteBeast(data: { album: State? }, beastId: string, rarity: number)
	local album = data.album
	if album == nil or not validBeastRarity(beastId, rarity) then
		return
	end
	local page = album.beasts[beastId]
	if page == nil then
		page = {}
		album.beasts[beastId] = page
	end
	(page :: any)[tostring(rarity)] = true
end

-- Isi dari inventaris yang sudah ada (profil lama): herbal dan binatang yang dimiliki.
function AlbumMath.backfill(data: Data)
	local album = data.album
	if album == nil then
		return
	end
	local herbs = data.herbs
	if herbs then
		for key in herbs do
			local parsed = ItemKey.parse(key)
			if parsed then
				AlbumMath.noteHerb(data :: any, parsed.herbId, parsed.mutationId)
			end
		end
	end
	local beasts = data.beasts
	if beasts then
		for _, beast in beasts do
			AlbumMath.noteBeast(data :: any, beast.beastId, beast.rarity)
		end
	end
end

-- Daftar entri tiap halaman (kunci tetap, urutan data). Cosmetics: hanya yang tidak dijual (hadiah realm/musim).
function AlbumMath.entries(page: string): { string }
	local out = {}
	if page == "herbs" then
		for _, herb in Herbs.List do
			table.insert(out, `{herb.id}|normal`)
			for _, mutation in Mutations.List do
				table.insert(out, `{herb.id}|{mutation.id}`)
			end
		end
	elseif page == "beasts" then
		for _, beastId in Nest.BeastIds do
			for _, entry in Nest.RarityWeights[beastId] do
				table.insert(out, `{beastId}|{entry.rarity}`)
			end
		end
	elseif page == "cosmetics" then
		for _, aura in Cosmetics.AuraColors do
			local key = `aura:{aura.id}`
			if aura.productKey == nil and not AlbumData.ExcludedCosmetics[key] then
				table.insert(out, key)
			end
		end
		for _, title in Cosmetics.Titles do
			local key = `title:{title.id}`
			if title.productKey == nil and not AlbumData.ExcludedCosmetics[key] then
				table.insert(out, key)
			end
		end
	end
	return out
end

-- Apakah entri `entry` (dari entries) sudah ditemukan.
function AlbumMath.found(data: Data, page: string, entry: string): boolean
	local album = data.album
	if page == "cosmetics" then
		local m = data.monetization
		return m ~= nil and m.cosmetics.owned[entry] == true
	end
	if album == nil then
		return false
	end
	local id, variant = string.match(entry, "^(.-)|(.*)$")
	if id == nil or variant == nil then
		return false
	end
	if page == "herbs" then
		local p = album.herbs[id]
		return p ~= nil and p[variant] == true
	elseif page == "beasts" then
		local p = album.beasts[id]
		return p ~= nil and p[variant] == true
	end
	return false
end

-- (ditemukan, total) satu halaman.
function AlbumMath.progress(data: Data, page: string): (number, number)
	local list = AlbumMath.entries(page)
	local found = 0
	for _, entry in list do
		if AlbumMath.found(data, page, entry) then
			found += 1
		end
	end
	return found, #list
end

function AlbumMath.percent(data: Data, page: string): number
	local found, total = AlbumMath.progress(data, page)
	if total == 0 then
		return 0
	end
	return found / total * 100
end

local function reached(data: Data, milestone: AlbumData.Milestone): boolean
	if milestone.page == "all" then
		for _, page in AlbumData.Pages do
			if AlbumMath.percent(data, page) < milestone.percent then
				return false
			end
		end
		return true
	end
	return AlbumMath.percent(data, milestone.page) >= milestone.percent
end

function AlbumMath.milestoneReached(data: Data, id: string): boolean
	for _, milestone in AlbumData.Milestones do
		if milestone.id == id then
			return reached(data, milestone)
		end
	end
	return false
end

-- Klaim satu tonggak: (berhasil, alasan, Stone, gelar). Alasan: bad_request, unknown, already, not_reached, no_data.
function AlbumMath.claim(data: Data, id: unknown): (boolean, string?, number, string?)
	local album = data.album
	if album == nil then
		return false, "no_data", 0, nil
	end
	if type(id) ~= "string" then
		return false, "bad_request", 0, nil
	end
	local milestone: AlbumData.Milestone? = nil
	for _, m in AlbumData.Milestones do
		if m.id == id then
			milestone = m
		end
	end
	if milestone == nil then
		return false, "unknown", 0, nil
	end
	if album.claimed[id] then
		return false, "already", 0, nil
	end
	if not reached(data, milestone) then
		return false, "not_reached", 0, nil
	end
	album.claimed[id] = true
	data.spiritStones = math.min(data.spiritStones + milestone.stones, Config.MaxStones)
	local titleId = milestone.titleId
	if titleId ~= nil and data.monetization ~= nil then
		data.monetization.cosmetics.owned[`title:{titleId}`] = true
	end
	return true, nil, milestone.stones, titleId
end

return AlbumMath
