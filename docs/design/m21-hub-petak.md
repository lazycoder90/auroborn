# M21: HUB besar, tori, bedeng tunggal, jalan peziarah (kerangka)

Rencana: `docs/plan/m21-m22-hub-petak-upgrade.md`. Cabang `m21-hub-petak`, commit `bfbef60`. Menggantikan keputusan lama
"hub tidak bergeser / pulau tetap" (`docs/design/m15-world-gameplay.md`).

## Keputusan
- Hub r35 -> 70. Inti r<35 tidak berubah. Cincin r35-70 = ruang event (panggung, 2 papan, 4 lapak festival, 6 lahan kosong);
  belum ada sistem event. Data di `WorldLayout.hub`.
- Sungai 76-116, pulau 56 stud di r150 diputar 22,5 derajat (poros utara kosong), hutan r215 (sudut 45/135/225/315).
- **Pembaruan 2026-12-09 (Jejak Binatang)**: sarang tidak lagi di cincin r215. Kini berderet ke utara di sisi barat, urut tingkat buka, makin tinggi makin jauh: ayam (-205,-300), serigala (-380,-365), bangau (-385,-550), naga (-565,-565). Jalur berantai dari `groves.trailStart` (-21,-200, sisi Gate Shrine) ke sarang 1 lalu sarang ke sarang; panjang ruas 205 / 171 / 170 / 166 stud (batas 165-230). Jarak kejar penjaga 80 / 95 / 110 / 125 (`Nest.GuardianOverrides`), tes: 0,35-0,8 x ruas masuk dan naik per tingkat. Rumah penjaga 8 stud dari gundukan, 55 derajat di samping arah datang jalur (10,7 stud dari ujung jalur, setara tata letak lama); lampu dan totem di titik tepi alas terlega dari jalur dan patroli (`WorldMath.nestProps`). Studio solo: keempat sarang terbangun di koordinat baru; curi telur ayam lalu lari menyusuri jalur 16 stud/dtk: penjaga mengejar mulai 0,8 dtk dan menyerah di 81 stud, terdekat 9,2 stud, telur terbawa. Belum diuji: kejaran serigala/bangau/naga (95/110/125), antar sampai pulau, 2 pemain, ponsel. Jalur batu sarang (dan jalan peziarah) terbaca Grass di permukaan, cacat lama belum diperbaiki. Zona dekor `aroundGroves`: 16 pohon per sarang dalam 22-60 stud (jarak antar pohon dijaga lintas zona). Naga dipindah ke dalam: tes meminta lingkaran kejar penjaga + 10 stud tetap di dalam tanah (naga 122 stud dari tepi; dulu 32). Dampak ke laju telur tidak dimodelkan simulasi.
- Tori skala 2,2, agung 3,2 (jembatan utara); jembatan 12 stud; tori sisi hub di tanah hub, sisi pulau di atas pulau.
- Satu bedeng `Plot` per pulau + slot `Plot_n` (atribut lama tetap). `WorldMath.plotGrid(kapasitas)`: 2x2, 3x2, 3x3, 4x3, 4x4;
  posisi slot sama untuk semua kapasitas. Slot di luar kapasitas tak terlihat; satu label "Locked" pada slot terkunci berikutnya.
- Jalan peziarah: jembatan utara (180 derajat) -> jalan batu memutar sisi timur cekungan Realm -> kaki gunung -> jejak gunung.
  4 kuil (tier 3, 4, 5, 7), jarak naik ketat (200, 324, 406, ~587). Kuil 4 di lereng.
- Penyimpangan disetujui pemilik: jejak gunung mulai di sisi yang menghadap hub (`trail.startAngleDeg = 0`; dulu 180 = sisi jauh).

## Terbukti (Lune, typecheck, selene, stylua, rojo build)
Tata letak tanpa tumpang tindih, jarak kuil naik, slot stabil, bedeng muat di pulau, tori melewati jembatan; tes dibuktikan
merah lewat mutasi. Audit independen 7 temuan: 6 diperbaiki, 1 kosmetik (kuil 3 berjarak 21 stud dari jalan).

## Belum terbukti
Tampilan di Studio (Terrain voxel, ramp, tanda teks, kuil 4 rata), jumlah instance nyata (perkiraan +230 dari 1.540),
2+ pemain, sentuh, ponsel.

## Uji Studio (2026-12-06, satu pemain, Studio MCP: `execute_luau` Server/Client, `screen_capture`, `start_stop_play`)
Terbukti: dunia terbangun 1.520 instance (M16.7: 1.540; perkiraan +230 salah, anggaran 3.000 aman); hub r70 dengan sungai, 8 jembatan 12 stud,
tori besar di ujung jembatan, panggung event dan lapak terlihat (`docs/images/m21-m22/m21_hub.jpg`); jembatan utara + 8 jembatan pulau
(`m21_north.jpg`); kuil 1 berdiri dengan papan "Gate Shrine / Requires Foundation" terbaca (`m21_shrine1.jpg`); bedeng pulau 1 = 17x17
(2x2), 16 slot, 4 terlihat; setelah upgrade bedeng menjadi 24x17 dan 6 slot terlihat; satu label "Locked (upgrade the garden bed)" saja.

**Cacat ditemukan, BUKAN dari M21 (ada sejak M15; foto M16.7 `docs/images/m16/plot_ready_in.jpg` juga menunjukkannya) tetapi menutupi hasil M21:**
permukaan Terrain 1,5 stud (tanah) sampai 2,0 stud (isi hub/lingkaran) di atas puncak Part gameplay (y=0), jadi dasar pulau, bedeng, slot
tanam, lantai hub, dan alas kuil terkubur (`m21_bed.jpg`: hanya label "Empty" melayang; kuil 4 terkubur ~3 stud). Pengukuran `FillBlock` di Play:
puncak diminta t -> permukaan t + 2 (t=-0,5 -> 1,5; t=-2,5 -> -0,48); `FillCylinder` selalu 2,0 pada uji (tidak mengikuti t). Asumsi desain
`terrainTopY = -0,5` ("tertanam 0,5 stud") salah; tes Lune hanya memeriksa angka data, bukan voksel. Belum diperbaiki: butuh keputusan
(turunkan Terrain ~2 stud dan ukur ulang tiap jenis operasi, atau naikkan semua Part).
Catatan lingkungan: `Terrain.Decoration` dari `default.project.json` tidak diterapkan oleh sinkron Rojo langsung (Studio menunjukkan `true`
sampai disetel `false` lewat `execute_luau` di mode Edit); hanya berlaku untuk uji lewat plugin Rojo, bukan untuk `rojo build`.

Belum terbukti: jalan peziarah Terrain terlihat (permukaan jalan datar dengan tanah), alas kuil 4 rata, tabrakan pemain dengan bangunan event,
2+ pemain, sentuh, ponsel, `Terrain` di perangkat lemah.
