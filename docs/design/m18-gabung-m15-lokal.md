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

## Uji Studio satu pemain (2026-12-03, Rojo dari cabang ini, DataStore hanya memori)
Terbukti: semua modul baru termuat; dunia, 9 tombol menu kanan (604 px di layar 735 px), tidak ada error skrip di konsol;
panel Training (T) dan Album (J) tampil bertema `UiKit`, saling menutup; Realm (G) tetap jalan (Frozen Lotus Hollow aktif);
`GetAlbum`/`ClaimAlbum`/`GetTraining` benar (klaim belum tercapai -> `not_reached`, tipe salah -> `bad_request`, id asing -> `unknown`);
lari Training sah via ProximityPrompt + berjalan 6 ruas selesai (20,07 dtk, peringkat 0 karena batas peringkat 1 < 20 dtk);
teleport ke checkpoint saat lari membatalkan lari.
Tidak teruji: Realm kedua dan Season 2 hidup (butuh jendela berikutnya, hanya diuji lewat Lune), Blessing (butuh senior tier 5+ + pemula),
klaim Album yang berhasil, rank Training berhasil (hadiah Stone), 2 pemain, layar pendek/telepon, tumpang tindih lintasan dengan prop hub
(tidak dilihat secara visual), `blessedLabel` HUD.
