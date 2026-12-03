# Glosarium

| Istilah | Arti dalam game ini |
|---|---|
| **Qi** | Pengalaman kultivasi. Mengisi bar level; hanya naik lewat `Cultivation.grantQi`. |
| **Tingkat (tier) / level** | 8 tingkat (Mortal ... Immortal), tiap tingkat 10 level. Level 10 penuh + Pil Terobosan = terobosan ke tingkat berikutnya. |
| **Terobosan** | Naik tingkat: butuh Qi penuh di level 10 dan Pil Terobosan, ada peluang gagal dan jeda coba lagi, adegan se-server. Pertama dijamin berhasil. |
| **Pil Qi / Pil Terobosan** | Hasil tungku. Pil Qi memberi Qi; Pil Terobosan (3 herbal sekelangkaan, maks 1 dipegang) dipakai saat terobosan. |
| **Spirit Stone** | Mata uang belanja (bibit, kosmetik tidak). Diperoleh dari jual herbal, misi, Season. |
| **Herbal / bibit** | Tanaman di kebun; 12 jenis, 6 kelangkaan, ukuran acak (Runt ... Colossal), mutasi dari fenomena. |
| **Fenomena langit** | Kondisi dunia bergilir tiap 5 menit (Spirit Rain, Blood Moon, Aurora, Thunderstorm, Eclipse) yang bisa memutasi herbal. |
| **Urat Roh (Spirit Vein)** | Titik meditasi di hub yang berpindah tiap 5 menit; 3 pemain pertama mendapat Qi meditasi 2,5x. |
| **Sarang / penjaga / telur** | Sarang binatang roh dijaga induk; telur dicuri (bawa 1), tertangkap = telur kembali ke sarang. |
| **Altar tetas / binatang roh** | Telur menetas di altar jadi binatang yang memberi Qi/detik (total dibatasi 120% laju target tingkat). |
| **Meditasi** | Diam dan duduk (M); Qi dasar per detik. Penuh sampai 2 jam per hari UTC, lalu 25%. |
| **Qi offline / jatah offline** | Qi saat pergi (maks 8 jam per jatah, terisi penuh dalam 24 jam nyata, dibatasi 35% total Qi tingkat per kembali). "Offline bank" di panel Quests. |
| **Qi dasar** | Qi sebelum pengali pemula/boost; dasar skor King. |
| **Elder** | Admin server (slot ke-8): panel K, tidak ikut peringkat. |
| **Cultivation King** | Pemenang bulanan: Qi aktivitas terbanyak bulan UTC itu (meditasi, binatang, pil, herbal mentah). Hadiah: gelar, mahkota, patung, lencana Former King. |
| **Secret Realm** | Zona sementara tiap 14 hari (gerbang di hub); kumpulkan **Realm Token**, tukar dengan kosmetik permanen. |
| **Merit** | Poin jasa pemain tingkat 5+ yang memberkahi pemula (meditasi dekat pemula tingkat <= 3); membuka aura Mentor (500) dan gelar Senior Mentor (2.000); tidak bisa ditukar Qi. |
| **Album** | Koleksi tiga halaman (herbal x mutasi, binatang x kelangkaan, kosmetik hadiah); tonggak memberi Stone sekali dan gelar Collector. Tanpa Qi. |
| **Season Pass** | Musim 28 hari, 30 tingkat, jalur gratis dan premium (game pass `SeasonPremium`); poin dari misi, login, terobosan. |
| **Aura** | Efek visual per tingkat; kecerahan naik per level; tint dari kosmetik. Lihat `docs/design/auras.md`. |
| **LOD aura** | Pengurangan detail aura menurut jarak dan perangkat (full / lite / none). |
| **Kosmetik** | Warna aura dan gelar; murni gaya, dibeli atau hadiah. |
| **Game pass / developer product** | Produk Robux permanen / sekali pakai; semua `robloxId = 0` sampai dibuat di Creator Dashboard. |
| **Set A** | Paket penyetelan pacing M11 yang diterapkan (efisiensi offline, Qi meditasi, Qi binatang x2). |
| **Jam-target** | Satuan pacing: 1 jam laju Qi/jam yang diharapkan di tingkat itu (`Realms.expectedQiPerHour`). |
| **Gerbang verifikasi** | stylua, selene, typecheck, tes Lune, rojo build, release_check, lalu audit independen. |
| **Lembah Sekte** | Peta M15: hub + sungai cincin + 8 pulau + 4 Hutan Liar (sarang) + gunung Puncak + lubang Realm, dibangun dari `Data/WorldLayout` (Terrain + primitif). |
| **Hutan Liar / jalur sarang** | Tempat sarang di luar cincin pulau; dicapai lewat jalur batu berkelok 60-90 stud dari pulau 1/3/5/7. |
| **Siklus penjaga (doze)** | Penjaga terjaga 45 dtk lalu terlelap 15 dtk ("Zzz"): reaksi lebih lama dan kejar lebih lambat. |
| **Resonansi** | 3+ pemain bermeditasi dalam 8 stud: Qi meditasi x1,15. |
| **Paviliun Puncak** | Titik meditasi di puncak gunung untuk tingkat 8: Qi meditasi x1,5 (tidak bertumpuk dengan Urat Roh). |
| **Terbang pedang** | Dibuka tingkat 6 (F): kecepatan 40, batas tinggi 120; tidak bisa membawa telur, bermeditasi, atau masuk lubang Realm. |
| **Pendamping** | Satu binatang tetasan yang mengikuti pemain (gaya saja, tanpa Qi tambahan). |
| **Juice** | Umpan balik visual: teks "+Qi", kilat level, partikel, guncangan kamera, suara (slot kosong sampai aset dipilih). |
| **Hotbar** | 10 slot (1-9, 0) di bawah tengah berisi item tas: Pil Terobosan, bibit, Pil Qi, herbal mentah (M16). |
| **Terobosan lewat pil** | Terobosan dipicu dari slot Pil Terobosan di hotbar; server tetap memeriksa syarat; pemain melayang 3 stud selama adegan (M16). |
| **UiKit.Theme** | Palet dan sistem desain UI (kartu, chip, tombol menu kanan); modul UI tidak boleh memuat warna literal (M16). |
| **BeastRig / BeastAnimator** | Model binatang primitif dari `Beasts.visual` (akar + bagian bersendi) dan animasi lokalnya; dipakai penjaga dan pendamping (M16). |
| **Props** | Definisi properti dunia dari primitif (`Data/Props`: kios, lapak, tungku, altar, patung King pengganti), dirakit `World.buildProp` (M16). |
