--!strict
-- Pose meditasi duduk bersila (R15). Data saja: angka disetel di Studio, logika tidak berubah.
--
-- Turun badan dikerjakan server lewat Humanoid.HipHeight (root benar-benar turun, jadi aura/partikel/nameplate/kamera ikut).
-- Lipatan sendi dikerjakan tiap klien lewat Motor6D.Transform (tidak direplikasi) untuk semua pemain yang Meditating.
--
-- Sudut sendi dalam derajat, diterapkan sebagai CFrame.fromEulerAnglesYXZ(x, y, z): putaran Z dulu, lalu X, lalu Y (sumbu
-- bagian induk). Karakter menghadap -Z, kanan = +X. X positif pada pinggul/bahu = tungkai ke depan; Y positif = memutar
-- ke kiri karakter.

local MeditationPose = {}

export type Joint = { x: number, y: number, z: number }

MeditationPose.BlendSeconds = 0.35 -- lama transisi masuk/keluar pose
MeditationPose.SeatedHipHeightFraction = 0.25 -- HipHeight saat duduk = HipHeight berdiri x ini (R15 bawaan 2 -> 0.5)
MeditationPose.StartGraceSeconds = 1.5 -- server mengabaikan FloorMaterial=Air selama badan turun di awal meditasi
MeditationPose.LocalCancelMoveThreshold = 0.05 -- klien lokal: MoveDirection di atas ini -> lepas pose tanpa menunggu server

-- Nama sendi R15 (Motor6D, atau AnimationConstraint pada rig yang di-upgrade) -> sudut pose. Sumbu rig upgrade diasumsikan sama; setel di Studio bila beda.
-- Sendi yang tidak disebut tetap mengikuti animasi bawaan.
MeditationPose.R15 = {
	-- Paha ke depan (90) dan terbuka ke samping (40).
	LeftHip = { x = 90, y = 40, z = 0 },
	RightHip = { x = 90, y = -40, z = 0 },
	-- Betis dilipat mendatar ke arah tengah badan (putaran pada sumbu Z paha yang kini tegak).
	LeftKnee = { x = 0, y = 0, z = 130 },
	RightKnee = { x = 0, y = 0, z = -130 },
	LeftAnkle = { x = 0, y = 0, z = 0 },
	RightAnkle = { x = 0, y = 0, z = 0 },
	-- Punggung tegak, kepala sedikit menunduk.
	Waist = { x = 0, y = 0, z = 0 },
	Neck = { x = -8, y = 0, z = 0 },
	-- Lengan turun ke depan, siku sedikit tertekuk: telapak di atas lutut.
	LeftShoulder = { x = 30, y = 0, z = -10 },
	RightShoulder = { x = 30, y = 0, z = 10 },
	LeftElbow = { x = 40, y = 0, z = 0 },
	RightElbow = { x = 40, y = 0, z = 0 },
	LeftWrist = { x = 0, y = 0, z = 0 },
	RightWrist = { x = 0, y = 0, z = 0 },
} :: { [string]: Joint }

return MeditationPose
