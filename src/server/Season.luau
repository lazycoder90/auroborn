--!strict
-- Season Pass (M12): poin musim dari misi, login, dan terobosan; hadiah jalur gratis + premium (game pass SeasonPremium).
-- Server memegang poin dan hadiah; klien hanya meminta ringkasan dan klaim. Hadiah tidak pernah berupa Qi atau tingkat.
--
-- Kontrak:  SeasonClaim(track: "free"|"premium", tier: number)   GetSeason() -> ringkasan
-- Urutan validasi: laju -> bentuk -> data -> keadaan -> aturan murni (SeasonMath.claim) -> terapkan (tanpa yield).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local ProductMath = require(Shared.ProductMath)
local Remotes = require(Shared.Remotes)
local SeasonData = require(Shared.Data.Season)
local SeasonMath = require(Shared.SeasonMath)
local Limiter = require(script.Parent.Limiter)
local PlayerData = require(script.Parent.PlayerData)

local Season = {}

local debugOffset = 0 -- detik; hanya diubah di Studio (/season)

local function now(): number
	return os.time() + debugOffset
end

local function notify(player: Player, payload: { [string]: any })
	Remotes.event("ActionResult"):FireClient(player, payload)
end

-- Poin musim untuk kejadian `kind` (lihat Data/Season.Points). Aman dipanggil kapan saja; tanpa musim aktif tidak berbuat apa-apa.
function Season.award(player: Player, kind: string)
	local data = PlayerData.get(player)
	local window = SeasonMath.current(now())
	if data == nil or window == nil then
		return
	end
	-- Pergantian musim: klaim otomatis yang belum diambil sebelum poin direset.
	SeasonMath.rollover(data, window, ProductMath.hasPass(data.monetization, "SeasonPremium"))
	local before = SeasonMath.tierOf(data.season.points)
	local added = SeasonMath.award(data.season, window, kind)
	if added <= 0 then
		return
	end
	PlayerData.replicate(player)
	local after = SeasonMath.tierOf(data.season.points)
	notify(player, {
		action = "season_points",
		ok = true,
		points = added,
		tier = after,
		tierUp = after > before,
	})
end

local function summary(player: Player): { [string]: any }?
	local data = PlayerData.get(player)
	if data == nil then
		return nil
	end
	local at = now()
	local current = SeasonMath.current(at)
	local state = data.season
	-- Musim yang bisa diklaim: milik poin pemain (bisa musim lalu dalam masa tenggang).
	local window = SeasonMath.windowByNo(state.seasonNo)
	if window and at >= window.claimEndsAt then
		window = nil
	end
	local premium = ProductMath.hasPass(data.monetization, "SeasonPremium")
	return {
		active = current ~= nil,
		name = if current then current.season.name else nil,
		endsAt = if current then current.endsAt else nil,
		seasonId = if current then current.season.id else nil,
		claimSeasonId = if window then window.season.id else nil,
		claimName = if window then window.season.name else nil,
		claimEndsAt = if window then window.claimEndsAt else nil,
		points = if window then state.points else 0,
		tier = if window then SeasonMath.tierOf(state.points) else 0,
		pointsPerTier = SeasonData.PointsPerTier,
		premium = premium,
		free = if window then state.free else {},
		premiumClaimed = if window then state.premium else {},
	}
end

local function onClaim(player: Player, track: unknown, tier: unknown)
	if not Limiter.consume(player, 2) then
		return
	end
	local data = PlayerData.get(player)
	if data == nil then
		return
	end
	local premium = ProductMath.hasPass(data.monetization, "SeasonPremium")
	local ok, reason, reward = SeasonMath.claim(data, now(), tier, track, premium)
	if ok then
		PlayerData.replicate(player)
	end
	notify(player, {
		action = "season_claim",
		ok = ok,
		reason = reason,
		track = track,
		tier = tier,
		stones = if reward then reward.stones else nil,
		cosmetic = reward ~= nil and reward.cosmetic ~= nil,
	})
end

-- Studio saja: geser jam musim sebanyak `days` hari (0 = normal).
function Season.debugShiftDays(days: number)
	debugOffset = math.floor(days * 86400)
end

function Season.start()
	Remotes.event("SeasonClaim").OnServerEvent:Connect(onClaim)
	Remotes.func("GetSeason").OnServerInvoke = function(player: Player)
		if not Limiter.consume(player, 1) then
			return nil
		end
		return summary(player)
	end
end

return Season
