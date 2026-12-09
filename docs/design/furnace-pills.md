# Tungku dan Pil (M4): ringkasan desain

**Status** (diperbarui 2026-11-29): kode selesai; alur **kebun -> pil -> level -> terobosan** terbukti di Studio (solo, lewat MCP). Struktur: Status, Alur, Aturan, Kontrak (remote), Terbukti di Studio, Belum terbukti, Perbaikan setelah audit, Keputusan pemilik, Knob.

## Alur
`panen herbal` -> `tungku (E di pulau sendiri)` -> `seduh (timer server)` -> `ambil` -> `pakai pil` -> Qi -> level -> `Pil Terobosan` -> terobosan. Di Mortal (belum ada tungku) herbal boleh dimakan mentah; terobosan pertama memakai pil awal gratis (M2).

## Aturan (semua diputuskan server; klien hanya mengirim niat)
- **Slot** (M22): 0 di tingkat 1; sejak tingkat 2 menurut level upgrade tungku (`Data/Upgrades`, `FurnaceMath.slotCapacity(tier, level, pass)`): 1/2/2/3/3 untuk level 1-5, pass +1. Level 3 membuka **seduh borongan** (3 herbal sejenis per slot, level 5: 5, waktu x jumlah sehingga tidak ada Qi baru), level 5 menambah kecepatan seduh 20%. `FurnaceBrew(slot, kind, itemKey?, count?)`, `count` nil = 1.
- **Pil Qi**: `floor(herb.pillQi x size.valueMult x mutasi.valueMult)`; waktu seduh `floor(growSeconds x 0,6 x size.timeMult / kecepatan)`. Kunci kanonik `qi|N`. Menyeduh mengonsumsi 1 herbal.
- **Makan mentah**: `floor(nilai pil x 0,5)`, hanya tingkat 1 (`RawHerbMaxTier`); tingkat lain `not_allowed`.
- **Pil Terobosan** (kunci `breakthrough`, maks 1): resep menurut tingkat ASAL: {2: uncommon x3 / 120 dtk, 3: rare x3 / 300 dtk, 4: epic x3 / 900 dtk, 5: legendary x3 / 2700 dtk, 6: legendary x5 / 5400 dtk, 7: mythic x3 / 14400 dtk} (`Data/Furnace.BreakthroughRecipes`; jumlah 3 kecuali tingkat 6 = 5). Cek dulu semua syarat, baru konsumsi (herbal termurah lebih dulu). Tidak bisa diseduh bila sudah memegang (`already_have`) atau sedang menyeduh satu (`already_brewing`).
- **Qi penuh**: pil Qi dan herbal mentah ditolak `qi_full` saat level 10 penuh (harus terobosan dulu).
- **Waktu**: `os.time()` server; seduhan tetap jalan saat pemain offline. Jarak tungku 22 stud (diperiksa server untuk seduh/ambil).
- Validasi: laju (token bucket) -> bentuk -> data -> jarak -> aturan murni -> terapkan tanpa yield.

### Kontrak (remote)
`FurnaceBrew(slot, "qi"|"breakthrough", itemKey?)`, `FurnaceCollect(slot)` (0 = semua yang siap), `UsePill(key, count?)`, `EatHerb(itemKey, count?)`. Hasil lewat `ActionResult` (aksi `brew/collect/usepill/eat`, `ok`, `reason`).

### Kasus tepi
| Kasus | Penanganan |
|---|---|
| Tungku belum terbuka (tingkat 1) / slot di atas kapasitas | `locked` / `bad_slot`; slot bukan bilangan bulat atau di luar 1..4 `bad_request`; `count` di atas batas level `bad_count` |
| Slot terisi | `occupied` |
| Herbal tidak dimiliki / kunci cacat bertipe string / `itemKey` bukan string pada seduh Qi | `no_herb` / `no_herb` (atau `bad_item`) / `bad_request` |
| Resep tidak ada / herbal tak cukup | `no_recipe` / `not_enough_herbs` |
| Ambil sebelum siap | `nothing_ready` |
| Pil Terobosan dipakai lewat `UsePill` | `not_usable` (dipakai otomatis saat terobosan); tanpa pil `no_pill` |
| Karakter jauh / data belum dimuat | `too_far` / `no_data` |
| Data lama/rusak | `InventorySanitize.repair` memperbaiki pil dan slot saat dimuat |

## Terbukti di Studio (2026-11-28, solo)
Makan mentah di Mortal (+10 Qi, naik level); `qi_full` saat penuh; terobosan memakai pil awal; seduh/ambil Pil Qi (+30 Qi dipakai, naik level); seduh/ambil Pil Terobosan; penolakan `occupied`, `bad_slot`, `nothing_ready`, `too_far`; panel tungku dan bagian Pills di Tas tampil; tombol Eat hanya muncul di Mortal (8 tombol vs 0 di tingkat 2).

## Belum terbukti
Persistensi DataStore, mobile, 2+ pemain khusus tungku.

## Perbaikan setelah audit
Penjepitan "Use all", pesan galat yang lebih jelas, tombol yang pasti ditolak disembunyikan, panel tidak bertumpuk, pil awal maks 1, slot di atas kapasitas ditolak. Keterbatasan yang tersisa: penyeimbangan Qi/jam per slot ditentukan di M11 (toleransi uji 0,6-1,6x); tombol seduh memakai slot kosong pertama; kunci `breakthrough` bisa tersisa bernilai 0 di `pills` (UI menyaring `> 0`).

## Keputusan pemilik
Makan herbal mentah 50% **hanya di Mortal**; Pil Terobosan = **3 herbal dengan kelangkaan menurut resep tingkat asal** (maksimal 1 dipegang); pil Qi **disimpan sebagai barang dan dipakai manual**.

## Knob penyetelan
`Data/Furnace.luau` (`QiBrewFactor`, `BreakthroughRecipes`, `RawHerbEfficiency`, `UnlockTier`), `Herbs.pillQi/growSeconds`, `Config.FurnaceInteractDistance`.
