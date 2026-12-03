--!strict
-- Hitungan murni lintasan latihan (M15): posisi checkpoint, validasi per ruas, peringkat, hadiah, pengali Agility.

local TrainingData = require(script.Parent.Data.Training)

local TrainingMath = {}

export type State = { best: number, rank: number, runs: number }

function TrainingMath.newState(): State
	return { best = 0, rank = 0, runs = 0 }
end

-- Posisi datar (x, z) checkpoint ke-i (1..Checkpoints) relatif pusat hub; i = 1 adalah garis start/finish.
function TrainingMath.position(index: number): (number, number)
	local step = 2 * math.pi / TrainingData.Checkpoints
	local angle = math.rad(TrainingData.StartAngleDegrees) + (index - 1) * step
	return math.sin(angle) * TrainingData.Radius, math.cos(angle) * TrainingData.Radius
end

-- Urutan checkpoint yang harus dilewati setelah start: 2, 3, ..., N, lalu kembali ke 1 (finish).
function TrainingMath.order(): { number }
	local order = {}
	for i = 2, TrainingData.Checkpoints do
		table.insert(order, i)
	end
	table.insert(order, 1)
	return order
end

-- Panjang ruas lurus antar dua checkpoint berurutan (stud).
function TrainingMath.legLength(): number
	return 2 * TrainingData.Radius * math.sin(math.pi / TrainingData.Checkpoints)
end

-- Waktu minimum mustahil dikalahkan untuk satu ruas pada kecepatan maksimum `speedCap` (jari-jari lewat dikurangi di kedua ujung).
function TrainingMath.minLegSeconds(speedCap: number): number
	if speedCap ~= speedCap or speedCap <= 0 then
		return math.huge
	end
	return math.max(0, (TrainingMath.legLength() - 2 * TrainingData.PassRadius) / speedCap)
end

-- Peringkat (0..MaxRank) untuk waktu lari `seconds`; 0 = di atas batas peringkat 1 atau tak valid.
function TrainingMath.rankFor(seconds: number): number
	if seconds ~= seconds or seconds <= 0 then
		return 0
	end
	local rank = 0
	for i, limit in TrainingData.RankSeconds do
		if seconds <= limit then
			rank = i
		end
	end
	return rank
end

-- Pengali kecepatan lari dari peringkat Agility.
function TrainingMath.agilityMultiplier(rank: number): number
	if type(rank) ~= "number" or rank ~= rank then
		return 1
	end
	return 1 + TrainingData.AgilityPerRank * math.clamp(math.floor(rank), 0, TrainingData.MaxRank)
end

export type Result = {
	accepted: boolean,
	reason: string?,
	best: number,
	rank: number,
	newRank: boolean,
	stones: number,
}

-- Mencatat lari selesai `seconds` ke `state`: memperbarui terbaik/peringkat dan menghitung Stone untuk peringkat baru.
-- Waktu di bawah MinRunSeconds atau tak valid ditolak (tidak mengubah state).
function TrainingMath.complete(state: State, seconds: number): Result
	if
		type(seconds) ~= "number"
		or seconds ~= seconds
		or seconds < TrainingData.MinRunSeconds
		or seconds > TrainingData.MaxRunSeconds
	then
		return {
			accepted = false,
			reason = "bad_time",
			best = state.best,
			rank = state.rank,
			newRank = false,
			stones = 0,
		}
	end
	state.runs += 1
	if state.best <= 0 or seconds < state.best then
		state.best = seconds
	end
	local rank = TrainingMath.rankFor(seconds)
	local stones = 0
	local newRank = false
	if rank > state.rank then
		for r = state.rank + 1, rank do
			stones += TrainingData.RankStones[r]
		end
		state.rank = rank
		newRank = true
	end
	return {
		accepted = true,
		best = state.best,
		rank = state.rank,
		newRank = newRank,
		stones = stones,
	}
end

return TrainingMath
