--!strict
-- Matematika pose rig binatang (M16), murni (tanpa Roblox): dari Beasts.VisualPart + fase langkah menjadi
-- sendi (pivot), sudut animasi, lengan ke pusat bagian, dan orientasi diam. BeastRig mengubahnya ke CFrame:
--   partCFrame = root * T(pivot*s) * R(anim) * T(arm*s) * R(rot)
-- Satuan: stud pada skala 1 (dikali skala oleh pemanggil), sudut radian. Sumbu: x kanan, y atas, z depan negatif.

local Beasts = require(script.Parent.Data.Beasts)

local BeastRigMath = {}

export type Vec = { number }
export type Pose = { pivot: Vec, anim: Vec, arm: Vec, rot: Vec }

BeastRigMath.StrideStuds = 2.4 -- jarak tempuh (pada skala 1) untuk satu siklus langkah
BeastRigMath.RunSpeed = 16 -- stud/detik pada skala 1 yang dianggap "lari penuh" (amplitudo 1)
BeastRigMath.LegSwing = 0.6 -- radian, ayun kaki maksimum
BeastRigMath.WingFlap = 0.55 -- radian, kepak sayap maksimum
BeastRigMath.WingRest = 0.2 -- radian, sayap sedikit terangkat saat diam
BeastRigMath.TailWag = 0.35 -- radian
BeastRigMath.HeadBob = 0.12 -- radian
BeastRigMath.DozePitch = 0.55 -- radian, kepala menunduk saat terlelap
BeastRigMath.IdleBreath = 0.12 -- amplitudo sisa saat diam (ekor/sayap tetap hidup)

local TWO_PI = math.pi * 2

local function degToRad(rot: Vec?): Vec
	if rot == nil then
		return { 0, 0, 0 }
	end
	return { math.rad(rot[1]), math.rad(rot[2]), math.rad(rot[3]) }
end

local function sign(x: number): number
	return if x < 0 then -1 else 1
end

-- Jarak dari pusat akar ke titik terendah rig pada pose diam (stud, positif), untuk menaruh kaki di tanah.
function BeastRigMath.groundOffset(visual: Beasts.Visual, scale: number): number
	local lowest = 0
	for _, part in visual.parts do
		lowest = math.min(lowest, part.offset[2] - part.size[2] / 2)
	end
	return -lowest * scale
end

-- Kemajuan fase (0..1, berulang) dari jarak tempuh pada skala `scale`.
function BeastRigMath.advance(phase: number, movedStuds: number, scale: number): number
	local stride = BeastRigMath.StrideStuds * math.max(scale, 0.05)
	return (phase + movedStuds / stride) % 1
end

-- Amplitudo 0..1 dari kecepatan (stud/detik) pada skala `scale`; tidak pernah di bawah IdleBreath.
function BeastRigMath.amplitude(speed: number, scale: number): number
	local full = BeastRigMath.RunSpeed * math.max(scale, 0.05)
	return math.max(BeastRigMath.IdleBreath, math.clamp(speed / full, 0, 1))
end

-- Pose satu bagian. `t` = waktu (detik) untuk gerak diam (napas), `phase` 0..1 fase langkah,
-- `amp` 0..1 amplitudo, `doze` 0..1 derajat terlelap (kepala menunduk, kaki diam).
function BeastRigMath.pose(
	part: Beasts.VisualPart,
	phase: number,
	amp: number,
	doze: number,
	t: number
): Pose
	local o, s = part.offset, part.size
	local role = part.role
	local p = (phase + (part.phase or 0)) % 1
	local wave = math.sin(p * TWO_PI)
	local rot = degToRad(part.rot)
	if role == "leg" then
		local half = s[2] / 2
		return {
			pivot = { o[1], o[2] + half, o[3] },
			anim = { wave * BeastRigMath.LegSwing * amp * (1 - doze), 0, 0 },
			arm = { 0, -half, 0 },
			rot = rot,
		}
	elseif role == "wing" then
		local side = sign(o[1])
		local half = s[1] / 2
		local flap = BeastRigMath.WingRest + wave * BeastRigMath.WingFlap * amp
		return {
			pivot = { o[1] - side * half, o[2], o[3] },
			anim = { 0, 0, side * flap * (1 - doze) }, -- ujung sayap naik saat flap > 0
			arm = { side * half, 0, 0 },
			rot = rot,
		}
	elseif role == "tail" then
		local half = s[3] / 2
		local wag = math.sin((p + t * 0.6) * TWO_PI) * BeastRigMath.TailWag * amp
		return {
			pivot = { o[1], o[2], o[3] - half },
			anim = { 0, wag * (1 - doze * 0.5), 0 },
			arm = { 0, 0, half },
			rot = rot,
		}
	elseif role == "head" then
		local halfY, halfZ = s[2] / 2, s[3] / 2
		local bob = math.sin(p * 2 * TWO_PI) * BeastRigMath.HeadBob * amp
		return {
			pivot = { o[1], o[2] - halfY, o[3] + halfZ },
			anim = { bob - doze * BeastRigMath.DozePitch, 0, 0 }, -- sudut X negatif = menunduk
			arm = { 0, halfY, -halfZ },
			rot = rot,
		}
	end
	return { pivot = { o[1], o[2], o[3] }, anim = { 0, 0, 0 }, arm = { 0, 0, 0 }, rot = rot }
end

return BeastRigMath
