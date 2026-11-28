# Tungku dan Pil (M4): ringkasan desain

Status (2026-11-28): kode selesai; alur **kebun -> pil -> level -> terobosan** terbukti di Studio (solo, lewat MCP).
Audit independen: lihat bagian bawah. Belum terbukti: persistensi DataStore, mobile, 2+ pemain khusus tungku.
Keputusan pemilik: makan herbal mentah 50% **hanya di Mortal**; Pil Terobosan = **3 herbal kelangkaan tingkat itu**
(maksimal 1 dipegang); pil Qi **disimpan sebagai barang dan dipakai manual**.

## Alur
`panen herbal` -> `tungku (E di pulau sendiri)` -> `seduh (timer server)` -> `ambil` -> `pakai pil` -> Qi -> level ->
`Pil Terobosan` -> terobosan. Di Mortal (belum ada tungku) herbal boleh dimakan mentah; terobosan pertama memakai pil
awal gratis (M2).

## Aturan (semua diputuskan server; klien hanya mengirim niat)
- **Slot**: 0 di tingkat 1, 1 di tingkat 2-3, 2 mulai tingkat 4 (`FurnaceMath.slotCapacity`).
- **Pil Qi**: `floor(herb.pillQi x size.valueMult x mutasi.valueMult)`; waktu seduh `floor(growSeconds x 0,6 x size.timeMult / kecepatan)`.
  Kunci kanonik `qi|N`. Menyeduh mengonsumsi 1 herbal.
- **Makan mentah**: `floor(nilai pil x 0,5)`, hanya tingkat 1.
- **Pil Terobosan** (kunci `breakthrough`, maks 1): resep menurut tingkat ASAL: {2: uncommon x3 / 120 dtk, 3: rare x3 / 300 dtk,
  4: epic x3 / 900 dtk, 5: legendary x3 / 2700 dtk, 6: legendary x5 / 5400 dtk, 7: mythic x3 / 14400 dtk}. Cek dulu semua syarat,
  baru konsumsi (herbal termurah lebih dulu). Tidak bisa diseduh bila sudah memegang atau sedang menyeduh satu.
- **Qi penuh**: pil Qi dan herbal mentah ditolak `qi_full` saat level 10 penuh (harus terobosan dulu).
- **Waktu**: `os.time()` server; seduhan tetap jalan saat pemain offline. Jarak tungku 22 stud (diperiksa server untuk seduh/ambil).
- Validasi: laju (token bucket) -> bentuk -> data -> jarak -> aturan murni -> terapkan tanpa yield.

## Kontrak remote
`FurnaceBrew(slot, "qi"|"breakthrough", itemKey?)`, `FurnaceCollect(slot)` (0 = semua yang siap), `UsePill(key, count?)`,
`EatHerb(itemKey, count?)`. Hasil lewat `ActionResult` (aksi `brew/collect/usepill/eat`, `ok`, `reason`).

## Kasus tepi
| Kasus | Penanganan |
|---|---|
| Slot tidak ada/terkunci | `bad_slot` |
| Slot terisi | `occupied` |
| Herbal tidak dimiliki / kunci cacat | `no_herb` / `bad_request` |
| Ambil sebelum siap | `nothing_ready` |
| Pil Terobosan dipakai lewat `UsePill` | ditolak (dipakai otomatis saat terobosan) |
| Data lama/rusak | `InventorySanitize.repair` memperbaiki pil dan slot saat dimuat |

## Terbukti di Studio (2026-11-28)
Makan mentah di Mortal (+10 Qi, naik level); `qi_full` saat penuh; terobosan memakai pil awal; seduh/ambil Pil Qi
(+30 Qi dipakai, naik level); seduh/ambil Pil Terobosan; penolakan `occupied`, `bad_slot`, `nothing_ready`, `too_far` (karakter jauh);
panel tungku dan bagian Pills di Tas tampil; tombol Eat hanya muncul di Mortal (8 tombol vs 0 di tingkat 2).

## Keterbatasan yang diketahui
- Qi per jam per slot diseimbangkan awal oleh uji pacing (toleransi 0,6-1,6x); penyeimbangan penuh di M11.
- UI sederhana (UiKit); dirapikan di M9. Tombol seduh memakai slot kosong pertama.
- Kunci `breakthrough` bisa tersisa bernilai 0 di `pills` (UI menyaring `> 0`).

## Knob penyetelan
`Data/Furnace.luau` (`QiBrewFactor`, `BreakthroughRecipes`, `RawHerbEfficiency`, `UnlockTier`), `Herbs.pillQi/growSeconds`,
`Config.FurnaceInteractDistance`.
