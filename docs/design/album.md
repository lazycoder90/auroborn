# Album Koleksi (M15.3): ringkasan desain

**Status** (2026-11-29): kode selesai, diuji di Studio (1 pemain) dan lolos gerbang Lune; belum diaudit independen (audit M15 setelah berkah senior). Ditunda dari M7. Struktur: Status, Aturan, Kontrak, Terbukti di Studio, Belum terbukti, Keputusan pemilik, Knob.

## Aturan
- Tiga halaman, penemuan **permanen** (tidak hilang saat herbal dijual/binatang dilepas):
  - **Herbs** (72 entri): 12 herbal x (normal + 5 mutasi), dicatat saat **panen** (`GardenActions.harvest`).
  - **Beasts** (15 entri): binatang x kelangkaan yang bisa keluar dari sarangnya (ayam 3, serigala 4, bangau 4, naga 4), dicatat saat **ambil dari altar** (`EggActions.collect`).
  - **Cosmetics** (12 entri): kosmetik hadiah gratis (realm, Season, dan Merit berkah senior, termasuk yang sudah pensiun), dibaca dari kepemilikan `monetization.cosmetics.owned`. Kosmetik yang dijual dan gelar Collector tidak dihitung.
- Tonggak (`Data/Album.luau`), klaim manual, sekali: Herbs 25/50/100% = 200/600/2.500 Stone; Beasts 25/50/100% = 200/600/2.500; Cosmetics 50/100% = 400/1.500; **Collector** (semua halaman >= 50%) = 1.000 Stone + gelar kosmetik "Collector". **Tidak ada Qi atau kecepatan.** Stone dijepit `Config.MaxStones`.
- Profil lama: sanitasi mengisi album dari herbal dan binatang yang sedang dimiliki; entri dan tonggak yang tidak ada di katalog dibuang.
- Entri baru (herbal, mutasi, binatang, kosmetik) otomatis menambah total halaman; tonggak persen yang sudah diklaim tetap diklaim.

## Kontrak
`GetAlbum()` (RemoteFunction: halaman dengan entri berlabel, tonggak dengan reached/claimed); `ClaimAlbum(id)` (RemoteFunction: `{ok, reason?, stones?, titleId?, summary?}`; alasan `not_reached`, `already`, `unknown`, `bad_request`, `no_data`, `rate`). Panel "Album" (tombol J). Logika murni: `AlbumMath`, data: `Data/Album.luau`, profil: `data.album`.

## Terbukti di Studio (2026-11-29, 1 pemain)
Remote: `not_reached`, `bad_request` (id angka), `unknown` ditolak; tanam dan panen moonleaf -> Herbs 1/72 ("Moonleaf - Normal"); panel J terbuka dengan tiga tab, tonggak, dan 72 baris (tangkapan layar diperiksa). Tes Lune: katalog (72/15/12), pencatatan lewat aksi nyata, panen belum siap tidak tercatat, id palsu diabaikan, klaim sekali, Collector (Stone + gelar), Stone dijepit, sanitasi (palsu dibuang, profil lama terisi); dibuktikan dengan mutasi (klaim tidak ditandai, filter Collector). Tes menemukan satu bug nyata: sanitasi awalnya membuang semua entri.

## Belum terbukti
Klaim sukses lewat remote di server Studio (hanya penolakan; jalur sukses terbukti di Lune pada fungsi yang sama), tab Beasts dan Cosmetics terisi di klien, 2+ pemain, ponsel, DataStore. Jumlah Stone tonggak adalah angka awal; total semua tonggak = 9.500 Stone (3.300 Herbs + 3.300 Beasts + 1.900 Cosmetics + 1.000 Collector) dan belum diperiksa terhadap ekonomi tingkat 6-8 (keputusan terbuka: sink Stone).

**Terbuka (audit M15)**: 6 dari 12 entri Cosmetics (ember, moonstone, sunforge, ashveil, season_vanguard, season_ember_knight) adalah hadiah jalur premium Season = game pass Robux. Akibatnya tonggak `cosmetics_100` (1.500 Stone) butuh game pass Season, dan `cosmetics_50` (syarat Collector) tanpa Robux butuh keenam hadiah gratis (frost, frost_wanderer, emberheart, caldera_walker, Mentor aura dan gelar). Mungkin tidak disengaja; perlu keputusan pemilik (mis. keluarkan kosmetik premium dari halaman atau turunkan syarat Collector).

## Keputusan pemilik
Album 3 halaman (Herb, Beast, Cosmetics/Realm); tonggak memberi Stone + gelar "Collector"; tanpa bonus Qi.

## Knob
`Data/Album.luau` (Milestones: persen, Stone, gelar; ExcludedCosmetics).
