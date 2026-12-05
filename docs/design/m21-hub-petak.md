# M21: HUB besar, tori, bedeng tunggal, jalan peziarah (kerangka)

Rencana: `docs/plan/m21-m22-hub-petak-upgrade.md`. Cabang `m21-hub-petak`, commit `bfbef60`. Menggantikan keputusan lama
"hub tidak bergeser / pulau tetap" (`docs/design/m15-world-gameplay.md`).

## Keputusan
- Hub r35 -> 70. Inti r<35 tidak berubah. Cincin r35-70 = ruang event (panggung, 2 papan, 4 lapak festival, 6 lahan kosong);
  belum ada sistem event. Data di `WorldLayout.hub`.
- Sungai 76-116, pulau 56 stud di r150 diputar 22,5 derajat (poros utara kosong), hutan r215 (sudut 45/135/225/315).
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
