# Penyeimbangan angka (M11): temuan simulasi

**Keputusan pemilik (2026-11-29): Set A DITERAPKAN** (`Config.OfflineEfficiency 0,75`, `OfflineTierCapFraction 0,35`, `MeditateQiFraction 0,40`, `Beasts.baseQiPerSecond x2`; aturan tes Qi binatang
dilonggarkan 15% -> 25% laju tingkat; **Urat Roh 4x -> 2,5x** supaya tetap = 100% laju yang diharapkan, menutup keputusan terbuka M6 poin 1). Peran bermain aktif (offline 66-85% di tingkat 4+)
**ditunda sebagai keputusan M12**: perkuat penguat aktif (misi berhadiah Qi lebih besar, bonus kebun/Urat). Tabel di bawah dibuat SEBELUM penerapan; angka "Set A" adalah hasil sesudahnya.

Alat: `lune run tools/simulate.luau [jam/hari] [hari maks] [pengali...]` (satu pemain teladan memakai data permainan yang SAMA: stok toko deterministik per rotasi dengan batas
beli per pemain, harga, timer tumbuh/seduh/tetas, tungku, binatang, meditasi, Qi offline, peluang dan jeda terobosan) dan `./tools/simulate_avg.sh` (rata-rata 5 seed).
`lune run tools/balance.luau` menunjukkan batas atas Qi/jam per sumber. Pengali percobaan (tanpa mengubah data): `med=` `off=` `cap=` `pill=` `beast=`.

**Batasan model** (jujur): pemain teladan satu kebijakan tetap (tanam herbal Qi/detik tertinggi yang terjangkau, jual sisa untuk bibit, racik Pil Qi bila ada slot, curi 1 telur
tiap 5 menit, meditasi 30% waktu aktif). Tidak ada misi harian/mingguan, login beruntun, Urat Roh, hadiah King, bonus pemula, maupun Robux. Pemain nyata yang cerdas bisa lebih cepat.
Angka dipakai untuk membandingkan **arah** dan menemukan tingkat yang melenceng jauh, bukan sebagai prediksi.

## Temuan (angka sekarang = bawaan data, rata-rata 5 seed, 2,5 jam main/hari)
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

1. **Tingkat 1-3 mendekati target; tingkat 4 ke atas rata-rata 2,2-2,5x lebih lambat dari target** untuk pemain 2,5 jam/hari.
2. **Qi offline mendominasi mulai tingkat 4: 66-85% dari seluruh Qi**; Pil Qi (kebun/tungku) hanya 2-11%, meditasi 8-14%, binatang menyusut dari 55% (tingkat 2) ke 2-6%.
   Artinya bermain aktif (kebun) hampir tidak memajukan tingkat tinggi; pemain "login lalu keluar" nyaris sama majunya. Skalanya terhadap waktu main lemah (lihat bawah).
3. **Skala terhadap waktu main lemah**: dengan set A di bawah, Immortal tercapai hari ~133 (1 jam/hari), ~120 (2,5 jam), ~75 (5 jam). Rencana: gratis rutin 1-2 jam/hari ±6-7 minggu, sangat aktif ±3-4 minggu.
4. **Terobosan tingkat 6-7**: peluang sukses 50% / 40% dan Pil Terobosan mahal (legendary x5 / mythic x3), plus jarak minimum 2-3 hari dan jeda gagal 2-4 jam, membuat tingkat 7 (Tribulation) paling lambat.
5. Stone tidak menjadi hambatan di tingkat tinggi (ratusan ribu Stone menganggur di simulasi); tidak ada **penyerap Stone** selain bibit dan pembelian Robux.

## Kandidat penyetelan (diuji di simulasi, belum diterapkan)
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
**Sebelum menerapkan** perlu menyesuaikan aturan yang sudah dijaga tes: "Qi dasar binatang <= 15% laju tingkat tempat ia terbuka" (M1) dan tes Qi/jam per slot tungku vs target; dan
memutuskan apakah perilaku "offline mendominasi" memang diinginkan (permainan idle) atau aktif harus lebih berarti.

## Keputusan yang dibutuhkan dari pemilik
- Apakah target pacing (`Realms.targetDays`) tetap, dan sumber Qi disetel agar pemain 2,5 jam/hari mendekatinya (set A atau lebih kuat)?
- Seberapa besar peran bermain aktif dibanding offline di tingkat tinggi? (Rencana awal: Qi offline hanya satu dari beberapa sumber.)
- Tingkat 6-7: longgarkan terobosan (peluang, resep Pil, jarak minimum) atau biarkan sebagai tembok panjang?
- Penyerap Stone untuk tingkat tinggi (mis. kosmetik/slot tambahan berbayar Stone, bibit mahal) atau dibiarkan.
- Saran harga Robux awal (placeholder, tanpa data pasar): Finish Now ~25-49, Finish All ~99, Restock ~49, Isi Ulang Sarang ~99, Double Qi ~49, Luck/Swift Potion ~49, jimat ~29-49,
  paket Stone 49/199/499, game pass 149-599, kosmetik 99-199. Sesuaikan dengan data rilis terbatas.
