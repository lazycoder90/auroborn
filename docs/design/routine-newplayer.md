# Rutinitas dan Pemain Baru (M7): ringkasan desain

Status (2026-11-29): kode selesai, **diuji di Studio** (1 pemain, lewat MCP) dan **diaudit independen** (temuan penting diperbaiki, lihat "Diperbaiki setelah audit").
Belum terbukti: DataStore (lastSeen nyata antar-sesi), 2+ pemain, mobile. Keputusan pemilik: Qi offline =
**(binatang + meditasi dasar 25%) x 50%**; hadiah = **Spirit Stone + bibit + Qi kecil** (tidak pernah menjual tingkat);
cakupan **inti**: offline, login beruntun, misi harian/mingguan, alur pemula, bonus pemula. **Ditunda**: album koleksi
dan berkah senior.

## Qi offline
- Saat data dimuat: `away = sekarang - lastSeen`; Qi = `min(away, 8 jam) x (Qi/detik binatang + meditasi dasar tingkat itu) x 0,5`.
- **Batas per kembali = 25% total Qi tingkat itu** (`Config.OfflineTierCapFraction`). Ditemukan oleh tes: tanpa batas, 8 jam
  offline di tingkat 1-3 (laju meditasi dihitung per jam bermain) melampaui bagian besar bahkan seluruh tingkat. Batas hanya
  mengikat di tingkat awal; tingkat 4+ jauh di bawahnya.
- `away < 60 dtk`, NaN, atau negatif -> 0 (keluar-masuk cepat tidak menghasilkan apa-apa). `lastSeen` diperbarui saat Loaded
  sehingga pemicu ganda tidak menghitung dua kali.
- Qi masuk lewat `Cultivation.grantQi` (ikut pengali pemula, terpotong di level 10 penuh).

## Login beruntun
Hari UTC. Hari berurutan: streak +1; bolos sehari: reset 1; hari sama / jam mundur: tidak berubah dan **tidak ada hadiah ganda**.
Hadiah siklus 7 hari (20..50 Stone, sedikit bibit, hari ke-7 = 120 Stone + telur ayam langka); otomatis saat masuk.

## Misi harian dan mingguan
- 3 harian (reset 00:00 UTC) dan 3 mingguan (reset Senin 00:00 UTC), dipilih deterministik dari kolam menurut `(hari|pekan, UserId)`
  dan **tingkat pemain** (misi tungku hanya muncul di tingkat 2+). Disimpan di profil sehingga naik tingkat tidak mengacak ulang.
- Jenis: tanam, panen, uang dari jual (`earn`), beli bibit, seduh pil, curi telur (dihitung saat telur **sampai di tas**, bukan saat
  diambil), tetas, meditasi (detik).
- Klaim manual (`ClaimMission`); kemajuan dibatasi target; tidak bisa diklaim dua kali. Hadiah: Stone, bibit, telur, dan Qi =
  pecahan dari biaya level saat ini (2-3% harian, 8-10% mingguan).
- Penggantian hari/pekan hanya maju (jam mundur diabaikan).

## Alur 5 menit pertama (tutorial)
Profil baru mulai dengan 1 bibit moonleaf. Langkah: tanam -> panen -> makan di Tas -> Qi penuh (level 10) -> terobosan.
**Tanam pertama matang tepat 10 dtk** (`TutorialMath.growSpeed`, hanya saat langkah 1). Pelacak tujuan di layar kiri; pesan sukses saat
selesai. Profil lama dengan tingkat 2+ langsung dianggap selesai (`TutorialMath.sync`). Terobosan pertama memakai pil awal (M2).

## Bonus pemula
Qi x2 selama 3 hari sejak `createdAt` (`RoutineMath.newbieMultiplier`), lewat `Cultivation.grantQi` untuk sumber bermain (kebun, pil,
binatang, meditasi). **Tidak berlaku** untuk `offline`, `login`, `mission` (sudah dibatasi pecahan tingkat; batas 25% tidak boleh digandakan).
Statistik (`stats.qiGainedMonth/Total`) memakai **Qi dasar** (dibagi pengali), jadi peringkat King M10 adil bagi pemain lama. Sejak M13+ skor bulanan hanya dari Qi aktivitas (lihat `king.md`).

## Kontrak
Remote baru `ClaimMission(scope, id)`. Hasil via `ActionResult`: `login`, `offline`, `claim`, `tutorial`. Kemajuan misi dikirim
lewat snapshot data (digabung tiap 2 dtk). Perintah debug: `/dayskip [week]`, `/away <dtk>`, `/mission <jenis> <n>`, `/tutorial <1-6>`.

## Terbukti di Studio (2026-11-29)
Profil baru: Stone 70 (50 + login 20), 1 bibit, langkah tutorial 1; tanam pertama **10 dtk**; panen, makan (6 -> **+12 Qi**, pemula 2x),
Qi penuh -> langkah 5; terobosan -> tingkat 2 dan langkah 6. Klaim: `not_complete`, `bad_scope`, `bad_request`, `bad_mission` ditolak;
klaim sukses +30 Stone; klaim kedua `already_claimed` tanpa Stone tambahan. `/dayskip`: streak 2, misi harian baru, kemajuan mingguan
dipertahankan. `/away 7200` di tingkat 2: +250 Qi (batas 25%) dan `/away 30` memberi 0. Panel Quests dan pelacak tampil benar.

## Diperbaiki setelah audit
- Pergantian hari/pekan **saat pemain online** (sebelumnya hanya saat masuk): dicek tiap 2 dtk; misi baru dan hadiah login datang tanpa masuk ulang.
- Hari/pekan di masa depan pada data (korup, jam salah) dijepit ke sekarang saat dimuat (sebelumnya bisa mengunci misi dan login selamanya).
- Bonus pemula tidak lagi menggandakan Qi offline/login/misi; statistik bulanan memakai Qi dasar.
- Panel Quests tidak lagi bertumpuk dengan Bag/Toko/Tungku/Altar; teks login memakai hari siklus (1-7) dan streak.
- Tanam pertama 10 dtk hanya untuk bibit pemula (moonleaf), bukan bibit mahal yang dibeli di langkah 1.
- Tes: variabel mati dihapus; uji sanitasi hari masa depan, tidak terkunci setelah dijepit, dan tanam cepat hanya moonleaf.

## Tidak diubah (dicatat)
- Notifikasi klaim melaporkan Qi sebelum terpotong batas level 10 penuh; `Limiter` menolak diam-diam; sanitasi tidak mengisi ulang misi yang
  sebagian dibuang (set kosong sampai pergantian hari); `lastSeen` basi bila simpan terakhir gagal (dampak kecil, maks 25% tingkat).
- Server `Routine.luau` tidak punya tes Lune (hanya Studio).

## Keterbatasan yang diketahui
- Pemberitahuan login/offline dikirim 3 dtk setelah data dimuat (menunggu klien menyambung pendengar); jika klien lambat bisa terlewat
  (hadiah tetap diberikan).
- Batas 25% membuat offline di tingkat 1-3 hampir datar (cukup ±25 menit offline untuk mencapai batas); sengaja, agar tingkat awal
  tidak terlewati.
- Akun baru gratis mendapat 1 bibit dan hadiah login; tidak ada pembatasan multi-akun (di luar jangkauan).

## Knob penyetelan
`Data/Missions.luau` (kolam, target, hadiah, hadiah login), `Config.Offline*`, `Config.NewbieBonusSeconds/NewbieQiMultiplier`,
`Config.TutorialGrowSeconds`, `TutorialMath.Steps`.
