# Panel UI permainan

Semua UI dibangun dengan kode (`src/client/*.luau`, helper bersama `UiKit.luau`), tanpa aset gambar. Server tetap berwenang: UI hanya mengirim niat lewat remote (`src/shared/Remotes.luau`) dan menampilkan hasil.
Gambar adalah tangkapan layar asli Studio (2026-11-29, satu pemain, tingkat 4 level 3, data uji). Skala UI responsif: `UiScaleMath` (0,5-1; ponsel kecil diperkecil, layar besar tidak diperbesar) dipasang pada `GardenUi`, `CultivationHud`, `WorldEventsGui`.
Hanya satu panel kiri-tengah terbuka pada satu waktu: membuka satu menutup yang lain (Bag, Shop, Furnace, Hatchery, Quests, Store, Ranking, Realm, Season, Elder).

## HUD (selalu tampil)
![HUD di hub](../images/ui/hud_hub.jpg)
- **Kiri atas** (`GardenUi`): Spirit Stone, bibit terpilih ("Planting: ..."), tombol **Bag (B)** dan **Harvest all (R)**. Di bawahnya baris tombol panel: Quests (Q), Store (P), Elder (K, hanya admin), Ranking (L), Realm (G), Season (H); lalu pelacak tujuan tutorial (5 langkah pertama).
- **Atas tengah** (`WorldEvents`): fenomena langit aktif dengan peluang mutasi dan sisa waktu; informasi Urat Roh (titik meditasi 2,5x Qi) dan jam rotasinya.
- **Bawah tengah** (`CultivationHud`): tingkat dan level, bar Qi, jumlah Pil Terobosan, tombol **Meditate (M)** dan **Breakthrough**. Di atasnya muncul toast dan, bila meditasi hari ini sudah melewati batas, tulisan "Meditation is tiring today".
- Toast hasil aksi muncul di tengah atas (beli, tanam, panen, jual, klaim, dll.).

## Bag (B)
![Bag](../images/ui/bag.jpg)
Bibit (pilih bibit yang ditanam), herbal panen (jual 1 / jual semua / jual semuanya, harga per item), pil. Herbal bisa dimakan mentah hanya di tingkat Mortal, Pil Qi dipakai dari sini. Remote: `SellItems`, `UsePill`, `EatHerb`. Dibuka juga lewat Sell Stand di hub.

## Seed Shop (prompt "Browse" di kios hub)
![Shop](../images/ui/shop.jpg)
Stok se-server berganti tiap 5 menit (hitung mundur di subtitle), jumlah stok dan batas beli per pemain per kelangkaan ("you 0/4"), tombol Buy 1 / Max. Warna garis kiri = kelangkaan. Remote: `ShopBuy`, `GetShopStock`/`ShopStock`; pemilik game pass "Shop Foresight" melihat stok rotasi berikutnya.

## Alchemy Furnace dan Hatching Altar (prompt di pulau sendiri)
Dua panel ini dibuka lewat `ProximityPrompt` di pulau pemain; **tangkapan layar tidak diambil** karena prompt tidak bisa dipicu dari MCP Studio (hold 0 detik), bukan karena belum ada.
- **Furnace** (`FurnaceUi`): slot tungku (1, 2 mulai tingkat 4) dengan hitung mundur, seduh Pil Qi dari herbal di tas, seduh Pil Terobosan (3 herbal sekelangkaan, resep per tingkat), ambil hasil. Remote: `FurnaceBrew`, `FurnaceCollect`.
- **Hatchery** (`HatchUi`): slot altar (1, 3 mulai tingkat 4), telur di tas (maks 12), binatang (maks 12) dan Qi/detik tiap binatang (total dibatasi 120% laju target tingkat). Remote: `EggPlace`, `HatchCollect`.

## Quests (Q)
![Quests](../images/ui/quests.jpg)
Subtitle: login beruntun, hadiah besok, dan **Offline bank** (jam jatah Qi offline yang tersedia). Misi harian (reset 00:00 UTC) dan mingguan (reset Senin) dengan progres, hadiah Stone/bibit/Qi, tombol Claim bila selesai. Remote: `ClaimMission`.

## Store (P) dan pemilihan aura/gelar
![Store atas](../images/ui/store_top.jpg)
Bagian atas: produk Robux per kelompok (Speed up, Boosts and talismans, Permanent passes, ...). Di Studio pembelian disimulasikan; di server nyata tombol "Soon" sampai `robloxId` diisi. Tidak ada produk yang menjual tingkat kultivasi.

![Store kosmetik](../images/ui/store_cosmetics.jpg)
Bagian **Cosmetics (style only)**: lima warna aura dan empat gelar. Yang dimiliki menampilkan **Equip / Unequip** ("Equipped" untuk yang dipakai); kosmetik hadiah realm/Season muncul di sini setelah dimiliki. Hasilnya terlihat langsung pada aura dan gelar di atas kepala. Remote: `PromptPurchase`, `EquipCosmetic`.

## Ranking (L)
![Ranking](../images/ui/ranking.jpg)
Cultivation King: King sekarang, posisi sendiri, 10 besar bulan ini (nama dan Qi aktivitas), Hall of Kings, hitung mundur penutupan bulan. Gambar memakai skor palsu (`/kingfake`) dan "Test mode" karena penyimpanan di Studio hanya memori; admin terdaftar tidak ikut (tulisan "Elders do not compete in the ranking"). Remote: `GetKingBoard`. Papan fisik dan patung ada di hub (`KingPlaza`).

## Secret Realm (G)
![Realm](../images/ui/realm.jpg)
Realm aktif, sisa waktu, syarat tingkat, batas token harian, jumlah Realm Token, hadiah yang bisa ditukar (tombol Exchange aktif bila token cukup), masa klaim. Gerbang fisik di hub utara. Remote: `RealmAction("exchange")`, `GetRealm`.

## Season Pass (H)
![Season](../images/ui/season.jpg)
Tingkat dan poin, jalur gratis dan premium per tingkat dengan tombol Claim (Locked bila belum tercapai atau tanpa pass). Premium memakai game pass `SeasonPremium`. Remote: `SeasonClaim`, `GetSeason`.

## Elder (K, hanya admin)
![Elder](../images/ui/elder.jpg)
Pilih pemain sasaran, beri Qi/Stone/bibit/telur, kick, panggil fenomena, isi ulang sarang/toko, pengumuman (disaring TextService), konfirmasi/diskualifikasi pemenang King. Server memeriksa admin pada setiap aksi (`Admin.isAdmin`, `ServerConfig.AdminUserIds`). Remote: `ElderAction`.

## Catatan teknis dan batas
- Layar kecil: skala 0,5-1; ponsel portrait sempit (< 450 px) dikunci 0,5 sehingga teks kecil. Belum dinilai di perangkat nyata.
- Kunci papan ketik hanya pintasan; semua panel punya tombol di layar. Aksi dunia (tanam, ambil telur, tungku, altar, kios) memakai `ProximityPrompt` (sentuh otomatis).
- Bug ditemukan saat mengambil gambar: panel Elder tetap terbuka bila Shop/Furnace/Hatchery/Quests/Store dibuka lewat prompt atau tombol; diperbaiki (daftar panel yang ditutup kini memuat "Elder").
