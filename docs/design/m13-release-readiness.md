# M13: kesiapan rilis terbatas (ringkasan)

Status (2026-11-29): kode selesai, diuji di Studio (1 pemain, skala UI disimulasikan 0,55) dan tes Lune. Keputusan pemilik: fokus M13 = kesiapan rilis terbatas tanpa place/aset (tanpa mengubah angka pacing tingkat).

## Yang dikerjakan
- **UI responsif** (`UiScaleMath`, `client/UiScale`): UIScale pada `GardenUi`, `CultivationHud`, `WorldEventsGui`; skala = min(lebar/900, tinggi/620) dibatasi 0,5..1 (layar besar tidak diperbesar). Ponsel landscape 800x360 -> 0,58: semua tombol (8) dan panel muat (terbukti di Studio dengan skala 0,55). Ponsel portrait sempit dibatasi 0,5 (teks kecil, belum nyaman).
- **Petunjuk status di layar**: baris "Meditation is tiring today" di HUD saat hasil meditasi turun (atribut `MeditateReduced`), "Offline bank: X h" di subtitle panel Quests (`RoutineMath.offlineBank`, dipakai juga oleh `offlineAllowance`), dan satu petunjuk per sesi untuk Secret Realm (tombol G) dan Season (tombol H).
- **Simulasi misi** (`tools/simulate.luau missions=1 [mscale=]`): pemain aktif mengklaim 3 misi harian + login tiap hari dan 3 mingguan tiap 7 hari; Qi = pecahan x biaya level saat klaim.

## Simulasi misi (2,5 jam/hari; hari ke tingkat; target dalam kurung)
Koreksi setelah audit independen: tabel awal memakai rata-rata 5 seed, tetapi tingkat ke tingkat dikuantisasi oleh terobosan acak sehingga galat 5 seed ±5-8 hari; angka "Immortal 70" dan "misi lama lebih lambat dari tanpa misi" adalah derau. Ulang dengan **20 seed** (`SEEDS=20 ./tools/simulate_avg.sh ...`, rata-rata ± galat baku rata-rata):
| | Nascent | Spirit Tr. | Tribulation | Immortal |
|---|---|---|---|---|
| Target | 10,1 | 24,1 | 45,1 | 73,1 |
| tanpa misi | 13,6 ± 0,5 | 33,7 ± 1,6 | 85,0 ± 4,2 | 107,8 ± 4,1 |
| misi lama (x0,33) | 14,1 ± 0,7 | 33,1 ± 1,2 | 73,8 ± 5,4 | 91,3 ± 5,4 |
| **misi baru (M12.2)** | 12,8 ± 0,7 | 30,6 ± 1,7 | 68,8 ± 5,6 | **81,0 ± 5,6** |
Kesimpulan yang bisa dipertahankan: misi (lama maupun baru) mempercepat tingkat 7-8 secara nyata (Immortal -17 hari dengan misi lama, -27 dengan misi baru dibanding tanpa misi); **selisih misi baru vs lama (±10 hari) hanya sekitar 1,3 galat baku**, jadi belum pasti. Tingkat 7-8 tetap di atas target (Tribulation 1,5x, Immortal 1,1x). Angka 5 seed di `balance-m11.md` (mis. Immortal 119,8 tanpa misi) juga berderau; basis 20 seed tanpa misi = 107,8.
Catatan model: sim mengasumsikan pemain mengerjakan 3 misi harian dan 3 mingguan tiap hari/pekan (batas atas untuk pemain 2,5 jam). Klaim di awal hari memakai biaya level saat itu; sejak audit M13 server memakai **biaya level saat misi dipilih** (snapshot), jadi sim dan server sama dan menunda klaim sampai level tinggi tidak menguntungkan.

## Perbaikan setelah audit independen M13
- Hadiah Qi misi kini dihitung dari biaya level saat misi dipilih (`MissionSet.levelCost`), bukan saat klaim: menutup celah "tunda klaim sampai level 10 baru ambil" (±5% total tingkat per hari di level 10). Profil lama tanpa snapshot memakai level saat klaim.
- Label "Meditation is tiring" dihapus saat meditasi berhenti (atribut `MeditateReduced` dikembalikan ke false).
- Teks "Offline bank" ikut diperbarui (masuk tanda tangan daftar + segar tiap 30 dtk saat panel terbuka).
- Tes `offlineBank` diperkuat (NaN/negatif = 0, jam mundur, kapasitas, 16 jam; mutasi sanitasi/jam mundur kini merah). Tes snapshot misi + sanitasi `levelCost`.
- `simulate_avg.sh`: `SEEDS=N` dan galat baku.
Tidak diubah: UIScale tanpa pembungkus (tangkapan layar skala 0,55 di Studio menunjukkan panel bawah-tengah dan dipusatkan tetap benar, jadi dugaan pergeseran anchor tidak terbukti); `BreakthroughBanner` tidak diskalakan (tidak rusak, hanya tidak konsisten); sambungan sinyal kamera lama tidak diputus; (Dikoreksi) Skor King kini hanya Qi aktivitas (opsi b); Qi misi tidak dihitung.

**Keputusan pemilik (2026-11-29): Qi misi dibiarkan** (harian 6-8%, mingguan 12-15% biaya level saat misi dipilih). Skor King: opsi b (lihat `king.md`).

## Tidak dikerjakan (butuh keputusan/aset/perangkat)
- Ekonomi tingkat 6-8 lanjutan (kebijakan terobosan, penyerap Stone), akun ganda Urat Roh (skor King sudah diputuskan: opsi b).
- Uji di perangkat sungguhan (skala nyaman di layar kecil belum dinilai manusia); tombol sentuh khusus untuk aksi papan-ketik-saja (semua panel sudah punya tombol layar; E lewat ProximityPrompt).
- Tutorial berlapis untuk Secret Realm/Season (hanya satu petunjuk toast).
