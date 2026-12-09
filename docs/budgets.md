# Budget aset Auroborn (disetujui pemilik 2026-12-03; perubahan angka berikutnya ditandai `[proposal]`)

Dibaca `tools/count.py --budgets` (studkit) dan skill `asset-budgets`. Dasar: uji 8 pemain tingkat 8 di Studio
(`docs/release-checklist.md` bagian kinerja: 2.646 instance, Heartbeat p50 16,7 ms; M16 satu pemain 1.540 instance),
LOD aura ponsel maksimal 3 penuh + 4 ringan. Server 8 pemain, peta satu zona ("Lembah Sekte", tanah 1.400 x 1.400 stud).

## Per model (tabel dibaca mesin; header harus `kelas`)
| kelas | tris_maks | part_maks | stud_maks | contoh |
|---|---|---|---|---|
| prop_small | 300 | 3 | 12 | telur, pil, lentera, pedang |
| prop_medium | 1500 | 6 | 40 | kios, lapak, tungku, altar, patung King |
| creature | 1500 | 10 | 0 | binatang roh dewasa (pendamping 0,45x, penjaga 1,6x: geometri sama) |
| guardian | 3000 | 16 | 0 | varian penjaga dengan aksen Neon (hanya bila berbeda dari creature) |
| building | 5000 | 12 | 60 | Paviliun Puncak, gerbang Realm, pailou (batas untuk model Blender; primitif sekarang: paviliun 38, pailou 48 part) |
| plant | 150 | 3 | 0 | tanaman 3 tahap per petak (8 pulau x kapasitas petak; M21 membuat slot sampai 16 per pulau tetapi hanya yang terbuka yang digambar, maksimum 8 x 16 = 128 petak x 3 tahap) |

## Per zona dan perangkat
- M21 `[proposal]` perkiraan tambahan sebelum diukur di Studio: dekor tetap 650 -> 678 (tori 2,2x, lentera jalan peziarah),
  ruang event + kuil + jembatan utara ~110 part, bedeng tunggal 1 + 16 slot x 8 pulau = 136 part (dulu 48): sekitar +230
  dari dasar M16 satu pemain 1.540. Angka sebenarnya diukur lewat Studio MCP (`execute_luau`).
- Pulau gabungan `[proposal]`: Tangga Agung + dek ~160 instance (belum diukur dengan 8 pemain); 8 jembatan pulau
  (24 part), 16 torii (64), 16 spanduk (32) dihapus.
- Gaya Tiongkok (2026-12-09, terukur di Studio solo): `Workspace.World` = 2.368 instance (atap genteng 13/10 part per
  atap, pailou 48, paviliun 38 x 4, jembatan lengkung 76, lentera 5 + lampu). Belum diukur dengan 8 pemain + aura.
- Instance dunia total <= 3.000 (dasar M11 2.646 sudah termasuk aura 8 pemain); dekorasi seeded 120 pohon + 60 batu +
  80 bunga tetap primitif sampai model pohon <= 150 tri.
- Satu MeshPart per warna per model (studkit); `CollisionFidelity = Box`; outline tanpa collide/bayangan.
- Tekstur: nol (warna lewat `Color` + `Material`); ikon UI dari Krita <= 256x256.
- Ponsel: kualitas grafis rendah = LOD aura 2 penuh + 3 ringan (`AuraLod`), model lebih jauh dari 150 stud (`AuraLod.MaxDistance`) tanpa outline.
- Cara ukur: `python3 -I <plugin>/tools/count.py assets/blender/models/<nama>.py --style docs/art/style.md --budgets docs/budgets.md`
  sebelum Blender; jumlah instance dan Heartbeat lewat Studio MCP (`execute_luau`, lihat `docs/design/balance-m11.md`).
