# Panduan pemain dan tester

Untuk pemilik yang bermain/menguji di Studio. Angka diambil dari `src/shared/Data`; lihat playground (`docs/playground/index.html`) untuk tabel dan kalkulator.

## Kontrol
| Tombol | Fungsi |
|---|---|
| **E** | berinteraksi dengan prompt di dunia (tanam, panen, ambil telur, kios, tungku, altar, gerbang) |
| **1-9, 0** | hotbar (M16): pilih bibit, pakai Pil Qi, makan herbal mentah (Mortal), **Pil Terobosan = terobosan** |
| **B** | Bag (jual herbal, pakai pil, item di luar 10 slot) |
| **R** | panen semua (tombol di kiri hotbar) |
| **M** | meditasi (tombol di kiri hotbar; diam; berhenti otomatis bila bergerak) |
| **F** | terbang pedang (tingkat >= 6); **Space** naik, **Shift** turun (gamepad A / L2); W/A/S/D relatif kamera; masuk lubang Realm dari udara = dipindahkan ke hub (M15) |
| **Esc** | menutup semua panel (M15) |
| **Q / P / L / G / H** | Quests / Store / Ranking / Secret Realm / Season Pass |
| **T / J** | Training (lintasan latihan) / Album koleksi |
| **K** | panel Elder (admin) |
Semua panel juga punya tombol di layar (cocok untuk sentuh; terbang: tombol Fly + Up/Down). Detail tiap panel: `docs/design/ui-panels.md`.

## Alur 5 menit pertama
1. Tanam bibit Moonleaf di petak pulau sendiri (E) -> tunggu ±10 detik -> panen (E atau R).
2. Makan herbal mentah dari Bag (hanya tingkat Mortal) -> isi Qi.
3. Qi penuh di level 10 -> tekan **slot Pil Terobosan di hotbar** (berdenyut "Breakthrough!"; pil awal sudah ada; terobosan pertama dijamin berhasil) -> pemain melayang 7 detik lalu Qi Gathering dengan aura pertama.
Pelacak tujuan di kiri atas memandu 5 langkah ini.

## Cara naik tingkat
- **Sumber Qi**: (1) kebun -> tungku -> Pil Qi; (2) curi telur di sarang -> tetas -> binatang memberi Qi/detik; (3) meditasi (lebih besar di Urat Roh); (4) misi harian/mingguan dan login; (5) Qi offline saat pergi.
- Terobosan butuh Pil Terobosan: seduh di tungku dari 3 herbal sekelangkaan tertentu (resep naik per tingkat).
- Target pemain gratis 2,5 jam/hari: Immortal ±73 hari rencana; simulasi pemain teladan 81 ± 6 hari (`docs/design/balance-m11.md`, `m13-release-readiness.md`).
- Tingkat tidak dijual dengan Robux.

## Hub dan dunia ("Lembah Sekte", M15)
Hub di tengah (gazebo di atas alas King, kios bibit, Sell Stand, papan peringkat, gerbang Secret Realm di utara, titik Urat Roh yang berpindah) dikelilingi **sungai cincin**. Di selatan hub, **Tangga Agung** (gerbang paifang, 24 anak tangga) turun ke **satu pulau gabungan** di danau: 8 halaman pemain (petak, tungku, altar tetas) di kiri-kanan jalan tengah. Tangga itu satu-satunya jalan hub <-> pulau (`docs/design/pulau-gabungan.md`). Dari jalan peziarah di utara, **jalur batu berkelok** (Jejak Binatang) menuju sarang ayam/serigala/bangau/naga: penjaga mengejar sepanjang jalur (menyerah 80 stud) dan **terlelap 15 dtk tiap menit** ("Zzz": saat terbaik mencuri). Di utara: **lubang Realm** (hanya lewat gerbang) dan **gunung** dengan **Paviliun Puncak** (meditasi Immortal x1,5). Bermeditasi bersama 2+ pemain lain dalam 8 stud memberi **resonansi** x1,15. Tingkat 6 membuka **terbang pedang** (F); binatang tetasan bisa dijadikan **pendamping** yang mengikuti (tombol "Companion" di altar). Detail: `docs/design/m15-world-gameplay.md`.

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
10. **Peta**: jalan dari hub turun Tangga Agung ke halaman sendiri, jatuh ke danau dan naik lewat ramp batu di ujung jalan tengah, jatuh ke sungai dan naik lewat ramp, jalur ke tiap sarang, coba memanjat tepi lubang Realm (harus gagal), naik gunung ke Puncak. Cek Output untuk galat Terrain.
11. **Penjaga M15**: curi saat "Zzz" vs saat terjaga; lari sepanjang jalur sampai pulau; penjaga tidak tersangkut bukit.
12. **Terbang**: `/tier 6 1`, tekan F; naik/turun; coba ambil telur saat terbang (ditolak); terbang ke lubang Realm (dipaksa mendarat); terbang di atas 128 stud (dipaksa turun); pemain lain melihat pedang.
13. **Pendamping**: `/egg spirit_wolf 4 3`, tetas (`/hatchdone`), tombol Companion; pendamping mengikuti dan bercahaya (kelangkaan >= 4).
14. **Resonansi/Puncak** (2+ pemain): 3 pemain duduk bersama -> label "Resonance"; `/tier 8 1` lalu meditasi di Puncak -> label "Mountain Peak".
15. **Tanaman dan juice**: lihat 3 tahap tumbuh, kilau mutasi, teks "+Qi", kilat naik level, guncangan saat terobosan, penanda tutorial (`/tutorial 1`).
16. **M16** (belum pernah dilihat di Studio): lantai hijau tanpa helai; prompt petak "Growing 4m 20s"; hotbar 1-9,0 (bibit/pil/herbal) di sentuh dan keyboard; terobosan lewat slot pil: melayang, rune, pilar cahaya, FOV; kolom menu kanan di layar kecil; penjaga dan pendamping berkaki/bersayap beranimasi (chase cepat, "Zzz" menunduk); kios/lapak/tungku/altar baru dan patung King pengganti. Daftar lengkap: `docs/design/m16-review-followup.md`.

## Yang belum terbukti
DataStore dan King lintas server di place yang dipublikasikan, pembelian Robux sungguhan, perangkat nyata, 2+ pemain asli untuk Urat Roh/King, suara dan model buatan sendiri, **seluruh M15** (peta Terrain, sungai, penjaga di jalur, terbang, pendamping, resonansi/Puncak, visual tanaman, juice; lihat `docs/design/m15-world-gameplay.md`), dan **seluruh M16** (hotbar, UI baru, melayang saat terobosan, rig binatang, properti; `docs/design/m16-review-followup.md`). Daftar lengkap tugas Anda: `docs/release-checklist.md`.
