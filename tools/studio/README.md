# Uji multipemain di Studio (M14)

`m14_server_harness.luau` dan `m14_client_harness.luau` bukan bagian game. Pasang SEMENTARA di place uji lewat MCP Studio (`execute_luau` di mode Edit):
1. Buat `Script` (RunContext Server) bernama `ZZM14Server` di `ServerScriptService` dengan Source = isi berkas server; `LocalScript` `ZZM14Client` di `StarterPlayer.StarterPlayerScripts` dengan Source = isi berkas klien.
2. Jalankan `game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(2, {})`; fungsi menunggu sampai server harness memanggil `EndTest(hasil)`; serialkan hasil dengan `HttpService:JSONEncode`.
3. HAPUS kedua skrip dan periksa hierarki mode Edit bersih (`search_game_tree`).
Hasil: daftar `checks` (nama, ok, detail) dan catatan; hasil terakhir dicatat di `docs/design/multiplayer-test-m14.md`.

M15.4: `m15_server_harness.luau` + `m15_client_harness.luau` (berkah senior, nama skrip sementara `ZZM15Server`/`ZZM15Client`), cara pasang sama.

M18: `m18_server_harness.luau` + `m18_client_harness.luau` (Album, Training bersamaan, Realm 2 lewat `SecretRealm.debugShiftDays`, adegan terobosan terlihat klien lain + gerbang `busy`), skrip sementara `ZZM18Server`/`ZZM18Client`. Cara praktis: sajikan folder ini lewat server HTTP lokal Python di 127.0.0.1 (port bebas), di Edit buat kedua skrip dengan `HttpService:GetAsync`, panggil `ExecuteMultiplayerTestAsync(2, {})`, HAPUS skrip. Sejak M18 harness M14 dan M15 menunggu kondisi (posisi/meditasi, telur) alih-alih jeda tetap, karena klien dingin lambat dan penjaga M15 menangkap dalam hitungan detik.
