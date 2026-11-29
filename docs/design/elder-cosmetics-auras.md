# Panel Elder, Kosmetik, Aura 5-8, Sarang Bangau/Naga (M9): ringkasan desain

Status (2026-11-29): kode selesai, **diuji di Studio** (1 pemain, lewat MCP), dan **diaudit independen** (tanpa temuan yang bisa dieksploitasi non-admin; temuan minor diperbaiki). Belum terbukti: penegakan
admin di server SUNGGUHAN (di Studio semua pemain dianggap admin), pembelian kosmetik dengan Robux sungguhan (id 0), 2+ pemain, mobile/kinerja
8 pemain tingkat 8. Keputusan pemilik: cakupan = panel Elder + aura 5-8 + sarang bangau/naga + kosmetik; kosmetik = **warna aura + gelar** (pedang
menunggu model); Elder = fenomena, isi ulang sarang/toko, beri Qi/Stone/item, kick, pengumuman (tanpa set tingkat dan tanpa ban permanen).
**Tidak dikerjakan**: suara (butuh aset), model Blockbench, penyetelan UI/visual besar.

## Panel Elder (tombol K)
- Admin = Studio, atau UserId di `ServerConfig.AdminUserIds` (server saja). `Admin.isAdmin` dipakai bersama perintah debug. Atribut `IsElder` hanya
  untuk menampilkan tombol; **server memeriksa admin pada setiap aksi**.
- `ElderMath.validate` (murni, teruji) mengubah masukan klien menjadi perintah ternormalisasi: aksi dikenal, UserId bulat, jumlah bulat dalam batas
  (Qi/Stone 1..1.000.000, bibit 1..100), bibit/fenomena/telur valid, teks dirapikan (karakter kontrol dibuang, UTF-8 valid, maks 120/80). Field tak
  dikenal tidak diteruskan.
- Aksi: `phenomenon`, `refillNests`, `restockShop`, `announce` (disaring `TextService`), `giveQi`, `giveStones`, `giveSeed`, `giveEgg`, `kick`
  (admin terdaftar dan diri sendiri dilindungi). **Tidak ada aksi mengubah tingkat.** Laju dibatasi; tiap aksi dicatat `[Elder]` di log server.
- Qi dari Elder (`source = "elder"`): tidak digandakan pengali dan **tidak dihitung di statistik peringkat** (King M10).

## Kosmetik
- `Data/Cosmetics`: 5 warna aura + 4 gelar; 9 produk Robux sekali beli (`Cosmetic*`, id 0 sampai dibuat). Kepemilikan permanen di
  `data.monetization.cosmetics.owned`, terpilih di `.aura` / `.title`. Pembelian idempoten (kedua kali tetap sukses, tanda terima tidak macet);
  prompt menolak yang sudah dimiliki. Equip lewat `EquipCosmetic(kind, id?)` (server memeriksa kepemilikan).
- Server menyalin ke atribut Player `AuraTint` (hex) dan `Title` (teks dari data, bukan dari klien); klien menggambar tint pada aura dan gelar di
  atas kepala (`TitleDisplay`). Murni gaya.

## Aura tingkat 5-8 (data + jenis lapisan baru)
| Tingkat | Aura |
|---|---|
| 5 Nascent Soul | siluet roh melayang di belakang, 2-4 bola roh, percikan |
| 6 Spirit Transformation | 8 kelopak teratai di kaki, 2-5 pedang cahaya mengorbit, jejak |
| 7 Tribulation | awan gelap kecil di atas kepala, petir ungu yang menyambar acak, percikan |
| 8 Immortal | lingkaran cahaya, sayap energi mengepak, pilar cahaya ke langit, 6 bola, jejak |
Jenis lapisan baru di `AuraController`: `statue` (bagian menempel dengan goyang/kepak) dan `bolt` (berkas petir berselang acak); orbit `blade`/`petal`.
"Langit sekitar berubah warna" untuk Immortal diganti **pilar cahaya** (perubahan langit lokal menunggu M11).

## Sarang bangau (tingkat 5) dan naga muda (tingkat 7)
Pola sama dengan ayam/serigala: bobot kelangkaan (bangau 2-5, naga 3-6), 2 sarang baru di sela pulau 3-4 dan 7-8, penjaga, jembatan.
Tes integritas menemukan telur dengan kelangkaan yang mustahil dijatuhkan sarangnya. Validasi dipisah: `isValidEgg` (bentuk, LONGGAR terhadap
kelangkaan; dipakai sanitasi supaya penyetelan bobot sarang M11 tidak menghapus item sah) dan `isDroppableEgg` (ketat; dipakai untuk MEMBUAT
telur, mis. hadiah Elder).

## Terbukti di Studio (2026-11-29)
Aura 5-8 tampil (siluet, kelopak+pedang, awan+petir, lingkaran+sayap+pilar; dituning dari tangkapan layar); semua aksi Elder berhasil dan semua
masukan jahat ditolak (jumlah negatif/NaN, aksi `setTier`, argumen bukan tabel, tanpa target, kick diri); Qi Elder tidak masuk statistik; kosmetik: equip
yang belum dimiliki ditolak, beli aura+gelar (simulasi), beli ulang ditolak, atribut `AuraTint`/`Title` benar, gelar tampil di atas kepala, aura emas;
sarang bangau/naga ada dan terkunci/terbuka menurut tingkat; panel Elder tampil lewat tombol K.

## Diperbaiki setelah audit
- **Sanitasi tidak lagi menghapus telur/binatang sah** yang kelangkaannya di luar bobot sarang saat ini (temuan terpenting; `isValidEgg` vs `isDroppableEgg`).
- Aksi dunia Elder (`announce`, `phenomenon`, `refillNests`, `restockShop`) punya kooldown 5 dtk per admin.
- Kepemilikan kosmetik berbentuk sah **tetap disimpan** walau id kelak dihapus dari katalog (barang berbayar tidak hilang diam-diam).
- `AuraController`: tidak ada rig yatim saat rebuild beruntun (uji: 6 perubahan tingkat cepat -> tepat 1 rig dan 1 lampu); benda statis tidak diperbarui tiap frame;
  awan gelap tingkat 7 tidak ikut diwarnai tint; `AuraTint` rusak tidak melempar galat. `TitleDisplay` menunggu `Head`. Pesan `/egg` diperbarui; tes lemah diperkuat.

## Tidak diubah (dicatat untuk tahap berikut)
- "Admin tidak ikut peringkat" belum ditegakkan karena peringkat belum ada: **M10 wajib memfilter `Admin.isListed`** di pembaca peringkat (Qi meditasi admin sendiri
  masih masuk statistik; Qi bantuan Elder tidak).
- Admin bisa memberi diri sendiri Qi/Stone/telur tanpa batas total (dipercaya, dicatat di log). Di Studio semua pemain dianggap admin.
- Pembelian ganda kosmetik lewat dua dialog/server menghasilkan Robux terbayar tanpa efek tambahan (batas umum dev product); pertimbangkan game pass untuk
  kepemilikan permanen. Tingkat 8 dengan 8 pemain belum diuji kinerjanya.

## Keterbatasan yang diketahui
- Penegakan admin hanya benar-benar teruji bila place dijalankan di server nyata (Studio mengizinkan semua).
- Teks pengumuman disaring `TextService` (tidak teruji di Studio tanpa akses API); gagal disaring -> ditolak.
- Aura tingkat 8 dengan 8 pemain belum diuji kinerjanya (banyak part/emitter + pilar); batas partikel mobile di M11.
- Pedang kosmetik, suara, dan model Blockbench belum ada.
