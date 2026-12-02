--!strict
-- Terbang pedang (M15): dibuka di tingkat MinTier ("Sword flight" di Data/Realms). Hanya cara bergerak dan gaya;
-- tidak memberi Qi. Angka dibaca server (validasi) dan klien (gerak).

local Flight = {}

Flight.MinTier = 6 -- = tingkat dengan unlocks "Sword flight" (dijaga tes)
Flight.Speed = 40 -- stud/detik mendatar (lari 16)
Flight.VerticalSpeed = 24 -- stud/detik naik/turun
Flight.MaxY = 120 -- batas tinggi terbang (puncak gunung 100)
Flight.MinY = -20 -- di bawah dasar sungai (-14): jatuh dari dunia mengakhiri terbang
Flight.HeightTolerance = 8 -- stud di atas MaxY sebelum server menghentikan terbang (lag / momentum)
Flight.HollowMargin = 10 -- stud dari tepi luar lubang Realm: terbang berakhir (masuk hanya lewat gerbang)
Flight.WatchdogSeconds = 1 -- interval pemeriksaan server

-- Visual pedang (dibuat server, terlihat semua pemain; dilas ke HumanoidRootPart).
Flight.Sword = {
	bladeSize = { 0.3, 0.15, 7 }, -- x, y, z (stud)
	guardSize = { 1.6, 0.25, 0.4 },
	offsetY = -3.2, -- di bawah kaki
	bladeColor = { 205, 215, 235 },
	guardColor = { 190, 150, 60 },
	trailColor = { 150, 200, 255 }, -- Trail hanya pada LOD aura "full"
	trailLifetime = 0.6,
}

return Flight
