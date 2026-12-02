--!strict
-- Logika murni terbang pedang (M15): boleh mulai, batas kecepatan, dan kapan server menghentikan.
-- Tanpa Vector3 supaya bisa diuji di Lune; server/klien mengemas komponennya sendiri.

local Flight = require(script.Parent.Data.Flight)
local WorldLayout = require(script.Parent.Data.WorldLayout)
local WorldMath = require(script.Parent.WorldMath)

local FlightMath = {}

export type State = {
	alive: boolean,
	tier: number,
	carrying: boolean, -- membawa telur curian
	meditating: boolean,
	stunned: boolean,
	busy: boolean, -- adegan terobosan berjalan
	x: number,
	y: number,
	z: number,
}

-- Urutan alasan tetap (yang pertama gagal yang dilaporkan):
-- "dead" -> "tier" -> "carrying" -> "meditating" -> "stunned" -> "busy" -> "realm" (di dalam lubang Realm).
function FlightMath.canStartFlight(s: State): (boolean, string?)
	if not s.alive then
		return false, "dead"
	end
	if s.tier < Flight.MinTier then
		return false, "tier"
	end
	if s.carrying then
		return false, "carrying"
	end
	if s.meditating then
		return false, "meditating"
	end
	if s.stunned then
		return false, "stunned"
	end
	if s.busy then
		return false, "busy"
	end
	if FlightMath.inHollow(s.x, s.z) then
		return false, "realm"
	end
	return true, nil
end

-- Di dalam / dekat lubang Realm (terbang tidak boleh melewati penghalangnya).
function FlightMath.inHollow(x: number, z: number): boolean
	return WorldMath.pointInHollow(WorldLayout, { x = x, z = z }, Flight.HollowMargin)
end

local function finite(v: number): number
	if v ~= v or v == math.huge or v == -math.huge then
		return 0
	end
	return v
end

-- Membatasi kecepatan: mendatar <= Speed, vertikal <= VerticalSpeed; NaN/inf = 0; di batas tinggi tidak naik lagi,
-- di batas bawah tidak turun lagi.
function FlightMath.clampVelocity(
	vx: number,
	vy: number,
	vz: number,
	y: number
): (number, number, number)
	vx, vy, vz = finite(vx), finite(vy), finite(vz)
	local horizontal = math.sqrt(vx * vx + vz * vz)
	if horizontal > Flight.Speed then
		local k = Flight.Speed / horizontal
		vx, vz = vx * k, vz * k
	end
	vy = math.clamp(vy, -Flight.VerticalSpeed, Flight.VerticalSpeed)
	if (y >= Flight.MaxY and vy > 0) or (y <= Flight.MinY and vy < 0) then
		vy = 0
	end
	return vx, vy, vz
end

-- Server (watchdog tiap WatchdogSeconds): terbang berakhir bila mati, tingkat turun di bawah MinTier
-- (admin/debug), membawa telur, pingsan, terobosan, bermeditasi, masuk lubang Realm, terlalu tinggi
-- (MaxY + toleransi) atau jatuh di bawah MinY.
function FlightMath.shouldEndFlight(s: State): (boolean, string?)
	if not s.alive then
		return true, "dead"
	end
	if s.tier < Flight.MinTier then
		return true, "tier"
	end
	if s.carrying then
		return true, "carrying"
	end
	if s.stunned then
		return true, "stunned"
	end
	if s.busy then
		return true, "busy"
	end
	if s.meditating then
		return true, "meditating"
	end
	if FlightMath.inHollow(s.x, s.z) then
		return true, "realm"
	end
	if s.y > Flight.MaxY + Flight.HeightTolerance then
		return true, "too_high"
	end
	if s.y < Flight.MinY then
		return true, "too_low"
	end
	return false, nil
end

return FlightMath
