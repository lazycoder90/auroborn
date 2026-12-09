--!strict
-- Lintasan latihan lari di hub (M15, ditunda dari M5). Checkpoint melingkar; waktu terbaik per pemain menentukan peringkat Agility
-- (+2% kecepatan lari per peringkat, maks +10%). Tidak memberi Qi: hanya Stone sekali per peringkat baru dan kecepatan.

local Training = {}

Training.Radius = 31 -- radius lintasan dari pusat hub (stud); hub berjari-jari 70 sejak M21; lintasan tetap di inti r<35
Training.Checkpoints = 6 -- jumlah checkpoint (1 = garis start/finish), sudut merata mulai StartAngleDegrees
Training.StartAngleDegrees = 30
Training.PassRadius = 5.5 -- jarak datar ke checkpoint agar dianggap lewat
Training.StartDistance = 10 -- jarak maksimum ke garis start untuk memulai
Training.MaxRunSeconds = 40 -- lewat ini lari dibatalkan
Training.MinRunSeconds = 5.5 -- lebih cepat dari ini mustahil (anti-teleport), ditolak; harus <= lari sah tercepat (tes)
Training.SpeedCapFactor = 1.3 -- toleransi kecepatan maksimum terhadap WalkSpeed untuk validasi per ruas
Training.AgilityPerRank = 0.02
Training.MaxRank = 5

-- Batas waktu (detik) tiap peringkat 1..5: peringkat tertinggi yang waktunya <= batas.
Training.RankSeconds = { 20, 16, 13.5, 11.5, 10.5 }
-- Spirit Stone satu kali saat mencapai peringkat itu untuk pertama kali.
Training.RankStones = { 100, 250, 500, 1000, 2000 }

return Training
