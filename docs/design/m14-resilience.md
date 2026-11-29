# M14: ketahanan teknis (uji 2 pemain dan audit lintas sistem)

**Status** (2026-11-29): selesai sebagian. Keputusan pemilik: fokus M14 = ketahanan teknis. Dikerjakan: uji 2 pemain di Studio (harness `tools/studio/`), audit independen anti-eksploit lintas sistem, perbaikan temuan. **Tidak dikerjakan**: tes server berbasis layanan palsu di Lune (kode server memanggil `game:GetService` di mana-mana; harness Studio dipakai sebagai gantinya) dan uji beban 8 pemain dengan realm aktif (menunggu Studio bebas, lihat "Belum terbukti").

## Uji 2 pemain (`StudioTestService:ExecuteMultiplayerTestAsync(2)`, kode produksi, 6 putaran)
Harness server+klien sementara memanggil `PlayerData`, `SpiritVein`, `SecretRealm`, `King` pada server uji yang sama dengan game; sudah dihapus dari place (hierarki Edit diperiksa bersih). Hasil tiap skenario:
| Skenario | Hasil |
|---|---|
| **Urat Roh**: dua pemain bermeditasi di titik | `Occupied = 2`, pengali kedua pemain 2,5; laju Qi 1,389/dtk = tepat 2,5x laju dasar 0,556 (tingkat 3). Di luar titik: laju 0,556/dtk, pengali 1. Lulus di 4 dari 6 putaran. **2 putaran gagal (Occupied = 0, pengali 1, laju dasar)**: penyebab belum dipastikan (harness mengunci jendela rotasi titik; dugaan: meditasi belum aktif/posisi saat pengukuran), tidak ada kematian atau galat; perlu diulang dengan `veinInfo` (sudah ditambahkan ke harness) |
| **Telur**: dua pemain mengambil dari sarang yang sama (4 telur) | keduanya membawa 1 telur bersamaan, sarang tersisa 2; penjaga menangkap keduanya, telur kembali: sarang + dibawa = 4 (kekekalan terbukti) |
| **Secret Realm**: dua pemain, simpul yang sama | token independen per pemain (Rime Blossom 1 + Ice Orchid 2 = 3 tiap pemain); percobaan langsung ulang ditolak `cooling_down` untuk masing-masing; simpul pusat berebut: pemain yang tiba lebih dulu dari Frost Warden mendapat 6 token + herbal, yang lain tertangkap (`realm_caught`) atau tidak sempat (perilaku desain) |
| **King**: dua pemain dengan skor dari meditasi | kedua klien menerima papan berisi kedua pemain, urutan menurun menurut Qi |
| Kematian/jatuh | 0 kematian di semua putaran |
Catatan harness: klien yang memindahkan karakter sering ditimpa teleport server (gerbang realm) sehingga prompt di luar jangkauan klien diam-diam tidak terpicu; harness kini mengulang pindah sampai dekat (`goNear`). Itu kekhasan uji, bukan galat game.

## Audit independen lintas sistem (read-only): temuan dan status
| Temuan | Status |
|---|---|
| A1 perintah debug entitlement (`/pass`, `/receipt`, `/buy`, `/buyagain`) terjangkau admin terdaftar di produksi | **diperbaiki**: hanya Studio (perintah progres lain tetap untuk admin; Panel Elder tetap jalur produksi) |
| A2 telur bisa dicuri dengan teleport klien ke pulau sendiri (tidak ada validasi kecepatan) | **diperbaiki**: jarak dari titik ambil <= max(WalkSpeed,16) x 1,6 x waktu + 12 stud, kalau tidak telur kembali ke sarang (`teleport`); terbukti di Studio. Pola yang sama di rebutan Urat Roh dan panen realm dinilai MINOR (jeda/batas harian) dan belum dikerjakan |
| B2 `King.tick` bersamaan (tiap pemain masuk memicu) | diperbaiki (penjaga `ticking`, pcall) |
| B3 `King.start` menahan `Main` sampai ~9 dtk | diperbaiki (`task.spawn`) |
| B4 `prepare()` tidak dibungkus pcall (thread muat mati) | diperbaiki: galat -> diperlakukan sebagai gagal muat |
| B6 Studio (API aktif) memakai DataStore produksi | diperbaiki: store `Studio_PlayerData_v1` |
| Field inti profil tidak disanitasi (tier, level, qi, waktu, stats) | diperbaiki di `InventorySanitize.repair` + tes |
| B1 skor King terakhir mungkin tidak terkirim saat pemain keluar (handler `PlayerRemoving` King berjalan setelah sesi dilepas) | **diperbaiki**: hook `PlayerData.onBeforeRelease` dipanggil sebelum sesi dilepas; King mendaftarkan `submitPlayer` (belum diuji dengan pemain yang benar-benar keluar: Studio multipemain menunggu restart) |
| B5 kunci sesi direbut server lain hanya memberi warning (kemajuan hilang diam-diam) | **diperbaiki (keputusan pemilik: kick)**: simpanan berkala/pembelian yang menemukan kunci milik sesi lain mengeluarkan pemain dengan pesan jelas; simpanan saat keluar tidak menendang. Belum terbukti di server nyata (Studio tanpa DataStore) |
| B7 `SetMeditating`, `AttemptBreakthrough`, `GetCultivation` tanpa Limiter | **diperbaiki** (Limiter 1 token tiap panggilan; terobosan yang ditolak laju = `busy`) |
| B8 atribut yang bocor ke semua klien (`PaidRandomRestricted`, `IsElder`, `BeastQiPerSecond`, atribut pulau) | `PaidRandomRestricted` **dipindah ke kanal per pemain** (bidang `paidRandomRestricted` pada salinan data yang dikirim ke pemain itu; terbukti di Studio: atribut tak ada lagi); `IsElder`, `BeastQiPerSecond`, atribut pulau dicatat (intel, bukan jalur pencurian) |
| B9 kebocoran kecil (`Shop.bought`, `King.nameCache`); `forceRestock` mereset batas semua pemain | dicatat: `Shop.bought` sengaja tidak dibersihkan saat keluar (mencegah mengulang batas beli dengan masuk-keluar; direset tiap rotasi); lainnya desain |
Dinilai aman: ShopBuy, PlotAction, SellItems, FurnaceBrew/Collect, UsePill, EatHerb, ClaimMission, EquipCosmetic, PromptPurchase, EggPlace, HatchCollect, SeasonClaim, RealmAction, ElderAction, GetData/GetShopStock/GetNextStock/GetSeason/GetRealm/GetKingBoard; jalur duplikasi telur, panen/jual/pil/herbal realm, kredit/kosmetik, Qi offline, skor King; semua kunci tabel DataStore bertipe string; pembersihan memori per pemain.

## Belum terbukti
- Studio menolak uji multipemain berikutnya ("a previous one is still in progress") setelah satu panggilan MCP kehabisan waktu menjalankan beberapa putaran sekaligus; pulihkan dengan restart Studio. Jalankan SATU putaran per panggilan (±100 dtk).
- Uji beban 8 pemain dengan realm aktif, uji 3+ pemain, DataStore nyata, perangkat nyata.
- Kegagalan Urat Roh 2 dari 6 putaran (lihat atas).
