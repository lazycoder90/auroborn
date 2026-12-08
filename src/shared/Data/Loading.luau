--!strict
-- Data layar muat (M19). Warna (tabel RGB, agar bisa dimuat tes Lune) ada di sini (bukan di UiKit) karena layar muat berjalan di ReplicatedFirst,
-- sebelum modul klien lain ada.
local Loading = {
	Title = "Auroborn",
	Subtitle = "Entering the valley...",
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
		-- Bahasa Inggris, sama dengan UI di dalam game (M24).
		"Plant herbs in your plot and harvest them when ripe.",
		"Meditating near other players adds resonance.",
		"Nest guardians doze off: that is when to take an egg.",
		"Breakthrough starts from the Breakthrough Pill hotbar slot.",
		"Robux buys time and style, never a tier.",
		"Open Settings to change options and redeem codes.",
	},
}
return Loading
