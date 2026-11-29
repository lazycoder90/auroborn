--!strict
-- Misi harian/mingguan dan hadiah login (M7). Hadiah tidak pernah menjual tingkat: Spirit Stone, bibit, telur,
-- dan Qi (pecahan dari biaya level saat ini). M12: Qi misi diperbesar (harian 6-8%, mingguan 12-15%) sebagai penguat bermain aktif;
-- tetap pecahan biaya level dan sekali per misi, jadi tidak menembus pacing tingkat.

local Missions = {}

export type Reward = {
	stones: number,
	qiFraction: number, -- pecahan dari biaya level saat ini (0 = tanpa Qi)
	seeds: { [string]: number }?,
	egg: { beastId: string, rarity: number, sizeId: number }?,
}

export type Mission = {
	id: string,
	kind: string, -- salah satu Missions.Kinds
	target: number,
	text: string,
	minTier: number, -- tingkat minimal pemain agar misi ini bisa muncul
	reward: Reward,
}

-- Jenis kejadian yang dihitung server (lihat server/Routine.record).
Missions.Kinds = { "plant", "harvest", "earn", "buy", "brew", "steal", "hatch", "meditate" }

Missions.DailyCount = 3
Missions.WeeklyCount = 3

Missions.Daily = {
	{
		id = "d_plant",
		kind = "plant",
		target = 5,
		text = "Plant 5 seeds",
		minTier = 1,
		reward = { stones = 30, qiFraction = 0.06 },
	},
	{
		id = "d_harvest",
		kind = "harvest",
		target = 6,
		text = "Harvest 6 herbs",
		minTier = 1,
		reward = { stones = 35, qiFraction = 0.06 },
	},
	{
		id = "d_buy",
		kind = "buy",
		target = 3,
		text = "Buy 3 seeds",
		minTier = 1,
		reward = { stones = 25, qiFraction = 0.06, seeds = { moonleaf = 1 } },
	},
	{
		id = "d_earn",
		kind = "earn",
		target = 150,
		text = "Earn 150 Spirit Stones selling herbs",
		minTier = 1,
		reward = { stones = 40, qiFraction = 0.06 },
	},
	{
		id = "d_earn_big",
		kind = "earn",
		target = 1500,
		text = "Earn 1,500 Spirit Stones selling herbs",
		minTier = 3,
		reward = { stones = 200, qiFraction = 0.08 },
	},
	{
		id = "d_meditate",
		kind = "meditate",
		target = 120,
		text = "Meditate for 2 minutes",
		minTier = 1,
		reward = { stones = 30, qiFraction = 0.08 },
	},
	{
		id = "d_steal",
		kind = "steal",
		target = 1,
		text = "Steal an egg from a nest",
		minTier = 1,
		reward = { stones = 45, qiFraction = 0.08 },
	},
	{
		id = "d_hatch",
		kind = "hatch",
		target = 1,
		text = "Hatch a beast",
		minTier = 1,
		reward = { stones = 50, qiFraction = 0.08 },
	},
	{
		id = "d_brew",
		kind = "brew",
		target = 3,
		text = "Brew 3 pills",
		minTier = 2,
		reward = { stones = 60, qiFraction = 0.08 },
	},
} :: { Mission }

Missions.Weekly = {
	{
		id = "w_plant",
		kind = "plant",
		target = 40,
		text = "Plant 40 seeds",
		minTier = 1,
		reward = { stones = 200, qiFraction = 0.12, seeds = { dewgrass = 3 } },
	},
	{
		id = "w_harvest",
		kind = "harvest",
		target = 40,
		text = "Harvest 40 herbs",
		minTier = 1,
		reward = { stones = 220, qiFraction = 0.12 },
	},
	{
		id = "w_earn",
		kind = "earn",
		target = 2500,
		text = "Earn 2,500 Spirit Stones selling herbs",
		minTier = 2,
		reward = { stones = 300, qiFraction = 0.12 },
	},
	{
		id = "w_meditate",
		kind = "meditate",
		target = 1800,
		text = "Meditate for 30 minutes",
		minTier = 1,
		reward = { stones = 250, qiFraction = 0.15 },
	},
	{
		id = "w_steal",
		kind = "steal",
		target = 8,
		text = "Steal 8 eggs",
		minTier = 1,
		reward = { stones = 260, qiFraction = 0.12 },
	},
	{
		id = "w_hatch",
		kind = "hatch",
		target = 4,
		text = "Hatch 4 beasts",
		minTier = 1,
		reward = { stones = 280, qiFraction = 0.15 },
	},
	{
		id = "w_brew",
		kind = "brew",
		target = 15,
		text = "Brew 15 pills",
		minTier = 2,
		reward = { stones = 320, qiFraction = 0.15 },
	},
} :: { Mission }

Missions.ById = {} :: { [string]: Mission }
for _, mission in Missions.Daily do
	Missions.ById[mission.id] = mission
end
for _, mission in Missions.Weekly do
	Missions.ById[mission.id] = mission
end

-- Hadiah login menurut hari berturut-turut (siklus 7 hari; hari ke-8 mengulang dari hari 1, hari ke-7 = telur langka).
Missions.Login = {
	{ stones = 20, qiFraction = 0.02 },
	{ stones = 25, qiFraction = 0.02 },
	{ stones = 30, qiFraction = 0.02, seeds = { moonleaf = 1 } },
	{ stones = 35, qiFraction = 0.02 },
	{ stones = 40, qiFraction = 0.03, seeds = { dewgrass = 1 } },
	{ stones = 50, qiFraction = 0.03 },
	{
		stones = 120,
		qiFraction = 0.05,
		egg = { beastId = "spirit_chicken", rarity = 3, sizeId = 3 },
	},
} :: { Reward }

return Missions
