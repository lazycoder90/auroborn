--!strict
-- Fenomena langit: berganti berkala dan memberi peluang mutasi pada herbal yang sedang tumbuh.
-- `clear` tidak memberi mutasi (jeda tenang antar-fenomena).

local Phenomena = {}

export type Phenomenon = {
	id: string,
	name: string,
	weight: number, -- peluang relatif saat memilih fenomena berikutnya
	durationSeconds: number,
	mutationId: string?, -- nil = tanpa mutasi
	mutationChance: number, -- peluang per herbal yang sedang tumbuh saat fenomena dimulai
	tint: string, -- warna suasana (hex), dipakai klien
	tintAmount: number, -- 0..1, seberapa kuat warna menimpa suasana
}

Phenomena.List = {
	{
		id = "clear",
		name = "Clear Sky",
		weight = 40,
		durationSeconds = 300,
		mutationId = nil,
		mutationChance = 0,
		tint = "#FFFFFF",
		tintAmount = 0,
	},
	{
		id = "spirit_rain",
		name = "Spirit Rain",
		weight = 30,
		durationSeconds = 300,
		mutationId = "dewy",
		mutationChance = 0.12,
		tint = "#7FB8FF",
		tintAmount = 0.25,
	},
	{
		id = "blood_moon",
		name = "Blood Moon",
		weight = 20,
		durationSeconds = 300,
		mutationId = "crimson",
		mutationChance = 0.10,
		tint = "#FF4A4A",
		tintAmount = 0.35,
	},
	{
		id = "aurora",
		name = "Aurora",
		weight = 20,
		durationSeconds = 300,
		mutationId = "prismatic",
		mutationChance = 0.08,
		tint = "#9CFFD0",
		tintAmount = 0.25,
	},
	{
		id = "thunderstorm",
		name = "Thunderstorm",
		weight = 20,
		durationSeconds = 240,
		mutationId = "stormcharged",
		mutationChance = 0.08,
		tint = "#6C6CC8",
		tintAmount = 0.35,
	},
	{
		id = "eclipse",
		name = "Eclipse",
		weight = 5,
		durationSeconds = 180,
		mutationId = "umbral",
		mutationChance = 0.05,
		tint = "#5A2A8A",
		tintAmount = 0.45,
	},
} :: { Phenomenon }

Phenomena.ById = {} :: { [string]: Phenomenon }
for _, phenomenon in Phenomena.List do
	Phenomena.ById[phenomenon.id] = phenomenon
end

function Phenomena.get(id: string): Phenomenon
	local phenomenon = Phenomena.ById[id]
	assert(phenomenon, `Phenomena.get: fenomena '{id}' tidak ada`)
	return phenomenon
end

function Phenomena.weightedEntries(): { { item: string, weight: number } }
	local entries = {}
	for _, phenomenon in Phenomena.List do
		table.insert(entries, { item = phenomenon.id, weight = phenomenon.weight })
	end
	return entries
end

return Phenomena
