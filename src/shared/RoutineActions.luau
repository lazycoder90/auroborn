--!strict
-- Perubahan data rutinitas sebagai fungsi murni (teruji di Lune): pergantian hari/pekan, pencatatan kemajuan misi,
-- klaim hadiah, dan penerapan hadiah. Tidak ada yield.

local Config = require(script.Parent.Config)
local EggActions = require(script.Parent.EggActions)
local Missions = require(script.Parent.Data.Missions)
local RoutineMath = require(script.Parent.RoutineMath)
local SeededRandom = require(script.Parent.Util.SeededRandom)
local ShopMath = require(script.Parent.ShopMath)

local RoutineActions = {}

export type MissionSet = {
	ids: { string },
	progress: { [string]: number },
	claimed: { [string]: boolean },
	levelCost: number, -- biaya level saat misi dipilih (hadiah Qi dihitung dari ini, bukan dari level saat klaim; 0 = tak diketahui)
}

export type Routine = {
	lastLoginDay: number,
	streak: number,
	dailyDay: number,
	daily: MissionSet,
	weeklyWeek: number,
	weekly: MissionSet,
	offlineCredit: number, -- jatah detik offline (lihat RoutineMath.offlineAllowance)
	offlineCreditAt: number, -- kapan jatah terakhir dihitung (0 = belum pernah: penuh)
	meditateDay: number, -- hari UTC penghitung meditasi
	meditateSeconds: number, -- detik meditasi pada hari itu
}

local SALT_DAILY = 13
local SALT_WEEKLY = 17

function RoutineActions.newSet(): MissionSet
	return { ids = {}, progress = {}, claimed = {}, levelCost = 0 }
end

function RoutineActions.newRoutine(): Routine
	return {
		lastLoginDay = 0,
		streak = 0,
		dailyDay = 0,
		daily = RoutineActions.newSet(),
		weeklyWeek = 0,
		weekly = RoutineActions.newSet(),
		offlineCredit = 0,
		offlineCreditAt = 0,
		meditateDay = 0,
		meditateSeconds = 0,
	}
end

-- Mencatat `seconds` detik meditasi pada hari UTC `today`; mengembalikan pengali hasil (1 sampai MeditateFullSecondsPerDay,
-- setelah itu MeditateReducedFactor; campuran bila batas terlewati di dalam rentang ini).
function RoutineActions.meditationFactor(routine: Routine, today: number, seconds: number): number
	if routine.meditateDay ~= today then
		routine.meditateDay, routine.meditateSeconds = today, 0
	end
	local before = routine.meditateSeconds
	local full = math.max(0, math.min(seconds, Config.MeditateFullSecondsPerDay - before))
	routine.meditateSeconds = before + seconds
	if seconds <= 0 then
		return 1
	end
	return (full + (seconds - full) * Config.MeditateReducedFactor) / seconds
end

-- Memilih `count` misi berbeda dari `pool` yang terbuka bagi `tier`, deterministik menurut `seed`.
function RoutineActions.pick(
	pool: { Missions.Mission },
	tier: number,
	count: number,
	seed: number
): { string }
	local eligible: { string } = {}
	for _, mission in pool do
		if mission.minTier <= tier then
			table.insert(eligible, mission.id)
		end
	end
	local rng = SeededRandom.new(seed)
	for i = #eligible, 2, -1 do -- Fisher-Yates
		local j = math.floor(rng() * i) + 1
		eligible[i], eligible[j] = eligible[j], eligible[i]
	end
	local picked = {}
	for i = 1, math.min(count, #eligible) do
		picked[i] = eligible[i]
	end
	return picked
end

local function freshSet(
	pool: { Missions.Mission },
	tier: number,
	count: number,
	seed: number,
	levelCost: number
): MissionSet
	local set = RoutineActions.newSet()
	set.levelCost = levelCost
	set.ids = RoutineActions.pick(pool, tier, count, seed)
	for _, id in set.ids do
		set.progress[id] = 0
		set.claimed[id] = false
	end
	return set
end

-- Mengganti misi harian/mingguan bila hari/pekan berganti (jam mundur diabaikan). Mengembalikan (harian baru, mingguan baru).
function RoutineActions.rollover(
	routine: Routine,
	now: number,
	tier: number,
	userId: number,
	levelCost: number?
): (boolean, boolean)
	local cost = if type(levelCost) == "number"
			and levelCost == levelCost
			and levelCost > 0
		then levelCost
		else 0
	local day, week = RoutineMath.dayOf(now), RoutineMath.weekOf(now)
	local dailyChanged, weeklyChanged = false, false
	if day > routine.dailyDay then
		routine.dailyDay = day
		routine.daily = freshSet(
			Missions.Daily,
			tier,
			Missions.DailyCount,
			ShopMath.seedForSlot(day, SALT_DAILY + userId % 1000003),
			cost
		)
		dailyChanged = true
	end
	if week > routine.weeklyWeek then
		routine.weeklyWeek = week
		routine.weekly = freshSet(
			Missions.Weekly,
			tier,
			Missions.WeeklyCount,
			ShopMath.seedForSlot(week, SALT_WEEKLY + userId % 1000003),
			cost
		)
		weeklyChanged = true
	end
	return dailyChanged, weeklyChanged
end

local function recordInSet(set: MissionSet, kind: string, amount: number)
	for _, id in set.ids do
		local mission = Missions.ById[id]
		if mission and mission.kind == kind and not set.claimed[id] then
			set.progress[id] = math.min(mission.target, (set.progress[id] or 0) + amount)
		end
	end
end

-- Mencatat kemajuan. Jumlah tidak valid (NaN, <= 0, tak hingga) diabaikan.
function RoutineActions.record(routine: Routine, kind: string, amount: number)
	if type(amount) ~= "number" or amount ~= amount or amount <= 0 or amount == math.huge then
		return
	end
	recordInSet(routine.daily, kind, amount)
	recordInSet(routine.weekly, kind, amount)
end

-- Mengklaim satu misi. Mengembalikan (hadiah?, alasan, biaya level saat misi dipilih). Alasan: bad_scope, bad_mission, not_complete, already_claimed.
function RoutineActions.claim(
	routine: Routine,
	scope: string,
	id: string
): (Missions.Reward?, string?, number?)
	local set
	if scope == "daily" then
		set = routine.daily
	elseif scope == "weekly" then
		set = routine.weekly
	else
		return nil, "bad_scope"
	end
	local mission = Missions.ById[id]
	if mission == nil or table.find(set.ids, id) == nil then
		return nil, "bad_mission"
	end
	if set.claimed[id] then
		return nil, "already_claimed"
	end
	if (set.progress[id] or 0) < mission.target then
		return nil, "not_complete"
	end
	set.claimed[id] = true
	return mission.reward, nil, set.levelCost
end

export type RewardData = EggActions.Data & {
	spiritStones: number,
	seeds: { [string]: number },
}

-- Menerapkan hadiah ke data pemain. `levelCost` = biaya Qi level saat ini. Mengembalikan jumlah Qi yang harus diberikan
-- (pemanggil memberi lewat Cultivation.grantQi). Telur tidak muat -> diganti 50 Spirit Stone (tidak hilang).
function RoutineActions.applyReward(
	data: RewardData,
	reward: Missions.Reward,
	levelCost: number
): number
	data.spiritStones = math.min(Config.MaxStones, data.spiritStones + math.max(0, reward.stones))
	if reward.seeds then
		for herbId, n in reward.seeds do
			data.seeds[herbId] = math.min(Config.MaxItemCount, (data.seeds[herbId] or 0) + n)
		end
	end
	if reward.egg then
		local ok = EggActions.addEgg(data, reward.egg)
		if not ok then
			data.spiritStones = math.min(Config.MaxStones, data.spiritStones + 50)
		end
	end
	if reward.qiFraction > 0 then
		return math.max(1, math.floor(levelCost * reward.qiFraction))
	end
	return 0
end

return RoutineActions
