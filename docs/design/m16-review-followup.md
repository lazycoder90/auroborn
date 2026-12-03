# M16: Tindak lanjut tinjauan pemilik atas prototipe M15

**Status** (2026-12-03): kode selesai, lolos 5 gerbang verifikasi per sub-milestone (M16.1-M16.5, satu commit tiap sub-milestone; tes baru dibuktikan merah dengan mutasi sekali), diaudit independen di M16.6, lalu **diuji satu pemain di Studio lewat MCP (M16.7)**: tiga cacat ditemukan dan diperbaiki (bagian "Terbukti di Studio"); yang masih menunggu pemilik (2+ pemain, sentuh, ponsel) ada di "Belum terbukti". Semua data tetap lokal (rencana di `~/.claude/plans/matangkan-untuk-perancangan-game-atomic-rivest.md`, dokumen di repo); push hanya atas perintah pemilik.

## Keputusan pemilik (tinjauan Studio M15, 2026-12-02)
1. Petak menampilkan **sisa waktu sampai panen**, bukan "Growing...".
2. Rumput Terrain terlalu lebat: **lantai hijau polos** menyerupai rumput.
3. Area bawah tengah menjadi **hotbar slot 1-9, 0** berisi **item tas** (bibit dipilih, pil dipakai, herbal mentah dimakan; Bag tetap ada). Meditate menjadi tombol biasa.
4. Terobosan terjadi **saat pemain mengonsumsi Pil Terobosan** (syarat lain tetap diperiksa server). Adegan terobosan lebih dramatis, pemain **melayang** dengan efek.
5. Karakter/aset: **model primitif lebih detail dari data** (tanpa aset katalog Roblox; model dibuat dengan Blender). Karakter pemain tetap avatar Roblox (keputusan: tanpa aset).
6. UI dimodernkan mengikuti gaya umum game Roblox sekarang.

## M16.1 Lantai polos + sisa waktu petak
- `NumberFormat.duration(detik)` -> `"5s"`, `"4m 20s"`, `"2h 5m"`, `"1d 5h"` (NaN/negatif -> `"0s"`, tak hingga -> `"∞"`); dipakai prompt petak (`Growing 4m 20s`), papan petak (`Ready in ...`), dan HUD.
- `WorldTheme.Terrain = { decoration = false, grassColor = {104,168,86} }`: helai rumput dimatikan lewat Rojo (`default.project.json`: `Workspace.Terrain.$properties.Decoration = false`; Script tidak boleh menulis `Terrain.Decoration`, lihat M16.7), `World.buildTerrain` mencoba lagi dalam `pcall` dan menyetel warna material Grass. Material tanah tetap Grass.

## M16.2 Hotbar + Meditate tombol + terobosan lewat pil
- `HotbarMath.build(seeds, herbs, pills, tier, selectedSeed)` (murni, maks 10 slot): Pil Terobosan -> bibit (kelangkaan naik, urutan `Herbs.List`) -> Pil Qi (N naik) -> herbal mentah (nilai jual turun) **hanya bila `FurnaceMath.canEatRaw(tier)`**; `keyToIndex` One..Nine/Zero.
- `client/Hotbar.luau`: ScreenGui `HotbarGui`, 10 tombol 46 px (celah 4; lebar 496 agar Harvest/Meditate kiri dan Fly/Up/Down kanan muat di lebar desain 900), kunci 1-9,0; bibit -> `GardenState.selectSeed`; Pil Qi -> `UsePill`; herbal -> `EatHerb`; Pil Terobosan -> pra-periksa `readyAt`/`restUntil` dengan jam server lalu `AttemptBreakthrough`. Kontrak server **tidak berubah**: pil tetap dikonsumsi di `resolveBreakthrough`; `not_ready/cooldown/too_soon/no_pill` ditolak dengan toast. Slot pil berdenyut "Breakthrough!" saat siap.
- `CultivationHud`: kartu tingkat/bar Qi/bonus di **atas tengah**; **Meditate (M)** dan **Harvest all (R)** di kiri hotbar; Fly/Up/Down (`FlightController`) bertumpuk satu kolom di kanan hotbar; Harvest all di atas Meditate. Tombol Breakthrough dihapus; penanda tutorial langkah 5 menandai slot pil (`TutorialMath` langkah 5: "Use the Breakthrough Pill in your hotbar...").

## M16.3 Adegan terobosan dramatis + melayang
- Server `Cultivation.attemptBreakthrough`: selain membekukan WalkSpeed/JumpPower, `HumanoidRootPart.Anchored = true` dan Heartbeat server menaikkan CFrame `Config.BreakthroughLiftStuds` (3) selama `BreakthroughLiftSeconds` (1,5) lalu mengambang + berputar perlahan; `PlatformStand = true` selama adegan (akar dijangkar membuat Humanoid jatuh bebas dan memutar animasi jatuh); dipulihkan di `resolveBreakthrough` (CFrame awal, Anchored false, PlatformStand false) juga saat batal/mati/keluar (periksa Parent). Replikasi lewat CFrame akar yang dijangkar server.
- Klien `BreakthroughScene`: piringan + 8 rune Neon berputar di kaki (naik bersama), pilar cahaya (Beam + PointLight), partikel spiral, FOV kamera 70 -> 58 untuk pemain sendiri, kilat putih saat hasil; sukses: shockwave emas + semburan aura tingkat baru; gagal: shockwave merah + layar retak. Warna dari `Data/Auras` tingkat tujuan. Dibersihkan per pemain (PlayerRemoving).

## M16.4 UI modern
- `UiKit` jadi sistem desain: `UiKit.Theme` (palet gelap kaca: `bg`, `card`, `slot`, `track`, `stroke`, `text`, `muted`, `primary`/`primaryActive`, `success`/`successText`, `warn`/`warnText`, `gold`, `danger`/`dangerText`, `accent`/`accentText`, `info`/`infoText`), `Radius`, `Font`, `card`, `chip`, `panelFrame` (bayangan, pita header, tombol tutup ✕), `button` (sheen + stroke + umpan tekan + slot suara `click` di `Data/Sounds`), `menuButton` di **kolom menu kanan** (`UIListLayout`; Elder tersembunyi tidak menyisakan celah).
- Tata letak HUD: kiri atas chip Spirit Stone (◆) + petunjuk bibit + kartu pelacak tutorial; kanan kolom Bag/Quests/Store/Ranking/Realm/Season/Elder; atas tengah kartu kultivasi, lalu toast (y 112), lalu spanduk fenomena (y 206); bawah tengah hotbar + Meditate/Harvest/Fly.
- Tes Lune memindai sumber: 14 modul UI tanpa `Color3.fromRGB(angka)` dan memakai `UiKit.Theme`; 20 token Theme ada; urutan tombol menu unik; slot suara `click`.

## M16.5 Aset primitif lebih detail
- `Beasts.visual` diperkaya per binatang (ayam 13 bagian, serigala 15, bangau 15, naga 21): `color` body/accent/dark/eye, `rot` derajat, `role` leg/wing/tail/head dengan `phase` (kaki kiri/kanan berlawanan). `Beasts.GuardianScale = 1.6` (pendamping tetap 0,45 x `Sizes.scale`).
- `BeastRigMath` (murni): `pose(part, phase, amp, doze, t)` -> pivot/sudut/lengan/rot; kaki berayun di pangkal atas, sayap mengepak di sisi dekat tubuh (kiri/kanan cermin), ekor bergoyang di pangkal depan, kepala mengangguk dan **menunduk saat terlelap**; `advance` (fase per `StrideStuds` x skala), `amplitude` (kecepatan / `RunSpeed`, minimal `IdleBreath`), `groundOffset` (kaki menapak tanah).
- `BeastRig.build(visual, scale, {name, rootName, glow})` (shared): Model dari Part anchored non-kolisi; akar = "Body" (bisa dinamai `Guardian_<id>`); `applyPose` menata bagian lain dari CFrame akar. Dipakai **penjaga** (server `World.buildNest`: akar tetap `Guardian_<id>` dengan atribut `Kind/BeastId/State`, server/Nest hanya memindahkan akar; `home.y` dari `groundOffset`) dan **pendamping** (klien `CompanionController`, hanya akar yang di-lerp).
- `client/BeastAnimator`: tiap frame menghitung perpindahan akar -> fase/amplitudo, `State = "chase"` amplitudo penuh, atribut `Dozing` gundukan -> menunduk dan kaki diam; penjaga dilewati > 120 stud dari kamera, pendamping mengikuti LOD aura. Server tidak pernah memindahkan bagian selain akar, jadi penataan klien tidak dilawan replikasi.
- `Data/Props.luau` + `World.buildProp(prop, cframe, parent)`: kios bibit (meja, apron, 3 guci bertunas, atap 3 tingkat + bubungan emas), lapak jual (timbangan, tumpukan herbal, koin), tungku (kuali besi di tripod batu, bara Neon, tutup + kenop emas, mulut Neon), altar (undakan, 3 pilar marmer bertutup emas, cawan, cincin rune, permata), patung King pengganti (kultivator emas bersila dengan pedang di pangkuan). **Nama bagian utama dan atribut `Kind` tidak berubah** (`ShopKiosk`, `SellStand`, `Furnace`, `Altar`), bagian utama tetap padat; `KingPlaza` memasang patung pengganti selama alas King kosong dan menghapusnya saat avatar pemenang terpasang.
- Bagian hias Furnace/Altar lama (`FurnaceChimney`, `KioskRoof`, `StandRoof`, `Eyes`) tidak ada lagi; tidak ada kode lain yang mencarinya.

## Perbaikan setelah audit independen (M16.6)
Audit (subagen segar, cakupan commit M16.1-M16.5) menjalankan 5 gerbang (bersih) dan memberi 12 temuan; semua diverifikasi ke kode sebelum diperbaiki:
- **Tanda sudut kepala dan sayap terbalik** (`CFrame.Angles(x)` positif = mendongak; sayap berayun ke bawah): kepala kini `bob - doze * DozePitch`, sayap `side * flap`; tes menegaskan tanda (menunduk = sudut X < -0,3).
- **Tata letak bawah terlalu lebar** untuk lebar desain 900 (Harvest all di x -539, Down di +489, menyentuh kolom menu kanan): slot hotbar 46 px celah 4 (lebar 496), `SideGap` 258, Harvest all di atas Meditate, Up/Down bertumpuk di atas Fly (kanan maksimal +350, kiri -382).
- **Gerbang Secret Realm saat adegan terobosan**: teleport diam-diam dibatalkan oleh loop melayang; gerbang kini menolak `busy` (`SecretRealm.isBusy = Cultivation.isBusy` dari Main.server; toast klien).
- **Animasi jatuh saat melayang** (akar dijangkar -> Humanoid Freefall): `PlatformStand = true` selama adegan, dipulihkan bersama WalkSpeed (hanya bisa dibuktikan di Studio).
- Ujung sayap bangau yang statis (terlepas saat mengepak) digabung ke sayap (3,0 stud).
- `World.buildProp`: `Enum.Material:FromName` (indeks nama tak dikenal melempar galat, fallback lama mati).
- Hotbar: denyut emas dikembalikan ke garis tepi biasa saat `ready` berubah false tanpa perubahan tas; pencarian view tanpa `string.match` nama tiap frame.
- `BeastRig`: tabel `parts` mati dihapus. Tes baru: `pivot + arm == offset` untuk tiap peran (pose diam = offset).
- Dicatat, tidak diubah: ruas ekor naga berputar di pangkalnya masing-masing (sedikit terpisah saat bergoyang; kosmetik); `applyPose` memakai `FindFirstChild` per bagian per frame (ukur dulu di Studio).

## Kontrak
Tidak ada remote baru. Remote yang dipakai hotbar sudah ada: `UsePill(key, n)`, `EatHerb(key, n)`, `AttemptBreakthrough()`. Atribut baru: tidak ada. `Config.BreakthroughLiftStuds/Seconds` (server + tes). Nama Part yang dicari klien/harness tetap: `ShopKiosk`, `SellStand`, `Furnace`, `Altar`, `NestMound_<id>`, `Guardian_<id>`, `World/Peak`.

## Tes Lune baru (semua dibuktikan merah dengan mutasi sekali)
`NumberFormat.duration` (batas 59/60/3599/3600/86400, NaN, tak hingga); `WorldTheme.Terrain`; `HotbarMath` (urutan, batas 10, herbal hilang di tingkat 2, bibit terpilih, kunci angka, jumlah tak valid); teks tutorial langkah 5; knob melayang; pindai sumber UI (`Color3.fromRGB`, Theme, urutan menu, slot `click`); `Beasts.visual` (nama unik, warna, peran, >= 1 kaki/sayap, GuardianScale > 1); `BeastRigMath` (pivot kaki/sayap/ekor/kepala, cermin kiri/kanan, amplitudo, terlelap, fase berulang, skala, `groundOffset`); `Data/Props` (5 properti, utama pertama dan padat, nama unik, ukuran/warna/material/bentuk sah, `Props.get` galat).

## Terbukti di Studio (M16.7, 2026-12-03, satu pemain, Studio MCP `execute_luau` + `screen_capture` + `user_keyboard_input`)
Tiga cacat ditemukan pada uji pertama dan diperbaiki (commit M16.7):
- **Dunia tidak terbangun, pemain jatuh terus**: `Terrain.Decoration` tidak bisa ditulis dari Script (`lacking capability PluginOrOpenCloud`), galatnya menghentikan `World.start` setelah Baseplate dihapus. Kini `Decoration = false` disetel dari Rojo (`default.project.json`, `Workspace.Terrain.$properties`), dan `World.buildTerrain` hanya mencoba dalam `pcall` lalu memperingatkan bila nilainya masih berbeda.
- **Main.client macet**: `BeastAnimator.start` memakai `WaitForChild("World")` secara sinkron, sehingga UI (GardenUi, Hotbar) tidak pernah dibangun bila dunia terlambat/gagal. Kini pendaftaran penjaga berjalan di `task.spawn`.
- **Penjaga "lepas badan" dari kejauhan**: di luar `MaxDistance` (120 stud) bagian rig tidak ditata sama sekali, padahal server terus memindahkan akar saat patroli (kepala terukur di z +6,7 relatif akar, seharusnya -3,1). Kini rig jauh tetap diberi pose statis tiap `FarPoseInterval` (0,5 dtk) tanpa animasi; terukur pada jarak kamera 261 stud: kepala z -3,02, ekor +3,86 saat akar berpindah 5,4 stud.

Yang terbukti (satu klien, Studio, data hanya memori):
1. Dunia terbangun 1540 instance; lantai rumput rata tanpa helai, `Terrain.Decoration=false` setelah Play.
2. Petak: setelah `PlotAction(1,"moonleaf")` prompt `Growing 44s` lalu `Growing 42s` dua detik kemudian; papan `Moonleaf (Normal)\nReady in 44s`. `PlotAction` dari jauh ditolak (`too_far`), seperti dirancang.
3. Hotbar 10 slot 46 px (lebar 496) di bawah tengah; Meditate (M) dan Harvest all (R) di kirinya; Fly/Up/Down tersembunyi di tingkat 1; kolom menu kanan Bag/Quests/Store/Ranking/Realm/Season/Elder; kartu kultivasi atas tengah, toast y 112, spanduk fenomena y 206 (viewport 1615x793, tidak tumpang tindih). Kunci **2** memilih Frost Lotus dan **1** Moonleaf (label "Planting: ..."), **M** menyalakan/mematikan meditasi; slot Pil Terobosan berisi "Breakthrough Pill" di tingkat 1 dan hilang setelah dikonsumsi.
4. Terobosan lewat `AttemptBreakthrough` (jalur yang sama dengan slot pil) setelah `/ready`: 1,2 dtk kemudian `Anchored=true`, `PlatformStand=true`, akar naik 3,05 stud (y 4,20 -> 7,25), banner "... is breaking through...", pilar cahaya dan rune terlihat di tangkapan layar; 8,5 dtk kemudian `Anchored=false`, `PlatformStand=false`, y kembali 4,20, WalkSpeed 16, tingkat 1 -> 2 level 1, pil terpakai.
5. Rig: 4 `GuardianRig` (ayam 12, serigala 14, bangau 14, naga 20 bagian), akar `Guardian_<id>` anchored, titik terendah ~0,1 stud di atas tanah. Dekat kamera (21 stud) serigala berpatroli: kaki berayun 20,6 derajat per 0,8 dtk, kepala di depan (z -3,08), ekor di belakang (z +3,80). Ayam dan naga terlihat terlelap ("Zzz", kepala menunduk); bangau sayap terbentang.
6. Pendamping: `/egg spirit_wolf 4 3` -> `EggPlace(1,1)` -> `/hatchdone` -> `HatchCollect(0)` -> `SetCompanion(1)`: atribut `Companion="spirit_wolf:4:3"`, model `Companion_<userId>` 14 bagian, 3,6 stud dari pemain, toast "Your companion follows you."
7. Properti pada posisi rancangan: kios (0,2,-14), lapak (0,2,14), tungku pulau (silinder padat) dan altar (prompt "Place an egg - press E"), patung King pengganti (12 bagian) di bawah Hall of Kings; label dan prompt lama tetap bekerja.
8. Konsol: hanya pemberitahuan DataStore Studio dan `ContentId: rbxassetid://203785492 failed due to: Asset type does not match requested type` (3x). Id itu tidak ada di repo dan tidak ada di properti Texture/Image/SoundId/MeshId/TextureID mana pun di Workspace, ReplicatedStorage, ServerStorage, Lighting, SoundService, StarterGui, PlayerGui saat Play; sumbernya di luar proyek (bawaan Studio), diabaikan.

Catatan alat: `screen_capture` dengan `camera_position` memotret dari titik itu; mengubah `CameraType` lewat `execute_luau` langsung direset Studio. `require` modul klien dari `execute_luau` memberi salinan modul (state kosong), jadi keadaan harus dibaca dari UI/atribut, bukan dari modul.

## Belum terbukti (menunggu pemilik di Studio, "Test > Local Server" 2+ pemain)
1. Adegan melayang dilihat klien lain (replikasi CFrame akar yang dijangkar server); pemulihan posisi saat mati/keluar/batal.
2. Layar sentuh dan ponsel: hotbar + Meditate/Harvest/Fly muat pada skala 0,5; kolom menu kanan (7 tombol); kartu/toast/spanduk di layar pendek.
3. Denyut emas slot Pil Terobosan saat `ready` (hanya diuji lewat remote, bukan dilihat); klik tombol slot dengan mouse/sentuh.
4. Animasi "chase" (penjaga mengejar pencuri telur) dan kaki diam saat terlelap dilihat langsung; ruas ekor naga saat bergoyang.
5. Patung King pengganti hilang saat avatar pemenang terpasang (butuh King nyata).
6. Suara klik: slot kosong (senyap) sampai id diisi.
7. Kinerja: 1540 instance terukur, waktu Heartbeat belum diukur vs anggaran M11.
8. Gerbang Secret Realm menolak saat adegan terobosan (`busy`).

## Knob penyetelan
`WorldTheme.Terrain`, `HotbarMath.MaxSlots/Colors`, `CultivationHud.BottomMargin/SideGap`, `Config.BreakthroughLiftStuds/Seconds`, `UiKit.Theme/Radius/Font/StrokeTransparency`, `Beasts.GuardianScale/CompanionScale`, `BeastRigMath.StrideStuds/RunSpeed/LegSwing/WingFlap/TailWag/HeadBob/DozePitch/IdleBreath`, `BeastAnimator.MaxDistance/FarPoseInterval`, `Data/Props`.
