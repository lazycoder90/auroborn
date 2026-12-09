# Gaya Tiongkok untuk bangunan + jembatan batu lengkung

Cabang `gaya-tiongkok` (dari `main`), 2026-12-09.

## Keputusan pemilik

- Semua bangunan mengikuti arsitektur kultivasi (Tiongkok).
- Jembatan utara: **batu, melengkung**, dinding **pejal yang menahan pemain** (masih bisa dilompati dengan sengaja).
- Dikerjakan dengan **Part primitif** dari data; model Blender bisa menggantikannya nanti.

## Yang berubah

| Bagian | Sebelum | Sesudah |
|---|---|---|
| Atap (kios, lapak, panggung, papan, lapak festival, kuil, paifang, paviliun) | kotak datar `Fabric` | `chineseRoof`: genteng, 4 tepi miring ke atas, 4 sudut terangkat, bubungan emas |
| Gerbang utara | torii Jepang 4 part | pailou 4 tiang 3 atap (`Props.gate`, 48 part), tinggi 22,4, bukaan bersih 19,2 |
| Paviliun (gazebo King, Puncak, 2 bordes tangga) | 9 part | `Props.pavilion`: tiang merah beralas batu, balok keliling, atap dua tingkat (38 part) |
| Lentera | tiang logam + bola | `Props.lantern`: tiang merah, alas batu, rumah lentera, atap kecil |
| Kuil peziarah | tiang marmer terbuka | rumah kuil beratap; permata emas di dalam |
| Altar tetas | 3 pilar marmer | alas bertingkat, sepasang pedupaan perunggu, prasasti |
| Panggung event | 2 tiang gelap + balok | rangka gerbang merah beratap genteng |
| Gerbang Alam Rahasia | lempeng Neon saja | bingkai batu beratap (`Props.RealmGateFrame`) |
| Dinding Tangga Agung | kotak batu | + kepala tiang marmer tiap potong |
| Jembatan utara | papan datar, pagar hiasan 1,1 stud | lihat di bawah |

Tidak berubah: posisi semua bangunan, nama part utama dan atribut `Kind`, tungku, singa batu, pembakar dupa, patung
King, pacing, logika permainan. Kunci data `torii` (WorldLayout, kind dekorasi) tetap dipakai untuk gerbang agung.

## Jembatan

Angka di `WorldLayout.pilgrimRoad`; bentuk dari `WorldMath.bridgeArc`.

| Hal | Angka |
|---|---|
| Bentang / lebar | 54 x 12 stud (tidak berubah) |
| Lengkung | parabola, naik 4 stud di tengah, 10 potong lurus, kemiringan terbesar 14,9 derajat |
| Dek | marmer, tebal 2 |
| Langkan | tinggi 3, tebal 1, `CanCollide`; tiang berkepala bulat di 11 sambungan per sisi; jalan bersih 10 stud |
| Pilar | 2, di 0,3 dan 0,7 bentang, sampai dasar sungai |

## Bukti

- Format, lint, typecheck, uji Lune, `rojo build` hijau. Uji baru (atap melengkung, gerbang, paviliun, lentera, busur
  jembatan, pilar) dibuktikan merah lewat 10 mutasi.
- Studio solo desktop: dunia terbangun tanpa galat; `Workspace.World` = 2.368 instance; menyeberang jembatan dua arah
  (4 detik, tidak tersangkut); didorong ke langkan dari tengah, karakter berhenti di x ±4,5; melompat lalu mendorong =
  lolos ke sungai (sesuai rancangan); tangkapan layar hub, pailou, jembatan, kuil 1, tangga.

## Audit independen (subagen baru) dan perbaikannya

- Label gerbang Alam tertutup atap bingkai -> label dinaikkan ke atas atap.
- Lentera hub (sudut 150) menembus tiang bingkai gerbang Alam -> tiang bingkai dilebarkan ke +-5,8. Pemilik memilih
  menggeser lentera: keenam lentera hub diputar -15 derajat (`hub.lampOffsetDeg`), lentera terdekat kini 11 stud
  dari gerbang (dijaga uji; di Studio keenam lentera tidak menyentuh part lain).
- Tanda "EVENT STAGE" menembus atap panggung -> diturunkan ke bawah balok.
- Tanda kuil menutupi permata -> jadi papan nama di bawah tepi atap depan (terlihat di Studio: terbaca, permata
  tampak di bawahnya).
- Uji gerbang hanya memeriksa titik pusat -> uji baru: sudut terjauh alas tiang (r 73,3) harus <= tebing sungai - 1.
- Komentar/teks basi (tori, jembatan kayu, pilar altar) diperbarui.
- Kosmetik, dibiarkan: tepi dalam atap samping pailou menembus tiang tengah.

## Belum diuji

- 2+ pemain, sentuh/ponsel, 8 pemain + aura terhadap batas 3.000 instance.
- Kios/lapak/tungku/altar/kuil hanya dicek keberadaan part utama + `Kind`, prompt tidak ditekan ulang.
- Paviliun Puncak, kuil 2-4, lapak festival, papan pengumuman, altar tidak dilihat dari dekat.
- Penjaga yang mengejar sampai jembatan (bergerak di bidang XZ dengan Y tetap, bisa menembus dek).

## Catatan

- Cacat lama: permukaan Terrain 1,5-2 stud di atas Part. Ujung jembatan (Y 0) tertanam di tanah, jadi dari tepi
  lengkung terlihat sekitar 2 stud, bukan 4. Karena itu `bridgeRise` dinaikkan dari 3 (rencana) ke 4.
- Menyimpang dari rencana: bilah busur di bawah dek tidak dibuat; dek dipertebal menjadi 2 stud dan diberi 2 pilar.
