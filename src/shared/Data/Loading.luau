--!strict
-- Data layar muat (M19). Warna (tabel RGB, agar bisa dimuat tes Lune) ada di sini (bukan di UiKit) karena layar muat berjalan di ReplicatedFirst,
-- sebelum modul klien lain ada.
local Loading = {
	Title = "Auroborn",
	Subtitle = "Memuat lembah...",
	TimeoutSeconds = 20, -- layar muat dilepas paksa bila klien tidak memberi tanda siap
	FadeSeconds = 0.5,
	MinSeconds = 1.2, -- tampil minimal agar tidak berkedip
	TipSeconds = 3.5,
	Colors = {
		bg = { 10, 12, 20 },
		text = { 244, 241, 255 },
		muted = { 170, 172, 196 },
		bar = { 132, 96, 220 },
		track = { 40, 44, 64 },
	},
	Tips = {
		"Tanam herb di plotmu, lalu panen saat matang.",
		"Meditasi bersama pemain lain menambah resonansi.",
		"Penjaga sarang tidur sesaat: saat itulah telur bisa diambil.",
		"Terobosan dimulai dari slot Breakthrough Pill di hotbar.",
		"Robux membeli waktu dan gaya, tidak pernah tingkat.",
		"Tekan O untuk membuka pengaturan dan menebus kode.",
	},
}
return Loading
