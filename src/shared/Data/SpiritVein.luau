--!strict
-- Urat Roh (M6): titik meditasi ber-Qi tinggi di hub yang berpindah tiap slot dan diperebutkan (kapasitas terbatas).

local SpiritVein = {}

SpiritVein.SlotSeconds = 5 * 60 -- berpindah tiap 5 menit
SpiritVein.Radius = 9 -- stud dari pusat titik
SpiritVein.Capacity = 3 -- hanya 3 pemain pertama yang mendapat bonus
SpiritVein.MaxHoldSeconds = 150 -- pemegang lebih lama dari ini menyerahkan kursi bila ada yang menunggu (anti-AFK, M20)
SpiritVein.QiMultiplier = 2.5 -- pengali Qi meditasi (meditasi biasa = 40% laju yang diharapkan sejak M11, jadi 2,5x = 100%; sebelumnya 4x pada 25%)
SpiritVein.HubRadius = 24 -- titik berada di lingkaran ini dari pusat hub

-- 8 titik mengelilingi inti hub, di luar poros Tangga Agung (0) dan jembatan utara (180); sudut dalam derajat,
-- diukur dari sumbu +Z.
SpiritVein.AnglesDegrees = { 22.5, 67.5, 112.5, 157.5, 202.5, 247.5, 292.5, 337.5 }

return SpiritVein
