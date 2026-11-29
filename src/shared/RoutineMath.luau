--!strict
-- Rumus murni rutinitas (M7): hari/pekan UTC, login beruntun, Qi offline, bonus pemula.

local Config = require(script.Parent.Config)
local Missions = require(script.Parent.Data.Missions)
local Realms = require(script.Parent.Data.Realms)

local RoutineMath = {}

local DAY = 86400

-- Indeks hari UTC (0 = 1970-01-01).
function RoutineMath.dayOf(now: number): number
	return math.floor(now / DAY)
end

-- Indeks pekan yang dimulai hari Senin UTC (1970-01-01 adalah Kamis, jadi geser 3 hari).
function RoutineMath.weekOf(now: number): number
	return math.floor((RoutineMath.dayOf(now) + 3) / 7)
end

-- Laju Qi meditasi dasar per detik pada tingkat ini.
function RoutineMath.meditationQiPerSecond(tier: number): number
	return Realms.expectedQiPerHour(tier) * Config.MeditateQiFraction / 3600
end

-- Qi offline untuk `away` detik: (binatang + meditasi dasar) x lama (dibatasi 8 jam) x efisiensi.
-- Di bawah MinOfflineSeconds, atau lama tak valid, hasilnya 0. Dibatasi OfflineTierCapFraction dari total Qi tingkat.
function RoutineMath.offlineQi(
	tier: number,
	beastQiPerSecond: number,
	away: number,
	capSeconds: number?
): number
	if type(away) ~= "number" or away ~= away or away < Config.MinOfflineSeconds then
		return 0
	end
	if beastQiPerSecond ~= beastQiPerSecond or beastQiPerSecond < 0 then
		beastQiPerSecond = 0
	end
	local seconds = math.min(away, capSeconds or Config.OfflineQiCapSeconds)
	local rate = beastQiPerSecond + RoutineMath.meditationQiPerSecond(tier)
	local raw = seconds * rate * Config.OfflineEfficiency
	return math.min(raw, Realms.getTier(tier).totalQi * Config.OfflineTierCapFraction)
end

-- Pengali Qi pemula selama NewbieBonusSeconds sejak profil dibuat.
function RoutineMath.newbieMultiplier(createdAt: number, now: number): number
	if createdAt > 0 and now >= createdAt and now - createdAt < Config.NewbieBonusSeconds then
		return Config.NewbieQiMultiplier
	end
	return 1
end

-- Login beruntun: (streak baru, apakah hari baru). Hari yang sama atau jam mundur tidak mengubah apa pun.
function RoutineMath.updateStreak(
	lastLoginDay: number,
	streak: number,
	today: number
): (number, boolean)
	if lastLoginDay >= today and lastLoginDay > 0 then
		return streak, false
	end
	if lastLoginDay > 0 and lastLoginDay == today - 1 then
		return math.min(streak + 1, 1e6), true
	end
	return 1, true
end

-- Hadiah login untuk streak ke-N (siklus 7 hari).
function RoutineMath.loginReward(streak: number): Missions.Reward
	local index = (math.max(1, math.floor(streak)) - 1) % #Missions.Login + 1
	return Missions.Login[index]
end

return RoutineMath
