# M19: kelengkapan UI/UX

Sumber daftar layar: https://exampleui.makeup/ (halaman produk alat pembuat UI; dipakai hanya sebagai daftar layar contoh,
tanpa token desain; zip dan alatnya tidak dipakai). Gaya tetap `UiKit.Theme`.

## Yang dibangun
- **Settings** (menu kanan, tombol O): volume SFX, skala UI, kurangi gerakan, penanda tutorial, efek rendah, mode buta warna.
  Data `Data/Settings.luau`, logika murni `SettingsMath`, disimpan di profil (`settings`, dibersihkan `InventorySanitize`),
  remote `SetSetting` (Limiter). Klien membaca lewat `Prefs`; `Sfx`, `UiScale`, `Juice`, `TutorialMarkers`, `AuraController`
  memakainya. Klik +/- bertumpuk lewat cermin lokal optimistis.
- **Tebus kode** (di panel Settings): remote `RedeemCode`, `CodesMath` (normalisasi, sekali per akun, jendela waktu, batas
  salah ketik 5 per 60 dtk), hadiah hanya Spirit Stone (dijepit `Config.MaxStones`; penuh -> ditolak `full` tanpa
  menghabiskan kode). Daftar kode ada di `src/server/CodesList.luau` (server saja, kosong sampai pemilik mengisi).
- **Layar muat**: `src/loading/Loading.client.luau` (ReplicatedFirst), data `Data/Loading.luau`; hilang saat `Main.client`
  menandai `AuroReady` atau setelah 20 dtk.
- **Gamepad**: fokus otomatis ke tombol pertama saat panel dibuka (bila input terakhir gamepad), ButtonY memindahkan fokus ke
  kolom menu, ButtonB menutup (sudah ada).
- **Layar pendek**: kolom menu mengecil (`UiScaleMath.menuFit`, batas bawah 0,55).

## Audit (subagen segar) dan tindak lanjut
Temuan terverifikasi dan diperbaiki: daftar kode di shared terbaca klien (dipindah ke server); Stone hilang saat penuh
(ditolak `full`); klik +/- cepat kehilangan langkah; `LocalPlayer` belum siap di layar muat. Palet buta warna hanya berlaku
penuh setelah masuk ulang (dicatat di UI).

## Bukti
Gerbang hijau (stylua, selene, typecheck, Lune, rojo build); mutasi membuktikan merah untuk: kode dipakai dua kali,
batas bawah `menuFit`, pembulatan langkah pengaturan, daftar kode di shared.

## Uji Studio (2026-12-03)
Satu pemain (Rojo tersambung, kode M19 tersinkron): layar muat hilang (`AuroReady` true, `LoadingScreen` tidak tersisa); panel Settings
terbuka dengan tombol O (tangkapan layar: 6 setelan + bagian Redeem code, kolom menu 10 tombol muat, `FitScale` 1);
`SetSetting` dari klien tersimpan di server, nilai besar dijepit ke 1, tipe salah/kunci asing/NaN diabaikan; `RedeemCode` kode
salah -> `unknown`, ke-5 salah -> `slow_down`.
Dua pemain (`ExecuteMultiplayerTestAsync(2)`, harness `m19`, skrip sementara dihapus): 11/11 lolos: kode sekali per akun, akun lain
boleh memakai kode yang sama, `already` pada percobaan kedua, `slow_down` tidak menahan pemain lain, setelan p1 tidak mengubah p2,
tipe salah dan kunci asing diabaikan.

## BELUM terbukti
Mutasi pada harness tidak dijalankan; daftar kode server kosong (harness menyisipkan kode uji sementara, jalur "kode sah" lewat UI
tidak diklik); tombol +/- dan fokus gamepad tidak diklik di Studio; sentuh/ponsel nyata, gamepad fisik, buta warna nyata,
DataStore nyata; layar sempit hanya diuji lewat matematika (`menuFit`), bukan viewport kecil.
