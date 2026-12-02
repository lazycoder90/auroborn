--!strict
-- Paviliun Puncak (M15): titik meditasi di puncak gunung utara, hanya berguna bagi tingkat tertinggi.
-- Posisinya diambil dari Data/WorldLayout (mountain.puncak), bukan ditulis ulang di sini.

local Peak = {}

Peak.MinTier = 8 -- tingkat minimum yang mendapat pengali (= Realms.TierCount; teks unlock tingkat 8 "Mountain peak")
Peak.QiMultiplier = 1.5 -- pengali Qi meditasi di puncak; <= Urat Roh (2,5) supaya target 28 hari tingkat 8 tidak jauh meleset
Peak.Radius = 10 -- stud mendatar dari pusat paviliun
Peak.HeightTolerance = 6 -- stud vertikal dari lantai puncak (menolak pemain yang melayang di bawah/atas)

return Peak
