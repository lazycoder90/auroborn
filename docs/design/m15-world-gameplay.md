# M15: Peta "Lembah Sekte" dan kedalaman gameplay

**Status** (2026-12-02): kode selesai, lolos 5 gerbang verifikasi per sub-milestone (M15.1-M15.8, satu commit tiap sub-milestone), diaudit independen di M15.9. **Belum ada yang dibuktikan di Studio**: seluruh M15 ditulis tanpa Studio dan menunggu tinjauan pemilik (daftar di "Belum terbukti"). Permintaan pemilik: perancangan lebih detail dan playable, peta diperbaiki, seluruh keputusan diserahkan tanpa konfirmasi, tinjauan setelah prototipe siap; semua data tetap lokal (rencana di `~/.claude/plans/`, dokumen di repo).

## Peta "Lembah Sekte" (M15.1)
Tata letak murni di `Data/WorldLayout.luau`, geometri murni di `WorldMath.luau` (teruji di Lune), dibangun saat server mulai oleh `server/World.luau`:
- **Terrain** (`workspace.Terrain`, bukan Part): tanah rumput 1400x16 dengan puncak Y -0,5 (Part gameplay tetap puncak Y 0, jadi tertanam 1,5 stud); daftar operasi `WorldMath.terrainOps` (97 op: FillBlock/FillCylinder/FillBall/FillWedge) dijalankan berurutan setelah `Terrain:Clear()`.
- **Sungai cincin** antara hub (r35) dan pulau: air r76..116 (M21; semula r40..74), permukaan Y -8, dasar pasir Y -14; hanya 8 jembatan yang menyeberang; 8 ramp pasir di sisi hub agar pemain yang jatuh bisa naik. Warna/ombak air dari `WorldTheme.Water`.
- **Hub** (M21: radius 35 -> 70; keputusan "tidak bergeser" digantikan, inti r<35 tetap: patung King, kios, lapak, gerbang Realm, Urat Roh): gazebo primitif di atas alas King, torii di 16 ujung jembatan, 2 spanduk per jembatan.
- **8 pulau** (M21: cincin r150, 56x56, diputar 22,5 derajat; semula r105, 46x46) dengan `onOwnIsland` dan jangkauan panen tetap berlaku dan `onOwnIsland`, jangkauan panen, dan pencarian klien tidak berubah (keputusan lama "pulau tetap" digantikan M21, lihat `docs/plan/m21-m22-hub-petak-upgrade.md`).
- **4 Hutan Liar** (sarang) di r215 (M21; semula r155) sudut 45 / 135 / 225 / 315 derajat (semula 22,5 / 112,5 / 202,5 / 292,5) (ayam -> pulau 1, bangau -> 3, serigala -> 5, naga -> 7). Jembatan sarang dihapus; diganti **jalur Cobblestone berkelok** 60-90 stud dari tepi pulau ke tepi sarang, 2 belokan, bukit batu di luar belokan, 3 lentera. Ujung jalur < `Config.NestInteractDistance` dari gundukan.
- **Pembaruan 2026-12-09 (Jejak Binatang)**: sarang tidak lagi di cincin r215. Kini berderet ke utara di sisi barat, urut tingkat buka, makin tinggi makin jauh: ayam (-205,-300), serigala (-380,-365), bangau (-420,-545), naga (-245,-655). Jalur berantai dari `groves.trailStart` (-21,-200, sisi Gate Shrine) ke sarang 1 lalu sarang ke sarang; panjang ruas 205 / 171 / 169 / 190 stud (batas 165-230). Jarak kejar penjaga 80 / 95 / 110 / 125 (`Nest.GuardianOverrides`), tes: 0,35-0,8 x ruas masuk dan naik per tingkat. Rumah penjaga 8 stud dari gundukan, 55 derajat di samping arah datang jalur (10,7 stud dari ujung jalur, setara tata letak lama); lampu dan totem di titik tepi alas terlega dari jalur dan patroli (`WorldMath.nestProps`). Studio solo: keempat sarang terbangun di koordinat baru; curi telur ayam lalu lari menyusuri jalur 16 stud/dtk: penjaga mengejar mulai 0,8 dtk dan menyerah di 81 stud, terdekat 9,2 stud, telur terbawa. Belum diuji: kejaran serigala/bangau/naga (95/110/125), antar sampai pulau, 2 pemain, ponsel. Jalur batu sarang (dan jalan peziarah) terbaca Grass di permukaan, cacat lama belum diperbaiki. Pohon/batu berhenti di r330/360, jadi sarang serigala/bangau/naga di padang terbuka. Naga 32 stud dari tepi dunia tanpa penghalang. Dampak ke laju telur tidak dimodelkan simulasi.
- **Gunung utara** pusat (0,-520) r100 tinggi 100 (silinder bertumpuk, salju di atas 70), jalur batu spiral, platform **Puncak** r14 dengan paviliun `World/Peak` (`Kind=Peak`).
- **Lubang Realm** di (0,0,-300): cincin batu r62..78 tinggi 40, lantai salju, 24 segmen penghalang tak terlihat (`CanCollide`, `CanQuery=false`): masuk hanya lewat teleport gerbang.
- **Dekorasi** deterministik (`SeededRandom` seed 7): 120 pohon, 60 batu, 80 bunga, tolak-sampel terhadap area terpakai; perkiraan 650 instance (anggaran 1.500; dasar M11 2.646).
- `World.release` kini mereset papan ("Empty island") dan atribut `Locked`.

## Gameplay (M15.3-M15.6)
- **Siklus penjaga** (`GuardianMath`, `Data/Nest.Guardian`): terjaga 45 dtk / terlelap 15 dtk, geseran per sarang (tidak semua terlelap bersamaan), fase dari jam server (`workspace:GetServerTimeNow()`), deterministik. Terlelap: penjaga diam di rumah, reaksi 2,5 dtk (bukan 0,8), kejar 18 stud/dtk (bukan 20). Reaksi **disimpan di carry saat ambil** (head start tidak berubah bila fase bergeser di tengah kejaran). `GiveUpDistance` 50 -> 80 (>= 0,8 x jalur terpanjang; tes). Atribut gundukan `Dozing`/`PhaseEndsAt` ditulis hanya saat berubah; klien menggambar "Zzz" dan baris "Guardian dozing - Ns". `Nest.GuardianOverrides[beastId]` untuk penyesuaian per sarang (kosong saat rilis).
- **Resonansi meditasi** (`Config.ResonanceMultiplier` 1,15, `ResonanceRadius` 8, `ResonanceMinOthers` 2): 3+ pemain bermeditasi dalam 8 stud -> x1,15. Dihitung di tick 1 dtk dari posisi semua meditator (`CultivationMath.neighboursWithin`); atribut Player `Resonating` (jumlah tetangga) hanya bila ambang tercapai. Pengaruh pacing < 0,5%/hari (`balance-m11.md` B2).
- **Paviliun Puncak** (`Data/Peak.luau`: `MinTier` 8, `QiMultiplier` 1,5, `Radius` 10, `HeightTolerance` 6; `PeakMath`; `server/Peak.luau`): pengali meditasi untuk Immortal di puncak gunung; atribut `OnPeak`; papan label di paviliun; pengali total = Urat Roh x Puncak x resonansi x faktor harian (`CultivationMath.meditationMultiplier`; sumber tetap `"meditation"`). 2,0x ditolak (lihat `balance-m11.md`).
- **Terbang pedang** (`Data/Flight.luau`, `FlightMath`, `server/Flight.luau`, `client/FlightController.luau`): tingkat >= 6 ("Sword flight"), remote `SetFlying(bool)`; server memeriksa laju -> bentuk -> data -> keadaan (`canStartFlight`: hidup, tingkat, tidak membawa telur, tidak meditasi, tidak pingsan, tidak terobosan, tidak di lubang Realm) lalu menulis atribut `Flying` dan rig pedang (2 Part Massless dilas ke HRP, terlihat semua). Watchdog 1 dtk (`shouldEndFlight`: + tinggi > 128, jatuh < -20, masuk lubang Realm). Klien: `LinearVelocity` + `AlignOrientation`, `PlatformStand`, F / tombol layar, W/A/S/D relatif kamera, Space naik, Shift turun, tombol Up/Down di sentuh; kecepatan dijepit `clampVelocity` (40 mendatar, 24 vertikal, tidak naik di 120). `NestTake`, terobosan, dan meditasi ditolak `"flying"`. Jejak pedang (Trail) hanya LOD aura "full".
- **Pendamping binatang** (profil `companion` = indeks di `beasts`, 0 = tidak ada; sanitasi mereset indeks tak valid): remote `SetCompanion(index)` (indeks sama = lepas); atribut Player `Companion = "beastId:rarity:sizeId"` (`EggMath.companionKey/parseCompanionKey`); klien `CompanionController` membangun model primitif dari `Beasts.visual` (skala `CompanionScale` 0,45 x `Sizes.scale`), anchored, non-kolisi, lerp mengikuti pemilik + ayunan; kelangkaan >= 4 aksen Neon + PointLight; LOD mengikuti aura (none = sembunyi, lite = tanpa cahaya). Tombol "Companion"/"Active" di panel altar. Tanpa Qi tambahan.

## Visual dan umpan balik (M15.2, M15.7, M15.8)
- **Toast terpadu** (`client/Toast.luau`): antrean maks 3, gabung duplikat, tween; menggantikan 4 label; penolakan meditasi dari server (`moving`, `busy`, `flying`).
- **Panel**: `UiKit.show/hide/toggle/closeAll`, tween muncul, Escape / tombol B / menu Roblox menutup semua.
- **Tanaman** (`Herbs.Forms` 5 bentuk x 3 tahap, `Herbs.Visuals` per 12 herbal, `Herbs.StageThresholds` {0,34, 0,67}, `GardenMath.growthStage`, `Mutations.glow`): `PlotVisuals` membangun model per kunci `herbal|tahap|ukuran|mutasi|siap`; kilau partikel hanya tanaman bermutasi; cahaya saat siap.
- **Juice** (`JuiceMath`, `client/Juice.luau`): teks "+N Qi" melayang (selisih snapshot ditumpuk 0,8 dtk), kilat bar saat naik level, bar Qi tween 0,3 dtk, semburan partikel saat panen/tetas/pil/beli, guncangan kamera (trauma^2, meluruh) saat terobosan sendiri dan saat disambar penjaga.
- **Suara** (`Data/Sounds.luau`, `client/Sfx.luau`): slot harvest, hatch, levelup, breakthrough, caught, buy, bell, flight; semua `id = ""` (senyap) sampai pemilik memilih audio milik Roblox; tes menjaga bentuk id/volume.
- **Penanda tutorial** (`TutorialMath.targetKind`, `client/TutorialMarkers.luau`): langkah 1-2 Highlight + bola Neon + Beam ke petak sasaran di pulau sendiri; langkah 3-4 UIStroke berdenyut pada tombol Bag; langkah 5 pada tombol Breakthrough.
- Perintah uji `/realm`, `/season`, `/realmtokens` kini terdaftar di klien; tes memastikan daftar klien = server.

## Kontrak remote baru
`SetFlying(value: boolean)`, `SetCompanion(index: number)`; keduanya lewat `Limiter`, hasil lewat `ActionResult` (`action = "flight"` / `"companion"`). Atribut Player baru: `Flying`, `Companion`, `Resonating`, `OnPeak`; atribut gundukan: `Dozing`, `PhaseEndsAt`.

## Tes Lune baru (semua dibuktikan bisa merah dengan mutasi sekali)
WorldLayout/WorldMath (angka lama 35/105/46/45, moat, ramp, pulau tak tumpang tindih, jalur 60-90, bukit, lentera, GiveUpDistance, lubang vs zona realm, penghalang, gunung, op terrain valid, dekorasi deterministik dan dalam anggaran); sinkron perintah debug klien/server; penjaga doze (fase per detik 2 siklus, geseran seed, reaksi/kecepatan, override); resonansi (tetangga batas inklusif, pengali, hasil kali, NaN); Puncak (MinTier = TierCount, QiMultiplier <= Urat Roh, radius, tinggi); terbang (tiap alasan + urutan, clamp, NaN, batas tinggi, watchdog); pendamping (setCompanion, kunci bolak-balik, sanitasi, visual lengkap); tanaman (12 x 3 tahap, ambang, growthStage, glow); juice (qiDelta, accumulate, shake), targetKind, bentuk Sounds.

## Perbaikan setelah audit independen (M15.9)
Audit (subagen segar, cakupan commit M15.1-M15.8) menjalankan 4 gerbang (bersih) dan memberi 10 temuan; semua diverifikasi ke kode sebelum diperbaiki:
- **Terbang melewati dinding lubang Realm** (dinding 40 stud < MaxY 120; watchdog 1 dtk x 40 stud/dtk + luncuran bisa mendarat di dalam zona tanpa gerbang): kini saat watchdog mengakhiri terbang dengan alasan `realm`, pemain dipindahkan ke titik kembali hub (0, 4, 9), sama seperti evakuasi Secret Realm. Pesan klien disesuaikan.
- **Penanda tutorial setelah respawn**: Attachment awal Beam ikut hancur bersama karakter lama (Parent terkunci); kini dibuat baru untuk HRP baru, bukan dipindahkan.
- **Guncangan kamera** dipindah dari `RenderStepped` ke `BindToRenderStep` prioritas `Camera + 1` agar tidak ditimpa skrip kamera bawaan (efek hanya bisa dibuktikan di Studio).
- **AutoMeditate** tidak lagi menyalakan meditasi saat terbang (sebelumnya watchdog lalu menjatuhkan penerbang).
- `shouldEndFlight` juga mengakhiri terbang bila tingkat turun di bawah `MinTier` (admin/debug), alasan `tier`; tes baru (dibuktikan merah).
- `Flight.start` memasang `CharacterRemoving` juga untuk pemain yang sudah ada saat server mulai.
- Label pendamping ikut disembunyikan saat LOD `none`.
- Turun saat terbang di gamepad memakai **L2**, bukan B (B menutup panel di `UiKit`).
- Tes override penjaga yang berjalan 0 kali (tabel kosong) dihapus.
- Dicatat, tidak diubah (keputusan desain): **skor King** memakai Qi dasar yang sudah termasuk pengali Urat Roh, Puncak, dan resonansi (hanya pengali pemula/boost yang dibagi), konsisten dengan Urat Roh sejak M6; tingkat 8 di Puncak mengumpulkan skor King 1,5x lebih cepat. Kecepatan terbang 40 dijepit di klien saja (server hanya membatasi tinggi dan keadaan; tidak ada dampak Qi).

## Belum terbukti (menunggu pemilik di Studio, "Test > Local Server" 2+ pemain)
1. **Bentuk Terrain**: celah atau Z-fighting di permukaan Y -0,5 vs Part Y 0; tepi sungai; apakah jalur Cobblestone terlihat dan bisa dilalui; replikasi terrain untuk pemain yang bergabung belakangan.
2. **Sungai**: berenang, naik lewat ramp, tidak ada jebakan di dasar.
3. **Lubang Realm** tidak bisa dipanjat/dilompati dari luar; penghalang tak terlihat tidak mengganggu teleport gerbang.
4. **Penjaga**: kejaran di sepanjang jalur sampai tepi pulau (80 stud), "Zzz" dan baris label; pencurian saat terlelap memberi head start yang terasa; penjaga tidak tersangkut bukit.
5. **Kinerja**: jumlah instance dan Heartbeat vs dasar M11 (2.646 instance / 16,7 ms p50); FPS klien dengan dekorasi dan tanaman model.
6. **Terbang**: fisika `LinearVelocity`/`AlignOrientation`, PlatformStand tidak membuat karakter jatuh saat mendarat, pedang terlihat pemain lain, watchdog tinggi, `NestTake` ditolak saat terbang, tombol sentuh.
7. **Pendamping** mengikuti pemilik tanpa tersendat, LOD, label.
8. **Resonansi/Puncak**: atribut dan label HUD dengan 3 pemain duduk bersama; tingkat 8 di puncak (`/tier 8 1`, berjalan/terbang ke gunung).
9. **Visual tanaman** 12 herbal x 3 tahap x ukuran; kilau mutasi; cahaya siap panen.
10. **Juice**: teks melayang, kilat, guncangan, partikel; toast dan Escape di ponsel.
11. **Suara**: semua slot senyap sampai id diisi; verifikasi id milik Roblox di Studio.
12. `tools/release_check.luau` dan simulasi pacing tidak memodelkan resonansi/Puncak (dicatat di `balance-m11.md`).
13. Tiga cabang penolakan di handler server (`SetMeditating`, `NestTake`, `AttemptBreakthrough` menolak `flying`) dan pemindahan ke hub saat terbang masuk lubang Realm tidak punya tes Lune (handler tipis): hanya bisa dibuktikan di Studio. Gamepad (A naik, L2 turun) belum dicoba.

## Knob penyetelan
`Data/WorldLayout.luau` (semua ukuran peta), `Data/WorldTheme.luau` (warna, air), `Data/Nest.Guardian.*` + `GuardianOverrides`, `Config.Resonance*`, `Data/Peak.luau`, `Data/Flight.luau`, `Data/Beasts.CompanionScale/GlowRarity/FollowOffset`, `Herbs.Forms/Visuals/StageThresholds`, `Mutations.glow`, `Data/Sounds.luau`.
