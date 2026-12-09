--!strict
-- Tingkat kultivasi: 8 tingkat x 10 level.
--
-- `totalQi` adalah TOTAL Qi untuk menyelesaikan seluruh 10 level di tingkat itu.
-- Angkanya diturunkan dari target kecepatan (targetDays) untuk pemain gratis yang aktif
-- ±1,5 jam/hari (±2,5 jam efektif/hari dengan Qi offline). `expectedQiPerHour` adalah
-- laju Qi yang HARUS dicapai sistem lain (kebun, binatang, meditasi) di tingkat itu;
-- ini target desain, dan penyeimbangan akhir dilakukan di tahap uji (M11).

local Realms = {}

export type Tier = {
	id: number,
	name: string,
	targetDays: number, -- target lama menyelesaikan tingkat ini (pemain gratis rutin)
	totalQi: number, -- total Qi 10 level
	breakthroughChance: number, -- peluang terobosan ke tingkat berikutnya (0 = tingkat akhir)
	failCooldownSeconds: number, -- jeda sebelum boleh mencoba lagi setelah gagal
	minGapSeconds: number, -- jeda minimum antar-terobosan (pembatas percepatan Robux)
	unlocks: string,
}

Realms.LevelsPerTier = 10
Realms.LevelCostGrowth = 1.25 -- biaya level n+1 = biaya level n x 1,25
Realms.EffectiveHoursPerDay = 2.5 -- asumsi pemain gratis rutin, untuk laporan target

local DAY = 1

Realms.Tiers = {
	{
		id = 1,
		name = "Mortal",
		targetDays = 5 / 1440,
		totalQi = 100,
		breakthroughChance = 1.0, -- terobosan pertama dijamin berhasil
		failCooldownSeconds = 0,
		minGapSeconds = 0,
		unlocks = "4 garden plots, spirit chicken nest",
	},
	{
		id = 2,
		name = "Qi Gathering",
		targetDays = 25 / 1440,
		totalQi = 1000,
		breakthroughChance = 0.9,
		failCooldownSeconds = 60,
		minGapSeconds = 0,
		unlocks = "Pill furnace",
	},
	{
		id = 3,
		name = "Foundation",
		targetDays = 2 / 24,
		totalQi = 10000,
		breakthroughChance = 0.8,
		failCooldownSeconds = 300,
		minGapSeconds = 0,
		unlocks = "Spirit wolf nest",
	},
	{
		id = 4,
		name = "Golden Core",
		targetDays = 3 * DAY,
		totalQi = 75000,
		breakthroughChance = 0.7,
		failCooldownSeconds = 1800,
		minGapSeconds = 0,
		unlocks = "Garden, furnace and altar upgrades (level 3+)",
	},
	{
		id = 5,
		name = "Nascent Soul",
		targetDays = 7 * DAY,
		totalQi = 350000,
		breakthroughChance = 0.6,
		failCooldownSeconds = 3600,
		minGapSeconds = 1 * 86400,
		unlocks = "Spirit crane nest",
	},
	{
		id = 6,
		name = "Spirit Transformation",
		targetDays = 14 * DAY,
		totalQi = 1400000,
		breakthroughChance = 0.5,
		failCooldownSeconds = 7200,
		minGapSeconds = 2 * 86400,
		unlocks = "Sword flight",
	},
	{
		id = 7,
		name = "Tribulation",
		targetDays = 21 * DAY,
		totalQi = 4200000,
		breakthroughChance = 0.4,
		failCooldownSeconds = 14400,
		minGapSeconds = 3 * 86400,
		unlocks = "Young dragon nest",
	},
	{
		id = 8,
		name = "Immortal",
		targetDays = 28 * DAY,
		totalQi = 11200000,
		breakthroughChance = 0, -- tingkat tertinggi saat rilis
		failCooldownSeconds = 0,
		minGapSeconds = 0,
		unlocks = "Mountain peak",
	},
} :: { Tier }

Realms.TierCount = #Realms.Tiers

-- Biaya Qi tiap level dihitung sekali: deret geometris yang jumlahnya = totalQi tingkat itu.
local levelCosts: { { number } } = {}
for _, tier in Realms.Tiers do
	local weights, weightSum = {}, 0
	for level = 1, Realms.LevelsPerTier do
		local w = Realms.LevelCostGrowth ^ (level - 1)
		weights[level] = w
		weightSum += w
	end
	local costs = {}
	local assigned = 0
	for level = 1, Realms.LevelsPerTier - 1 do
		costs[level] = math.max(1, math.round(tier.totalQi * weights[level] / weightSum))
		assigned += costs[level]
	end
	-- Level terakhir menyerap sisa pembulatan agar jumlahnya tepat totalQi.
	costs[Realms.LevelsPerTier] = tier.totalQi - assigned
	levelCosts[tier.id] = costs
end

function Realms.getTier(tierId: number): Tier
	local tier = Realms.Tiers[tierId]
	assert(tier, `Realms.getTier: tingkat {tierId} tidak ada`)
	return tier
end

function Realms.isMaxTier(tierId: number): boolean
	return tierId >= Realms.TierCount
end

-- Qi yang dibutuhkan untuk menyelesaikan `level` pada `tierId`.
function Realms.qiForLevel(tierId: number, level: number): number
	local costs = levelCosts[tierId]
	assert(costs and costs[level], `Realms.qiForLevel: tingkat {tierId} level {level} tidak ada`)
	return costs[level]
end

-- Laju Qi per jam yang dibutuhkan agar tingkat selesai tepat sesuai target.
function Realms.expectedQiPerHour(tierId: number): number
	local tier = Realms.getTier(tierId)
	-- Tingkat yang selesai dalam < 1 hari dimainkan dalam satu sesi: pakai jam bermain nyata.
	-- Tingkat yang lebih lama tersebar di banyak hari: pakai jam efektif per hari.
	local hours = if tier.targetDays < 1
		then tier.targetDays * 24
		else tier.targetDays * Realms.EffectiveHoursPerDay
	return tier.totalQi / hours
end

return Realms
