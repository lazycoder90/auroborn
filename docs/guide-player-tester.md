# Panduan pemain dan tester

Untuk pemilik yang bermain/menguji di Studio. Angka diambil dari `src/shared/Data`; lihat playground (`docs/playground/index.html`) untuk tabel dan kalkulator.

## Kontrol
| Tombol | Fungsi |
|---|---|
| **E** | berinteraksi dengan prompt di dunia (tanam, panen, ambil telur, kios, tungku, altar, gerbang) |
| **B** | Bag (jual herbal, pakai pil) |
| **R** | panen semua |
| **M** | meditasi (diam; berhenti otomatis bila bergerak) |
| **Q / P / L / G / H** | Quests / Store / Ranking / Secret Realm / Season Pass |
| **T / J** | Training (lintasan latihan) / Album koleksi |
| **K** | panel Elder (admin) |
Semua panel juga punya tombol di layar (cocok untuk sentuh). Detail tiap panel: `docs/design/ui-panels.md`.

## Alur 5 menit pertama
1. Tanam bibit Moonleaf di petak pulau sendiri (E) -> tunggu ±10 detik -> panen (E atau R).
2. Makan herbal mentah dari Bag (hanya tingkat Mortal) -> isi Qi.
3. Qi penuh di level 10 -> tekan **Breakthrough** (Pil Terobosan awal sudah ada; terobosan pertama dijamin berhasil) -> Qi Gathering dengan aura pertama.
Pelacak tujuan di kiri atas memandu 5 langkah ini.

## Cara naik tingkat
- **Sumber Qi**: (1) kebun -> tungku -> Pil Qi; (2) curi telur di sarang -> tetas -> binatang memberi Qi/detik; (3) meditasi (lebih besar di Urat Roh); (4) misi harian/mingguan dan login; (5) Qi offline saat pergi.
- Terobosan butuh Pil Terobosan: seduh di tungku dari 3 herbal sekelangkaan tertentu (resep naik per tingkat).
- Target pemain gratis 2,5 jam/hari: Immortal ±73 hari rencana; simulasi pemain teladan 81 ± 6 hari (`docs/design/balance-m11.md`, `m13-release-readiness.md`).
- Tingkat tidak dijual dengan Robux.

## Hub dan dunia
Hub di tengah: kios bibit (utara-selatan), Sell Stand, alas patung King dan papan peringkat, gerbang Secret Realm (utara), titik Urat Roh yang berpindah, sarang di sela pulau (ayam, serigala; bangau dan naga di tingkat lebih tinggi). 8 pulau pemain melingkar dihubungkan jembatan; pulau sendiri memuat petak, tungku, altar tetas.

## Perintah uji (chat; hanya admin, di Studio semua)
| Skenario | Perintah |
|---|---|
| Naik tingkat cepat | `/tier 5 1`, `/ready` (Qi penuh), `/pill 2`, `/qi 5000`, `/cooldown`, `/resetme` |
| Kebun | `/stones 5000`, `/seed frost_lotus 3`, `/grow`, `/herb jade_bamboo 3 3`, `/brewdone` |
| Telur dan sarang | `/egg spirit_wolf 3 4`, `/hatchdone`, `/nestrefill` |
| Hari/offline | `/dayskip` (hari baru, login), `/dayskip week`, `/away 28800` (kembali setelah 8 jam), `/mission harvest 40` |
| Tutorial | `/tutorial 1`..`6` |
| Robux (simulasi) | `/buy FinishTimer plot 1`, `/pass SeasonPremium on`, `/receipt ...`, `/buyagain ...` |
| Fenomena | `/phenomenon spirit_rain` |
| King | `/kingperiod 40` (bulan 40 detik), `/kingfake <userId> <qi>`, `/kingtick`, `/kingadmin off` (ikut peringkat) |
| Secret Realm | `/realm 1` (aktifkan jendela), `/realmtokens 100` |
| Season | `/season 1 660` (geser jadwal + 660 poin) |
Perintah `/king*`, `/realm*`, `/season`, `/buy`, `/pass` hanya di Studio. Di server nyata hanya admin terdaftar (`ServerConfig.AdminUserIds`) yang boleh memakai perintah uji dasar.

## Skenario uji untuk pemilik
1. **Naik tingkat 1 -> 8** dengan `/tier` dan lihat aura tiap tingkat dan level 1 vs 10 (`docs/design/auras.md` sebagai pembanding).
2. **Kebun penuh**: beli bibit, tanam, panen, jual, seduh pil, pakai pil; cek hitung mundur dan mutasi saat fenomena.
3. **Telur**: ambil telur dari sarang dengan penjaga mengejar, tertangkap vs sampai pulau, tetas, lihat Qi/detik.
4. **Offline**: `/away 28800` dua kali; kedua kalinya jatah habis (Quests menampilkan Offline bank).
5. **King**: bulan 40 detik, skor palsu, konfirmasi/diskualifikasi di panel Elder, patung dan Hall of Kings.
6. **Secret Realm**: `/realm 1`, masuk lewat gerbang, panen simpul, lolos dari Frost Warden, tukar token, pakai aura hadiah di Store.
7. **Season**: `/season 1 660`, klaim gratis, premium ditolak tanpa pass, `/pass SeasonPremium on`, klaim premium.
8. **Dua pemain** (Test > Local Server): aura pemain lain, adegan terobosan, perebutan telur/Urat Roh.
9. **Layar kecil**: perkecil jendela Studio atau Device Simulator; panel dan tombol harus muat (skala UI 0,5-1).

## Yang belum terbukti
DataStore dan King lintas server di place yang dipublikasikan, pembelian Robux sungguhan, perangkat nyata, 2+ pemain asli untuk Urat Roh/King, suara dan model buatan sendiri. Daftar lengkap tugas Anda: `docs/release-checklist.md`.
