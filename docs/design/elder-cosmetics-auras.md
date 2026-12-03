# Panel Elder, Kosmetik, Aura 5-8, Sarang Bangau/Naga (M9): ringkasan desain

**Status** (diperbarui 2026-11-29): kode selesai, diuji di Studio (1 pemain, lewat MCP) dan diaudit independen (tanpa temuan yang bisa dieksploitasi non-admin). Dokumen ini hanya memuat **Elder dan kosmetik**; aura dan galeri ada di `auras.md`, sarang bangau/naga di `nests-eggs.md`, tampilan panel di `ui-panels.md`. Struktur: Status, Aturan, Kontrak, Terbukti di Studio, Belum terbukti, Perbaikan setelah audit, Keputusan pemilik.

## Aturan

### Panel Elder (tombol K)
- Admin = Studio, atau UserId di `ServerConfig.AdminUserIds` (server saja). `Admin.isAdmin` dipakai bersama perintah debug. Atribut `IsElder` hanya untuk menampilkan tombol; **server memeriksa admin pada setiap aksi**.
- `ElderMath.validate` (murni, teruji) mengubah masukan klien menjadi perintah ternormalisasi: aksi dikenal, UserId bulat, jumlah bulat dalam batas (Qi/Stone 1..1.000.000, bibit 1..100), bibit/fenomena/telur valid, teks dirapikan (karakter kontrol dibuang, UTF-8 valid, maks 120/80). Field tak dikenal tidak diteruskan.
- Aksi: `phenomenon`, `refillNests`, `restockShop`, `announce` (disaring `TextService`), `giveQi`, `giveStones`, `giveSeed`, `giveEgg`, `kick` (admin terdaftar dan diri sendiri dilindungi), serta (M10) `kingConfirm` dan `kingDisqualify {userId}` (lihat `king.md`). **Tidak ada aksi mengubah tingkat.** Laju dibatasi; aksi dunia (`announce`, `phenomenon`, `refillNests`, `restockShop`) punya kooldown 5 dtk per admin; tiap aksi dicatat `[Elder]` di log server. Tombol telur di UI hanya Chicken/Wolf; validasi server menerima telur yang bisa dijatuhkan sarang (`EggMath.isDroppableEgg`).
- Qi dari Elder (`source = "elder"`): tidak digandakan pengali dan **tidak dihitung di statistik peringkat**. "Admin tidak ikut peringkat" dituntaskan di M10 (`Admin.isListed` disaring di pembaca peringkat).

### Kosmetik
- `Data/Cosmetics`: **11 warna aura + 8 gelar** (sejak M15). 5 warna + 4 gelar dijual sebagai 9 produk Robux sekali beli (`Cosmetic*`, id 0 sampai dibuat); sisanya hadiah tanpa `productKey`: `frost`/`frost_wanderer` (Secret Realm Frozen Lotus Hollow), `emberheart`/`caldera_walker` (Ember Caldera), `ember`/`moonstone`/`season_vanguard` (Season 1 premium), `sunforge`/`ashveil`/`season_ember_knight` (Season 2 premium). Katalog warna dengan gambar: `auras.md`.
- Kepemilikan permanen di `data.monetization.cosmetics.owned`, terpilih di `.aura` / `.title`. Pembelian idempoten (kedua kali tetap sukses, tanda terima tidak macet); prompt menolak yang sudah dimiliki. Equip lewat `EquipCosmetic(kind, id?)` (server memeriksa kepemilikan).
- Server menyalin ke atribut Player `AuraTint` (hex) dan `Title` (teks dari data, bukan dari klien); klien menggambar tint pada aura dan gelar di atas kepala (`TitleDisplay`). Murni gaya.

### Aura tingkat 5-8 dan sarang bangau/naga
Aura tingkat 5-8 (siluet roh; teratai + pedang cahaya; awan + petir; lingkaran cahaya + sayap + pilar) dan jenis lapisan baru `statue`/`bolt` ada di `auras.md`. "Langit sekitar berubah warna" untuk Immortal **tidak dikerjakan**; diganti pilar cahaya (tidak ada kode perubahan langit per aura). Sarang bangau (tingkat 5) dan naga muda (tingkat 7) memakai pola sarang yang sama (lihat `nests-eggs.md`); validasi telur dipisah `isValidEgg` (longgar terhadap kelangkaan; dipakai sanitasi) dan `isDroppableEgg` (ketat; untuk membuat telur, mis. hadiah Elder).

### Kontrak
`ElderAction(aksi, args)`, `EquipCosmetic(kind, id?)`, `PromptPurchase` (kosmetik). Hasil lewat `ActionResult` (`elder`, `equip`, `purchase`).

## Terbukti di Studio (2026-11-29)
Aura 5-8 tampil (dituning dari tangkapan layar); semua aksi Elder berhasil dan semua masukan jahat ditolak (jumlah negatif/NaN, aksi `setTier`, argumen bukan tabel, tanpa target, kick diri); Qi Elder tidak masuk statistik; kosmetik: equip yang belum dimiliki ditolak, beli aura+gelar (simulasi), beli ulang ditolak, atribut `AuraTint`/`Title` benar, gelar di atas kepala, aura emas; sarang bangau/naga terkunci/terbuka menurut tingkat; panel Elder lewat tombol K.

## Belum terbukti
Penegakan admin di server SUNGGUHAN (Studio mengizinkan semua pemain; admin bisa memberi diri sendiri Qi/Stone/telur tanpa batas total: dipercaya dan dicatat di log); pembelian kosmetik dengan Robux sungguhan (id 0); pembelian ganda lewat dua dialog/server menghasilkan Robux terbayar tanpa efek tambahan (batas umum dev product; pertimbangkan game pass); teks pengumuman disaring `TextService` (tidak teruji di Studio tanpa akses API; gagal disaring -> ditolak); 2+ pemain, perangkat nyata; pedang kosmetik, suara, dan model Blender belum ada (butuh aset Anda; M15 menambah pedang terbang primitif dan pendamping primitif, keduanya data-driven dan belum dilihat di Studio).

## Perbaikan setelah audit
- **Sanitasi tidak lagi menghapus telur/binatang sah** yang kelangkaannya di luar bobot sarang saat ini (`isValidEgg` vs `isDroppableEgg`).
- Aksi dunia Elder punya kooldown 5 dtk per admin.
- Kepemilikan kosmetik berbentuk sah tetap disimpan walau id kelak dihapus dari katalog.
- `AuraController`: tidak ada rig yatim saat rebuild beruntun; benda statis tidak diperbarui tiap frame; awan gelap tingkat 7 tidak ikut diwarnai tint; `AuraTint` rusak tidak melempar galat. `TitleDisplay` menunggu `Head`. Pesan `/egg` diperbarui; tes lemah diperkuat.
- M13: panel Elder ikut ditutup saat panel lain dibuka.

## Keputusan pemilik
Cakupan = panel Elder + aura 5-8 + sarang bangau/naga + kosmetik; kosmetik = **warna aura + gelar** (pedang menunggu model); Elder = fenomena, isi ulang sarang/toko, beri Qi/Stone/item, kick, pengumuman (tanpa set tingkat dan tanpa ban permanen). Tidak dikerjakan: suara dan model Blender (butuh aset).
