# Pulau Gabungan + Tangga Agung

Cabang `pulau-gabungan` (dari `sarang-ke-utara`), 2026-12-09.

## Keputusan pemilik

- 8 pulau di cincin diganti **satu pulau besar** untuk semua pemain.
- Letak: **selatan hub** (+Z; bawah hub pada `docs/playground/map.html`).
- Pulau **lebih rendah** dari hub (hub tidak berubah tinggi).
- **Satu** tangga besar bergaya Tiongkok sebagai satu-satunya jalan hub <-> pulau.
- Tiap pemain tetap punya bedeng + tungku + altar sendiri.

## Bentuk

Semua angka di `src/shared/Data/WorldLayout.luau` (`islands`, `lake`, `grandStair`).

| Bagian | Angka |
|---|---|
| Dek pulau (`Commons`) | Y -12; X -134..134, Z 134..290 (268 x 156) |
| Halaman pemain (`Island_N`, 56 x 56) | kisi 4 x 2: X ±36, ±100; Z 186 dan 258; sisi spawn menghadap jalan tengah Z 222 |
| Danau | X ±160, Z 126..316; air Y -14, dasar Y -18 |
| Tanggul sungai-danau | 10 stud (sungai r116, danau mulai Z 126) |
| Tangga Agung | lebar 24; bordes atas Z 64..74 (Y 0), 12 anak tangga, bordes tengah Z 98..110 (Y -6), 12 anak tangga, kaki di Z 134 (Y -12); naik 0,5 / maju 2 |
| `ground.depth` | 16 -> 24 (dasar danau harus di dalam blok tanah) |

Model `Island_N` dipertahankan sebagai "halaman": isi lokalnya sama seperti pulau lama, jadi `Garden`, `Furnace`,
`Hatch`, `Upgrades`, `Nest`, `PlotVisuals`, `TutorialMarkers` tidak berubah. Yang berubah hanya letak dan arah hadap
(`WorldMath.islandCenter`, `islandForward`).

Hiasan tangga: paifang 4 tiang 3 atap (`Props.Paifang`), sepasang paviliun kecil di bordes tengah, dinding batu
berundak, 12 tiang lentera merah, lajur merah di tengah, sepasang singa batu (`Props.StoneLion`) dan pembakar dupa
(`Props.IncenseBurner`) di kaki. Semua primitif; `Data/Props` bisa diganti model Blender tanpa mengubah kode.

## Ikut berubah

- 8 jembatan pulau, 16 torii jembatan, 16 spanduk: dihapus. Tori agung utara tetap.
- Panggung event pindah dari selatan hub (sudut 0) ke **timur** (90) supaya mulut tangga terbuka; lahan event 6 -> 5;
  satu papan pengumuman 90 -> 67,5.
- Ramp sungai cincin: daftar sudut tetap `moat.rampAnglesDeg` (45, 135, 192, 225, 315).
- Danau punya 2 ramp batu (ujung timur dan barat jalan tengah).
- Penghalang tak terlihat: di ruas tangga yang memotong tanggul (dinding penahan + 10 stud) dan keliling tepi danau
  (`WorldMath.lakeBarriers`, 12 stud di atas tanah, 4 stud ke bawah). Dari daratan tidak bisa melompat ke danau atau
  ke tangga; penerbang pedang (tingkat 6) lewat di atasnya.

## Terbukti

- Gerbang: stylua, selene, typecheck, tes Lune, `rojo build`. Tes baru dimutasi (9 mutasi data, semuanya merah).
- Studio solo (MCP, desktop): dunia terbangun; pemain muncul di halaman 1; jalan kaki halaman -> jalan tengah ->
  kaki tangga -> hub dan kembali tanpa melompat; jatuh ke danau lalu naik lewat ramp timur; posisi spawn di dalam
  batas `onOwnIsland`; paifang, tangga, dek terlihat. Penghalang: dari tanggul ke tangga dan sebaliknya tertahan;
  masuk danau sambil melompat dari barat, timur, selatan, utara, sudut, dan sambungan tangga tertahan.

## Belum terbukti

- 2+ pemain (halaman berbeda, lepas halaman saat keluar), sentuh/ponsel, DataStore nyata.
- Tanam/panen, tungku, altar, antar telur ke halaman baru: logikanya tidak diubah, tetapi belum dijalankan ulang di
  Studio setelah pindah.
- Tampilan air danau dan tebing tanggul dari dekat; anggaran instance (tangga ~150 instance, 8 jembatan + torii +
  spanduk hilang; belum dihitung ulang di `docs/budgets.md`).

## Risiko terbuka

- **Jarak antar telur naik**: sarang di barat laut, halaman di selatan. Angka kejar penjaga dan pacing tidak diubah;
  simulasi Qi binatang perlu dilihat lagi (keputusan pemilik).
- **Cacat Terrain lama** (permukaan Terrain 1,5-2 stud di atas Part): lantai hub masih tertutup tanah setinggi ~2 stud,
  jadi tanah hub melandai turun ke bordes atas tangga. Bila cacat itu diperbaiki, landaian hilang sendiri.
- Dari dek ke luar hanya lewat tangga (atau terbang tingkat 6). Tebing danau ~14 stud.
- Penerbang pedang masih bisa mendarat di pulau dari arah mana pun (disengaja: penghalang hanya setinggi 12 stud).
