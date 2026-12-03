# Daftar periksa rilis (diperbarui sampai M13)

Dokumen kerja untuk pemilik. Yang **tidak bisa saya buktikan dari lingkungan pengembangan** ditandai [PEMILIK]. Jalankan otomatis dulu:

```sh
lune run tools/release_check.luau      # produk, admin, nilai uji yang tersisa (keluar 1 bila ada PENGHALANG)
lune run tools/simulate.luau 2.5 150   # pacing pemain 2,5 jam/hari (lihat docs/design/balance-m11.md)
./tools/simulate_avg.sh 2.5 150        # rata-rata 5 seed
```
Lalu gerbang biasa: `stylua --check src tools`, `selene src`, `./tools/typecheck.sh`, `lune run tools/test/run.luau`, `rojo build -o /tmp/x.rbxl`.

## 1. Place dan akses API [PEMILIK]
- [ ] Publikasikan place ke experience baru (File > Publish to Roblox). **Place belum pernah dipublikasikan**: DataStore, Marketplace, PolicyService baru bisa diuji sesudahnya.
- [ ] Studio: Game Settings > Security > **Enable Studio Access to API Services** (agar DataStore terbaca saat uji).
- [ ] Game Settings > Places: **Max Players = 8**. Server Fill: bawaan. (Kode mengasumsikan 8 pulau.)
- [ ] Game Settings > Avatar: R15, gaya bebas (patung King memakai `CreateHumanoidModelFromUserId`).
- [ ] Game Settings > Basic Info: nama final (sekarang nama kerja "Auroborn"; ganti di `src/shared/Config.GameName` satu baris), deskripsi, genre, perangkat yang didukung (Komputer, Ponsel, Tablet; **konsol tidak diuji**).
- [ ] Privasi: set **Private** sampai uji terbatas selesai.

## 2. Persistensi yang belum terbukti [PEMILIK + saya]
Uji ini hanya bisa jalan setelah poin 1. Urutan:
1. Join, main sebentar (`/tier`, `/stones` hanya Studio), keluar, join lagi: data harus kembali; `createdAt` tidak berubah.
2. Keluar-masuk cepat 5x: tidak ada data hilang atau kunci sesi macet.
3. Dua server bergantian (Studio: Test > Start Server + 2 Players, atau dua perangkat): tidak ada duplikasi item.
4. King: papan lintas server (`KingBoard_YYYY_MM`) dan `KingHistory_v1/records`; pastikan `Studio_*` TIDAK dipakai di produksi (otomatis: hanya saat `IsStudio`).

## 3. Produk Robux [PEMILIK]
Buat di Creator Dashboard > experience > Monetization, lalu isi `robloxId` di `src/shared/Data/Products.luau` (satu berkas, satu angka per produk). Nama/deskripsi di bawah boleh diubah di Dashboard (kode memakai **kunci**, bukan nama).
Harga ditetapkan di Dashboard; saran awal ada di `docs/design/balance-m11.md`. Jalankan `release_check.luau` setelah mengisi untuk memastikan tidak ada id ganda.

| Kunci | Jenis di Dashboard | Nama | Deskripsi |
|---|---|---|---|
| `FinishTimer` | Developer Product | Finish Now | Finish one growing, brewing, or hatching timer. |
| `FinishAllTimers` | Developer Product | Finish All | Finish every running timer. |
| `RestockShop` | Developer Product | Restock Shop | Refresh the seed shop stock now. |
| `RefillNest` | Developer Product | Refill Nests | Refill the nests for the whole server. |
| `ProtectTalisman` | Developer Product | Protection Talisman | Survive one guardian catch. |
| `RunPotion` | Developer Product | Swift Potion | Run faster for 10 minutes. |
| `CallPhenomenon` | Developer Product | Call Phenomenon | Summon a chosen heavenly phenomenon for the server. |
| `BreakthroughRetry` | Developer Product | Retry Breakthrough | Skip the cooldown after a failed breakthrough. |
| `AntiFailTalisman` | Developer Product | Anti-Fail Talisman | A failed breakthrough costs nothing. |
| `DoubleQi` | Developer Product | Double Qi | 2x Qi for 15 minutes. |
| `LuckPotion` | Developer Product | Luck Potion | Better size and mutation odds for 15 minutes. |
| `StonePackSmall` | Developer Product | Spirit Stones (Small) | A small pack of Spirit Stones. |
| `StonePackMedium` | Developer Product | Spirit Stones (Medium) | A medium pack of Spirit Stones. |
| `StonePackLarge` | Developer Product | Spirit Stones (Large) | A large pack of Spirit Stones. |
| `CosmeticAuraGold` | Developer Product | Aura Color: Golden Glow | Tint your aura gold. |
| `CosmeticAuraCrimson` | Developer Product | Aura Color: Crimson Flame | Tint your aura crimson. |
| `CosmeticAuraJade` | Developer Product | Aura Color: Jade Mist | Tint your aura jade. |
| `CosmeticAuraAzure` | Developer Product | Aura Color: Azure Tide | Tint your aura azure. |
| `CosmeticAuraViolet` | Developer Product | Aura Color: Violet Storm | Tint your aura violet. |
| `CosmeticTitleSeeker` | Developer Product | Title: Seeker of the Dao | Show a title above your head. |
| `CosmeticTitleHerbalist` | Developer Product | Title: Master Herbalist | Show a title above your head. |
| `CosmeticTitleBeastTamer` | Developer Product | Title: Beast Tamer | Show a title above your head. |
| `CosmeticTitleSwordSaint` | Developer Product | Title: Sword Saint | Show a title above your head. |
| `ExtraSlots` | Game Pass | Extra Slots | Extra plots, furnace and hatch slots. |
| `FasterTimers` | Game Pass | Faster Timers | Timers run 25% faster. |
| `SeeNextStock` | Game Pass | Shop Foresight | See the next shop stock. |
| `CarryTwo` | Game Pass | Carry Two | Carry two eggs at once. |
| `RunBoost` | Game Pass | Swift Feet | +20% run speed. |
| `AutoMeditate` | Game Pass | Auto Meditate | Meditate automatically. |
| `LongOffline` | Game Pass | Long Seclusion | Offline Qi cap 8h to 16h. |
| `LuckBoost` | Game Pass | Fortune | Slightly better odds of larger herb sizes (10% heavier weight on large sizes). |
| `SeasonPremium` | Game Pass (sekarang boleh dibuat; M12) | Season Pass Premium | Premium season reward track. |

Setelah id terisi:
- [ ] Uji beli tiap produk dengan akun uji (Robux sungguhan sangat kecil atau fitur "Test Purchases" bila tersedia), pantau log `[Monetization]`.
- [ ] Uji **pembelian ganda** (dua dialog), pemain keluar saat dialog, dan koneksi putus: tanda terima harus idempoten (kredit/granted, tidak ada Robux hilang).
- [ ] Uji `PolicyService`: akun dengan pembatasan acak-berbayar tidak melihat paket Stone, hoki, Restock, Isi Ulang.
- [ ] Peluang ukuran benih tampil di toko dan sama dengan undian (sudah dijaga tes; verifikasi visual).

## 4. Admin [PEMILIK]
- [ ] Isi `src/server/ServerConfig.AdminUserIds` dengan UserId admin sebenarnya (sekarang: satu id; periksa benar). Admin tidak ikut peringkat King.
- [ ] Pastikan `KingPeriodSeconds` dan `KingConfirmWindowSeconds` bernilai `nil` (dijaga `release_check`).
- [ ] Uji gerbang admin di server nyata: akun non-admin harus ditolak untuk semua aksi `ElderAction` (log `[Elder] ditolak`).

## 4b. Secret Realm (M12)
- [ ] [PEMILIK] Jadwal: epoch jendela pertama = 2026-11-30 00:00 UTC (`Data/SecretRealms/init.luau`); ubah bila tanggal rilis berbeda. Pastikan realm berikutnya sudah ada sebelum jendela pertama berakhir (daftar 1 realm = realm yang sama berulang).
- [ ] [PEMILIK] Uji dengan 2+ pemain di zona (penjaga, simpul, jeda per pemain) dan di ponsel (prompt tahan 0,6 dtk).
- [ ] [PEMILIK] Seni dan suara zona/gerbang (saat ini bagian polos).

## 4c. Season Pass (M12)
- [ ] [PEMILIK] Buat game pass `SeasonPremium` di Creator Dashboard dan isi `robloxId` di `Data/Products.luau`; uji beli di place yang dipublikasikan (premium tidak boleh bisa diklaim tanpa pass).
- [ ] [PEMILIK] Epoch musim pertama = 2026-11-30 (`Data/Season.luau`); siapkan data musim berikutnya sebelum 28 hari berakhir.
- [ ] [PEMILIK] Pantau poin vs perilaku nyata (target: pemain rajin ±tingkat 29, santai < 15) dan pasokan Stone.

## 5. Perangkat dan kinerja
Sudah (di Studio, mesin pengembang): uji 8 pemain tingkat 8 (semua aura terberat) -> server Heartbeat p50 16,7 ms, p99 17,7 ms, maksimum 27,9 ms; 2.646 instance Workspace;
tidak ada galat. FPS klien di uji itu **tidak representatif** (8 klien Studio di satu mesin).
Sudah (kode): LOD aura (`AuraLod`): ponsel maksimal 3 aura penuh + 4 ringan, kualitas grafis rendah 2 + 3, lebih dari 150 stud tanpa aura. Teruji di Lune.
- [ ] [PEMILIK] Uji di perangkat sungguhan: ponsel Android/iOS kelas bawah, tablet, dan PC. Ukur FPS dengan 8 pemain (undang teman atau akun uji) di hub saat semua tingkat 8.
- [ ] [PEMILIK] (M13: skala UI responsif sudah ada, 0,5..1; nilai apakah nyaman di ponsel kecil) Orientasi layar dan sentuh: semua panel (Bag, Toko, Tungku, Altar, Quests, Store, Ranking, Realm, Season, Elder) muat di layar ponsel kecil. Semua panel punya tombol di layar (Bag, Harvest all, Quests, Store, Ranking, Realm, Season, Elder, Meditate, hotbar 1-9,0 termasuk slot Pil Terobosan; M16); kunci papan ketik hanya pintasan, dan prompt E lewat ProximityPrompt (sentuh otomatis; tahan 0,4-0,8 dtk, simpul realm 0,6 dtk).
- [ ] [PEMILIK] Uji `Settings > Graphics Quality` rendah: aura berkurang, tidak ada galat.
- [ ] [PEMILIK] (M15, belum pernah di Studio) Peta Terrain: ukur ulang jumlah instance dan Heartbeat vs dasar di atas (perkiraan +650 instance dekorasi + model tanaman per petak); cek celah/Z-fighting, berenang dan ramp sungai, lubang Realm tidak bisa dipanjat, replikasi terrain untuk pemain yang bergabung belakangan, penjaga mengejar di jalur, terbang (fisika, pedang terlihat pemain lain, watchdog), pendamping, resonansi/Puncak dengan 3 pemain, visual tanaman, juice. Skenario 10-15 di `docs/guide-player-tester.md`; daftar lengkap di `docs/design/m15-world-gameplay.md`.
- [ ] [PEMILIK] (M16, diuji satu pemain lewat Studio MCP 2026-12-03: hotbar/kunci 1-0/M, prompt "Growing Ns", melayang + pemulihan, rig penjaga dan pendamping, properti, 1540 instance) Sisa: Hotbar dan Meditate/Harvest/Fly di sentuh dan ponsel; kolom menu kanan di ponsel; melayang dilihat pemain lain dan pulih saat mati/keluar; animasi "chase"; patung King pengganti hilang saat avatar King terpasang; waktu Heartbeat vs anggaran M11. Skenario 16 di `docs/guide-player-tester.md`; daftar di `docs/design/m16-review-followup.md`.

## 6. Aset dan tampilan [PEMILIK]
Belum ada (butuh aset buatan Anda): ikon experience (512x512), thumbnail (1920x1080, minimal 3), ikon game pass/produk (150x150), suara (slot sudah ada di `Data/Sounds.luau`: harvest, hatch, levelup, breakthrough, caught, buy, bell, flight, click; isi `id` dengan audio milik Roblox `rbxassetid://<angka>` setelah dicoba di Studio; penobatan belum punya slot), model Blender gaya stud (`assets/blender/models/`, baru altar dan Spirit Chicken sebagai contoh, belum dipasang ke game; keduanya sudah dilihat di Studio 2026-12-03: `docs/images/m17/studio-*.jpg`) untuk petak, kios, tungku, altar, binatang, telur, pil, pedang; M15-M16 memakai primitif data-driven untuk tanaman, penjaga/pendamping bersendi (`Beasts.visual` + `BeastRig`), kios/lapak/tungku/altar/patung King pengganti (`Data/Props`), pedang terbang, pohon/batu; keputusan pemilik M16: tanpa Blockbench dan tanpa aset katalog; usulan M17 (belum disetujui): model dari Blender lewat plugin roblox-skills), tekstur partikel Krita (saat ini tekstur bawaan Roblox). Semua berbasis data/kode: mengganti aset tidak mengubah logika.
Saran thumbnail: tangkapan layar aura tingkat 8 + patung King di hub (alur untuk mengambil gambar: `/tier 8 10`, `/kingfake`, lihat `docs/design/auras.md` bagian "Cara mengulang pengambilan gambar"; gambar aura yang sudah ada: `docs/images/aura/`).

## 7. Telemetri dan rilis bertahap
- Sudah: `server/Telemetry.luau` mengirim corong "NewPlayer" (langkah tutorial 1-6) dan kejadian "Breakthrough" (tingkat, sukses/gagal) lewat AnalyticsService (hanya angka, tanpa data pribadi). Di Studio tidak ada yang terkirim.
- [PEMILIK] Rilis terbatas (privat/teman, 3-7 hari): pantau corong pemula (berapa persen selesai < 10 menit), hari mencapai tiap tingkat vs `simulate.luau`, galat server, dan keluhan. Setel angka di `Data/*.luau` (semua parameter ada di data, bukan logika).
- Pertimbangan sebelum publik: nama final, ikon/thumbnail, uji beli, uji persistensi, penyeimbangan (keputusan di `docs/design/balance-m11.md`).

## 8. Yang sengaja tertunda
Album koleksi (termasuk realm yang sudah pensiun), berkah senior, lintasan latihan, suara dan model buatan sendiri, konsol.
