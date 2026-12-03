# Panel UI permainan

Semua UI dibangun dengan kode (`src/client/*.luau`, helper bersama `UiKit.luau`), tanpa aset gambar. Server tetap berwenang: UI hanya mengirim niat lewat remote (`src/shared/Remotes.luau`) dan menampilkan hasil.
Gambar adalah tangkapan layar asli Studio (2026-11-29, satu pemain, tingkat 4 level 3, data uji). **Kedaluwarsa sejak M16 (2026-12-02)**: tata letak dan palet berubah (lihat "Tata letak M16" di bawah dan `m16-review-followup.md`); pengambilan ulang menunggu pemilik di Studio.

## Tata letak M16 (tangkapan layar Studio MCP 2026-12-03 di `../images/m16/`: `hud_hub.jpg`, `breakthrough_levitate.jpg`, `plot_ready_in.jpg`, `companion_altar.jpg`, `guardian_crane.jpg`, `guardian_dragon_doze.jpg`, `king_placeholder.jpg`; satu pemain, data uji)
- `UiKit.Theme` satu palet gelap kaca untuk semua panel; tes Lune menolak `Color3.fromRGB(angka)` di modul UI selain `UiKit.luau`.
- **Kiri atas**: kartu chip Spirit Stone (◆) + petunjuk bibit, pelacak tutorial sebagai kartu di bawahnya.
- **Kanan tengah**: kolom tombol menu (`UiKit.menuButton`, urutan tetap): Bag (B), Quests (Q), Store (P), Ranking (L), Realm (G), Season (H), Elder (K, hanya admin, tanpa menyisakan celah).
- **Atas tengah**: kartu kultivasi (tingkat, bar Qi, bonus), di bawahnya toast (y 112), lalu spanduk fenomena (y 206).
- **Bawah tengah**: hotbar 10 slot (1-9, 0); kiri hotbar Meditate (M) dan Harvest all (R); kanan hotbar Fly, lalu Up dan Down bertumpuk di atasnya (tingkat >= 6; satu kolom agar muat di lebar desain 900). Slot 46 px, celah 4. Skala UI responsif: `UiScaleMath` (0,5-1; ponsel kecil diperkecil, layar besar tidak diperbesar) dipasang pada `GardenUi`, `CultivationHud`, `WorldEventsGui`, `HotbarGui`, `ToastGui`, dan gui terbang (`FlightController`).
Hanya satu panel kiri-tengah terbuka pada satu waktu: membuka satu menutup yang lain (Bag, Shop, Furnace, Hatchery, Quests, Store, Ranking, Realm, Season, Elder). Sejak M15 semua panel lewat `UiKit.show/toggle` (tween muncul) dan **Escape / tombol B gamepad / menu Roblox menutup semua**; toast digabung dalam satu antrean (`Toast.luau`, maks 3, duplikat digabung "xN").

## HUD (selalu tampil)
![HUD di hub](../images/ui/hud_hub.jpg)
- **Kiri atas** (`GardenUi`): Spirit Stone, bibit terpilih ("Planting: ..."), tombol **Bag (B)** dan **Harvest all (R)**. Di bawahnya baris tombol panel: Quests (Q), Store (P), Elder (K, hanya admin), Ranking (L), Realm (G), Season (H); lalu pelacak tujuan tutorial (5 langkah pertama).
- **Atas tengah** (`WorldEvents`): spanduk fenomena langit aktif dengan peluang mutasi dan sisa waktu (hanya untuk fenomena yang bermutasi). Info **Urat Roh** (titik meditasi 2,5x Qi, kursi terisi, sisa waktu) bukan di HUD: papan melayang 7 stud di atas titik Urat di hub (terlihat sampai 140 stud).
- **Bawah tengah** (`CultivationHud`): tingkat dan level, bar Qi (tween 0,3 dtk, M15), jumlah Pil Terobosan, tombol **Meditate (M)** dan **Breakthrough**. Di atasnya muncul toast dan, bila meditasi hari ini sudah melewati batas, tulisan "Meditation is tiring today"; M15 menambah baris bonus ("Resonance with N cultivators: x1.15 Qi", "Mountain Peak: x1.5 Qi") dari atribut `Resonating`/`OnPeak`, dan teks "+N Qi" melayang (`Juice`).
- **Kanan bawah** (`FlightController`, M15): tombol **Fly (F)** hanya bila tingkat >= 6; saat terbang berubah "Land (F)" dan di layar sentuh muncul Up/Down.
- Toast hasil aksi muncul di tengah atas (beli, tanam, panen, jual, klaim, dll.).
- **Hatchery** (M15): tiap binatang punya tombol **Companion** / **Active** (`SetCompanion`).

## Bag (B)
![Bag](../images/ui/bag.jpg)
Bibit (pilih bibit yang ditanam), herbal panen (tombol Eat / Eat all di Mortal) (jual 1 / jual semua / jual semuanya, harga per item), pil. Herbal bisa dimakan mentah hanya di tingkat Mortal, Pil Qi dipakai dari sini. Remote: `SellItems`, `UsePill`, `EatHerb`. Dibuka juga lewat Sell Stand di hub.

## Seed Shop (prompt "Browse" di kios hub)
![Shop](../images/ui/shop.jpg)
Stok se-server berganti tiap 5 menit (hitung mundur di subtitle), jumlah stok dan batas beli per pemain per kelangkaan ("you 0/4"), tombol Buy 1 / Max. Warna garis kiri = kelangkaan. Remote: `ShopBuy`, `GetShopStock`/`ShopStock`; pemilik game pass "Shop Foresight" melihat stok rotasi berikutnya.

## Alchemy Furnace dan Hatching Altar (prompt di pulau sendiri)
Dua panel ini dibuka lewat `ProximityPrompt` di pulau pemain; **tangkapan layar tidak diambil** karena prompt tidak bisa dipicu dari MCP Studio (hold 0 detik), bukan karena belum ada.
- **Furnace** (`FurnaceUi`): slot tungku (tungku terbuka di tingkat 2; slot ke-2 mulai tingkat 4 atau dengan pass Extra Slots) dengan hitung mundur, seduh Pil Qi dari herbal di tas, seduh Pil Terobosan (3 herbal sekelangkaan, resep per tingkat), ambil hasil. Remote: `FurnaceBrew`, `FurnaceCollect`.
- **Hatchery** (`HatchUi`): slot altar (1; 2 mulai tingkat 4 atau dengan pass Extra Slots), telur di tas (maks 12), binatang (maks 12) dan Qi/detik tiap binatang (total dibatasi 120% laju target tingkat). Remote: `EggPlace`, `HatchCollect`.

## Quests (Q)
![Quests](../images/ui/quests.jpg)
Subtitle: login beruntun, hadiah besok, dan **Offline bank** (jam jatah Qi offline yang tersedia). Misi harian (reset 00:00 UTC) dan mingguan (reset Senin) dengan progres, hadiah Stone/bibit/Qi, tombol Claim bila selesai. Remote: `ClaimMission`.

## Store (P) dan pemilihan aura/gelar
![Store atas](../images/ui/store_top.jpg)
Bagian atas: produk Robux per kelompok (Speed up, Boosts and talismans, Permanent passes, ...). Di Studio pembelian disimulasikan; di server nyata tombol "Soon" sampai `robloxId` diisi. Tidak ada produk yang menjual tingkat kultivasi.

![Store kosmetik](../images/ui/store_cosmetics.jpg)
Bagian **Cosmetics (style only)**: lima warna aura dan empat gelar yang dijual; kosmetik hadiah (frost, ember, moonstone, frost_wanderer, season_vanguard) baru muncul setelah dimiliki. Yang dimiliki menampilkan **Equip / Unequip** ("Equipped" untuk yang dipakai); kosmetik hadiah realm/Season muncul di sini setelah dimiliki. Hasilnya terlihat langsung pada aura dan gelar di atas kepala. Remote: `PromptPurchase`, `EquipCosmetic`.

## Ranking (L)
![Ranking](../images/ui/ranking.jpg)
Cultivation King: King sekarang, posisi sendiri, 10 besar bulan ini (nama dan Qi aktivitas), Hall of Kings, hitung mundur penutupan bulan. Gambar memakai skor palsu (`/kingfake`) dan "Test mode" karena penyimpanan di Studio hanya memori; admin terdaftar tidak ikut (tulisan "Elders do not compete in the ranking"). Remote: `GetKingBoard`. Papan fisik dan patung ada di hub (`KingPlaza`).

## Secret Realm (G)
![Realm](../images/ui/realm.jpg)
Realm aktif, sisa waktu, syarat tingkat, batas token harian, jumlah Realm Token, hadiah yang bisa ditukar (tombol Exchange aktif bila token cukup), masa klaim. Gerbang fisik di hub utara. Remote: `RealmAction("exchange")`, `GetRealm`.

## Training (T) dan Album (J)
Tanpa tangkapan layar baru. **Training**: waktu terbaik, peringkat Agility 1-5 dan Stone per peringkat (lihat `training-track.md`). **Album**: bagian Senior Blessing (Merit, hadiah), tiga tab (Herbs, Beasts, Cosmetics) dengan hitungan penemuan, tonggak dengan tombol Claim (aktif bila tercapai) dan daftar entri `[x]`/`[ ]` (lihat `album.md`).

## Season Pass (H)
![Season](../images/ui/season.jpg)
Tingkat dan poin, jalur gratis dan premium per tingkat dengan tombol Claim (Locked bila belum tercapai atau tanpa pass). Premium memakai game pass `SeasonPremium`. Remote: `SeasonClaim`, `GetSeason`.

## Elder (K, hanya admin)
![Elder](../images/ui/elder.jpg)
Pilih pemain sasaran, beri Qi/Stone/bibit/telur, kick, panggil fenomena, isi ulang sarang/toko, pengumuman (disaring TextService), konfirmasi/diskualifikasi pemenang King. Server memeriksa admin pada setiap aksi (`Admin.isAdmin`, `ServerConfig.AdminUserIds`). Remote: `ElderAction`.

## Kontrak ringkas (remote per panel)
Bag: `SellItems`, `UsePill`, `EatHerb`; Shop: `ShopBuy`, `GetShopStock`/`ShopStock`; Furnace: `FurnaceBrew`, `FurnaceCollect`; Hatchery: `EggPlace`, `HatchCollect`, `SetCompanion`; HUD: `SetMeditating`, `AttemptBreakthrough`, `SetFlying`; Quests: `ClaimMission`; Store: `PromptPurchase`, `EquipCosmetic`; Ranking: `GetKingBoard`; Realm: `RealmAction`, `GetRealm`; Season: `SeasonClaim`, `GetSeason`; Elder: `ElderAction`. Aturan tiap sistem ada di dokumen desainnya.

## Belum terbukti
Tampilan di ponsel nyata dan skala UI pada layar kecil sungguhan (hanya disimulasikan 0,55 di Studio); panel Furnace dan Hatchery tidak ditangkap (prompt tidak bisa dipicu dari MCP).

## Perbaikan setelah audit dan catatan teknis
- Layar kecil: skala 0,5-1; ponsel portrait sempit (< 450 px) dikunci 0,5 sehingga teks kecil. Belum dinilai di perangkat nyata.
- Kunci papan ketik hanya pintasan; semua panel punya tombol di layar. Aksi dunia (tanam, ambil telur, tungku, altar, kios) memakai `ProximityPrompt` (sentuh otomatis).
- Bug ditemukan saat mengambil gambar: panel Elder tetap terbuka bila Shop/Furnace/Hatchery/Quests/Store dibuka lewat prompt atau tombol; diperbaiki (daftar panel yang ditutup kini memuat "Elder").
