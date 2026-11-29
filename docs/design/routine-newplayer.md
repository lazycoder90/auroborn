# Rutinitas dan Pemain Baru (M7): ringkasan desain

**Status** (diperbarui 2026-11-29): kode selesai, diuji di Studio (1 pemain, lewat MCP) dan diaudit independen. Angka offline/meditasi/misi telah berubah sejak M7 (M11, M12, M13); bagian di bawah memuat nilai SEKARANG. Struktur: Status, Aturan, Kontrak, Terbukti di Studio, Belum terbukti, Perbaikan setelah audit, Keputusan pemilik, Knob.

## Aturan

### Qi offline (jatah bergulir, M12)
- Saat data dimuat: `away = sekarang - lastSeen`. Detik yang dibayar = `min(away, bank jatah)`; bank = token bucket berkapasitas 8 jam (16 jam dengan pass LongOffline), terisi penuh dalam 24 jam NYATA (online maupun offline; `RoutineMath.offlineBank/offlineAllowance`, `Config.OfflineCreditRefillSeconds`). Kembali berulang tidak menggandakan Qi; pemain sekali sehari tetap dapat 8 jam. Profil lama/baru = bank penuh. Panel Quests menampilkan "Offline bank".
- Qi = `detik dibayar x (Qi/detik binatang (dibatasi 120% laju target) + meditasi dasar tingkat itu (40% laju Qi/jam target)) x 0,75` (`Config.OfflineEfficiency`), **dibatasi 35% total Qi tingkat itu per kembali** (`Config.OfflineTierCapFraction`).
- Batas 35% ditemukan oleh tes (tanpa batas, 8 jam offline di tingkat awal melampaui seluruh tingkat). Dengan angka sekarang batas tercapai sekitar 6 menit (tingkat 1), 29 menit (tingkat 2), 2,3 jam (tingkat 3) tanpa binatang (perhitungan dari data; tes menjaga batas); di tingkat 4 meditasi saja 8 jam (24.000) masih di bawah batas (26.250), dengan binatang bisa mengikat.
- `away < 60 dtk`, NaN, atau negatif -> 0. `lastSeen` diperbarui saat Loaded sehingga pemicu ganda tidak menghitung dua kali.
- Qi masuk lewat `Cultivation.grantQi` dengan sumber `offline` yang **tidak dikalikan** pengali pemula/boost; terpotong di level 10 penuh.

### Meditasi harian (M12)
Meditasi penuh sampai 2 jam per hari UTC, setelah itu x0,25 sampai hari berikutnya (`RoutineActions.meditationFactor`; atribut `MeditateReduced` memunculkan peringatan di HUD).

### Login beruntun
Hari UTC. Hari berurutan: streak +1; bolos sehari: reset 1; hari sama / jam mundur: tidak berubah dan **tidak ada hadiah ganda**. Hadiah siklus 7 hari (20..50 Stone, sedikit bibit, Qi 2-3% biaya level, hari ke-7 = 120 Stone + telur ayam langka + Qi 5%); otomatis saat masuk.

### Misi harian dan mingguan
- 3 harian (reset 00:00 UTC) dan 3 mingguan (reset Senin 00:00 UTC), dipilih deterministik dari kolam menurut `(hari|pekan, UserId)` dan **tingkat pemain** (misi tungku hanya di tingkat 2+). Disimpan di profil sehingga naik tingkat tidak mengacak ulang.
- Jenis: tanam, panen, uang dari jual (`earn`), beli bibit, seduh pil, curi telur (dihitung saat telur **sampai di tas**), tetas, meditasi (detik).
- Klaim manual (`ClaimMission`); kemajuan dibatasi target; tidak bisa diklaim dua kali. Hadiah: Stone, bibit, telur, dan Qi = pecahan dari **biaya level saat misi DIPILIH** (`MissionSet.levelCost`, M13: menunda klaim sampai level tinggi tidak menguntungkan): harian 6% (8% untuk misi berat), mingguan 12% (15%). Klaim juga memberi poin Season.
- Penggantian hari/pekan hanya maju (jam mundur diabaikan).

### Alur 5 menit pertama (tutorial)
Profil baru mulai dengan 1 bibit moonleaf. Langkah: tanam -> panen -> makan di Tas -> Qi penuh (level 10) -> terobosan. **Tanam pertama matang tepat 10 dtk** (`TutorialMath.growSpeed`, hanya langkah 1, hanya moonleaf). Pelacak tujuan di layar kiri; pesan sukses saat selesai. Profil lama tingkat 2+ langsung dianggap selesai (`TutorialMath.sync`). Terobosan pertama memakai pil awal (M2). Telemetri corong "NewPlayer" mengirim langkah 1-6.

### Bonus pemula
Qi x2 selama 3 hari sejak `createdAt` (`RoutineMath.newbieMultiplier`), lewat `Cultivation.grantQi` untuk sumber bermain (kebun, pil, binatang, meditasi). **Tidak dikalikan**: `offline`, `login`, `mission`, `breakthrough_witness`, `elder`. Statistik (`stats.qiGainedMonth/Total`) memakai **Qi dasar** (dibagi pengali); skor bulanan King hanya dari sumber aktivitas (lihat `king.md`).

### Kontrak
Remote `ClaimMission(scope, id)`. Hasil via `ActionResult`: `login`, `offline`, `claim`, `tutorial`. Kemajuan misi dikirim lewat snapshot data (digabung tiap 2 dtk). Notifikasi login/offline dikirim 3 dtk setelah data dimuat (menunggu klien menyambung pendengar). Perintah debug: `/dayskip [week]`, `/away <dtk>`, `/mission <jenis> <n>`, `/tutorial <1-6>`.

### Knob penyetelan
`Data/Missions.luau` (kolam, target, hadiah, hadiah login), `Config.OfflineEfficiency/OfflineTierCapFraction/OfflineQiCapSeconds/OfflineCreditRefillSeconds/MinOfflineSeconds`, `Config.MeditateQiFraction/MeditateFullSecondsPerDay/MeditateReducedFactor`, `Config.BeastQiCapFraction`, `Config.NewbieBonusSeconds/NewbieQiMultiplier`, `Config.TutorialGrowSeconds`, `TutorialMath.Steps`.

## Terbukti di Studio
**2026-11-29 (M7, angka saat itu)**: profil baru Stone 70 (50 + login 20), 1 bibit, langkah tutorial 1; tanam pertama **10 dtk**; panen, makan (6 -> +12 Qi, pemula 2x), Qi penuh -> langkah 5; terobosan -> tingkat 2 dan langkah 6; klaim `not_complete`, `bad_scope`, `bad_request`, `bad_mission` ditolak, klaim sukses +30 Stone, klaim kedua `already_claimed`; `/dayskip`: streak 2, misi harian baru, kemajuan mingguan dipertahankan; `/away 30` memberi 0; panel Quests dan pelacak tampil benar. (Saat itu `/away 7200` di tingkat 2 memberi +250 Qi dengan batas 25%; kini batas 35% = 350 Qi.)
**M12-M13**: `/away 28800` pertama dibayar penuh, kedua dan ketiga tidak (jatah habis); klaim misi memakai biaya level snapshot (135 vs 1.008 Qi di level 10).

## Belum terbukti
DataStore (`lastSeen` nyata antar-sesi), 2+ pemain, mobile. Server `Routine.luau` tidak punya tes perilaku di Lune (hanya pemindaian teks sumber `grantQi` dan fungsi murni); catatan kecil: notifikasi klaim melaporkan Qi sebelum terpotong batas level 10 penuh; `Limiter` menolak diam-diam; sanitasi tidak mengisi ulang misi yang sebagian dibuang; `lastSeen` basi bila simpan terakhir gagal; akun baru gratis mendapat 1 bibit dan hadiah login tanpa pembatasan multi-akun.

## Perbaikan setelah audit
- Pergantian hari/pekan **saat pemain online** (dicek tiap 2 dtk); misi baru dan hadiah login datang tanpa masuk ulang.
- Hari/pekan di masa depan pada data dijepit ke sekarang saat dimuat (sebelumnya bisa mengunci misi dan login).
- Bonus pemula tidak menggandakan Qi offline/login/misi; statistik memakai Qi dasar.
- Panel Quests tidak bertumpuk dengan panel lain; teks login memakai hari siklus (1-7).
- Tanam cepat 10 dtk hanya untuk bibit pemula (moonleaf).
- Audit M11-M13: jatah offline bergulir, meditasi harian menurun, biaya level misi di-snapshot, telemetri tutorial langkah 1.

## Keputusan pemilik
Qi offline awalnya (binatang + meditasi dasar 25%) x 50% (M7); sekarang 40% x 75% dengan jatah bergulir (M11, M12). Hadiah = **Spirit Stone + bibit + Qi** (tidak pernah menjual tingkat); Qi misi diperbesar dan dibiarkan (M13). Cakupan inti: offline, login beruntun, misi, alur pemula, bonus pemula. Album koleksi dikerjakan di M15 (`album.md`); berkah senior di M15 (`senior-blessing.md`).
