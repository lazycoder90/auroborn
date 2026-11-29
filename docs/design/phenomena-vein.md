# Fenomena Langit, Mutasi, dan Urat Roh (M6): ringkasan desain

Status (2026-11-29): kode selesai, **diuji di Studio** (1 pemain, lewat MCP) dan **diaudit independen** (temuan penting/minor diperbaiki; sisanya di "Keputusan terbuka").
Belum terbukti: 2+ pemain berebut Urat Roh, mobile, DataStore. Keputusan desain di sini mengikuti rencana M6 dan
bukan hasil tanya ke pemilik (angka awal, disetel di M11).

## Fenomena langit
- **Slot 5 menit** (`Config.PhenomenonSlotSeconds`), fenomena tiap slot dipilih berbobot dengan PRNG deterministik
  (`ShopMath.seedForSlot(slot, 7)`), jadi **semua server menampilkan fenomena yang sama pada detik yang sama**.
  Bobot: Clear 40, Spirit Rain 30, Blood Moon / Aurora / Thunderstorm 20, Eclipse 5.
- Fenomena aktif selama `durationSeconds` dari awal slot (180-300 dtk), lalu `clear` sampai slot berikutnya.
- **Mutasi** (peluang per herbal): Spirit Rain -> Dewy 12%, Blood Moon -> Crimson 10%, Aurora -> Prismatic 8%,
  Thunderstorm -> Stormcharged 8%, Eclipse -> Umbral 5%. Pengali nilai ada di `Data/Mutations` (1,5x sampai 6x),
  berlaku pada harga jual dan Qi pil.
- **Siapa yang diundi**: (a) herbal yang SEDANG TUMBUH milik pemain online saat fenomena dimulai; (b) tanaman yang
  ditanam selama fenomena berlangsung (satu undian saat tanam). Satu petak tidak diundi dua kali oleh fenomena yang sama;
  petak yang sudah bermutasi atau sudah siap panen tidak diundi dan tidak ditimpa.
- Tidak ada undian saat pemain masuk atau server mulai (mencegah mengulang undian dengan masuk-keluar/pindah server).
- **Tampilan**: atribut Workspace (`Phenomenon`, `PhenomenonEndsAt`) -> klien menggeser warna suasana dengan
  `ColorCorrection` (halus 2,5 dtk) dan menampilkan spanduk dengan peluang dan sisa waktu.

## Urat Roh
- Lingkaran di hub (radius 9 stud) yang **berpindah tiap 5 menit** ke salah satu 8 titik di sela jembatan (radius 24 dari pusat).
  Slot genap memakai titik genap dan slot ganjil titik ganjil, jadi **tidak pernah di titik yang sama dua slot berturut-turut**
  (cacat awal ditemukan tes: koreksi berbasis nilai mentah tidak menjamin ini).
- **Rebutan**: hanya **3 pemain pertama** (menurut waktu masuk saat bermeditasi di dalam lingkaran, seri -> id kecil) yang
  mendapat **pengali Qi meditasi 2,5x** (sejak M11; awalnya 4x. Meditasi biasa 40% laju yang diharapkan, jadi 2,5x = 100%). Sisanya meditasi biasa.
  Urat pindah: antrean diulang dari awal.
- Server memegang daftar pemenang (tabel internal); klien hanya melihat label (`Occupied/Capacity`, sisa waktu).

## Kontrak
Tidak ada remote baru. Fenomena dan urat murni digerakkan server; klien membaca atribut. Hasil mutasi lewat `ActionResult`
(`mutation`, dan `plant` membawa `mutationId`). Perintah debug `/phenomenon <id>` (admin atau Studio).

## Terbukti di Studio (2026-11-29)
Atribut fenomena dan warna suasana berubah; tanam saat Spirit Rain menghasilkan `dewy` pada satu petak, tiga lainnya tidak;
12 siklus Aurora memutasi tiga petak lain menjadi `prismatic` dan `dewy` tidak ditimpa; Urat Roh muncul di titik hub dengan
atribut `Spot/Capacity/Occupied`; meditasi di titik = **pengali di titik vs di luar** (angka saat uji M6: 4x; kini 2,5x);
`Occupied` = 1 saat di titik dan 0 di luar.

## Keputusan terbuka (dari audit; butuh keputusan pemilik / diukur di M11)
1. **Urat 4x vs target ekonomi**: meditasi di urat = 100% `expectedQiPerHour` dari meditasi saja, padahal target itu jumlah SEMUA sumber
   (kebun, binatang, pil, meditasi). Pemenang urat tetap mendapat Qi lain di atasnya, dan pengali M8 akan menumpuk. Kapasitas membatasi
   jumlah orang, bukan laju per orang. Saran: ukur total Qi/jam pemenang terhadap target di M11, lalu turunkan `QiMultiplier` (mis. 2-3x)
   atau batasi durasi per pemain.
2. **Akun ganda/bot**: tiga akun AFK bisa menguasai semua kursi server tiap slot (titik bisa dihitung dari kode shared). Belum ada
   mitigasi (batas durasi per pemain / rotasi); status "meditasi" dan posisi bergantung pada Humanoid milik klien (sama seperti M2).
3. **Jadwal fenomena terbuka**: seed publik, jadi pemain bisa menanam tepat sebelum fenomena bermutasi tinggi. Undian mutasinya tetap
   acak per server. Disengaja agar semua server sepakat; ubah ke seed rahasia server bila dianggap masalah (tetapi server tak akan sepakat).
4. **Peluang kumulatif**: spanduk menyebut peluang per fenomena; herbal yang tumbuh lama diundi di setiap fenomena bermutasi, jadi
   peluang kumulatifnya lebih besar (herbal 1 jam ~ 50%).

## Diperbaiki setelah audit
- Rebutan saat urat pindah: pemain yang menunggu di titik baru terstempel waktu yang sama; kini pemenang diundi lewat pemecah seri
  deterministik-adil (`SpiritVeinMath.tieBreak`), bukan urutan daftar pemain.
- Undian ganda dalam jendela ~1 dtk saat pergantian fenomena (tanam tepat di batas) dihilangkan.
- Tes: nilai emas urutan fenomena (menggantikan tes yang membandingkan fungsi dengan dirinya), toleransi sebaran relatif, cabang
  "clear setelah durasi" dipaksa lewat slot berdurasi pendek, uji pemecah seri.

## Pembaruan M11
Pengali Urat diturunkan **4x -> 2,5x** karena meditasi dasar naik 25% -> 40% laju yang diharapkan (2,5x x 40% = 100%, sama seperti sebelumnya). Keputusan terbuka poin 1 di atas ditutup; akun ganda (poin 2) tetap terbuka.

## Keterbatasan yang diketahui
- Rebutan hanya diuji sebagai fungsi murni (`SpiritVeinMath.winners`) dan 1 pemain di Studio; 4+ pemain belum.
- Posisi dan status meditasi dibaca dari karakter (milik klien) dan atribut server; eksploiter yang memindahkan karakternya
  ke titik tetap harus bermeditasi diam, jadi manfaatnya terbatas pada 3 slot per server.
- Fenomena dan titik urat bisa dihitung siapa pun (deterministik per slot, seperti stok toko) -- disengaja agar sama di semua server.
- Efek partikel fenomena (hujan, petir, aurora) belum ada; hanya warna suasana dan spanduk (M9).
- Qi/jam dari urat (2,5x meditasi = 100% laju target) sudah disetel di M11; masih terbuka: skor tumpuk dengan bonus pemula dan Double Qi (lihat balance-m11.md, temuan audit).

## Knob penyetelan
`Data/Phenomena.luau` (bobot, durasi, peluang, warna), `Data/Mutations.luau` (nilai), `Data/SpiritVein.luau`
(Capacity, QiMultiplier, Radius, titik), `Config.PhenomenonSlotSeconds`.
