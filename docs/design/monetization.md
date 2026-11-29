# Monetisasi Robux (M8): ringkasan desain

**Status** (diperbarui 2026-11-29): kode selesai, diuji di Studio lewat jalur SIMULASI (tanpa Robux sungguhan) dan diaudit independen. Season Pass (game pass `SeasonPremium`) dikerjakan di M12 (`season-pass.md`). Struktur: Status, Prinsip, Aturan, Kontrak (remote), Terbukti di Studio, Belum terbukti, Perbaikan setelah audit, Keputusan pemilik.

**Prinsip**: Robux membeli **waktu dan gaya, tidak pernah tingkat kultivasi**. Tes Lune memeriksa `description` dan `key` setiap produk terhadap kata "tier".

## Aturan

### Arsitektur
- `Data/Products.luau`: daftar produk (id Roblox, 0 = belum dibuat; 32 produk: developer product, 9 game pass, kosmetik). `Data/Monetization.luau`: parameter EFEK (durasi, pengali, paket Stone, `PaidRandom`, `Deferred` kini kosong). Harga Robux ditetapkan di Dashboard, bukan di kode.
- `shared/ProductMath.luau` (murni, teruji): keadaan (`receipts`, `passes`, `boosts`, `talismans`, `credits`, `cosmetics`), pengali (Qi, timer, hoki, lari, batas offline), `canGrant`/`grant`, `recordReceipt` (anti pembelian ganda, 200 terakhir).
- `server/Monetization.luau`: `ProcessReceipt`, game pass, kebijakan, simulasi Studio. Efek global (restock toko, isi ulang sarang, panggil fenomena) ditangani di sini.
- Keadaan tersimpan di profil (`data.monetization`), disanitasi saat dimuat (waktu boost dijepit maks 30 hari, kunci pass hanya yang sah; kepemilikan kosmetik sah tetap disimpan walau id kelak dihapus dari katalog).

### Alur pembelian produk
`StoreUi` -> `PromptPurchase(key, param)` (laju dibatasi) -> server memeriksa: bentuk, produk ada, kebijakan (acak-berbayar), **masih bermakna** (`canGrant`: mis. FinishTimer butuh timer berjalan) -> simpan `pending` (param per produk, kedaluwarsa 120 dtk) -> `PromptProductPurchase`. `ProcessReceipt`: pemain/data siap (menunggu maks 30 dtk)? produk dikenal? **duplikat -> PurchaseGranted**; baru -> beri efek, catat tanda terima **tanpa yield di antaranya**, simpan data (`PlayerData.saveNow`), lalu `PurchaseGranted`. Bila efek sudah tidak bermakna saat receipt diproses, pembelian dijadikan **kredit** (`monetization.credits`) dan `PurchaseGranted` dikembalikan; kredit dipakai gratis lewat tombol yang sama ("Use credit"). Gagal memberi/belum simpan -> `NotProcessedYet`.
Studio + `robloxId = 0` -> **produk** disimulasikan lewat jalur yang sama; **game pass** simulasi langsung `setPass` tanpa `ProcessReceipt`; produksi + id 0 -> `not_available` (dan pass simulasi yang bocor ke profil dicabut saat masuk di server nyata, M13).

### Kontrak (remote)
`PromptPurchase(key, param?)`, `EquipCosmetic(kind, id?)` (klien -> server); hasil lewat `ActionResult` (`purchase`, `equip`, ...); atribut Player `AuraTint` dan `Title` untuk kosmetik; `ProcessReceipt` dan `PromptGamePassPurchaseFinished` ditangani server.

### Produk
| Produk | Efek |
|---|---|
| FinishTimer / FinishAllTimers | selesaikan satu (pilihan pemain, atau yang terlama) / semua timer tanam, tungku, tetas |
| RestockShop / RefillNest | stok toko / sarang se-server (diumumkan dengan nama pembeli); **tunduk kebijakan acak-berbayar** |
| CallPhenomenon | panggil fenomena bermutasi pilihan se-server (jeda 5 menit) |
| BreakthroughRetry / AntiFailTalisman | hapus jeda gagal / terobosan gagal tanpa biaya (pil kembali, tanpa jeda) |
| ProtectTalisman | sekali tertangkap penjaga tanpa kehilangan telur (penjaga tidak bisa menangkap 5 dtk) |
| DoubleQi / LuckPotion / RunPotion | 2x Qi (sumber bermain) 15 mnt / ukuran+mutasi lebih baik 15 mnt / lari x1,25 10 mnt; durasi **menumpuk** |
| StonePack Small/Medium/Large | +1.000 / +6.000 / +20.000 Spirit Stone |
| ExtraSlots | petak, tungku, altar seolah tingkat 4 (tidak membuka tungku sebelum tingkat 2) |
| FasterTimers | timer yang BARU dimulai 25% lebih cepat (tanam, seduh Pil Qi, tetas) |
| SeeNextStock | pratinjau stok rotasi berikutnya (server menolak bila tidak punya pass) |
| CarryTwo | bawa 2 telur sekaligus |
| RunBoost | lari +20% (menumpuk dengan ramuan) |
| AutoMeditate | bermeditasi otomatis bila diam 3 dtk |
| LongOffline | kapasitas jatah Qi offline 16 jam (tetap tunduk batas 35% total Qi tingkat) |
| LuckBoost | +10% bobot ukuran besar |
| SeasonPremium | jalur premium Season Pass (M12); tidak menjual progres atau tingkat |
| Kosmetik (5 aura: Gold, Crimson, Jade, Azure, Violet; 4 gelar: Seeker, Herbalist, Beast Tamer, Sword Saint) | gaya saja; kepemilikan permanen, pilih/lepas lewat `EquipCosmetic` |

### Kebijakan acak-berbayar
`Monetization.PaidRandom` menandai 7 kunci: paket Stone (3), LuckPotion, LuckBoost, RestockShop, RefillNest. Pemain yang `ArePaidRandomItemsRestricted` (atau yang statusnya tak terbaca di luar Studio: default **dibatasi**) tidak bisa membeli dan tidak melihatnya; efek hoki/mutasi juga tidak berlaku bagi mereka (`server/Policy.luau`). `StoreUi` menampilkan peluang ukuran benih dari daftar yang SAMA dengan undian (`GardenMath.sizeOddsPercent`), termasuk saat hoki aktif.

## Terbukti di Studio (simulasi, 2026-11-29)
Semua jalur produk (dengan penolakan `no_timer`, `no_cooldown`, `bad_request`, `cooldown`, `bad_param`, `already_owned`); **replay tanda terima yang sama -> `duplicate`, boost tidak bertambah**; paket Stone +1.000; restock/isi ulang/panggil fenomena dengan pengumuman; jimat tercatat; 8 game pass (saat itu) aktif: petak 5 terbuka di tingkat 1, altar 2 slot, WalkSpeed 24 (16x1,25x1,2), tanam lebih cepat (angka saat uji: 32 vs 40 dtk), bawa 2 telur dan antar keduanya, jimat menyelamatkan dari tangkapan, auto-meditasi, pratinjau stok hanya untuk pemilik pass. M12: `SeasonPremium` simulasi, klaim premium hanya dengan pass.

## Belum terbukti
**Pembelian Robux sungguhan sama sekali**: `ProcessReceipt` dengan Roblox, `PromptProductPurchase`, `UserOwnsGamePassAsync`, `PolicyService` nyata ditulis menurut dokumentasi; semua `robloxId` 0 sampai Anda membuat produk di Creator Dashboard dan mempublikasikan place. Selain itu: perilaku retry `ProcessReceipt` Roblox tidak diverifikasi; efek global bisa terulang bila simpan gagal lalu receipt diulang di server lain; peluang mutasi ramuan hoki tidak ditampilkan di panel peluang; tidak ada tes perilaku untuk server `Monetization.luau` (hanya logika murni `ProductMath` dan sanitasi); simulasi Studio menyimpan ke DataStore yang sama bila Studio punya akses API (pakai place uji terpisah). Kepemilikan pass diperiksa saat masuk dan saat pembelian selesai, bukan terus-menerus. `FasterTimers` hanya untuk timer yang dimulai setelahnya; Pil Terobosan (resep tetap) belum dipercepat. Harga Robux, paket Stone, dan durasi boost adalah angka awal. RunBoost + RunPotion (24) membuat pemain lebih cepat dari penjaga sarang (20).

## Perbaikan setelah audit
- **Simpan sebelum PurchaseGranted**: `PlayerData.saveNow` menunggu simpanan yang sedang berjalan lalu menyimpan ulang.
- **Pembelian tidak pernah macet atau hilang**: efek yang tidak lagi bermakna -> kredit (lihat alur), bukan `NotProcessedYet` berulang; `canGrant` dan cooldown fenomena diperiksa sebelum prompt (jangan membayar untuk yang pasti ditolak). Pilihan target disimpan per produk; hanya slot terlihat yang bisa dipilih untuk FinishTimer; `onReceipt` menunggu data dimuat.
- **Kebijakan ditegakkan pada EFEK** (`Policy.luau`); RestockShop dan RefillNest ikut ditandai; pembelian game pass diverifikasi ulang lewat `UserOwnsGamePassAsync`.
- Terobosan ditolak saat pingsan; auto-meditasi bisa dimatikan pemain dan tidak menghasilkan Qi/replikasi saat Qi penuh; bonus saksi tidak digandakan.
- Toko: sisa waktu boost diperbarui tiap detik, status tombol mengikuti keadaan, atribut kebijakan yang belum diketahui dianggap dibatasi, panel tidak bertumpuk, deskripsi Fortune diperjelas.
- M13: pass simulasi dengan `robloxId` 0 dicabut dari profil di server sungguhan.

## Keputusan pemilik
Cakupan = semua produk, bertahap (Season Pass ikut di M12); acak-berbayar = peluang ditampilkan + gating `PolicyService`; pengujian = mode simulasi Studio + uji Lune.
