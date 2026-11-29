--!strict
-- Urat Roh (M6): titik meditasi ber-Qi tinggi di hub yang berpindah tiap slot dan diperebutkan (kapasitas terbatas).

local SpiritVein = {}

SpiritVein.SlotSeconds = 5 * 60 -- berpindah tiap 5 menit
SpiritVein.Radius = 9 -- stud dari pusat titik
SpiritVein.Capacity = 3 -- hanya 3 pemain pertama yang mendapat bonus
SpiritVein.QiMultiplier = 4 -- pengali Qi meditasi (meditasi biasa = 25% laju yang diharapkan, jadi 4x = 100%)
SpiritVein.HubRadius = 24 -- titik berada di lingkaran ini dari pusat hub

-- 8 titik di sela jembatan (jembatan ada di sudut kelipatan 45 derajat); sudut dalam derajat, diukur dari sumbu +Z.
SpiritVein.AnglesDegrees = { 22.5, 67.5, 112.5, 157.5, 202.5, 247.5, 292.5, 337.5 }

return SpiritVein
