# Sarang, Telur, Tetas (M5): ringkasan desain

Status (2026-11-29): kode selesai dan diaudit (temuan minor diperbaiki); alur **curi telur -> kejar penjaga -> (tertangkap | lolos) -> tas -> altar -> binatang -> Qi/detik**
terbukti di Studio (1 pemain, lewat MCP). Audit independen: lihat commit. Belum terbukti: 2+ pemain berebut sarang, mobile,
DataStore. Lintasan latihan lari **ditunda** (keputusan pemilik) ke tahap berikutnya.
Keputusan pemilik: tertangkap = **telur kembali ke sarang**; bawa **1 telur**, masuk **tas** dulu, tetas kapan saja di altar;
cakupan = ayam + serigala.

## Alur
`sarang (hub luar, E)` -> `membawa 1 telur (penjaga mengejar)` -> `sampai pulau sendiri: telur masuk tas` ->
`altar tetas (E di pulau): taruh telur` -> `timer server` -> `ambil binatang` -> Qi pasif tiap 5 dtk.

## Aturan (semua diputuskan server; klien hanya mengirim niat)
- **Sarang**: 2 sarang (ayam terbuka tingkat 1, serigala tingkat 3), masing-masing 4 telur; **lonceng isi ulang tiap 300 dtk**
  (se-server, selaras rotasi toko). Telur diundi saat isi ulang: kelangkaan dari `Nest.RarityWeights` (ayam 70/25/5 untuk
  common/uncommon/rare; serigala 50/30/15/5 sampai epic), ukuran dari `Sizes` (sama dengan herbal).
- **Ambil telur** (`NestTake`): harus dekat gundukan (14 stud), tingkat cukup, tidak sedang membawa, tidak pingsan, tas telur
  tidak penuh (12), sarang tidak kosong.
- **Penjaga** (satu per sarang, bagian di dunia yang digerakkan server): berpatroli di dekat sarang; **hanya mengejar pembawa telur
  dari sarangnya** setelah jeda reaksi 0,8 dtk, kecepatan 20 stud/dtk (pemain 16), menyerah bila target >50 stud dari sarang.
  Tersentuh (4,5 stud): **telur kembali ke sarang**, pemain pingsan 3 dtk. Pemain yang tidak membawa telur diabaikan (tanpa griefing).
- **Aman** = berada di atas pulau SENDIRI: telur otomatis masuk tas. Telur curian kembali ke sarang bila pembawa mati, keluar,
  atau lebih dari 180 dtk tak sampai. Tas penuh saat antar: telur kembali ke sarang (tidak hilang).
- **Altar**: 1 slot, 2 mulai Golden Core. Lama tetas = `baseHatchSeconds x size.timeMult` (ayam Normal 120 dtk).
- **Binatang**: maks 12. Qi/detik = `baseQiPerSecond x kelangkaan x ukuran` (ayam Normal common 0,03/dtk). Diberikan tiap 5 dtk
  lewat `Cultivation.grantQi` **hanya saat pemain online** (Qi offline di M7); Qi melewati level 10 penuh terpotong seperti sumber lain.
- Validasi: laju -> bentuk -> data -> keadaan -> jarak -> aturan murni -> terapkan tanpa yield.

## Kontrak remote
`NestTake(beastId)`, `EggPlace(eggIndex, slot)`, `HatchCollect(slot)` (0 = semua yang siap). Hasil lewat `ActionResult`
(`nest_take`, `egg_deliver`, `egg_lost`, `hatch_place`, `hatch_collect`).

## Kasus tepi
| Kasus | Penanganan |
|---|---|
| Sarang belum terbuka / id asing / bukan string | `locked` / `bad_request` |
| Sudah membawa telur | `already_carrying` |
| Tas telur penuh / sarang kosong | `eggs_full` / `nest_empty` |
| Slot altar di luar kapasitas, NaN, pecahan, indeks telur salah | `bad_slot` / `bad_request` / `bad_egg` |
| Binatang penuh saat ambil | `beasts_full`, telur TETAP di altar |
| Data lama tanpa `hatchery` | dilengkapi `{}` oleh reconcile + sanitasi |
| Data rusak (telur/binatang/inkubasi tidak valid, melebihi batas) | `InventorySanitize.repair` membuang dan melaporkan |

## Terbukti di Studio (2026-11-29, 1 pemain)
Sarang dan penjaga terbentuk; penolakan `locked`, `bad_request` (id asing dan angka), `already_carrying`, `too_far`, `bad_slot`,
`bad_egg`, `not_ready`; pencurian saat berdiri diam -> **tertangkap** (telur kembali, pingsan); pelari lurus 16 stud/dtk **lolos**
(jarak terdekat 12,3 stud, penjaga menyerah dan kembali patroli); telur masuk tas saat tiba di pulau; taruh, tetas (96 dtk = 120 x 0,8),
ambil, dan Qi pasif (+0,1575 dalam 5 dtk untuk 0,0315 Qi/dtk); panel altar tampil benar.
Penyetelan angka penjaga dilakukan dari uji ini: awalnya (22 stud/dtk, menyerah 80) pelari lurus tertangkap di 2,8 dtk -> mustahil lolos.

## Keterbatasan yang diketahui
- **Rute pulau-sarang panjang** (jembatan sarang -> hub -> jembatan pulau, >130 stud) dan penjaga hanya mengejar sampai 50 stud dari
  sarang: tegang hanya di beberapa detik pertama. Tegangan lebih lama (zona antar) disetel di M11.
- Simulasi lari memakai gerakan CFrame di server (16 stud/dtk), bukan pemain sungguhan dengan lompatan/rintangan.
- Jarak dibaca dari karakter milik klien (sama seperti M3/M4): eksploiter bisa memindahkan karakternya; tidak membuka celah ekonomi.
- Qi binatang ikut Qi offline sejak M7 (dibatasi per-kembali). Penyeimbangan Qi/jam binatang disetel di M11 (Set A: x2); lihat balance-m11.md untuk catatan batas atas 12 binatang kelangkaan tinggi.

## Knob penyetelan
`Data/Nest.luau` (RefillSeconds, EggsPerNest, RarityWeights, Guardian.*, slot altar, MaxEggs, MaxBeasts), `Data/Beasts.luau`
(baseQiPerSecond, baseHatchSeconds), `Rarities.beastQiMult`, `Sizes.beastQiMult/timeMult`, `Config.NestInteractDistance/AltarInteractDistance`.
