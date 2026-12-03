--!strict
-- Album koleksi (M15): ringkasan halaman dan klaim tonggak. Pencatatan penemuan terjadi di GardenActions.harvest / EggActions.collect
-- (fungsi murni); modul ini hanya membungkus pembacaan dan klaim. Hadiah: Spirit Stone sekali per tonggak + gelar "Collector". Tanpa Qi.
--
-- Kontrak: GetAlbum() -> ringkasan; ClaimAlbum(id) -> {ok, reason?, stones?, titleId?, summary?}.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local AlbumData = require(Shared.Data.Album)
local AlbumMath = require(Shared.AlbumMath)
local BlessingData = require(Shared.Data.Blessing)
local Beasts = require(Shared.Data.Beasts)
local Cosmetics = require(Shared.Data.Cosmetics)
local Herbs = require(Shared.Data.Herbs)
local Mutations = require(Shared.Data.Mutations)
local Rarities = require(Shared.Data.Rarities)
local RoutineMath = require(Shared.RoutineMath)
local Remotes = require(Shared.Remotes)
local Limiter = require(script.Parent.Limiter)
local PlayerData = require(script.Parent.PlayerData)

local Album = {}

local function label(page: string, entry: string): string
	if page == "herbs" then
		local herbId, variant = string.match(entry, "^(.-)|(.*)$")
		local herb = Herbs.ById[herbId or ""]
		local mutation = Mutations.ById[variant or ""]
		return `{if herb then herb.name else "?"} - {if mutation then mutation.name else "Normal"}`
	elseif page == "beasts" then
		local beastId, rarity = string.match(entry, "^(.-)|(.*)$")
		local beast = Beasts.ById[beastId or ""]
		local r = Rarities.List[tonumber(rarity or "") or 0]
		return `{if beast then beast.name else "?"} - {if r then r.name else "?"}`
	end
	local kind, id = string.match(entry, "^(.-):(.*)$")
	if kind == "aura" then
		local aura = Cosmetics.AuraById[id or ""]
		return `Aura: {if aura then aura.name else "?"}`
	end
	local title = Cosmetics.TitleById[id or ""]
	return `Title: {if title then title.text else "?"}`
end

local function summary(player: Player): { [string]: any }?
	local data = PlayerData.get(player)
	if data == nil then
		return nil
	end
	local pages = {}
	for _, page in AlbumData.Pages do
		local entries = {}
		for _, entry in AlbumMath.entries(page) do
			table.insert(entries, {
				label = label(page, entry),
				found = AlbumMath.found(data :: any, page, entry),
			})
		end
		local found, total = AlbumMath.progress(data :: any, page)
		table.insert(pages, { id = page, entries = entries, found = found, total = total })
	end
	local milestones = {}
	for _, m in AlbumData.Milestones do
		local titleText = if m.titleId then Cosmetics.TitleById[m.titleId].text else nil
		table.insert(milestones, {
			id = m.id,
			page = m.page,
			percent = m.percent,
			stones = m.stones,
			title = titleText,
			reached = AlbumMath.milestoneReached(data :: any, m.id),
			claimed = data.album.claimed[m.id] == true,
		})
	end
	local blessing = data.blessing
	local rewards = {}
	for _, r in BlessingData.Rewards do
		local text = if r.kind == "aura"
			then `Aura: {Cosmetics.AuraById[r.cosmeticId].name}`
			else `Title: {Cosmetics.TitleById[r.cosmeticId].text}`
		table.insert(
			rewards,
			{ merit = r.merit, label = text, given = blessing.rewards[r.id] == true }
		)
	end
	return {
		pages = pages,
		milestones = milestones,
		blessing = {
			merit = blessing.merit,
			dayMerit = if blessing.day == RoutineMath.dayOf(os.time())
				then blessing.dayMerit
				else 0,
			dayCap = BlessingData.DailyMeritCap,
			seniorTier = BlessingData.SeniorMinTier,
			noviceTier = BlessingData.NoviceMaxTier,
			radius = BlessingData.Radius,
			bonus = BlessingData.NoviceBonus,
			rewards = rewards,
		},
	}
end

function Album.start()
	Remotes.func("GetAlbum").OnServerInvoke = function(player: Player)
		if not Limiter.consume(player, 1) then
			return nil
		end
		return summary(player)
	end
	Remotes.func("ClaimAlbum").OnServerInvoke = function(player: Player, id: unknown)
		if not Limiter.consume(player, 2) then
			return { ok = false, reason = "rate" }
		end
		local data = PlayerData.get(player)
		if data == nil then
			return { ok = false, reason = "no_data" }
		end
		local ok, reason, stones, titleId = AlbumMath.claim(data :: any, id)
		if not ok then
			return { ok = false, reason = reason }
		end
		PlayerData.replicate(player)
		return { ok = true, stones = stones, titleId = titleId, summary = summary(player) }
	end
end

return Album
