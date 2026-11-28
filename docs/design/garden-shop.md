# Kebun dan Toko (M3): ringkasan desain

Status (2026-11-28): kode selesai, **diuji di Studio** (solo, 2 pemain, rotasi stok sungguhan) dan diaudit independen;
temuan audit sudah diperbaiki. Belum terbukti: persistensi DataStore (place belum dipublikasikan), mobile, 3+ pemain.
Keputusan pemilik:
stok toko **se-server dengan batas per pemain**, rotasi **5 menit**, suasana **senja/malam**.

## Alur
`beli bibit (toko, hub utara)` -> `tanam (E di petak pulau sendiri)` -> `tumbuh (timer server)` -> `panen (E)` ->
`jual (lapak, hub selatan)` -> Spirit Stone -> bibit lebih mahal. Panen juga bisa diracik jadi pil Qi di M4.

## Aturan (semua diputuskan server; klien hanya mengirim ID)
- **Stok**: slot = `floor(os.time() / 300)`. Stok = fungsi deterministik dari slot (PRNG Park-Miller), jadi semua server
  menampilkan daftar yang sama; yang berbeda per server hanya sisa jumlah. 6 herbal berbeda; **selalu ada 1 common**;
  sisanya diundi berbobot (`Rarities.shopWeight` dibagi jumlah herbal sekelangkaan).
- **Jumlah** per rotasi (se-server / batas per pemain): common 12/4, uncommon 8/3, rare 4/2, epic 2/1, legendary 1/1, mythic 1/1.
- **Tanam**: konsumsi 1 bibit; ukuran diundi di server (`Sizes`, 40/30/18/8/3,5/0,5 %); `readyAt = sekarang + growSeconds x size.timeMult`.
  Waktu memakai `os.time()` server, jadi tanaman tetap tumbuh saat pemain offline.
- **Panen**: hanya bila `sekarang >= readyAt`; masuk inventori dengan kunci `herbId|sizeId|mutasi`.
- **Jual**: `floor(sellValue x size.valueMult x mutasi.valueMult)`, minimal 1. Uang dibatasi `Config.MaxStones` (9e15).
- **Petak**: 4 saat awal, 6 mulai Golden Core (tingkat 4). Setiap pemain punya satu pulau (8 pulau, sesuai `MaxPlayers`).
- **Jarak** (diperiksa server): petak 16 stud, kios dan lapak 28 stud. **Laju**: token bucket 10 lonjakan, 5/detik per pemain.

## Kasus tepi dan jawabannya
| Kasus | Penanganan |
|---|---|
| Jumlah beli NaN, pecahan, 0, negatif, >10 | ditolak `bad_quantity` |
| Dua permintaan beli beruntun pada satu saldo | tidak ada `yield` antara cek dan potong, jadi tidak bisa lolos dua kali |
| Stok habis / batas pemain tercapai / uang kurang | `sold_out` / `cap_reached` / `not_enough_stones` |
| Menanam di petak terkunci, milik pulau lain, atau terlalu jauh | `locked` / tidak ada petak / `too_far` |
| Data lama atau rusak (NaN, negatif, ID asing, kunci cacat) | `InventorySanitize.repair` saat dimuat, dilaporkan lewat `warn` |
| Pemain keluar saat tanaman tumbuh | tersimpan di data; pulau dibebaskan dan atributnya dibersihkan |
| Jam server mundur | kemajuan dijepit 0..1, sisa waktu tidak negatif |

## Temuan ekonomi (dari simulasi di `tools/test/run.luau`)
1. **Jebakan Runt**: Runt menjual `floor(16 x 0,6) = 9`, di bawah harga bibit 10. Tanpa penanganan, **40% pemain yang
   memulai dengan 10 batu terjebak selamanya** (800 dari 2000 simulasi). Solusi: **bantuan darurat**, pemain yang tidak
   mampu bibit termurah dan tidak punya bibit/herbal/tanaman otomatis diberi 1 bibit Moonleaf. Simulasi: 0 terjebak.
   **Diperluas setelah audit**: "buntu" dinilai terhadap bibit termurah yang **tersedia bagi pemain itu sekarang**
   (masih ada stok dan belum mencapai batas pribadi), bukan termurah global. Alasan: stok common hanya 12 dengan batas 4
   per pemain, jadi 3 pemain menghabiskan satu jenis; pemain ke-7 dengan 50 batu bisa menemui toko yang semua yang
   terjangkau habis. Penilaian ulang juga terpicu tiap stok berubah (dibeli pemain lain, rotasi). Terbukti di Studio:
   saldo 30, batas common penuh, termurah tersedia 60 -> bantuan diberikan (aturan lama tidak).
2. **Untung per detik per petak naik tiap kelangkaan** (0,10 batu/dtk common sampai 4,3 mythic), jadi ada alasan naik bibit.
3. **Toko akan terasa mirip antar-rotasi**: common (>99%) dan uncommon (>91%) hampir selalu ada; ±12% rotasi berurutan
   punya himpunan bibit identik. Yang benar-benar berganti adalah 1 sampai 3 slot langka (rare 66%, epic 29%, legendary
   10%, mythic 3% per rotasi). Disetel lewat `Rarities.shopWeight`.
4. **Risiko kebijakan (untuk M8)**: ukuran herbal diundi setelah beli bibit, dan Spirit Stone bisa dibeli dengan Robux.
   Roblox mengatur "paid random items". Panel peluang dan undian sudah memakai SATU daftar (`GardenMath.sizeEntries`);
   periksa `PolicyService` dan tampilkan peluang sebelum produk paket Spirit Stone dirilis.

## Keterbatasan yang diketahui (disengaja atau di luar jangkauan M3)
- **Jarak dibaca dari karakter milik klien.** Eksploiter bisa memindahkan karakternya secara lokal dan membeli/menjual dari
  mana saja. Ini batasan umum Roblox; tidak membuka celah ekonomi tambahan (harga, stok, dan nilai tetap dari server).
- **Batas beli per pemain berlaku per server.** Pemain bisa pindah server untuk membeli lagi, termasuk bibit mythic
  (1 per server). Selaras dengan "stok se-server", tetapi perhatikan untuk produk M8. `Shop.forceRestock` juga mereset
  hitungan beli (disengaja).
- **Stok masa depan bisa dihitung siapa pun** (`peekNext` deterministik). Seed sudah diacak (bukan linear), tetapi bukan rahasia.
- **Menurunkan tingkat** (hanya lewat perintah debug) meninggalkan tanaman di petak yang kembali terkunci; tidak bisa dipanen.
  Di permainan nyata tingkat tidak pernah turun.
- Visual tanaman masih bola pengganti; model Blockbench dan penyetelan pencahayaan menyusul (M9).

## Knob penyetelan
`Config.ShopRotationSeconds`, `Data/Shop.luau` (jumlah slot, stok dan batas per kelangkaan), `Rarities.shopWeight`,
`Herbs.seedPrice/sellValue/growSeconds`, `Sizes.weight/valueMult`, `Config.ExtraPlots`.

## Kriteria penerimaan
- Beli -> tanam -> panen -> jual berjalan dan tersimpan, di 1 dan 2 pemain.
- Semua jalur ditolak yang tercantum di atas menghasilkan penolakan tanpa mengubah data.
- Stok berganti tiap 5 menit dan sama di semua klien; sisa jumlah konsisten setelah pemain lain membeli.
- Tidak ada galat baru di konsol; gerbang otomatis lolos.
