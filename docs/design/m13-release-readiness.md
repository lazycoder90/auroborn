# M13: kesiapan rilis terbatas (ringkasan)

Status (2026-11-29): kode selesai, diuji di Studio (1 pemain, skala UI disimulasikan 0,55) dan tes Lune. Keputusan pemilik: fokus M13 = kesiapan rilis terbatas tanpa place/aset (tanpa mengubah angka pacing tingkat).

## Yang dikerjakan
- **UI responsif** (`UiScaleMath`, `client/UiScale`): UIScale pada `GardenUi`, `CultivationHud`, `WorldEventsGui`; skala = min(lebar/900, tinggi/620) dibatasi 0,5..1 (layar besar tidak diperbesar). Ponsel landscape 800x360 -> 0,58: semua tombol (8) dan panel muat (terbukti di Studio dengan skala 0,55). Ponsel portrait sempit dibatasi 0,5 (teks kecil, belum nyaman).
- **Petunjuk status di layar**: baris "Meditation is tiring today" di HUD saat hasil meditasi turun (atribut `MeditateReduced`), "Offline bank: X h" di subtitle panel Quests (`RoutineMath.offlineBank`, dipakai juga oleh `offlineAllowance`), dan satu petunjuk per sesi untuk Secret Realm (tombol G) dan Season (tombol H).
- **Simulasi misi** (`tools/simulate.luau missions=1 [mscale=]`): pemain aktif mengklaim 3 misi harian + login tiap hari dan 3 mingguan tiap 7 hari; Qi = pecahan x biaya level saat klaim.

## Temuan penting simulasi misi (2,5 jam/hari, rata-rata 5 seed, hari ke tingkat; target dalam kurung)
| | Nascent | Spirit Tr. | Tribulation | Immortal |
|---|---|---|---|---|
| tanpa misi (M12.1) | 11,9 (10,1) | 33,0 (24,1) | 97,2 (45,1) | 119,8 (73,1) |
| misi lama (x0,33) | 15,0 | 36,9 | 85,0 | 102,6 |
| **misi baru (M12.2)** | 13,5 | 30,6 | 58,2 | **70,4** |
Qi misi yang diperbesar di M12 sebelumnya saya sebut "aman dari pacing" tanpa mengukurnya; ternyata Qi misi (pecahan biaya level saat klaim, level tinggi = biaya besar) menyumbang cukup besar di tingkat 7-8 dan **membawa Immortal ke ±70 hari (target 73)**. Ini selaras dengan niat "penguat bermain aktif", tetapi perlu keputusan Anda: biarkan (tingkat 6-8 mendekati target) atau turunkan.
Catatan model: sim mengasumsikan pemain mengerjakan 3 misi harian dan 3 mingguan setiap hari/pekan; pemain yang melewatkan misi lebih lambat. Pemain yang menunda klaim sampai level tinggi mendapat lebih banyak per klaim (hanya dalam hari yang sama: misi harian diganti tiap hari).

## Tidak dikerjakan (butuh keputusan/aset/perangkat)
- Ekonomi tingkat 6-8 lanjutan (kebijakan terobosan, penyerap Stone), skor King, akun ganda Urat Roh.
- Uji di perangkat sungguhan (skala nyaman di layar kecil belum dinilai manusia); tombol sentuh khusus untuk aksi papan-ketik-saja (semua panel sudah punya tombol layar; E lewat ProximityPrompt).
- Tutorial berlapis untuk Secret Realm/Season (hanya satu petunjuk toast).
