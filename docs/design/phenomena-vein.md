# Fenomena Langit, Mutasi, dan Urat Roh (M6): ringkasan desain

**Status** (diperbarui 2026-11-29): kode selesai, diuji di Studio (1 pemain, lewat MCP) dan diaudit independen. Angka awal mengikuti rencana M6 (bukan hasil tanya ke pemilik) dan disetel di M11. Struktur: Status, Aturan, Kontrak, Terbukti di Studio, Belum terbukti, Perbaikan setelah audit, Keputusan terbuka, Knob.

## Aturan

### Fenomena langit
- **Slot 5 menit** (`Config.PhenomenonSlotSeconds`), fenomena tiap slot dipilih berbobot dengan PRNG deterministik (`ShopMath.seedForSlot(slot, 7)`), jadi **semua server menampilkan fenomena yang sama pada detik yang sama**. Bobot: Clear 40, Spirit Rain 30, Blood Moon / Aurora / Thunderstorm 20, Eclipse 5.
- Fenomena aktif selama `durationSeconds` dari awal slot (180-300 dtk), lalu `clear` sampai slot berikutnya.
- **Mutasi** (peluang per herbal): Spirit Rain -> Dewy 12%, Blood Moon -> Crimson 10%, Aurora -> Prismatic 8%, Thunderstorm -> Stormcharged 8%, Eclipse -> Umbral 5%. Pengali nilai di `Data/Mutations` (1,5x sampai 6x), berlaku pada harga jual dan Qi pil.
- **Siapa yang diundi**: (a) herbal yang SEDANG TUMBUH milik pemain online saat fenomena dimulai; (b) tanaman yang ditanam selama fenomena berlangsung (satu undian saat tanam). Satu petak tidak diundi dua kali oleh fenomena yang sama; petak yang sudah bermutasi atau siap panen tidak diundi dan tidak ditimpa. Tidak ada undian saat pemain masuk atau server mulai (mencegah mengulang undian dengan masuk-keluar).
- **Tampilan**: atribut Workspace (`Phenomenon`, `PhenomenonEndsAt`) -> klien menggeser warna suasana dengan `ColorCorrection` (halus 2,5 dtk) dan menampilkan spanduk dengan peluang dan sisa waktu. Efek partikel fenomena belum ada.

### Urat Roh
- Lingkaran di hub (radius 9 stud) yang **berpindah tiap 5 menit** (`SpiritVein.SlotSeconds`, terpisah dari `PhenomenonSlotSeconds` tetapi sama-sama 300) ke salah satu 8 titik di sela jembatan (radius 24 dari pusat). Paritas slot dan paritas nomor titik (1-basis) berselang, jadi **tidak pernah di titik yang sama dua slot berturut-turut** (cacat awal ditemukan tes: koreksi berbasis nilai mentah tidak menjamin ini).
- **Rebutan**: hanya **3 pemain pertama** (menurut waktu masuk saat bermeditasi di dalam lingkaran; seri waktu diputus pemecah seri deterministik-adil `SpiritVeinMath.tieBreak` dari hash slot + UserId, id kecil hanya pemecah terakhir) yang mendapat **pengali Qi meditasi 2,5x** (`SpiritVein.QiMultiplier`; awalnya 4x, diturunkan di M11 saat meditasi dasar naik 25% -> 40%). Sisanya meditasi biasa. Urat pindah: antrean diulang dari awal.
- **Interaksi dengan batas meditasi harian (M12)**: pengali Urat ikut dikalikan faktor harian. Setelah 2 jam meditasi per hari UTC hasil x0,25 (meditasi biasa 10% laju target, pemenang Urat 62,5% bukan 100%); dua jam pertama: biasa 40%, Urat 100% laju target.
- Server memegang daftar pemenang (tabel internal); klien hanya melihat label (`Occupied/Capacity`, sisa waktu).

### Kontrak
Tidak ada remote baru. Fenomena dan urat murni digerakkan server; klien membaca atribut. Hasil mutasi lewat `ActionResult` (`mutation`; `plant` membawa `mutationId`). Perintah debug `/phenomenon <id>` (admin atau Studio).

### Knob penyetelan
`Data/Phenomena.luau` (bobot, durasi, peluang, warna), `Data/Mutations.luau` (nilai), `Data/SpiritVein.luau` (Capacity, QiMultiplier, Radius, titik), `Config.PhenomenonSlotSeconds`, `Config.MeditateFullSecondsPerDay/MeditateReducedFactor`.

## Terbukti di Studio (2026-11-29)
Atribut fenomena dan warna suasana berubah; tanam saat Spirit Rain menghasilkan `dewy` pada satu petak, tiga lainnya tidak; 12 siklus Aurora memutasi tiga petak lain menjadi `prismatic` dan `dewy` tidak ditimpa; Urat Roh muncul di titik hub dengan atribut `Spot/Capacity/Occupied`; meditasi di titik memberi pengali di titik vs di luar (angka saat uji M6: 4x; kini 2,5x); `Occupied` = 1 saat di titik dan 0 di luar.

## Perubahan M15
Pengali meditasi kini hasil kali Urat Roh x Paviliun Puncak (tingkat 8, x1,5) x resonansi (3+ pemain dalam 8 stud, x1,15) x faktor harian (`CultivationMath.meditationMultiplier`); lihat `m15-world-gameplay.md` dan `balance-m11.md` B2. Belum dibuktikan di Studio.

## Belum terbukti
2+ pemain berebut Urat Roh (rebutan hanya diuji sebagai fungsi murni `SpiritVeinMath.winners` dan 1 pemain di Studio; 4+ pemain belum), mobile, DataStore. Posisi dan status meditasi dibaca dari karakter (milik klien) dan atribut server; eksploiter yang memindahkan karakternya ke titik tetap harus bermeditasi diam, jadi manfaatnya terbatas pada 3 kursi per server. Fenomena dan titik urat bisa dihitung siapa pun (deterministik per slot, seperti stok toko), disengaja agar sama di semua server.

## Perbaikan setelah audit
- Rebutan saat urat pindah: pemenang diundi lewat pemecah seri deterministik-adil, bukan urutan daftar pemain.
- Undian ganda dalam jendela ~1 dtk saat pergantian fenomena (tanam tepat di batas) dihilangkan.
- Tes: nilai emas urutan fenomena, toleransi sebaran relatif, cabang "clear setelah durasi" lewat slot berdurasi pendek, uji pemecah seri.
- M11: pengali Urat 4x -> 2,5x (2,5 x 40% = 100% laju target); keputusan terbuka "Urat vs target ekonomi" ditutup. M12: meditasi harian menurun mengurangi manfaat Urat setelah 2 jam (lihat atas).

## Keputusan terbuka
1. **Akun ganda/bot**: tiga akun AFK bisa menguasai semua kursi server tiap slot (titik bisa dihitung dari kode shared). Belum ada mitigasi (batas durasi per pemain / rotasi).
2. **Jadwal fenomena terbuka**: seed publik, jadi pemain bisa menanam tepat sebelum fenomena bermutasi tinggi. Undian mutasinya tetap acak per server. Disengaja agar semua server sepakat.
3. **Peluang kumulatif**: spanduk menyebut peluang per fenomena; herbal yang tumbuh lama diundi di setiap fenomena bermutasi, jadi peluang kumulatifnya lebih besar (herbal 1 jam ~ 50%).
4. Tumpukan pengali pemula/Double Qi dengan Urat menaikkan laju Qi/progres tier (bukan skor King: skor memakai Qi dasar sumber aktivitas); lihat `balance-m11.md`.
