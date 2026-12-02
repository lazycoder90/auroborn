--!strict
-- Hitungan murni pose meditasi (teruji di Lune): laju paduan pose, kurva ease, masa tenggang awal meditasi.

local MeditationPoseMath = {}

-- Memajukan `alpha` menuju `target` (0 atau 1) dengan laju 1/blendSeconds per detik; hasil selalu di [0, 1].
function MeditationPoseMath.stepAlpha(
	alpha: number,
	target: number,
	dt: number,
	blendSeconds: number
): number
	local goal = math.clamp(target, 0, 1)
	local current = math.clamp(alpha, 0, 1)
	if blendSeconds <= 0 then
		return goal
	end
	local step = math.max(dt, 0) / blendSeconds
	if current < goal then
		return math.min(current + step, goal)
	end
	return math.max(current - step, goal)
end

-- Smoothstep: 0 -> 0, 1 -> 1, monoton, landai di kedua ujung.
function MeditationPoseMath.ease(alpha: number): number
	local t = math.clamp(alpha, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Masih dalam masa tenggang sejak meditasi dimulai pada `startedAt` (nil = tidak sedang bermeditasi)?
function MeditationPoseMath.inGrace(startedAt: number?, now: number, grace: number): boolean
	return startedAt ~= nil and now >= startedAt and now - startedAt < grace
end

-- HipHeight duduk dari HipHeight berdiri; tidak pernah negatif dan tidak pernah lebih tinggi dari berdiri.
function MeditationPoseMath.seatedHipHeight(standing: number, fraction: number): number
	return math.max(0, standing * math.clamp(fraction, 0, 1))
end

return MeditationPoseMath
