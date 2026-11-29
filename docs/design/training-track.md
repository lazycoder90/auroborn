# Lintasan Latihan (M15.2): ringkasan desain

**Status** (2026-11-29): kode selesai, diuji di Studio (1 pemain) dan lolos gerbang Lune; belum diaudit independen (audit M15 dilakukan setelah album dan berkah senior). Ditunda dari M5 atas keputusan pemilik. Struktur: Status, Aturan, Kontrak, Terbukti di Studio, Belum terbukti, Keputusan pemilik, Knob.

## Aturan
- Cincin 6 checkpoint (radius 31 dari pusat hub), checkpoint 1 = garis start/finish dengan ProximityPrompt "Start run" (tahan 0 dtk, jarak maks 10 stud). Urutan: 2, 3, 4, 5, 6, lalu 1.
- Waktu terbaik per pemain disimpan (`data.training = {best, rank, runs}`). Peringkat 1-5 menurut `Training.RankSeconds` = 20 / 16 / 13,5 / 11,5 / 10,5 dtk.
- Hadiah: **Spirit Stone sekali per peringkat baru** (100 / 250 / 500 / 1000 / 2000; melompati peringkat membayar semua yang terlewat) dan **Agility**: +2% kecepatan lari per peringkat (maks +10%), lewat `Movement.targetSpeed`. **Tidak ada Qi.**
- Server memvalidasi: pemain hidup dan tidak pingsan, urutan checkpoint, batas waktu 40 dtk, dan **kecepatan per ruas** (lebih cepat dari 1,3x kecepatan lari maksimum pemain = `too_fast`, run dibatalkan). Waktu terbaik harus >= `MinRunSeconds` (5,5 dtk); sanitasi profil menjepit `best` dan `rank` (rank <= `rankFor(best)`).

## Kontrak
`GetTraining` (RemoteFunction: running, rank, best, runs, tabel peringkat); hasil lewat `ActionResult`: `training_start`, `training_checkpoint`, `training_done`, `training_fail` (alasan: `died`, `stunned`, `timeout`, `too_fast`). Atribut Player `TrainingRun`. Panel "Training" (tombol T). Logika murni: `TrainingMath`, data: `Data/Training.luau`.

## Terbukti di Studio (2026-11-29, 1 pemain)
Lintasan terbentuk (TrainingStart + 5 checkpoint); prompt memulai run (dari klien); **teleport ke checkpoint 2 segera setelah start dibatalkan** (`TrainingRun` terhapus); lari sah 22 stud/dtk lewat pivot CFrame (10,05 dtk; diuji saat batas masih 1,6x, batas kini 1,3x belum diulang di Studio) -> peringkat 5, `agility` 1,1, WalkSpeed 16 -> 17,6, `GetTraining` mengembalikan best/runs benar. Tes Lune: ambang, tabel Stone, kelayakan `MinRunSeconds` (Agility + ramuan + pass), dibuktikan dengan mutasi.

## Belum terbukti
Pemain sungguhan (lompat, rintangan), 2+ pemain di lintasan, ponsel, tampilan panel/toast (tidak ditangkap layar), jumlah Stone yang masuk dicek hanya lewat tes murni. Posisi dibaca dari karakter milik klien (eksploiter bisa mengakali dengan kecepatan wajar; hadiahnya hanya Stone sekali per peringkat dan +10% lari).

**Batas anti-teleport (audit M15)**: panjang efektif satu ruas 20 stud (31 dikurangi 2 x radius lewat 5,5), jadi pemalsu CFrame yang melompat tepat di batas kecepatan menyelesaikan 6 ruas dalam sekitar 5,8 dtk pada WalkSpeed 16 (1,3x) dan tetap bisa mencapai peringkat 5 (<= 10,5 dtk; lari sah tercepat teoretis 7,5 dtk). Dampak dibatasi: Stone sekali per peringkat (total 3.850) dan +10% lari, tanpa Qi. Tidak ditutup lebih jauh karena posisi berasal dari klien.

## Keputusan pemilik
Checkpoint ring di hub; waktu terbaik tersimpan; Stone per peringkat baru + Agility (+2%/peringkat, maks +10%), tanpa Qi; server memvalidasi urutan dan kecepatan.

## Knob
`Data/Training.luau` (Radius, Checkpoints, PassRadius, MaxRunSeconds, MinRunSeconds, SpeedCapFactor, AgilityPerRank, RankSeconds, RankStones).
