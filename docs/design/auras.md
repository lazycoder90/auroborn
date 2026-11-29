# Aura: tampilan, data, dan galeri

**Status**: kode selesai, diuji di Studio (1 pemain; 8 pemain tingkat 8 di M11: server p50 16,7 ms, tampilan klien tidak representatif). **Belum terbukti**: perangkat nyata, seni final (tekstur Krita), kinerja render ponsel.

Aura adalah daya tarik utama permainan. Semuanya digerakkan data (`src/shared/Data/Auras.luau`); `AuraController` (klien) merakit efeknya, sehingga mengganti seni tidak mengubah kode.
Pratinjau interaktif (perkiraan 2D dari data) ada di playground lokal: `docs/playground/index.html` -> bagian "Aura dan kosmetik". Gambar di bawah adalah **tangkapan layar asli Studio**.

> Batas gambar: diambil lewat MCP Studio pada 2026-11-29, satu pemain, di panggung gelap (pulau lokal di langit malam), tekstur partikel bawaan Roblox (belum seni final). Kecerahan nyata di hub, siang/malam, dan pada 8 pemain bisa berbeda. Warna kosmetik tampak bergeser oleh material Neon dan pencahayaan malam (mis. "Jade Mist" tampil kebiruan).

## Aturan
- **Tingkat** menentukan jenis lapisan; **level 1-10** menentukan kecerahan (`Auras.intensity`: 0,4 di level 1 sampai 1,0 di level 10) dan jumlah benda yang mengorbit (`Auras.orbitCount`).
- Jenis lapisan: `emitter` (partikel), `orbit` (benda mengorbit: bola, bilah, kelopak), `trail` (jejak di kaki), `statue` (bagian menempel di badan: siluet, sayap, lingkaran cahaya, pilar), `bolt` (petir berselang acak). Tingkat 2-8 punya satu `PointLight` (Mortal tanpa lampu).
- **Tint kosmetik**: server menyalin pilihan pemain ke atribut `AuraTint` (hex); klien mewarnai lapisan (campuran 70% ke warna tint) kecuali bagian ber-material SmoothPlastic (awan gelap tingkat 7); mahkota ikut diwarnai menurut kode (dari pembacaan kode, belum dibuktikan visual). Murni gaya.
- **Mahkota King** (`Auras.Crown`, 5 duri emas): tampil bila atribut `KingRank` = 1, pada detail penuh dan ringan.
- **LOD** (`AuraLod`): `full` = semua lapisan; `lite` = cahaya + satu emitter (+ mahkota); `none` = tanpa aura. Anggaran: desktop 8 full + 8 lite, ponsel 3 + 4, kualitas grafis rendah 2 + 3; lebih dari 150 stud tanpa aura; pemain lokal selalu full; histeresis 15% (peringkat) dan 110% (jarak) mencegah berkedip.

## Galeri per tingkat
| Tingkat | Level 1 | Level 10 | Lapisan |
|---|---|---|---|
| 1 Mortal (level 5) | ![tingkat 1](../images/aura/tier1_L5.jpg) | - | tanpa aura; napas tipis saat meditasi |
| 2 Qi Gathering | ![t2 L1](../images/aura/tier2_L1.jpg) | ![t2 L10](../images/aura/tier2_L10.jpg) | 2 emitter: kabut biru pucat di kaki + percikan biru; lampu putih kebiruan |
| 3 Foundation | ![t3 L1](../images/aura/tier3_L1.jpg) | ![t3 L10](../images/aura/tier3_L10.jpg) | cincin bilah biru berputar di tanah + emitter |
| 4 Golden Core | ![t4 L1](../images/aura/tier4_L1.jpg) | ![t4 L10](../images/aura/tier4_L10.jpg) | bola emas mengorbit (1 -> 4) + emitter + jejak |
| 5 Nascent Soul | ![t5 L1](../images/aura/tier5_L1.jpg) | ![t5 L10](../images/aura/tier5_L10.jpg) | siluet roh melayang + 2-4 bola roh + emitter |
| 6 Spirit Transformation | ![t6 L1](../images/aura/tier6_L1.jpg) | ![t6 L10](../images/aura/tier6_L10.jpg) | 8 kelopak teratai di kaki + 2-5 pedang cahaya + jejak |
| 7 Tribulation | ![t7 L1](../images/aura/tier7_L1.jpg) | ![t7 L10](../images/aura/tier7_L10.jpg) | awan gelap kecil + petir ungu acak (tidak tampak di semua bingkai) + percikan |
| 8 Immortal | ![t8 L1](../images/aura/tier8_L1.jpg) | ![t8 L10](../images/aura/tier8_L10.jpg) | lingkaran cahaya, sayap energi, pilar cahaya ke langit, 6 bola, jejak, percikan |

Level 1 sengaja redup (intensitas 0,4): di tingkat 7 level 1 hampir tidak terlihat di latar gelap; ini perilaku data, bukan galat.

## Mahkota King
![Immortal level 10 dengan mahkota King](../images/aura/tier8_L10_king_crown.jpg)

Mahkota emas 5 duri melayang di atas lingkaran cahaya (diaktifkan untuk gambar ini dengan mengatur atribut `KingRank = 1` di klien; di permainan nyata server yang mengaturnya setelah King sah).

## Warna kosmetik (pada tingkat 6, level 10)
Lima warna dijual sebagai produk sekali beli (`CosmeticAura*`); tiga warna hadiah (`frost` dari Secret Realm, `ember` dan `moonstone` dari Season Pass premium) tidak dijual.
| Warna | Id | Gambar |
|---|---|---|
| Golden Glow `#FFC83C` | gold | ![gold](../images/aura/tint_gold.jpg) |
| Crimson Flame `#FF4A5A` | crimson | ![crimson](../images/aura/tint_crimson.jpg) |
| Jade Mist `#4CD9A0` | jade | ![jade](../images/aura/tint_jade.jpg) |
| Azure Tide `#5CB4FF` | azure | ![azure](../images/aura/tint_azure.jpg) |
| Violet Storm `#B47CFF` | violet | ![violet](../images/aura/tint_violet.jpg) |
| Frostlotus Glow `#9EE7FF` (hadiah realm) | frost | ![frost](../images/aura/tint_frost.jpg) |
| Embergold Glow `#FF9A3C` (hadiah Season, tingkat 10 premium) | ember | ![ember](../images/aura/tint_ember.jpg) |
| Moonstone Halo `#D6D2FF` (hadiah Season, tingkat 30 premium) | moonstone | belum ditangkap (mirip ember: tint lavender terang) |

Memilih aura dan gelar: panel Store (tombol P), bagian "Cosmetics (style only)": lihat `docs/design/ui-panels.md`.

## Cara mengulang pengambilan gambar (MCP Studio)
1. `start_stop_play`, lalu di klien: `/tier T L` (DebugCommand), matikan `ScreenGui` pemain, buat `Part` panggung lokal di langit (mis. y=400), pindahkan karakter ke atasnya menghadap +Z.
2. `screen_capture` dengan `camera_position` ~ (0, 405.5, 16) dan `look_at_position` (0, 404.5, 0).
3. Salin berkas terbaru dari folder `tool-results` dan kecilkan: `sips -s format jpeg -s formatOptions 78 --resampleWidth 960 <src> --out docs/images/aura/<nama>.jpg`.
4. Tint: atur atribut klien `AuraTint` ke hex; mahkota: atribut `KingRank = 1`. Perubahan atribut membangun ulang aura dalam ±2 dtk.
