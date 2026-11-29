# Gelar Cultivation King bulanan (M10): ringkasan desain

**Status** (diperbarui 2026-11-29): kode selesai, **diuji di Studio dengan "bulan" 40 detik** (1 pemain asli + skor palsu), dan **diaudit independen** (temuan penting diperbaiki; lihat "Diperbaiki setelah audit").
**Belum terbukti: penyimpanan nyata lintas-server** (`OrderedDataStore`/`DataStore` hanya jalan di place yang dipublikasikan; di Studio otomatis memori), 2+ server
yang berlomba menentukan pemenang, dan 2+ pemain asli. Keputusan pemilik: pemenang **sah otomatis setelah 48 jam** bila admin tidak bertindak; hadiah =
**King: gelar + aura mahkota + lencana Former King permanen; peringkat 2-10: gelar bulan itu + Spirit Stone**.

## Alur
`Qi dasar bulan ini` -> `skor ke papan lintas-server (tiap 30 dtk)` -> `bulan berganti: server pertama menulis catatan "pending" (atomik)` ->
`admin mengonfirmasi / mendiskualifikasi, atau sah otomatis 48 jam` -> `King baru: pengumuman + upacara, patung, mahkota, lencana, hadiah`.

## Aturan
- **Skor = Qi dasar dari AKTIVITAS** yang dihitung server (`stats.qiGainedMonth`): hanya sumber `meditation`, `beast` (online), `pill`, `raw_herb` (daftar putih `King.ScoreSources`, keputusan pemilik opsi b, 2026-11-29). Tidak dihitung: misi, login, offline, bonus saksi, bantuan Elder, Qi debug (`/qi`; uji dengan `/kingfake`). Tanpa pengali pemula/boost. Tes memastikan setiap sumber `grantQi` baru sengaja dimasukkan/dikecualikan. **Admin terdaftar tidak ikut**:
  tidak mengirim skor dan disaring saat membaca (`Admin.isListed`).
- **Periode**: bulan kalender UTC (`YYYY_MM`, aritmetika sipil murni, kabisat benar). Untuk uji, `ServerConfig.KingPeriodSeconds` (debug `/kingperiod`)
  memendekkan periode jadi `T<n>`; jendela konfirmasi bisa dipendekkan (`/kingwindow`).
- **Finalisasi**: tiap putaran server memeriksa periode sebelumnya; bila belum ada catatan, mengambil 10 besar (admin disaring), lalu menulis catatan
  `pending` lewat `UpdateAsync` pada dokumen riwayat `KingHistory_v1/records` (server pertama menang; yang lain melihat catatan sudah ada). Periode tanpa skor
  tidak membuat catatan.
- **Konfirmasi**: panel Elder -> "Confirm winner" (`kingConfirm`) atau "Disqualify" (`kingDisqualify`, peringkat berikutnya naik; hanya selama `pending`, pemain
  boleh offline). Lewat 48 jam: sah otomatis. Catatan yang sudah sah tidak bisa diubah.
- **Hadiah** (sekali per periode per pemain, dicatat di `data.king.claimed`): peringkat 2-10 mendapat Spirit Stone (6.000 turun ke 800); peringkat 1 mendapat
  lencana **Former King** permanen (`data.king.formerKing`) dan selama menjabat gelar "Cultivation King - <bulan>" + **mahkota emas** (5 duri) di aura. Peringkat 2-10
  mendapat gelar "Top N - <bulan>" selama catatan itu yang terbaru. Gelar bulanan menimpa gelar kosmetik; lencana tampil di baris kedua.
- **Plaza di hub**: alas patung King (patung emas dari avatar pemenang, `CreateHumanoidModelFromUserId`, di-scale 1,7x), dua alas kecil untuk peringkat 2-3,
  papan 10 besar bulan ini (timur), dan dinding Hall of Kings (barat). Upacara saat King baru sah: pengumuman ke semua pemain + ledakan percikan emas.
- **Panel Ranking (L)**: 10 besar, Qi dan peringkat sendiri, hitung mundur penutupan bulan, King sekarang, Hall of Kings; catatan "mode uji" bila tidak tersimpan.

## Kontrak
Remote baru `GetKingBoard()` (fungsi). Elder: `kingConfirm`, `kingDisqualify {userId}` (divalidasi `ElderMath`). Atribut Player: `KingRank`, `KingTitle`, `FormerKing`.

## Terbukti di Studio (2026-11-29, periode 40 dtk)
Skor palsu + Qi asli -> papan 10 besar dengan nama sebenarnya (Roblox, John Doe, ...); admin (diri sendiri) tidak ikut peringkat saat terdaftar dan ikut saat dikeluarkan dari daftar
(`/kingadmin off`); pergantian periode -> catatan pending dengan hitung mundur konfirmasi; diskualifikasi pemenang -> peringkat 2 naik; diskualifikasi yang tak terdaftar ditolak;
konfirmasi -> pengumuman upacara, **hadiah peringkat 4 = 4.000 Stone**, atribut `KingRank/KingTitle`; konfirmasi kedua `nothing_pending`; 3 patung dan plakat terbentuk,
papan dan Hall terisi; siklus kedua dengan pemain lokal peringkat 1: **auto-sah** setelah jendela, `KingRank` 1, gelar King, lencana Former King, mahkota di aura.

## Diperbaiki setelah audit
- **Server produksi tanpa DataStore yang sah tidak lagi memberi hasil dari skor memori lokal**: probe diulang 4x; gagal terus -> mode baca-saja (tidak ada skor, finalisasi, hadiah) dan
  dicoba pulih tiap putaran. Memori hanya dipakai di Studio.
- **Studio memakai DataStore terpisah** (`Studio_KingHistory_v1`, `Studio_KingBoard_*`) sehingga uji tidak mengotori data produksi.
- **Perintah uji `/king*` hanya di Studio** (bukan hanya admin); di produksi catatan dengan kunci periode bukan `YYYY_MM` ditolak saat dibaca/ditulis (kunci uji `T<n>` tak bisa mencemari riwayat nyata).
- Nama pemain yang gagal dibaca tidak di-cache dan **menunda finalisasi** (nama cadangan "Player123" tidak pernah dibekukan di Hall of Kings).
- **Periode terlewat disusul** (3 periode terakhir, bukan hanya satu) dan finalisasi periode terbaru menunggu **masa tenggang 2 menit** (skor terakhir semua server sempat masuk);
  skor dikirim juga saat pemain keluar.
- Bacaan riwayat gagal -> putaran dilewati (tidak ada pengumuman palsu/atribut terhapus); `claimed` dipotong ke 48 TERBARU (bukan acak); catatan dengan userId ganda/qi tak hingga disanitasi.
- Plaza: papan tidak menghalangi jembatan (tidak solid), titik muncul cadangan dipindah dari alas King, pembuatan patung yang gagal dicoba lagi, Hall maksimal 10 baris (tidak terpotong).
- Semua kandidat didiskualifikasi -> pesan jelas `no_eligible_winner`.

## Tidak diubah (dicatat)
- Admin tetap bisa mendiskualifikasi tanpa alasan tersimpan permanen (hanya log server) dan tanpa konfirmasi UI; `ElderUi` hanya menampilkan 3 kandidat teratas.
- Keputusan pemilik (M13+): skor hanya Qi aktivitas; Qi misi/login/offline tidak lagi menggembungkan peringkat. `stats.qiGainedTotal` (statistik seumur hidup) tetap menghitung semua kecuali Elder.
- Mahkota tidak muncul bila atribut Tier/Level belum ada; teks Hall/papan memakai `DisplayName` untuk online dan nama akun untuk offline.
- Server King/KingStore/KingPlaza tidak punya tes Lune (hanya Studio).

## Keterbatasan yang diketahui
- Penyimpanan nyata (DataStore) belum diuji; fallback memori hanya dipilih bila probe `GetAsync` gagal saat server mulai.
- Periode terlewat disusul sampai 3 periode (`CatchUpPeriods`): sebuah bulan hanya tanpa King bila tidak ada server hidup lebih dari 3 periode sesudahnya atau tak ada skor.
- Nama pemain dibaca dari Roblox (`GetNameFromUserIdAsync`); patung butuh jaringan ke layanan avatar (gagal -> hanya plakat).
- Pergantian "bulan" memakai zona UTC; jam server yang salah mengubah batas periode.

## Kontrak tambahan
Hasil lewat `ActionResult`: `king_reward` (hadiah/gelar per periode) dan `announce` (upacara). Tampilan panel Ranking (L) ada di `ui-panels.md`.
