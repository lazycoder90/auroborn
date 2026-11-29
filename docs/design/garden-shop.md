# Kebun dan Toko (M3): ringkasan desain

**Status** (diperbarui 2026-11-29): kode selesai, diuji di Studio, diaudit independen; temuan sudah diperbaiki. Struktur dokumen: Status, Alur, Aturan, Kontrak (remote), Terbukti di Studio, Belum terbukti, Perbaikan setelah audit, Keputusan pemilik, Knob.

## Alur
`beli bibit (kios di hub, utara)` -> `tanam (E di petak pulau sendiri)` -> `tumbuh (timer server)` -> `panen (E atau R)` -> `jual (Sell Stand di hub, selatan, atau Bag)` -> Spirit Stone -> bibit lebih mahal. Panen juga bisa diracik jadi pil Qi (lihat `furnace-pills.md`).

## Aturan (semua diputuskan server; klien hanya mengirim ID)
- **Stok**: slot = `floor(os.time() / 300)`. Stok = fungsi deterministik dari slot (PRNG Park-Miller), jadi semua server menampilkan daftar yang sama; yang berbeda per server hanya sisa jumlah. 6 herbal berbeda; **selalu ada 1 common**; sisanya diundi berbobot (`Rarities.shopWeight` dibagi jumlah herbal sekelangkaan).
- **Jumlah** per rotasi (se-server / batas per pemain): common 12/4, uncommon 8/3, rare 4/2, epic 2/1, legendary 1/1, mythic 1/1 (`Data/Shop.luau`).
- **Tanam**: konsumsi 1 bibit; ukuran diundi di server (`Sizes`, 40/30/18/8/3,5/0,5 %). `readyAt = sekarang + max(1, floor(growSeconds x size.timeMult / kecepatan))`; kecepatan = bonus tutorial (bibit pertama pemain baru matang `Config.TutorialGrowSeconds` = 10 dtk) x pass "Faster Timers" (1,25). Waktu memakai `os.time()` server, jadi tanaman tumbuh saat pemain offline.
- **Panen**: hanya bila `sekarang >= readyAt`; masuk inventori dengan kunci `herbId|sizeId|mutasi`. Panen semua memakai jarak 3 x 16 = 48 stud dari pusat pulau.
- **Jual**: `floor(sellValue x size.valueMult x mutasi.valueMult)`, minimal 1. Uang dibatasi `Config.MaxStones` (9e15).
- **Petak**: 4 saat awal, 6 mulai Golden Core (tingkat 4); game pass "Extra Slots" memberi 6 sejak awal. Setiap pemain punya satu pulau (8 pulau).
- **Jarak** (diperiksa server): petak 16 stud, kios dan lapak 28 stud. **Laju**: token bucket 10 lonjakan, 5/detik per pemain.
- **Kebijakan**: ukuran herbal diundi setelah beli bibit dan Stone bisa dibeli dengan Robux, jadi berlaku aturan "paid random items". Panel peluang dan undian memakai SATU daftar (`GardenMath.sizeEntries`); `PolicyService` dipanggil (`Policy.isRestricted`): pemain terbatas tidak mendapat bonus hoki/mutasi berbayar dan panel peluang ukuran tampil di Store.

### Kontrak (remote)
`ShopBuy(herbId, quantity)`, `PlotAction(plotIndex, herbId?)` (0 = panen semua; herbId = tanam), `SellItems(itemKey | "all", count?)`; server ke klien: `ShopStock`, `ActionResult`; fungsi `GetShopStock`, `GetNextStock` (hanya pemilik pass Shop Foresight). Urutan validasi: laju -> bentuk -> data -> jarak -> aturan murni -> terapkan tanpa yield.

### Kasus tepi dan jawabannya
| Kasus | Penanganan |
|---|---|
| Jumlah beli NaN, pecahan, 0, negatif, >10 | `bad_quantity`; tipe bukan string/angka `bad_request`; data belum dimuat `no_data` |
| Dua permintaan beli beruntun pada satu saldo | tidak ada `yield` antara cek dan potong, tidak bisa lolos dua kali |
| Herbal tidak dijual / stok habis / batas pemain / uang kurang / jauh | `not_in_stock` / `sold_out` / `cap_reached` / `not_enough_stones` / `too_far` |
| Tanam: nomor petak bukan bilangan 1..6 | `bad_request`; di atas kapasitas `locked`; pemain tanpa pulau `no_island`; petak jauh/tak ditemukan `too_far` |
| Data lama atau rusak (NaN, negatif, ID asing, kunci cacat) | `InventorySanitize.repair` saat dimuat, dilaporkan lewat `warn` |
| Pemain keluar saat tanaman tumbuh | tersimpan di data; pulau dibebaskan dan atributnya dibersihkan |
| Jam server mundur | kemajuan dijepit 0..1, sisa waktu tidak negatif |

## Terbukti di Studio
Solo dan 2 pemain (stok bersama turun sama, batas pribadi independen, tanaman pemain lain terlihat tanpa prompt); beli/tanam/panen/jual dan puluhan masukan jahat ditolak tanpa mengubah data; pembatas laju (60 permintaan -> 10 dijawab); timer tumbuh; petak terbuka lewat tingkat; rotasi stok sungguhan tepat di detik prediksi dan identik di kedua klien (hitungan beli ter-reset); bantuan darurat terpicu (saldo 30, batas common penuh, termurah tersedia 60 -> bibit diberikan). Kriteria penerimaan yang dipenuhi: alur beli -> tanam -> panen -> jual tersimpan, semua penolakan tanpa perubahan data, stok sama di semua klien.

## Belum terbukti
Persistensi DataStore (place belum dipublikasikan), mobile, 3+ pemain, skenario sold-out langsung (hanya uji murni).

## Perbaikan setelah audit dan temuan ekonomi (simulasi di `tools/test/run.luau`)
1. **Jebakan Runt**: Runt menjual `floor(16 x 0,6) = 9`, di bawah harga bibit 10. Dalam simulasi yang memulai dari 10 batu (bukan nilai nyata; `StartingSpiritStones` = 50), **802 dari 2000 pemain terjebak** tanpa penanganan. Solusi: **bantuan darurat** (1 bibit Moonleaf untuk pemain tanpa bibit/herbal/tanaman yang tidak mampu bibit termurah); simulasi: 0 terjebak. Setelah audit, "buntu" dinilai terhadap bibit termurah yang **tersedia bagi pemain itu sekarang** (stok ada, batas pribadi belum penuh), bukan termurah global, dan dinilai ulang tiap stok berubah.
2. **Untung per detik per petak naik tiap kelangkaan** (0,10 batu/dtk common sampai 4,3 mythic), jadi ada alasan naik bibit.
3. **Toko terasa mirip antar-rotasi**: common (>99%) dan uncommon (>91%) hampir selalu ada; ±12% rotasi berurutan punya himpunan bibit identik; kemunculan per herbal (simulasi, tes): rare ±66%, epic ±29%, legendary ±10%, mythic ±3% per rotasi. Disetel lewat `Rarities.shopWeight`.
4. `GardenActions.sell` dengan NaN menjual semuanya (tak terjangkau dari remote, tetapi cacat): diperbaiki; klien tidak merender petak karena jeda tetap 0,5 dtk: diganti pendaftaran reaktif.
5. Keterbatasan yang dibiarkan: jarak dibaca dari karakter milik klien (batasan umum Roblox, tidak membuka celah ekonomi); batas beli per pemain berlaku per server (pindah server = beli lagi, termasuk mythic 1 per server; `Shop.forceRestock` mereset hitungan beli, disengaja); stok masa depan bisa dihitung siapa pun (`peekNext` deterministik, seed diacak tetapi bukan rahasia); menurunkan tingkat (hanya debug) meninggalkan tanaman di petak terkunci; visual tanaman masih bola pengganti (model Blockbench menunggu aset Anda).

## Keputusan pemilik
Stok toko **se-server dengan batas per pemain**, rotasi **5 menit**, suasana **senja/malam**.

## Knob penyetelan
`Config.ShopRotationSeconds`, `Data/Shop.luau`, `Rarities.shopWeight`, `Herbs.seedPrice/sellValue/growSeconds`, `Sizes.weight/valueMult`, `Config.ExtraPlots`.
