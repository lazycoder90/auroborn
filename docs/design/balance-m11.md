# Penyeimbangan angka (M11): temuan simulasi

**Keputusan pemilik (2026-11-29): Set A DITERAPKAN** (`Config.OfflineEfficiency 0,75`, `OfflineTierCapFraction 0,35`, `MeditateQiFraction 0,40`, `Beasts.baseQiPerSecond x2`; aturan tes Qi binatang
dilonggarkan 15% -> 25% laju tingkat; **Urat Roh 4x -> 2,5x** supaya tetap = 100% laju yang diharapkan, menutup keputusan terbuka M6 poin 1). Peran bermain aktif (offline 66-85% di tingkat 4+)
**ditunda sebagai keputusan M12**: perkuat penguat aktif (misi berhadiah Qi lebih besar, bonus kebun/Urat). Tabel di bawah dibuat SEBELUM penerapan; angka "Set A" adalah hasil sesudahnya.

Alat: `lune run tools/simulate.luau [jam/hari] [hari maks] [pengali...]` (satu pemain teladan memakai data permainan yang SAMA: stok toko deterministik per rotasi dengan batas
beli per pemain, harga, timer tumbuh/seduh/tetas, tungku, binatang, meditasi, Qi offline, peluang dan jeda terobosan) dan `./tools/simulate_avg.sh` (rata-rata 5 seed).
`lune run tools/balance.luau` menunjukkan batas atas Qi/jam per sumber. Pengali percobaan (tanpa mengubah data): `med=` `off=` `cap=` `pill=` `beast=`.

**Batasan model** (jujur): pemain teladan satu kebijakan tetap (tanam herbal Qi/detik tertinggi yang terjangkau, jual sisa untuk bibit, racik Pil Qi bila ada slot, curi 1 telur
tiap 5 menit, meditasi 30% waktu aktif). Tidak ada misi harian/mingguan, login beruntun, Urat Roh, hadiah King, bonus pemula, maupun Robux. Pemain nyata yang cerdas bisa lebih cepat.
Angka dipakai untuk membandingkan **arah** dan menemukan tingkat yang melenceng jauh, bukan sebagai prediksi.

## Temuan (angka sekarang = bawaan data, rata-rata 5 seed, 2,5 jam main/hari)
Waktu kumulatif (hari) mencapai selesai tiap tingkat vs target rencana (tingkat 1-3 target dihitung dalam **jam bermain**, bukan hari kalender):

| Tingkat selesai | Simulasi | Target |
|---|---|---|
| Mortal | menit pertama | 5 menit |
| Qi Gathering | ~15 menit main (hari 0,1) | 30 menit |
| Foundation | hari 2,0 (~5 jam main) | ±2,5 jam main |
| Golden Core | **hari 6,6** | 3,1 |
| Nascent Soul | **hari 22,2** | 10,1 |
| Spirit Transformation | **hari 54,8** | 24,1 |
| Tribulation | **hari 113,8** | 45,1 |
| Immortal | 4 dari 5 seed selesai dalam 200 hari | 73,1 |

1. **Tingkat 1-3 mendekati target; tingkat 4 ke atas rata-rata 2,2-2,5x lebih lambat dari target** untuk pemain 2,5 jam/hari.
2. **Qi offline mendominasi mulai tingkat 4: 66-85% dari seluruh Qi**; Pil Qi (kebun/tungku) hanya 2-11%, meditasi 8-14%, binatang menyusut dari 55% (tingkat 2) ke 2-6%.
   Artinya bermain aktif (kebun) hampir tidak memajukan tingkat tinggi; pemain "login lalu keluar" nyaris sama majunya. Skalanya terhadap waktu main lemah (lihat bawah).
3. **Skala terhadap waktu main lemah**: dengan set A di bawah, Immortal tercapai hari ~133 (1 jam/hari), ~120 (2,5 jam), ~75 (5 jam). Rencana: gratis rutin 1-2 jam/hari ±6-7 minggu, sangat aktif ±3-4 minggu.
4. **Terobosan tingkat 6-7**: peluang sukses 50% / 40% dan Pil Terobosan mahal (legendary x5 / mythic x3), plus jarak minimum 2-3 hari dan jeda gagal 2-4 jam, membuat tingkat 7 (Tribulation) paling lambat.
5. Stone tidak menjadi hambatan di tingkat tinggi (ratusan ribu Stone menganggur di simulasi); tidak ada **penyerap Stone** selain bibit dan pembelian Robux.

## Kandidat penyetelan (diuji di simulasi, belum diterapkan)
**Set A** = `Config.OfflineEfficiency 0,5 -> 0,75`, `Config.OfflineTierCapFraction 0,25 -> 0,35`, `Config.MeditateQiFraction 0,25 -> 0,40`, `Beasts.baseQiPerSecond x2`.
| (rata-rata 5 seed, hari kumulatif) | Golden Core | Nascent | Spirit Tr. | Tribulation | Immortal |
|---|---|---|---|---|---|
| Target | 3,1 | 10,1 | 24,1 | 45,1 | 73,1 |
| Bawaan (2,5 jam/hari) | 6,6 | 22,2 | 54,8 | 113,8 | >200 (4/5) |
| Set A (2,5 jam/hari) | 4,3 | 11,9 | 33,0 | 97,2 | 119,8 |
| Set A (5 jam/hari) | 2,7 | 9,3 | 23,9 | 55,0 | 75,4 |
| Set A (1 jam/hari) | - | 26,0 | 55,4 | 108,4 | 133,2 |
Dampak set A: tingkat 4-6 jadi 1,2-1,4x target (dari ~2,3x); tingkat 7-8 masih lambat (pengungkit: kebijakan terobosan, bukan sumber Qi). Menggandakan `pill` saja tidak membantu
(Qi pil bergantung pada stok bibit langka yang dibatasi dan Stone).
**Sebelum menerapkan** perlu menyesuaikan aturan yang sudah dijaga tes: "Qi dasar binatang <= 15% laju tingkat tempat ia terbuka" (M1) dan tes Qi/jam per slot tungku vs target; dan
memutuskan apakah perilaku "offline mendominasi" memang diinginkan (permainan idle) atau aktif harus lebih berarti.

## Keputusan yang dibutuhkan dari pemilik
- Apakah target pacing (`Realms.targetDays`) tetap, dan sumber Qi disetel agar pemain 2,5 jam/hari mendekatinya (set A atau lebih kuat)?
- Seberapa besar peran bermain aktif dibanding offline di tingkat tinggi? (Rencana awal: Qi offline hanya satu dari beberapa sumber.)
- Tingkat 6-7: longgarkan terobosan (peluang, resep Pil, jarak minimum) atau biarkan sebagai tembok panjang?
- Penyerap Stone untuk tingkat tinggi (mis. kosmetik/slot tambahan berbayar Stone, bibit mahal) atau dibiarkan.
- Saran harga Robux awal (placeholder, tanpa data pasar): Finish Now ~25-49, Finish All ~99, Restock ~49, Isi Ulang Sarang ~99, Double Qi ~49, Luck/Swift Potion ~49, jimat ~29-49,
  paket Stone 49/199/499, game pass 149-599, kosmetik 99-199. Sesuaikan dengan data rilis terbatas.

## M12 bagian 1: celah pacing ditutup (diputuskan pemilik 2026-11-29)
- **Jatah offline bergulir** (`RoutineMath.offlineAllowance`): kapasitas = batas offline (8 jam; 16 jam dengan game pass), terisi penuh dalam 24 jam NYATA. Kembali berulang tidak menggandakan Qi; pemain sekali sehari tetap dapat 8 jam. Profil lama = jatah penuh.
- **Meditasi** (`RoutineActions.meditationFactor`): penuh sampai 2 jam meditasi per hari UTC, setelah itu x0,25 sampai hari berikutnya (berlaku juga pada pengali Urat Roh; 24 jam diam = 7,5 jam-penuh, bukan 24). Atribut Player `MeditateReduced` disiapkan untuk HUD (belum ditampilkan).
- **Binatang** (`EggMath.capQiPerSecond`): Qi/detik total semua binatang <= 120% laju Qi/jam target tingkat pemain (online dan offline).
- Bug nyata ditemukan di Studio: `InventorySanitize` membangun ulang `routine` dan membuang field baru; diperbaiki + tes.
- Simulasi (`sessions=N` kembali/hari; `refill=60` meniru tanpa jatah), 2,5 jam/hari, rata-rata 5 seed, hari ke Immortal: 1 kembali 119,8 (tidak berubah); **3 kembali: tanpa jatah 61,4, dengan jatah 105,6**; 8 kembali dengan jatah 93,4. Target 73,1. Pemain 5 jam/hari 75,4 dan 1 jam/hari 133,2 tidak berubah (batas binatang dan meditasi tidak mengikat pemain teladan).
- **M13 mengukur Qi misi** (`simulate.luau missions=1`, 20 seed): Immortal 81 ± 6 hari dengan misi baru, 91 ± 5 dengan misi lama, 108 ± 4 tanpa misi; semua tabel 5 seed di dokumen ini berderau ±5-8 hari. Lihat `m13-release-readiness.md`.
- Catatan audit M12: Qi misi yang diperbesar (6-15% biaya level) tidak dimodelkan di `simulate.luau` (sekali per misi, jadi dibatasi tiga misi harian + tiga mingguan); belum diverifikasi lewat simulasi. Simpul Secret Realm tidak lagi jalur Qi pil tanpa batas (lihat `secret-realm.md`).
- Masih terbuka untuk M12 berikutnya: penguat bermain aktif (karena offline tetap 66-85% kemajuan), tingkat 6-8 yang lambat (2,2x target di tingkat 7), skor King, tampilan HUD untuk meditasi menurun.

## Temuan audit independen M11 (belum diputuskan; semua menyangkut pacing, jadi perlu persetujuan pemilik)
Audit mereproduksi tabel simulasi, lalu menemukan bahwa model **meremehkan** pemain yang cerdas. Angka di atas tetap benar untuk pemain teladan, tetapi bukan batas atas.
1. **Frekuensi kembali lebih kuat daripada waktu main.** Batas Qi offline (8 jam, 35% total Qi tingkat) berlaku **per kembali**. Di tingkat 4+, satu login 1 menit setelah 8 jam
   memberi 8 x 0,4 x 0,75 = 2,4 jam-target Qi (96% target harian). Pemain yang masuk tiap 8 jam bisa ±3x laju target tanpa bermain (±25 hari ke Immortal, target 73, di luar jarak minimum 6 hari).
   Simulasi hanya membayar offline sekali per hari. Opsi: batas Qi offline per hari/jam sejak pembayaran terakhir, atau pembayaran berikutnya menunggu.
2. **Meditasi AFK online tanpa batas harian**: 24 jam diam = 9,6 jam-target/hari (3,8x; sebelum M11 2,4x); pemain baru x2 dan Double Qi menumpuk; Urat Roh 2,5x bisa 400% laju target dengan semua pengali (perlu skrip karena urat pindah 5 menit).
3. **Simulasi membekukan 12 slot binatang** (tidak ada aksi buang). Batas atas `tools/balance.luau` untuk 12 binatang terbaik: 195% target di tingkat 4, 726% di tingkat 5-6, 1118% di tingkat 7. Binatang kelangkaan tinggi (mis. 12 bangau Legendary) bisa melampaui target jauh; angka "binatang 2-6%" adalah artefak kebijakan.
4. **Tes aturan Qi binatang (25%)** hanya memeriksa satu binatang Common/Normal (rasio aktual 18-22%), jadi tidak menjaga laju agregat 12 binatang. Perlu tes agregat bila pacing diputuskan.
5. Tingkat 1-3 bisa selesai dalam ±3 kali kembali karena batas 35%; sah menurut desain tetapi tidak dijaga apa pun.
6. Hasil simulasi sesudah Set A: tingkat 7 = 2,2x target (97,2 vs 45,1) dan Immortal 1,6x; hanya tingkat 4-6 yang 1,2-1,4x. Foundation selesai ±hari 1,1 (bukan dalam 2,5 jam main).
7. Skor King ikut naik oleh Qi dasar offline/login/misi (pengali 1): peringkat condong ke tingkat tinggi dan frekuensi login (sudah ditandai di `king.md`).
Sudah diperbaiki dari audit yang sama: `simulate.luau` kini menegakkan jarak minimum terobosan; telemetri tidak lagi mencatat terobosan batal sebagai gagal dan mengirim langkah tutorial 1 (dasar corong); `release_check.luau` mengabaikan komentar dan membaca nilai uji apa pun; label/komentar 4x/25%/50% yang basi.
Tidak diubah (minor, dicatat): AuraLod tanpa histeresis (aura bisa berkedip di batas peringkat/150 stud), mahkota King hanya pada LOD penuh, `SavedQualityLevel` 0 (Automatic) tidak pernah memakai anggaran rendah, pemain baru penuh selama ≤1 dtk sebelum LOD pertama.

## Sisa temuan minor audit yang diperbaiki kemudian (M13 lanjutan)
- LOD aura: histeresis (`AuraLod.StickyFactor` 0,85 untuk peringkat full, `StickyFactorLimit` 1,1 untuk batas 150 stud; parameter `previous` pada `assign`) agar aura tidak berkedip di batas; mahkota King kini juga tampil di detail ringan. Tes histeresis (mutasi merah).
- `UiScale` memutus sambungan kamera lama; petunjuk Realm/Season mencoba lagi bila data belum dimuat.
- `Monetization.verifyPasses`: di server sungguhan pass simulasi (robloxId 0) dicabut dari profil, supaya `/pass` di Studio tidak membocorkan premium ke data nyata.
- Tidak diubah: `SavedQualityLevel` 0 (Automatic) tetap memakai anggaran perangkat (bukan low); join penuh <=1 dtk sebelum LOD pertama; skor King masih menghitung semua Qi dasar (menunggu keputusan pemilik); `BreakthroughBanner` memakai skala layar sendiri (tidak diberi UIScale).
