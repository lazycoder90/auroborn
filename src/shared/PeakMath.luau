--!strict
-- Logika murni Paviliun Puncak (M15): apakah titik berada di puncak dan pengali Qi menurut tingkat.

local Peak = require(script.Parent.Data.Peak)
local WorldLayout = require(script.Parent.Data.WorldLayout)
local WorldMath = require(script.Parent.WorldMath)

local PeakMath = {}

export type Point3 = { x: number, y: number, z: number }

-- Pusat paviliun puncak (dari tata letak dunia).
function PeakMath.center(): Point3
	return WorldMath.puncakCenter(WorldLayout)
end

-- Di dalam puncak: jarak mendatar <= Radius dan selisih tinggi <= HeightTolerance.
function PeakMath.inside(p: Point3): boolean
	local c = PeakMath.center()
	local dx, dz = p.x - c.x, p.z - c.z
	return dx * dx + dz * dz <= Peak.Radius * Peak.Radius
		and math.abs(p.y - c.y) <= Peak.HeightTolerance
end

-- Pengali meditasi: QiMultiplier bila di puncak dan tingkat >= MinTier, selain itu 1.
function PeakMath.multiplier(tier: number, inside: boolean): number
	return if inside and tier >= Peak.MinTier then Peak.QiMultiplier else 1
end

return PeakMath
