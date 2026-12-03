# Uji 2 pemain M18 (Studio, 2026-12-03)

Cara: `ExecuteMultiplayerTestAsync(2, {})` lewat Studio MCP, harness di `tools/studio/` (lihat README di sana), place kosong dari Rojo
pada `main` = `7843e09`, DataStore hanya memori. Skrip sementara dihapus; hierarki Edit diperiksa bersih.

## Hasil (semua hijau pada proses akhir)
- **Tahap A, M14 pada `main` gabungan: 22/22.** Urat Occupied = 2 dan pengali 2,5; telur 4 -> masing-masing membawa 1 -> kekekalan; token Realm independen; papan King memuat keduanya.
- **Tahap B, M15 Blessing: 10/10.** Dekat: pemula Blessed, senior Blessing + Merit 10; jauh: tidak ada; senior tidak meditasi: tidak ada; Merit tidak masuk skor King. Rasio Qi dekat/jauh terukur 1,10 (nominal 1,25; granularitas tick 1 dtk, toleransi tes 0,15).
- **Tahap C+D, M18 baru: 28/28.** Album (klaim sah +200 Stone, klaim ulang `already`, p2 `not_reached`, id asing `unknown`); Training dua pemain bersamaan (selesai 16,0 dtk rank 1 +100 Stone; 13,6 dtk rank 2 +350 Stone, data cocok hasil); Realm: jendela +14 hari = Ember Caldera (zona dibangun, Frozen tak tersisa), kedua pemain masuk dan memanen, token independen, kembali ke Frozen; terobosan: gerbang realm menolak `busy`, akar dijangkar, klien lain melihat p1 naik >= 2,4 stud lalu turun ke tinggi awal, pemulihan (tidak busy, akar bebas, kecepatan pulih).
- Bukti tes bisa gagal (mutasi sekali): `BreakthroughLiftStuds = 0` dan angka Stone salah di salinan harness -> tepat dua pemeriksaan itu merah.

## Temuan yang diperbaiki (harness, bukan game)
1. Harness M15 gagal pada proses pertama (dekat: tidak Blessed): jeda tetap 3 dtk terlalu pendek untuk klien dingin. Sekarang menunggu posisi dan meditasi sesuai (maks 25 dtk).
2. Harness M14 gagal pada cek telur: penjaga M15 menangkap dalam hitungan detik, jadi cuplikan "membawa 2 / sarang 2" terlewat. Sekarang polling 0,1 dtk.
Tidak ada bug game yang ditemukan.

## BELUM terbukti
- Resonansi meditasi (butuh minimal 3 pemain: `ResonanceMinOthers = 2`); hanya tes Lune.
- Season 2 hidup (hanya Lune); hasil terobosan p1 (peluang acak, tidak diperiksa); layar sentuh/telepon dan tampilan visual (animasi chase, denyut emas, label Blessing HUD); kinerja Heartbeat; King nyata; DataStore nyata; pemain keluar saat adegan/lari (pemulihan saat mati/keluar belum diuji).
