# Game prompt Auroborn (disetujui pemilik 2026-12-03; sumber kebenaran desain)

Format dari skill `game-prompt` (plugin roblox-skills). Tag: `[mine]` kata pemilik apa adanya, `[confirmed]` disetujui
pemilik (rencana milestone yang disetujui, `CLAUDE.md`, dokumen desain dengan "Keputusan pemilik"), `[confirmed]` usulan
yang belum disetujui. Angka tidak disalin: dirujuk ke `src/shared/Data/*.luau`.

## 1. Ide asli
- `[confirmed]` Ringkasan ide yang disetujui di awal proyek ada di `docs/plan/ide-asli.md`; rincian, tahap, dan keputusan
  pemilik di `docs/plan/rencana-induk.md` (bagian Context): game kultivasi 8 pemain, dua pola acuan (tanam dan curi)
  dijadikan dua sumber Qi, kriteria mengikat (simpel, banyak titik percepat Robux, event tiap 2 minggu, naik tingkat
  butuh main rutin, pemain baru langsung ketagihan, semua aset buatan sendiri). Dokumen itu ringkasan, bukan kutipan
  kata pemilik, jadi tag `[mine]` belum dipakai.

## 2. Peran
- `[confirmed]` Programmer Luau (`--!strict`), server otoritatif, semua aset dibuat sendiri (`CLAUDE.md`).
- `[confirmed]` Peran lengkap: desainer game Roblox, programmer, desainer lingkungan, technical artist.

## 3. Deskripsi
- `[confirmed]` Game kultivasi Roblox untuk server 8 pemain (7 pemain + 1 Elder): naik 8 tingkat x 10 level lewat kebun
  herbal dan telur binatang roh yang dicuri dari penjaga, pamer aura tiap tingkat, satu Cultivation King per bulan;
  Robux membeli waktu dan gaya, tidak pernah tingkat.

## 4. Pilar
- `[confirmed]` Progres terlihat: aura berubah tiap tingkat (`Data/Auras.luau`), adegan terobosan se-server.
- `[confirmed]` Dua sumber Qi yang berbeda ritme: kebun (sabar, aman) dan sarang (berisiko, penjaga).
- `[confirmed]` Server kecil yang akrab: 8 pemain, Elder manusia, resonansi meditasi kelompok, King bulanan dengan patung.
- `[confirmed]` Adil: tingkat tidak dijual; Robux = waktu dan gaya; odds acak berbayar ditampilkan.
- `[confirmed]` Dunia kecil yang padat ("Lembah Sekte"), bukan peta luas.

## 5. Loop
- `[confirmed]` tanam -> tunggu -> panen -> jual/seduh pil -> Qi -> level -> Pil Terobosan -> tingkat baru -> aura baru;
  cabang: curi telur -> tetas di altar -> binatang memberi Qi/detik -> pendamping.
- `[confirmed]` Harian: meditasi (sampai 2 jam penuh), misi harian/mingguan, Qi offline (bank 8 jam), login beruntun.

## 6. Aturan + angka
- `[confirmed]` Pacing tiap tingkat: `Data/Realms.luau` (`targetDays`; dijaga tes, diubah hanya dengan persetujuan).
- `[confirmed]` Kebun/toko: `Data/Herbs.luau`, `Data/Shop.luau`, `shared/GardenActions`, `ShopMath` (`docs/design/garden-shop.md`).
- `[confirmed]` Tungku dan pil: `docs/design/furnace-pills.md`. Sarang/telur/penjaga: `docs/design/nests-eggs.md`,
  `Data/Beasts.luau`. Fenomena dan Urat Roh: `docs/design/phenomena-vein.md`. Rutinitas: `docs/design/routine-newplayer.md`.
- `[confirmed]` Qi hanya lewat `Cultivation.grantQi`; data pemain hanya lewat `PlayerData.get` di server.
- `[confirmed]` Secret Realm + Season Pass (`docs/design/secret-realm.md`, `season-pass.md`); King (`king.md`).

## 7. Kosakata
- `[confirmed]` Lihat `docs/glossary.md`: Qi (bukan "energi"/XP), Spirit Stone (mata uang), Pil Qi / Pil Terobosan,
  Terobosan, Urat Roh, Elder, Cultivation King, Secret Realm, Realm Token, jam-target.

## 8. Peta
- `[confirmed]` "Lembah Sekte" (`Data/WorldLayout.luau`, `WorldMath`): hub radius 70 (M21; inti r<35 tidak berubah, cincin
  r35-70 = ruang event: panggung, papan pengumuman, lapak festival, 6 lahan kosong), sungai cincin 76-116, 8 pulau di
  radius 150 (56 stud, cincin diputar 22,5 derajat), 4 hutan sarang di radius 215 dengan jalur berkelok, gunung utara dengan
  Paviliun Puncak (tingkat 8, x1,5), lubang Realm dengan penghalang; tanah 1.400 x 1.400 stud, lantai rumput polos.
- `[proposal]` Jalan peziarah utara (M21 kerangka, ritual M22): jembatan di poros utara (180 derajat) -> jalan batu memutar
  sisi timur cekungan Realm -> kaki gunung -> jejak gunung; 4 kuil (tier 3, 4, 5, 7) makin jauh dari hub (200, 324, 406, ~557
  stud). Tori >= 2x (skala 2,2; agung 3,2), jembatan 12 stud. Satu bedeng per pulau (slot tumbuh 4 -> 16 di M22).

## 9. Menit pertama
- `[confirmed]` Tutorial 5 menit (`TutorialMath.Steps`, `docs/design/routine-newplayer.md`): tanam -> panen -> makan herbal
  di Tas -> Qi penuh -> Pil Terobosan awal; penanda tutorial di dunia; terobosan pertama dijamin berhasil.
- `[confirmed]` Jalan keluar saat buntu: meditasi selalu memberi Qi dasar; bibit pemula; pemain bangkrut bisa memanen herbal
  mentah untuk Qi.

## 10. Monetisasi
- `[confirmed]` `Data/Products.luau` (`robloxId = 0` sampai dibuat), `docs/design/monetization.md`: boost waktu, timer
  selesai, kosmetik aura, Season Pass premium; tidak pernah menjual tingkat; odds acak berbayar ditampilkan dan
  `PolicyService` dihormati.

## 11. Perangkat + keamanan
- `[confirmed]` PC dan ponsel (skala UI 0,5-1; prompt tahan: gerbang Realm 0,6 dtk, sarang 0,4 dtk, petak/tungku/altar
  0); gamepad baru tombol B menutup panel (`UiKit`), navigasi gamepad belum ada; server memutuskan Qi, item, Stone;
  setiap remote di `shared/Remotes.luau` memvalidasi tipe, rentang, keadaan, laju; rahasia hanya di
  `server/ServerConfig.luau`.
- `[confirmed]` Uji ponsel dan 2+ pemain masih terbuka (`docs/release-checklist.md`).

## 12. Definisi selesai
- `[confirmed]` Perintah verifikasi `CLAUDE.md` (stylua, selene, typecheck, Lune, rojo build) + audit independen per
  milestone; bukti Studio (tangkapan layar, angka) untuk yang tidak dicakup tes; "Belum terbukti" ditulis eksplisit.
- `[confirmed]` Pemain baru menanam dan memanen pertama kali dalam 3 menit; terobosan pertama dalam 10 menit.

## Terbuka
1. Nama game final (belum diputuskan; nama kerja Auroborn, kandidat di `docs/plan/rencana-induk.md`).
