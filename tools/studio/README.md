# Uji multipemain di Studio (M14)

`m14_server_harness.luau` dan `m14_client_harness.luau` bukan bagian game. Pasang SEMENTARA di place uji lewat MCP Studio (`execute_luau` di mode Edit):
1. Buat `Script` (RunContext Server) bernama `ZZM14Server` di `ServerScriptService` dengan Source = isi berkas server; `LocalScript` `ZZM14Client` di `StarterPlayer.StarterPlayerScripts` dengan Source = isi berkas klien.
2. Jalankan `game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(2, {})`; fungsi menunggu sampai server harness memanggil `EndTest(hasil)`; serialkan hasil dengan `HttpService:JSONEncode`.
3. HAPUS kedua skrip dan periksa hierarki mode Edit bersih (`search_game_tree`).
Hasil: daftar `checks` (nama, ok, detail) dan catatan; hasil terakhir dicatat di `docs/design/multiplayer-test-m14.md`.

M15.4: `m15_server_harness.luau` + `m15_client_harness.luau` (berkah senior, nama skrip sementara `ZZM15Server`/`ZZM15Client`), cara pasang sama.
