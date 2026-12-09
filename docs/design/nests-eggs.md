# Sarang, Telur, Tetas (M5): ringkasan desain

**Status** (diperbarui 2026-11-29): kode selesai dan diaudit; alur **curi telur -> kejar penjaga -> (tertangkap | lolos) -> tas -> altar -> binatang -> Qi/detik** terbukti di Studio (1 pemain, lewat MCP). Cakupan sekarang 4 binatang (ayam, serigala, bangau, naga muda); keputusan awal M5 hanya ayam + serigala, diperluas di M9. Struktur: Status, Alur, Aturan, Kontrak (remote), Terbukti di Studio, Belum terbukti, Perbaikan setelah audit, Keputusan pemilik, Knob.

## Alur
`sarang (hub luar, E)` -> `membawa 1 telur (penjaga mengejar)` -> `sampai pulau sendiri: telur masuk tas` -> `altar tetas (E di pulau): taruh telur` -> `timer server` -> `ambil binatang` -> Qi pasif tiap 5 dtk.

## Aturan (semua diputuskan server; klien hanya mengirim niat)
- **Sarang**: 4 sarang (ayam tingkat 1, serigala 3, bangau 5, naga muda 7), masing-masing 4 telur; **isi ulang tiap 300 dtk** dihitung sejak server mulai (`now - lastRefillAt >= 300`), jadi fasenya berbeda antar server (tidak terkunci ke slot jam seperti toko). Telur diundi saat isi ulang: kelangkaan dari `Nest.RarityWeights` (ayam 70/25/5 untuk common-rare; serigala 50/30/15/5 sampai epic; bangau 35/35/22/8 untuk kelangkaan 2-5; naga 35/35/22/8 untuk 3-6), ukuran dari `Sizes` (sama dengan herbal).
- **Ambil telur** (`NestTake`): harus dekat gundukan (14 stud), tingkat cukup, tidak sedang membawa (1 telur; pass `CarryTwo` mengizinkan 2), tidak pingsan (`stunned`), tas telur tidak penuh (12), sarang tidak kosong.
- **Penjaga** (satu per sarang, bagian di dunia yang digerakkan server): berpatroli di dekat sarang; **hanya mengejar pembawa telur dari sarangnya** setelah jeda reaksi 0,8 dtk, kecepatan 20 stud/dtk (pemain berjalan 16, ramuan lari dan pass Swift Feet menambah), menyerah bila target >50 stud dari sarang. Tersentuh (4,5 stud): **telur kembali ke sarang** (bila sarang sudah penuh karena isi ulang, telur terbuang dan hanya dilaporkan `returned = false`), pemain pingsan 3 dtk. Pemain yang tidak membawa telur diabaikan.
- **Aman** = berada di atas pulau SENDIRI: telur otomatis masuk tas. Telur curian kembali ke sarang bila pembawa mati, keluar, atau lebih dari 180 dtk tak sampai. Tas penuh saat antar: telur kembali ke sarang (bila ada tempat).
- **Altar**: slot menurut level upgrade altar (M22: 1/2/2/3/4 untuk level 1-5, `Data/Upgrades`); sebelum M22 1 slot lalu 2 di Golden Core (catatan lama "3 slot" keliru). Pass "Extra Slots" +1. Level 3 dan 5 menambah kecepatan tetas 15% / 30%; naik level hanya lewat ritual di kuil jalan peziarah. Lama tetas = `floor(baseHatchSeconds x size.timeMult / kecepatan)` (ayam Normal 120 dtk).
- **Binatang**: maks 12. Qi/detik satu binatang = `baseQiPerSecond x kelangkaan x ukuran` (ayam Normal common 0,06/dtk setelah Set A x2). **Total semua binatang dibatasi** `EggMath.capQiPerSecond` = 120% laju Qi/jam target tingkat pemain / 3600 (`Config.BeastQiCapFraction`). Diberikan tiap 5 dtk lewat `Cultivation.grantQi` saat pemain online; ikut Qi offline (dibatasi). Qi melewati level 10 penuh terpotong seperti sumber lain.
- Validasi: laju -> bentuk -> data -> keadaan -> jarak -> aturan murni -> terapkan tanpa yield.

### Kontrak (remote)
`NestTake(beastId)`, `EggPlace(eggIndex, slot)`, `HatchCollect(slot)` (0 = semua yang siap). Hasil lewat `ActionResult` (`nest_take`, `egg_deliver`, `egg_lost`, `hatch_place`, `hatch_collect`).

### Kasus tepi
| Kasus | Penanganan |
|---|---|
| Sarang belum terbuka / id asing / bukan string | `locked` / `bad_request` |
| Sudah membawa telur / pingsan / jauh / data belum dimuat | `already_carrying` / `stunned` / `too_far` / `no_data` |
| Tas telur penuh / sarang kosong | `eggs_full` / `nest_empty` |
| Slot altar NaN atau pecahan / di luar kapasitas / indeks telur salah | `bad_request` / `bad_slot` / `bad_egg` |
| Ambil binatang: slot kosong / belum menetas / binatang penuh | `empty` / `not_ready` / `beasts_full` (telur TETAP di altar) |
| Data lama tanpa `hatchery` | dilengkapi `{}` oleh reconcile + sanitasi |
| Data rusak (telur/binatang/inkubasi tidak valid, melebihi batas) | `InventorySanitize.repair` membuang dan melaporkan; `isValidEgg` longgar terhadap kelangkaan supaya penyetelan bobot sarang tidak menghapus item sah, `isDroppableEgg` ketat untuk membuat telur |

## Terbukti di Studio (2026-11-29, 1 pemain)
Sarang dan penjaga terbentuk; penolakan `locked`, `bad_request`, `already_carrying`, `too_far`, `bad_slot`, `bad_egg`, `not_ready`; pencurian saat berdiri diam -> **tertangkap** (telur kembali, pingsan); pelari lurus 16 stud/dtk **lolos** (jarak terdekat 12,3 stud, penjaga menyerah dan kembali patroli); telur masuk tas saat tiba di pulau; taruh, tetas (96 dtk = 120 x 0,8), ambil, dan Qi pasif (angka saat uji, sebelum Set A: +0,1575 dalam 5 dtk untuk 0,0315 Qi/dtk, base 0,03; dengan data sekarang base 0,06 -> 0,063/dtk); panel altar tampil benar.

## Belum terbukti
2+ pemain berebut sarang, mobile, DataStore. **Lintasan latihan lari ditunda** (keputusan pemilik) ke tahap berikutnya.

## Perbaikan setelah audit
Penyetelan angka penjaga dari uji Studio: awalnya (22 stud/dtk, menyerah 80) pelari lurus tertangkap di 2,8 dtk -> mustahil lolos; kini 20 dan 50. Temuan minor audit M5 diperbaiki. Keterbatasan yang dibiarkan: rute pulau-sarang panjang (jembatan sarang -> hub -> jembatan pulau, >130 stud) dan penjaga hanya mengejar sampai 50 stud dari sarang, jadi tegang hanya beberapa detik pertama (penyetelan tegangan lebih lama belum dikerjakan; tidak termasuk M11); simulasi lari memakai gerakan CFrame di server, bukan pemain sungguhan dengan lompatan/rintangan; jarak dibaca dari karakter milik klien (eksploiter bisa memindahkannya; tidak membuka celah ekonomi). Qi binatang: ikut Qi offline sejak M7 (dibatasi per-kembali), Set A x2 di M11, batas total 120% di M12 (lihat `balance-m11.md`).

## Perubahan M15 (belum dibuktikan di Studio)
Sarang pindah ke 4 Hutan Liar di luar cincin pulau, dicapai lewat jalur batu berkelok 60-90 stud dari pulau 1/3/5/7 (jembatan sarang dihapus); `GiveUpDistance` 50 -> 80 (tes: >= 0,8 x jalur terpanjang), jadi kejaran berlangsung sepanjang jalur. Penjaga punya siklus terjaga 45 dtk / terlelap 15 dtk (`GuardianMath`): saat terlelap diam di rumah, reaksi 2,5 dtk, kejar 18 stud/dtk; reaksi disimpan di carry saat telur diambil. Pencurian saat terbang ditolak (`flying`). Binatang tetasan bisa menjadi pendamping (`SetCompanion`, atribut `Companion`). Detail: `m15-world-gameplay.md`.
- **Pembaruan 2026-12-09 (Jejak Binatang)**: sarang tidak lagi di cincin r215. Kini berderet ke utara di sisi barat, urut tingkat buka, makin tinggi makin jauh: ayam (-205,-300), serigala (-380,-365), bangau (-385,-550), naga (-565,-565). Jalur berantai dari `groves.trailStart` (-21,-200, sisi Gate Shrine) ke sarang 1 lalu sarang ke sarang; panjang ruas 205 / 171 / 170 / 166 stud (batas 165-230). Jarak kejar penjaga 80 / 95 / 110 / 125 (`Nest.GuardianOverrides`), tes: 0,35-0,8 x ruas masuk dan naik per tingkat. Rumah penjaga 8 stud dari gundukan, 55 derajat di samping arah datang jalur (10,7 stud dari ujung jalur, setara tata letak lama); lampu dan totem di titik tepi alas terlega dari jalur dan patroli (`WorldMath.nestProps`). Studio solo: keempat sarang terbangun di koordinat baru; curi telur ayam lalu lari menyusuri jalur 16 stud/dtk: penjaga mengejar mulai 0,8 dtk dan menyerah di 81 stud, terdekat 9,2 stud, telur terbawa. Belum diuji: kejaran serigala/bangau/naga (95/110/125), antar sampai pulau, 2 pemain, ponsel. Jalur batu sarang (dan jalan peziarah) terbaca Grass di permukaan, cacat lama belum diperbaiki. Zona dekor `aroundGroves`: 16 pohon per sarang dalam 22-60 stud (jarak antar pohon dijaga lintas zona). Naga dipindah ke dalam: tes meminta lingkaran kejar penjaga + 10 stud tetap di dalam tanah (naga 122 stud dari tepi; dulu 32). Dampak ke laju telur tidak dimodelkan simulasi.

## Keputusan pemilik
Tertangkap = **telur kembali ke sarang**; bawa **1 telur**, masuk **tas** dulu, tetas kapan saja di altar; cakupan awal = ayam + serigala (bangau dan naga ditambah di M9).

## Knob penyetelan
`Data/Nest.luau` (RefillSeconds, EggsPerNest, RarityWeights, Guardian.* termasuk AwakeSeconds/DozeSeconds/DozeReactionSeconds/DozeChaseSpeed, GuardianOverrides per sarang, slot altar, MaxEggs, MaxBeasts), `Data/Beasts.luau` (baseQiPerSecond, baseHatchSeconds, visual, CompanionScale), `Rarities.beastQiMult`, `Sizes.beastQiMult/timeMult`, `Config.NestInteractDistance/AltarInteractDistance/BeastQiCapFraction`, `Data/WorldLayout.groves/paths` (posisi sarang dan jalur).
