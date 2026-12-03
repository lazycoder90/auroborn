# M18: gabung `origin/m15-lokal` ke garis `main`

Cabang `m15-lokal` (7 commit, dikerjakan di komputer lain dari `02ae49f`, terlambat di-push) digabung ke cabang
`m18-gabung-m15-lokal`. Aturan pemilik: **yang ada di `main` dipertahankan**; dari cabang hanya fitur tambahan.

## Masuk
Secret Realm kedua (`ember_caldera`) dan Season 2; lintasan Agility (`Training`, `TrainingMath`, `TrainingUi`);
album koleksi (`Album`, `AlbumMath`, `AlbumUi`); berkah senior (`Blessing`, `BlessingMath`, bonus meditasi pemula,
sumber Qi "blessing" lewat `Cultivation.grantQi`); harness 2 pemain `m15_*_harness`; tes Lune cabang.

## Keputusan pada konflik (16 berkas)
- UI klien: kerangka `main` (`UiKit.toggle/show`, daftar `panels` otomatis). Daftar nama panel manual dari cabang tidak dipakai.
- `TrainingUi`/`AlbumUi`/label Blessing di `CultivationHud`: ditulis ulang dengan token `Theme` dan `UiKit.menuButton`
  (urutan 8 dan 9); keduanya ditambahkan ke daftar tes "UI tanpa warna literal".
- `Cultivation`: meditasi `main` utuh, hook `Blessing` ditambahkan. `Main.client`: kedua daftar `start()` digabung.
- `tools/test/run.luau`: kedua kumpulan tes dipertahankan. CLAUDE.md, ui-panels (kecuali entri baru), playground: sisi `main`;
  playground dibangun ulang dengan `tools/build_playground.sh`.

## Terbukti
`stylua --check`, `selene`, `typecheck`, `lune run tools/test/run.luau` (semua lolos), `rojo build`.

## BELUM terbukti
Tampilan/jalan di Studio (satu pemain), 2 pemain (harness M15 belum disesuaikan dengan M14/M16), layar pendek/telepon
dengan 9 tombol menu, Realm kedua tidak mengganggu Realm pertama di Studio, audit independen.

## Audit independen (subagen segar) dan tindak lanjut
Tidak ada blocker. Diverifikasi: nama penjaga "Frost Warden" ada di data realm 1; `agilityMultiplier(0) = 1` (pemain lama
tak berubah); epoch musim 2026-11-30, jadi Season 2 baru aktif sekitar 2026-12-28. Pergantian realm/season sekarang
bergilir 2 isi (perilaku baru, bukan regresi). Bagian penjaga diganti nama "FrostWarden" -> "Warden" (harness M14 sudah diperbarui).
Bonus "blessing" ikut `stats.qiGainedTotal` (peringkat umum), tidak ikut skor King; ubah bila pemilik ingin dikeluarkan.
Belum terbukti: lintasan Training (radius 31 dalam hub radius 35, cek Y 0,35/<10) tidak bertabrakan dengan kios/prop hub `main`;
`blessedLabel` (y -190) dan toast Training tidak menimpa elemen HUD lain; 9 tombol menu di layar pendek.
