# Monetisasi Robux (M8): ringkasan desain

Status (2026-11-29): kode selesai, **diuji di Studio lewat jalur SIMULASI** (tanpa Robux sungguhan), dan **diaudit independen** (temuan penting diperbaiki; lihat "Diperbaiki setelah audit").
**Belum terbukti sama sekali: pembelian Robux sungguhan** (`ProcessReceipt` dengan Roblox, `PromptProductPurchase`,
`UserOwnsGamePassAsync`, `PolicyService` nyata). Semua `robloxId` masih 0 sampai Anda membuat produk di Creator Dashboard dan
mempublikasikan place. Keputusan pemilik: cakupan = semua produk kecuali Season Pass (ditunda ke M12), bertahap; acak-berbayar =
peluang ditampilkan + gating `PolicyService`; pengujian = mode simulasi Studio + uji Lune.

**Prinsip**: Robux membeli **waktu dan gaya, tidak pernah tingkat kultivasi**. Tes Lune menjaga tidak ada produk yang menyebut tier.

## Arsitektur
- `Data/Products.luau`: daftar produk (id Roblox, 0 = belum dibuat). `Data/Monetization.luau`: parameter EFEK (durasi, pengali, paket Stone).
  Harga Robux ditetapkan di Dashboard, bukan di kode.
- `shared/ProductMath.luau` (murni, teruji): keadaan (`receipts`, `passes`, `boosts`, `talismans`), pengali (Qi, timer, hoki, lari,
  batas offline), `canGrant`/`grant` untuk produk yang hanya mengubah data, `recordReceipt` (anti pembelian ganda, 200 terakhir).
- `server/Monetization.luau`: `ProcessReceipt`, game pass, kebijakan, simulasi Studio. Efek global (restock toko, isi ulang sarang,
  panggil fenomena) ditangani di sini karena menyentuh sistem server lain.
- Keadaan tersimpan di profil (`data.monetization`), disanitasi saat dimuat (waktu boost dijepit maks 30 hari, kunci pass hanya yang sah).

## Alur pembelian produk
`StoreUi` -> `PromptPurchase(key, param)` (laju dibatasi) -> server memeriksa: bentuk, produk ada, bukan produk tertunda, kebijakan
(acak-berbayar), **masih bermakna** (`canGrant`: mis. FinishTimer butuh timer berjalan) -> simpan `pending` (param, kedaluwarsa 120 dtk) ->
`PromptProductPurchase`. `ProcessReceipt`: pemain/data siap? produk dikenal? **duplikat -> PurchaseGranted**; baru -> beri efek, catat
tanda terima **tanpa yield di antaranya**, simpan data (`PlayerData.saveNow`), lalu `PurchaseGranted`. Gagal memberi / belum simpan ->
`NotProcessedYet` (Roblox mengulang; tanda terima yang sudah tercatat membuat ulangan menjadi duplikat = granted).
Studio + `robloxId = 0` -> pembelian SIMULASI lewat jalur yang sama; **produksi + id 0 -> `not_available`**.

## Produk
| Produk | Efek |
|---|---|
| FinishTimer / FinishAllTimers | selesaikan satu (pilihan pemain, atau yang terlama) / semua timer tanam, tungku, tetas |
| RestockShop / RefillNest | stok toko / sarang se-server (diumumkan dengan nama pembeli); **tunduk kebijakan acak-berbayar** (hasilnya diundi) |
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
| LongOffline | batas Qi offline 16 jam (tetap tunduk batas 25% total Qi tingkat) |
| LuckBoost | +10% bobot ukuran besar |
| SeasonPremium | **ditunda** (M12) |

## Kebijakan acak-berbayar
Paket Stone, LuckPotion, dan LuckBoost ditandai (`Monetization.PaidRandom`). Pemain yang `ArePaidRandomItemsRestricted` (atau yang
statusnya tak terbaca di luar Studio: default **dibatasi**) tidak bisa membeli dan tidak melihatnya. `StoreUi` menampilkan peluang ukuran
benih dari daftar yang SAMA dengan undian (`GardenMath.sizeOddsPercent`), termasuk saat hoki aktif.

## Terbukti di Studio (simulasi, 2026-11-29)
Semua jalur produk (dengan penolakan `no_timer`, `no_cooldown`, `bad_request`, `deferred`, `cooldown`, `bad_param`, `already_owned`);
**replay tanda terima yang sama -> `duplicate`, boost tidak bertambah**; paket Stone +1.000; restock/isi ulang/panggil fenomena dengan
pengumuman; jimat tercatat; 8 game pass aktif: petak 5 terbuka di tingkat 1, altar 2 slot, WalkSpeed 24 (16x1,25x1,2), tanam 32 dtk vs 40 dtk,
bawa 2 telur dan antar keduanya, jimat pelindung menyelamatkan dari tangkapan, auto-meditasi, pratinjau stok hanya untuk pemilik pass.

## Diperbaiki setelah audit
- **Simpan sebelum PurchaseGranted**: `PlayerData.saveNow` kini menunggu simpanan yang sedang berjalan lalu menyimpan ulang (sebelumnya bisa
  mengembalikan true tanpa menyimpan pembelian terbaru).
- **Pembelian tidak pernah macet atau hilang**: bila efek sudah tidak bermakna saat tanda terima diproses (timer selesai alami, jeda terobosan habis,
  parameter fenomena hilang/kedaluwarsa, jeda fenomena, fenomena sama sedang aktif), pembelian dijadikan **kredit** (`monetization.credits`) dan
  `PurchaseGranted` dikembalikan. Kredit dipakai **gratis** lewat tombol yang sama ("Use credit") saat efeknya bermakna.
- Pilihan target disimpan **per produk** (membeli produk lain tidak menimpa/menghapusnya). Cooldown/aktif fenomena diperiksa **sebelum** prompt
  (jangan membayar untuk sesuatu yang pasti ditolak). Hanya slot yang terlihat (terbuka) yang bisa dipilih untuk FinishTimer.
- `onReceipt` menunggu data pemain dimuat (maks 30 dtk) alih-alih langsung `NotProcessedYet`.
- **Kebijakan ditegakkan pada EFEK** (`server/Policy.luau`): pemain yang dibatasi tidak mendapat bonus hoki/mutasi dari ramuan atau pass walau
  memilikinya. RestockShop dan RefillNest ikut ditandai acak-berbayar. Pembelian game pass diverifikasi ulang lewat `UserOwnsGamePassAsync`.
- Terobosan ditolak saat pingsan (WalkSpeed tidak macet di 0); auto-meditasi bisa dimatikan pemain (aktif lagi setelah bergerak) dan tidak
  menghasilkan Qi/misi/replikasi saat Qi penuh; bonus saksi tidak digandakan.
- Toko: teks sisa waktu boost diperbarui tiap detik, status tombol mengikuti keadaan, atribut kebijakan yang belum diketahui dianggap dibatasi (sama
  seperti server), panel tidak lagi bertumpuk dengan Furnace/Altar/Quests; deskripsi Fortune diperjelas.

## Tidak diubah (dicatat)
- Simulasi Studio menyimpan ke DataStore yang sama bila Studio punya akses API (pemain uji bisa membawa paket simulasi): pakai place uji terpisah.
- Perilaku retry `ProcessReceipt` Roblox (cadence/batas) tidak diverifikasi; efek global (restock/isi ulang/panggil) bisa terulang bila simpan gagal lalu
  receipt diulang di server lain; peluang mutasi ramuan hoki tidak ditampilkan di panel peluang; tak ada tes Lune untuk server `Monetization.luau`.
- Dengan RunBoost + RunPotion (24) pemain lebih cepat dari penjaga (20): catatan balans M11.

## Keterbatasan yang diketahui
- Tidak ada pembelian Robux sungguhan yang diuji (lihat atas). ProcessReceipt, `PromptGamePassPurchaseFinished`, dan `PolicyService` hanya
  ditulis menurut dokumentasi.
- Bila efek tidak lagi bermakna saat receipt diproses (mis. timer selesai sebelum receipt), produk tetap `NotProcessedYet` dan Roblox mengulang;
  `canGrant` sebelum prompt mengurangi risiko ini tetapi tidak menghapusnya.
- Harga Robux, jumlah paket Stone, dan durasi boost adalah angka awal (M11). Kepemilikan pass diperiksa saat masuk dan saat pembelian selesai,
  bukan terus-menerus.
- Pass `FasterTimers` hanya berlaku untuk timer yang dimulai setelahnya; Pil Terobosan (resep tetap) belum dipercepat.
