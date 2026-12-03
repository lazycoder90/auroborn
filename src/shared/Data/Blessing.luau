--!strict
-- Berkah senior (M15): pemain tingkat tinggi yang bermeditasi dekat pemula yang bermeditasi memberi pemula bonus Qi meditasi dan
-- mendapat "Merit". Pemberi tidak kehilangan apa pun. Merit hanya membuka kosmetik, tidak bisa ditukar Qi. Angka awal, disetel pemilik.

local Blessing = {}

Blessing.SeniorMinTier = 5 -- tingkat minimum pemberi (Nascent Soul ke atas)
Blessing.NoviceMaxTier = 3 -- tingkat maksimum penerima (sampai Foundation)
Blessing.Radius = 30 -- jarak datar maksimum (stud) antara pemberi dan penerima, keduanya sedang bermeditasi
Blessing.NoviceBonus = 0.25 -- tambahan Qi meditasi dasar penerima (tidak menumpuk walau ada beberapa pemberi)
Blessing.MeritPerSecond = 1 -- Merit per detik selama memberkahi paling sedikit satu pemula (tidak dikali jumlah pemula)
Blessing.DailyMeritCap = 1200 -- batas Merit per hari UTC
Blessing.MaxMerit = 1e9

-- Hadiah kosmetik tetap (permanen) saat total Merit tercapai.
Blessing.Rewards = {
	{ id = "mentor_500", merit = 500, kind = "aura", cosmeticId = "mentor" },
	{ id = "mentor_2000", merit = 2000, kind = "title", cosmeticId = "mentor" },
} :: { { id: string, merit: number, kind: string, cosmeticId: string } }

return Blessing
