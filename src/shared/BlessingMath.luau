--!strict
-- Hitungan murni berkah senior (M15): peran, jarak, Merit dengan batas harian, hadiah kosmetik. Tanpa layanan Roblox.

local BlessingData = require(script.Parent.Data.Blessing)

local BlessingMath = {}

export type State = {
	merit: number, -- total Merit seumur hidup
	day: number, -- hari UTC penghitung harian
	dayMerit: number, -- Merit yang sudah didapat di `day`
	rewards: { [string]: boolean }, -- id hadiah yang sudah diberikan
}

function BlessingMath.newState(): State
	return { merit = 0, day = 0, dayMerit = 0, rewards = {} }
end

function BlessingMath.isSenior(tier: number): boolean
	return tier >= BlessingData.SeniorMinTier
end

function BlessingMath.isNovice(tier: number): boolean
	return tier >= 1 and tier <= BlessingData.NoviceMaxTier
end

-- Jarak datar (x, z) dalam radius berkah. NaN/inf -> false.
function BlessingMath.inRange(ax: number, az: number, bx: number, bz: number): boolean
	local dx, dz = ax - bx, az - bz
	local d2 = dx * dx + dz * dz
	return d2 == d2 and d2 <= BlessingData.Radius * BlessingData.Radius
end

-- Menambah Merit `seconds` detik memberkahi pada hari `today` (UTC). Mengembalikan Merit yang benar-benar didapat.
function BlessingMath.award(state: State, today: number, seconds: number): number
	if type(seconds) ~= "number" or seconds ~= seconds or seconds <= 0 then
		return 0
	end
	if state.day ~= today then
		state.day, state.dayMerit = today, 0
	end
	local room = math.max(0, BlessingData.DailyMeritCap - state.dayMerit)
	local gain = math.min(math.floor(seconds * BlessingData.MeritPerSecond), room)
	gain = math.min(gain, BlessingData.MaxMerit - state.merit)
	if gain <= 0 then
		return 0
	end
	state.dayMerit += gain
	state.merit += gain
	return gain
end

export type Cosmetics = {
	cosmetics: { owned: { [string]: boolean }, aura: string?, title: string?, sword: string? },
}

-- Memberikan hadiah yang sudah tercapai tetapi belum diberikan. Mengembalikan daftar id hadiah baru (berurutan).
function BlessingMath.grantRewards(state: State, monetization: Cosmetics): { string }
	local given = {}
	for _, reward in BlessingData.Rewards do
		if state.merit >= reward.merit and not state.rewards[reward.id] then
			state.rewards[reward.id] = true
			monetization.cosmetics.owned[`{reward.kind}:{reward.cosmeticId}`] = true
			table.insert(given, reward.id)
		end
	end
	return given
end

return BlessingMath
