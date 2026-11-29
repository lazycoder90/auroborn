# Season Pass (M12): ringkasan desain

Status (2026-11-29): kode selesai dan **diuji di Studio (1 pemain)**: poin login (+10 lewat `/dayskip`), klaim gratis, klaim ganda ditolak, premium tanpa pass ditolak, tingkat belum tercapai/masukan jahat ditolak, game pass simulasi (`/pass SeasonPremium on`), kosmetik premium dimiliki dan dipakai (tint ember), panel H.
**Belum terbukti**: pembelian game pass Robux sungguhan (id 0), DataStore nyata, 2+ pemain, keseimbangan poin vs perilaku nyata, audit independen M12 (selesai, lihat bawah).
Keputusan pemilik: 4 minggu, 30 tingkat, jalur gratis + premium; premium dijual lewat game pass musiman, tidak menjual tingkat atau Qi.

## Aturan
- Musim 28 hari UTC dari epoch 2026-11-30 (`Data/Season.luau`), bergilir menurut `Season.List`. Masa tenggang klaim 3 hari setelah musim berakhir. Saat pemain mulai mengumpulkan di musim baru, hadiah yang sudah dicapai tetapi belum diambil di musim lama **diklaim otomatis** (premium hanya bila game pass dimiliki), baru poin direset (diperbaiki setelah audit: sebelumnya hangus, termasuk premium berbayar).
- Poin (`Season.Points`): misi harian +10, misi mingguan +40, login harian +10, terobosan berhasil +50. 60 poin per tingkat, total 1.800 poin. Pemain rajin (3 misi/hari + login, 3 mingguan 4x, 3 terobosan) 1.750 poin = tingkat 29; pemain santai (login + 1 misi, 14 hari) tingkat 4, di bawah 15 (dijaga tes `< 15`).
- Hadiah: jalur gratis = 92..440 Stone (80 + 12 x tingkat) + 3 bibit moonleaf tiap kelipatan 5. Premium = 138..660 Stone (120 + 18 x tingkat) + kosmetik musiman: aura Embergold (tingkat 10), gelar Season One Vanguard (20), aura Moonstone Halo (30). Tidak ada Qi, tingkat, atau kekuatan.
- Premium = game pass `SeasonPremium` (cache `data.monetization.passes`, diverifikasi server lewat `UserOwnsGamePassAsync` saat masuk). Klaim premium memeriksa pass di server.
- Season Pass tidak lagi `Deferred`; produk `SeasonPremium` perlu dibuat di Creator Dashboard (lihat `docs/release-checklist.md`).

## Kontrak
`SeasonClaim(track, tier)` dan `GetSeason()`; hasil lewat `ActionResult` (`season_points`, `season_claim`). Urutan validasi: laju -> bentuk -> data -> keadaan -> `SeasonMath.claim` murni -> terapkan tanpa yield.
Debug (Studio saja): `/season <hari> [poin]`. Hook poin: `Routine` (klaim misi, login) dan `Cultivation` (terobosan berhasil).

## Diperbaiki setelah audit independen
Klaim otomatis saat pergantian musim (lihat atas); HUD tidak macet saat `InvokeServer` gagal; `seasonNo` sanitasi dijepit. Tes: rollover dengan/tanpa pass, dua kali tanpa efek (terbukti merah bila klaim otomatis dihapus).
Tidak dikerjakan: tes dan simulasi keseimbangan Stone musim terhadap ekonomi (pantau saat rilis terbatas); pembelian pass sungguhan belum terbukti.

## Catatan
- Hadiah Stone tidak mengganggu pacing (Stone bukan pembatas tingkat tinggi, lihat `balance-m11.md`), tetapi total Stone gratis ±8 ribu per musim menambah pasokan; pantau saat rilis terbatas.
- Satu musim di daftar: musim berikutnya mengulang hadiah yang sama sampai ada data baru. Kosmetik yang sudah dimiliki tetap permanen.
- Tidak ada pembelian "lompat tingkat" musim; itu disengaja.

## Musim kedua (M15)
Kosmetik premium kini per musim (`Data/Season.List[i].cosmetics`, tingkat 10/20/30; `Season.rewardFor(season, track, tier)`): Season 1 Frost Lotus = Embergold (10), Season One Vanguard (20), Moonstone Halo (30); **Season 2 "Season of the Ember Court" = Sunforge Glow (10), Ember Court Knight (20), Ashveil Halo (30)**. Jalur gratis dan Stone sama tiap musim. Musim bergilir menurut daftar (ganjil Season 1, genap Season 2); klaim otomatis saat pergantian memakai hadiah musim yang berakhir. Tes: kosmetik berbeda per musim, klaim dan rollover memakai musim yang benar.

**Catatan penambahan konten (audit M15)**: jendela dipetakan `(no-1) % jumlah daftar + 1`. Menambah entri ke daftar saat sudah ada pemain mengubah isi jendela yang sedang berjalan (dan hadiah klaim musim berjalan). Tambahkan hanya sebelum epoch rilis atau saat pergantian jendela, dan jangan mengubah urutan entri yang ada.
