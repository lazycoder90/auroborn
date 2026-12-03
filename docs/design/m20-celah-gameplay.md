# M20: celah gameplay dan alat

Cabang `m20-celah-gameplay` (di atas M19). Semua yang bisa dibuat tanpa aset buatan pemilik.

## Yang dibangun
- **Pedang terbang kosmetik** (jenis baru "sword" selain aura/title): `Data/Cosmetics.Swords` (id, warna bilah/gagang/jejak, ukuran
  bilah opsional), `Cosmetics.byKind(kind)` menggantikan percabangan aura/title di `ProductMath.equip`, `SeasonMath`,
  `SecretRealmMath`, `SecretRealm`, `SeasonUi`. Disimpan di `monetization.cosmetics.sword` (dibersihkan `InventorySanitize`),
  atribut Player `SwordShape`, dibangun server di `Flight.buildSword`, jejak di klien `FlightController`. Murni gaya (tidak
  mengubah kecepatan/jangkauan). Dua dijual (`CosmeticSwordNeedle`, `CosmeticSwordBroad`, `robloxId = 0`), dua hadiah
  (Frostblade dari Realm 3, Emberedge dari Season 3 tingkat 10). Toko menampilkan barisnya.
- **Realm 3 "Rime Spire"** (`Data/SecretRealms/rime_spire.luau`, minTier 4, penjaga Gale Warden) dan **Season 3 "Season of the Storm
  Spire"** (pedang Emberedge, gelar Storm Herald, aura Stormveil): hanya berkas data + satu baris daftar + kosmetik. Siklus realm 42 hari,
  musim 84 hari. `tools/release_check.luau` kini memeriksa epoch Senin 00:00 UTC, id realm/musim unik, kosmetik hadiah ada,
  dan memperingatkan bila musim < 3.
- **Spirit Vein anti-AFK**: `SpiritVeinMath.winnersRotating` + `Data/SpiritVein.MaxHoldSeconds = 150`. Hanya bila ada rebutan
  (klaim > kapasitas), pemegang yang lebih lama dari batas menyerahkan kursi kepada pendatang; pemegang yang digeser masuk
  belakang antrean (jam tunggu diulang). Tanpa rebutan pemegang lama tetap dapat bonus. Keluar-masuk titik masih mengulang jam,
  tetapi itu butuh aktivitas pemain (bukan AFK).
- **Simulasi Stone Season**: `lune run tools/simulate_season.luau`. Hasil: Stone hadiah per musim gratis 7.980, premium 11.970;
  285 Stone/hari musim (jalur gratis). Poin pemain teladan (login + 3 misi harian + 3 mingguan/7) 57,1/hari = 1.600 poin dalam 28
  hari dari 1.800 yang dibutuhkan: **tanpa terobosan tidak tamat (31,5 hari)**; dengan >= 5 terobosan/musim tamat. Terobosan hanya
  7 kali sepanjang permainan, jadi pemain tingkat tinggi hampir pasti tidak menamatkan pass (aura tingkat 30). Angka poin BELUM diubah;
  keputusan pemilik: naikkan poin misi, kurangi `PointsPerTier`, atau terima.
- **Slot suara**: `crown` (penobatan King, diputar di `GardenUi`), `ambient` dan `music` (berulang, `Sfx.startLoops` dipanggil
  dari `Main.client`, mengikuti pengaturan SFX). Semua id kosong (senyap) sampai pemilik mengisi.

## Audit (subagen segar) dan tindak lanjut
Diperbaiki: tanda segar toko tidak memuat pedang (baris tidak ikut berganti Equip/Equipped); pemegang Urat yang digeser merebut kursi
kembali (kini masuk belakang antrean). Dicatat, tidak diubah: pedang baru terpilih tampil pada terbang berikutnya (rig dibangun sekali
saat mulai); album koleksi hanya menghitung aura/gelar, jadi pedang tidak masuk album, dan aura/gelar hadiah baru menambah total
album (sama seperti musim 1-2).

## Bukti
Gerbang hijau (stylua, selene, typecheck, Lune, rojo build, release_check 0 penghalang). Mutasi merah: pedang terpakai tanpa
mengubah aura, klasifikasi baru/lama rotasi Vein, epoch musim bukan Senin (release_check).

## Uji Studio 2 pemain (2026-12-03)
Harness `tools/studio/m20_*_harness.luau` (skrip sementara dihapus): 14/14 lolos. Pedang belum dimiliki tidak terpasang; setelah
dimiliki terpasang + atribut `SwordShape`; p2 tidak ikut berubah; id/jenis salah tidak mengubah pilihan; rig Needle dibangun saat terbang
(panjang 9), klien p2 melihatnya (warna e1ebf5), rig hilang saat berhenti; p2 tanpa pilihan memakai bentuk bawaan (panjang 7); Season 3
tingkat 10 premium memberi `sword:emberedge` (p2 tanpa pass tidak); jendela Realm 3 membangun zona Rime Spire (`gale_lily_1`) lalu
kembali ke Frozen Lotus.

## BELUM terbukti
Rotasi Spirit Vein hanya diuji matematika dan pembacaan kode (belum dengan 2+ pemain di titik); tampilan baris toko pedang dan jejak
pedang tidak dilihat lewat tangkapan layar; suara nyata (slot kosong); sentuh/ponsel; DataStore nyata.
