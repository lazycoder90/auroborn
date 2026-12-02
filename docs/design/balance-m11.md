# Penyeimbangan angka (M11-M13)

Dokumen ini bertumbuh bertahap. **Bagian A-C adalah keadaan SEKARANG; bagian D adalah arsip** (angka lama, jangan dipakai sebagai angka sekarang). Angka rata-rata 5 seed berderau (±5-8 hari); sumber angka yang bisa dipertahankan: 20 seed di `m13-release-readiness.md`.

## A. Keputusan yang berlaku sekarang
- **Set A diterapkan** (M11, keputusan pemilik): `Config.OfflineEfficiency` 0,75, `OfflineTierCapFraction` 0,35, `MeditateQiFraction` 0,40, `Beasts.baseQiPerSecond` x2 (ayam/serigala/bangau/naga 0,06/0,3/1,2/4,4 Qi/dtk dasar); aturan tes Qi binatang 15% -> 25%; Urat Roh 4x -> 2,5x. Target pacing `Realms.targetDays` dikunci (perlu persetujuan pemilik untuk mengubah).
- **Celah pacing M12 ditutup** (keputusan pemilik): jatah offline bergulir (8 jam, terisi 24 jam nyata; 16 jam dengan pass; `RoutineMath.offlineAllowance`), meditasi penuh 2 jam per hari UTC lalu x0,25 (`RoutineActions.meditationFactor`; HUD menampilkan peringatan lewat atribut `MeditateReduced`), Qi total binatang <= 120% laju target tingkat (`EggMath.capQiPerSecond`), simpul Secret Realm tidak lagi jalur Qi pil tanpa batas (`secret-realm.md`).
- **Qi misi** (M12-M13, dibiarkan oleh pemilik): harian 6-8%, mingguan 12-15% dari biaya level saat misi DIPILIH (`MissionSet.levelCost`).
- **Skor King** hanya Qi aktivitas (meditasi, binatang online, pil, herbal mentah; opsi b, `king.md`). Histeresis LOD aura, mahkota di LOD ringan, dan pencabutan pass simulasi di server sungguhan (M13).

**Angka sekarang** (20 seed, 2,5 jam/hari, hari ke selesai; target dalam kurung; sumber `m13-release-readiness.md`): tanpa misi Immortal 107,8 ± 4,1; **dengan misi baru 81,0 ± 5,6 (73,1)**; Tribulation 68,8 ± 5,6 (45,1). Set A 5 seed: Golden Core 4,3 (3,1), Nascent 11,9 (10,1), Spirit Tr. 33,0 (24,1); 5 jam/hari Immortal 75,4; 1 jam/hari 133,2; 3 kembali/hari tanpa jatah 61,4 vs dengan jatah 105,6, 8 kembali 93,4 (5 seed, berderau).

## B. Alat dan batasan model
`lune run tools/simulate.luau [jam/hari] [hari maks] [med= off= cap= pill= beast= refill= sessions= seed= missions=1 mscale=]` memakai data permainan yang SAMA (stok toko deterministik per rotasi dengan batas beli, harga, timer, tungku, binatang, meditasi, Qi offline, peluang dan jeda terobosan dengan jarak minimum). `./tools/simulate_avg.sh jam hari [opsi]` merata-ratakan seed (`SEEDS=N`, default 5; keluaran memuat galat baku). `lune run tools/balance.luau` menampilkan batas atas Qi/jam per sumber (angka batas 12 binatang di arsip D dihitung sebelum batas 120%). `missions=1` memodelkan klaim 3 misi harian + login + 3 mingguan (asumsi pemain selalu menyelesaikannya).
**Batasan** (jujur): pemain teladan satu kebijakan tetap (tanam herbal Qi/detik tertinggi terjangkau, jual sisa untuk bibit, racik Pil Qi, curi 1 telur per 5 menit, meditasi 30% waktu aktif). Tanpa Urat Roh, hadiah King, bonus pemula, maupun Robux; misi hanya dengan `missions=1`. Pemain nyata yang cerdas bisa lebih cepat. Angka membandingkan arah dan menemukan tingkat yang melenceng, bukan prediksi.

## B2. Pengali meditasi M15 (resonansi, Puncak) dan pacing

Sejak M15 pengali meditasi = Urat Roh x Puncak x resonansi x faktor harian (`CultivationMath.meditationMultiplier`; sumber tetap `"meditation"`, jadi daftar putih King tidak berubah).
- **Resonansi** (`Config.ResonanceMultiplier` 1,15, `ResonanceRadius` 8, `ResonanceMinOthers` 2): berlaku hanya saat **3+ pemain** bermeditasi dalam 8 stud satu sama lain. Batas atas pengaruh pacing: meditasi = 40% laju target x maks 2 jam penuh/hari -> 1,15x menambah paling banyak **0,15 x 0,4 x (2/24) ~ 0,5% laju harian** bagi pemain yang selalu bermeditasi berkelompok (jauh di bawah ambang 5%). Tidak dimodelkan di `tools/simulate*` (pemain teladan sendirian).
- **Paviliun Puncak** (`Data/Peak.luau`: `MinTier` 8, `QiMultiplier` 1,5, `Radius` 10, `HeightTolerance` 6): hanya tingkat 8 (Immortal), tempat tetap di puncak gunung utara, tidak bertumpuk dengan Urat Roh (keduanya butuh duduk di tempat berbeda). Pengaruh pada tingkat 8: meditasi 2 jam/hari x 1,5 = +0,2 jam-target/hari (~+0,8% dari 24 jam-target), jadi target 28 hari tingkat 8 bergeser < 1 hari. 2,0x ditolak karena bersama Double Qi + pemula bisa 300%+ laju target saat diam. Tidak dimodelkan di simulasi.

## C. Yang masih terbuka
- **Terobosan tingkat 6-7**: peluang 50% / 40%, Pil Terobosan mahal (legendary x5 / mythic x3), jarak minimum 2-3 hari, jeda gagal 2-4 jam membuat tingkat 7 paling lambat; tingkat 7-8 masih di atas target (Tribulation 1,5x, Immortal 1,1x dengan misi baru): longgarkan atau biarkan sebagai tembok panjang?
- **Penyerap Stone** untuk tingkat tinggi (ratusan ribu Stone menganggur): kosmetik/slot berbayar Stone, bibit mahal, atau dibiarkan.
- **Akun ganda Urat Roh** (`phenomena-vein.md`) dan tumpukan pengali pemula/Double Qi.
- **Harga Robux awal** (placeholder, tanpa data pasar): Finish Now ~25-49, Finish All ~99, Restock ~49, Isi Ulang Sarang ~99, Double Qi ~49, Luck/Swift Potion ~49, jimat ~29-49, paket Stone 49/199/499, game pass 149-599, kosmetik 99-199; sesuaikan dengan data rilis terbatas.
- Catatan minor yang tidak diubah: kualitas grafis Automatic (`SavedQualityLevel` 0) memakai anggaran perangkat (bukan low); pemain yang baru masuk tampil penuh <=1 dtk sebelum LOD pertama; `BreakthroughBanner` memakai skala layar sendiri tanpa UIScale.

## D. Arsip (riwayat; jangan dipakai sebagai angka sekarang)

### D1. Temuan M11 awal, SEBELUM Set A (5 seed, berderau)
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
(tabel ini: kondisi SEBELUM Set A; data sekarang = Set A)

1. **Tingkat 1-3 mendekati target; tingkat 4 ke atas rata-rata 2,2-2,5x lebih lambat dari target** untuk pemain 2,5 jam/hari.
2. **Qi offline mendominasi mulai tingkat 4: 66-85% dari seluruh Qi**; Pil Qi (kebun/tungku) hanya 2-11%, meditasi 8-14%, binatang menyusut dari 55% (tingkat 2) ke 2-6%.
   Artinya bermain aktif (kebun) hampir tidak memajukan tingkat tinggi; pemain "login lalu keluar" nyaris sama majunya. Skalanya terhadap waktu main lemah (lihat bawah).
3. **Skala terhadap waktu main lemah**: dengan set A di bawah, Immortal tercapai hari ~133 (1 jam/hari), ~120 (2,5 jam), ~75 (5 jam). Rencana: gratis rutin 1-2 jam/hari ±6-7 minggu, sangat aktif ±3-4 minggu.
4. **Terobosan tingkat 6-7**: peluang sukses 50% / 40% dan Pil Terobosan mahal (legendary x5 / mythic x3), plus jarak minimum 2-3 hari dan jeda gagal 2-4 jam, membuat tingkat 7 (Tribulation) paling lambat.
5. Stone tidak menjadi hambatan di tingkat tinggi (ratusan ribu Stone menganggur di simulasi); tidak ada **penyerap Stone** selain bibit dan pembelian Robux.


### D2. Kandidat Set A, 5 seed (sudah diterapkan, lihat A)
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
**(Dilakukan: tes Qi binatang kini 25%.)** Sebelum menerapkan perlu menyesuaikan aturan yang sudah dijaga tes: "Qi dasar binatang <= 15% laju tingkat tempat ia terbuka" (M1) dan tes Qi/jam per slot tungku vs target; dan
memutuskan apakah perilaku "offline mendominasi" memang diinginkan (permainan idle) atau aktif harus lebih berarti.


### D3. M12 bagian 1 (sudah ditutup; lihat A)
- **Jatah offline bergulir** (`RoutineMath.offlineAllowance`): kapasitas = batas offline (8 jam; 16 jam dengan game pass), terisi penuh dalam 24 jam NYATA. Kembali berulang tidak menggandakan Qi; pemain sekali sehari tetap dapat 8 jam. Profil lama = jatah penuh.
- **Meditasi** (`RoutineActions.meditationFactor`): penuh sampai 2 jam meditasi per hari UTC, setelah itu x0,25 sampai hari berikutnya (berlaku juga pada pengali Urat Roh; 24 jam diam = 7,5 jam-penuh, bukan 24). Atribut Player `MeditateReduced` disiapkan untuk HUD (belum ditampilkan).
- **Binatang** (`EggMath.capQiPerSecond`): Qi/detik total semua binatang <= 120% laju Qi/jam target tingkat pemain (online dan offline).
- Bug nyata ditemukan di Studio: `InventorySanitize` membangun ulang `routine` dan membuang field baru; diperbaiki + tes.
- Simulasi (`sessions=N` kembali/hari; `refill=60` meniru tanpa jatah), 2,5 jam/hari, rata-rata 5 seed, hari ke Immortal: 1 kembali 119,8 (tidak berubah); **3 kembali: tanpa jatah 61,4, dengan jatah 105,6**; 8 kembali dengan jatah 93,4. Target 73,1. Pemain 5 jam/hari 75,4 dan 1 jam/hari 133,2 tidak berubah (batas binatang dan meditasi tidak mengikat pemain teladan).
- **M13 mengukur Qi misi** (`simulate.luau missions=1`, 20 seed): Immortal 81 ± 6 hari dengan misi baru, 91 ± 5 dengan misi lama, 108 ± 4 tanpa misi; semua tabel 5 seed di dokumen ini berderau ±5-8 hari. Lihat `m13-release-readiness.md`.
- Catatan audit M12: Qi misi yang diperbesar (6-15% biaya level) tidak dimodelkan di `simulate.luau` (sekali per misi, jadi dibatasi tiga misi harian + tiga mingguan); belum diverifikasi lewat simulasi. Simpul Secret Realm tidak lagi jalur Qi pil tanpa batas (lihat `secret-realm.md`).
- Masih terbuka untuk M12 berikutnya: penguat bermain aktif (karena offline tetap 66-85% kemajuan), tingkat 6-8 yang lambat (2,2x target di tingkat 7), skor King, tampilan HUD untuk meditasi menurun.


### D4. Temuan audit independen M11 (ditutup oleh M12/M13/opsi b; ditulis sebagai kondisi saat itu)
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


### D5. Sisa temuan minor audit (M13 lanjutan)
- LOD aura: histeresis (`AuraLod.StickyFactor` 0,85 untuk peringkat full, `StickyFactorLimit` 1,1 untuk batas 150 stud; parameter `previous` pada `assign`) agar aura tidak berkedip di batas; mahkota King kini juga tampil di detail ringan. Tes histeresis (mutasi merah).
- `UiScale` memutus sambungan kamera lama; petunjuk Realm/Season mencoba lagi bila data belum dimuat.
- `Monetization.verifyPasses`: di server sungguhan pass simulasi (robloxId 0) dicabut dari profil, supaya `/pass` di Studio tidak membocorkan premium ke data nyata.
- Tidak diubah: `SavedQualityLevel` 0 (Automatic) tetap memakai anggaran perangkat (bukan low); join penuh <=1 dtk sebelum LOD pertama; skor King kini hanya Qi aktivitas (diputuskan: opsi b); `BreakthroughBanner` memakai skala layar sendiri (tidak diberi UIScale).
