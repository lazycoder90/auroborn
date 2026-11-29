# Berkah Senior (M15.4): ringkasan desain

**Status** (2026-11-29): kode selesai; lolos gerbang Lune; di Studio hanya terbukti **solo** (tanpa galat, tanpa Merit saat sendirian, panel). **Jalur dua pemain (pemberi + penerima) belum terbukti di Studio**: layanan uji multipemain macet ("previous test still in progress", butuh Studio di-restart). Harness siap di `tools/studio/m15_*`. Belum diaudit independen (audit M15 menyusul). Struktur: Status, Aturan, Kontrak, Terbukti, Belum terbukti, Keputusan pemilik, Knob.

## Aturan
- **Pemberi**: tingkat >= 5 yang sedang bermeditasi sah (diam, hidup, bukan terobosan). **Penerima**: tingkat <= 3, bermeditasi sah, Qi level belum penuh. Jarak datar <= 30 stud (posisi karakter; `BlessingMath.inRange`).
- **Penerima**: +25% Qi meditasi dasar (tidak menumpuk walau ada beberapa pemberi; ikut pengali pemula/penguat seperti meditasinya, tanpa pengali Urat Roh; ikut penurunan meditasi harian). Diberikan sebagai Qi terpisah dengan sumber `blessing`, **tidak masuk skor King**.
- **Pemberi**: +1 **Merit** per detik selama memberkahi >= 1 pemula (tidak dikali jumlah pemula), maksimal **1.200 Merit/hari UTC**, total maks 1e9. Pemberi **tidak kehilangan apa pun**. Merit tidak bisa ditukar Qi.
- **Hadiah** (permanen, otomatis, tidak dijual): 500 Merit = aura "Mentor Halo", 2.000 Merit = gelar "Senior Mentor" (butuh lebih dari satu hari). Keduanya muncul di Store dan di halaman Cosmetics album.
- UI: bagian "Senior Blessing" di panel Album (J): Merit, Merit hari ini, hadiah; label HUD "Blessed by a senior" / "Blessing a nearby novice". Atribut Player `Blessed`, `Blessing`, `Merit`.

## Kontrak
Tanpa remote baru: ringkasan lewat `GetAlbum` (`blessing`), pemberitahuan `ActionResult` `blessing_reward`. Logika murni `BlessingMath`, data `Data/Blessing.luau`, server `Blessing.luau` (dipanggil `Cultivation.meditationTick` tiap detik), profil `data.blessing`.

## Terbukti
Tes Lune (peran, batas jarak, Merit/batas harian/pergantian hari/NaN, hadiah sekali, sanitasi, sumber `blessing`; dibuktikan dengan 2 mutasi). Studio solo: pemain tingkat 5 yang bermeditasi sendirian tidak mendapat Merit atau Blessing, tidak ada galat, `GetAlbum` mengembalikan data berkah, panel diperiksa lewat tangkapan layar (teks penjelas awalnya terpotong, dipendekkan).

## Belum terbukti
Dua pemain sungguhan (bonus Qi rasio ~1,25, Merit hanya dekat, berhenti saat jauh atau pemberi berhenti meditasi; harness `m15_server_harness.luau` menguji ini), hadiah 500/2.000 Merit di server, 8 pemain, ponsel. Keterbatasan: posisi dibaca dari karakter milik klien dan satu orang dengan dua akun (pemberi + pemula) bisa menanam Merit dan +25% Qi tingkat awal (kosmetik dan Qi tingkat 1-3 saja; sama dengan celah multi-akun Urat Roh). Admin (Elder) tidak dikecualikan. Dampak pacing tingkat 1-3 tidak disimulasikan (tingkat 4+ tidak terpengaruh).

## Keputusan pemilik
Pemain tingkat 5+ dekat pemula tingkat <= 3 yang bermeditasi: pemula +25% Qi meditasi, pemberi dapat Merit (tampil di panel; kosmetik di 500/2000; ada batas harian; tidak bisa ditukar Qi; pemberi tidak kehilangan apa pun).

## Knob
`Data/Blessing.luau`: SeniorMinTier, NoviceMaxTier, Radius, NoviceBonus, MeritPerSecond, DailyMeritCap, Rewards.
