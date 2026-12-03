# Rencana Pengerjaan: Game Kultivasi Roblox (nama menyusul)

> **Salinan dalam repo** dari `~/.claude/plans/pasted-content-id-69ad-berikan-saya-reactive-whisper.md` (disalin 2026-12-03). **Dokumen ini adalah sumber rencana yang berlaku untuk perencanaan ke depan**; salinan di luar repo tidak lagi dipakai. Ide awal ringkas: [`ide-asli.md`](ide-asli.md).
>
> **Pembaruan status (2026-12-03)** — tabel "Status terkini" di bawah masih berhenti di M11/M12 (catatan sejarah). Keadaan sampai M14 (riwayat git):
> - M12 selesai: celah pacing ditutup, misi Qi lebih besar, Secret Realm (Frozen Lotus Hollow), Season Pass 30 tingkat.
> - M13 selesai: UI responsif, petunjuk status, simulasi misi. M14 selesai: uji 2 pemain, audit anti-eksploit lintas sistem, kunci sesi hilang = kick.
> - Setelah M14, `main` berlanjut ke **M15–M17** (peta Lembah Sekte, gameplay lebih dalam, UI modern, aset Blender). Status terbarunya ada di `CLAUDE.md` dan `docs/game-prompt.md`; rencana M15/M16 ada di `~/.claude/plans/matangkan-untuk-perancangan-game-atomic-rivest.md` (belum disalin ke repo).
> - Cabang `m15-lokal` memuat garis M15 alternatif (Secret Realm kedua + Season 2, lintasan latihan, album koleksi, berkah senior). Belum digabung ke `main`; penomoran M15-nya berbeda dari `main`.
> - Masih menunggu pemilik: place dipublikasikan + DataStore nyata, produk Robux (`robloxId = 0`), uji perangkat nyata, aset buatan sendiri, keputusan nama game. Rinciannya: [`../release-checklist.md`](../release-checklist.md).

> **Diperbarui 2026-12-03:** model 3D kini dari Blender (skrip Python, studkit dari plugin `roblox-skills`); lihat `CLAUDE.md` bagian Assets. Teks di bawah adalah sejarah.

## Context
Game Roblox baru untuk server 8 pemain (7 pemain + 1 admin). Konsep yang disetujui: **kultivasi**. Dua pola dari game acuan dipakai polanya saja, bukan disalin, dan dijadikan dua sumber Qi untuk naik tingkat:
- pola tanam: bibit berkelangkaan, ukuran acak, mutasi dari kondisi yang berganti;
- pola curi: rebut dari penjaga, reset 5 menit, latihan lari, tetas, pendapatan pasif.

Kriteria yang mengikat: simpel; banyak titik percepat dengan Robux; event baru tiap 2 minggu; naik tingkat butuh main rutin; pemain baru langsung ketagihan; semua aset dibuat sendiri (kode + Blender).

**Nama**: belum diputuskan, pemilik akan mengecek dulu. Kandidat: "King Cultivate" (usulan pemilik), "Cultivation King" (saran, tata bahasa lebih wajar), "King of Cultivation". Selama pengerjaan dipakai nama kerja, dan nama game disimpan di satu tempat (`shared/Config.GameName`) supaya penggantiannya satu baris.

## Status terkini (diperbarui 2026-11-28)

| Tahap | Status | Catatan |
|---|---|---|
| M0 Persiapan | ✅ selesai | Proyek `auroborn`, Rojo di port **34900**, repo di-push |
| M1 Data & penyimpanan | ✅ selesai + diaudit | Audit independen menemukan 2 bug penting; sudah diperbaiki (lihat M1) |
| M2 Kultivasi & aura | ✅ kode selesai, **tampilan belum diverifikasi di Studio** | Lolos typecheck, lint, dan uji Lune; belum ada yang melihat aura/adegan secara langsung |
| M2a Graphify | ✅ ditutup: **dibatalkan** | Uji Luau tidak lolos (76% berkas bersimbol, ada pemanggil hilang). Atas keputusan pemilik graphify tidak dipasang; CLI + venv dicabut (skill global bawaan pemilik tidak diubah) |
| AGSK subset | ✅ terpasang (commit lokal `e7208c5`, belum di-push) | 13 skill di `.claude/skills/`; baru termuat setelah Claude Code di-restart |
| Caveman (plugin) | ✅ terpasang, cakupan proyek, dikunci ke tag `v4.2.0` (commit lokal, belum di-push) | Dari `JuliusBrussee/caveman` (bukan `caveman-ai/caveman-code`: paket npm-nya 404 dan itu agen mandiri). Hook dan salinan terpasang diverifikasi; CLI/proksi/telemetri sengaja **tidak** dipasang. Aktif setelah restart. |
| M2b Penutupan M2 | 🟡 sebagian besar selesai (2026-11-28) | Diuji langsung di Studio lewat MCP; 1 bug nyata ditemukan dan diperbaiki; uji 2 pemain **lulus**; `AdminUserIds` **terisi dan dipindah ke `src/server/ServerConfig.luau`** (server saja; terbukti klien tidak bisa melihatnya; uji Lune menjaganya; di-push); tersisa **hanya persistensi DataStore** (butuh place yang dipublikasikan oleh pemilik) |
| M3 Pulau, kebun, toko | ✅ selesai, diuji di Studio dan diaudit (commit lokal, belum di-push) | Lihat catatan hasil M3 di bawah; tersisa persistensi DataStore, mobile, 3+ pemain |
| M4 Tungku & pil | ✅ selesai, diuji di Studio (solo) dan diaudit (commit lokal, belum di-push) | Lihat `docs/design/furnace-pills.md`; audit: 0 eksploit, 6 temuan minor diperbaiki (penjepitan "Use all", pesan galat, tombol yang pasti ditolak, panel bertumpuk, pil awal maks 1, slot di atas kapasitas) |
| M5 Sarang, penjaga, tetas | ✅ selesai, diuji di Studio (solo) dan diaudit (commit lokal, belum di-push) | Lihat `docs/design/nests-eggs.md`. Ayam + serigala; lintasan latihan **ditunda** atas keputusan pemilik. Audit: 0 eksploit, temuan minor diperbaiki |
| M6 Fenomena, mutasi, urat roh | ✅ selesai, diuji di Studio (solo) dan diaudit (commit lokal, belum di-push) | Lihat `docs/design/phenomena-vein.md`. **Keputusan terbuka**: urat 4x bisa melewati target ekonomi (ukur di M11), belum ada mitigasi akun ganda |
| M7 Rutin & pemain baru | ✅ inti selesai, diuji di Studio (solo) dan diaudit (commit lokal) | Lihat `docs/design/routine-newplayer.md`. Ditunda: album koleksi, berkah senior. Batas Qi offline 25% total Qi tingkat (ditemukan tes) |
| M8 Monetisasi | ✅ selesai, diuji di Studio lewat SIMULASI dan diaudit (commit lokal) | Lihat `docs/design/monetization.md`. **Pembelian Robux sungguhan belum terbukti** (semua `robloxId` = 0; perlu produk di Creator Dashboard + place dipublikasikan). Season Pass ditunda ke M12 |
| M9 Panel Elder, aura 5–8, kosmetik, sarang bangau/naga | ✅ selesai, diuji di Studio (solo) dan diaudit (commit lokal) | Lihat `docs/design/elder-cosmetics-auras.md`. **Belum dikerjakan: suara dan model Blender (butuh aset buatan Anda).** Gerbang admin hanya terbukti di Studio. M10 wajib memfilter admin dari peringkat |
| M10 Gelar King bulanan | ✅ selesai, diuji di Studio (periode 40 dtk, memori) dan diaudit (commit lokal) | Lihat `docs/design/king.md`. **Penyimpanan lintas-server nyata belum terbukti** (butuh place dipublikasikan); Studio memakai DataStore terpisah |
| M11 Uji & rilis (bagian yang bisa dikerjakan tanpa place/perangkat/aset) | ✅ selesai (commit lokal) | Simulasi pacing (`tools/simulate.luau`), **penyetelan Set A diterapkan** atas keputusan pemilik, uji 8 pemain tingkat 8 (server p50 16,7 ms, p99 17,7 ms, maks 27,9 ms), LOD aura, telemetri, `tools/release_check.luau`, `docs/release-checklist.md`, `docs/design/balance-m11.md`. **Belum**: uji perangkat nyata/ponsel, place dipublikasikan + persistensi, pembelian Robux nyata, ikon/thumbnail/suara/model (aset pemilik), rilis terbatas |
| M12 | belum dimulai | M12 (live-ops) berikutnya; keputusan terbawa: perkuat penguat bermain aktif |

**Repo**: `origin/main` = `48a9200` (M0–M2, di-push). `main` lokal = `9cab5f5`, **2 commit di depan dan belum di-push**: `e7208c5` (subset AGSK) dan `9cab5f5` (`CLAUDE.md` proyek). **CCGS sudah dihapus**: cabang `chore/install-ccgs` (`cab86ca`, tidak pernah di-push) dihapus; yang berguna darinya (aturan Roblox, perintah verifikasi, kebijakan git) diselamatkan ke `CLAUDE.md` tanpa impor CCGS. Pemulihan darurat: `git branch chore/install-ccgs cab86ca` (selama reflog masih ada).

**Keputusan sejak rencana disetujui**
1. **Kebijakan git**: commit per tahap selesai; **push hanya bila pemilik meminta** (di M1 dan M2 saya push tanpa diminta tiap kali; mulai sekarang tidak).
2. **Kerangka AI (CCGS vs awesome-gamedev-agent-skills)**: dibandingkan di bagian "Alat bantu AI" di bawah. Rekomendasi: pakai subset Roblox dari *awesome-gamedev-agent-skills*; CCGS tidak dipakai sebagai kerangka utama.
3. **Gerbang verifikasi tiap tahap** (sudah terbukti efektif di M1/M2): `stylua --check`, `selene`, `./tools/typecheck.sh`, `lune run tools/test/run.luau`, `rojo build`, lalu satu agen audit independen sebelum tahap ditutup.
4. **Koreksi angka**: kumulatif sampai Immortal selesai ±**73** hari (bukan 75); lihat tabel target kecepatan.
5. **Penyeimbangan awal** (M1): harga jual herbal ≥ 1,6× harga bibit; Qi dasar binatang ≤ 15% laju tingkat tempat ia terbuka. Keduanya dijaga uji otomatis.
6. **Graphify** (https://github.com/Graphify-Labs/graphify) dipasang lokal dan diterapkan ke proyek sebelum lanjut, sebagai peta pengetahuan kode untuk audit dan pencarian; syarat dan risikonya di langkah M2a.

## Desain

### Loop inti
```
Kebun herbal ──► tungku ──► pil Qi (lonjakan)      ─┐
                                                    ├─► level 1–10 ─► terobosan ─► tingkat baru + aura baru
Curi telur ──► tetas ──► binatang roh ──► Qi/detik ─┘
```
Mata uang: **Qi** (pengalaman kultivasi) dan **Spirit Stone** (belanja di toko).

### Tingkat kultivasi — 8 saat rilis, masing-masing 10 level
| # | Tingkat | Aura | Yang terbuka |
|---|---|---|---|
| 1 | Mortal | Belum ada; napas tipis saat meditasi | Kebun 4 petak, sarang ayam roh |
| 2 | Qi Gathering | Kabut putih di kaki | Tungku pil |
| 3 | Foundation | Cincin cahaya biru berputar di tanah | Sarang serigala roh |
| 4 | Golden Core | Bola emas mengorbit, jejak langkah bercahaya | Petak & slot tetas tambahan |
| 5 | Nascent Soul | Siluet roh melayang di belakang | Sarang bangau roh |
| 6 | Spirit Transformation | Kelopak teratai + pedang cahaya mengorbit | Terbang rendah di atas pedang |
| 7 | Tribulation | Petir ungu di tubuh, awan gelap kecil | Sarang naga muda |
| 8 | Immortal | Lingkaran cahaya, sayap energi, langit sekitar berubah warna | Puncak gunung |

- Per level, aura makin terang dan lebar. Tingkat lebih tinggi juga menambah kecepatan lari.
- **Terobosan** (level 10 → tingkat berikutnya): butuh Pil Terobosan, punya peluang gagal dan jeda coba lagi. Adegan: langit gelap, petir, ledakan cahaya; terlihat se-server; pemain di dekatnya dapat sedikit Qi.

### Sistem
- **Kebun**: toko bibit dengan stok berganti; 6 kelangkaan; timer tumbuh; ukuran acak (makin besar makin jarang, makin bernilai). Panen dijual jadi Spirit Stone atau diracik.
- **Fenomena langit** (berganti berkala: Spirit Rain, Blood Moon, Aurora, Thunderstorm, Eclipse langka): herbal yang sedang tumbuh bisa bermutasi → pengali nilai.
- **Tungku**: herbal → pil Qi / Pil Terobosan (timer).
- **Sarang**: dijaga induk binatang roh; terisi ulang tiap 5 menit dengan lonceng se-server; zona per tingkat. Tertangkap = telur jatuh dan bisa dipungut pemain lain.
- **Tetas**: telur punya kelangkaan & ukuran; makin besar makin lama; binatang menghasilkan Qi/detik.
- **Latihan**: lintasan lari (kecepatan). **Urat roh**: titik meditasi ber-Qi tinggi yang berpindah tiap 5 menit, diperebutkan.
- **Rutin**: Qi offline maks 8 jam; login beruntun; 3 misi harian; misi mingguan; album koleksi; season pass 4 minggu.
- **Pemain baru**: 5 menit pertama diatur (bibit 10 detik → pil → terobosan pertama dijamin berhasil); tingkat 1–3 di sesi pertama; bonus 2x selama 3 hari; **berkah senior** (pemain tingkat tinggi memberi bonus Qi ke pemula di dekatnya dan mendapat poin jasa).
- **Admin**: slot ke-8, panel "Elder", tidak ikut bersaing dan tidak masuk peringkat.

### Gelar King bulanan
- **Penentuan**: Qi terbanyak yang dikumpulkan **dalam bulan itu** (bukan total), lintas server; reset tiap tanggal 1 (UTC), jadi pemain baru bisa bersaing.
- **Patung**: di hub setiap server, patung emas avatar sang King di atas alas dengan aura mahkota, nama, bulan, jumlah Qi. Dua alas kecil untuk peringkat 2–3.
- **Papan peringkat** di samping patung: 10 besar bulan ini, posisi sendiri, hitung mundur.
- **Hadiah**: gelar King + aura mahkota selama menjabat; lencana permanen "Former King"; peringkat 2–10 dapat gelar dan Spirit Stone.
- **Hall of Kings**: dinding nama semua King terdahulu.
- **Upacara** singkat di semua server saat pergantian.
- **Pengaman**: Qi dihitung di server; pemenang baru tampil setelah dikonfirmasi admin di panel Elder.

### Target kecepatan (disetujui)
| Tingkat | Lama menyelesaikan | Kumulatif | Total Qi (M1) | Laju Qi/jam yang harus dicapai sistem lain |
|---|---|---|---|---|
| Mortal | 5 menit | 5 menit | 100 | 1.200 |
| Qi Gathering | 25 menit | 30 menit | 1.000 | 2.400 |
| Foundation | ±2 jam | ±2,5 jam | 10.000 | 5.000 |
| Golden Core | 3 hari | ±hari 3,1 | 75.000 | 10.000 |
| Nascent Soul | 7 hari | ±hari 10,1 | 350.000 | 20.000 |
| Spirit Transformation | 14 hari | ±hari 24,1 | 1.400.000 | 40.000 |
| Tribulation | 21 hari | ±hari 45,1 → masuk Immortal | 4.200.000 | 80.000 |
| Immortal level 1–10 | ±4 minggu | ±hari 73,1 | 11.200.000 | 160.000 |

Kolom kumulatif dikoreksi dari rencana awal (±75 hari): tiga tingkat awal selesai dalam kurang dari sehari. Kolom laju Qi/jam dihitung oleh `Realms.expectedQiPerHour` (asumsi pemain gratis ±2,5 jam efektif/hari termasuk Qi offline); inilah target yang harus dicapai kebun, binatang, dan meditasi, dan baru diseimbangkan penuh di M11.

Masuk Immortal: gratis rutin (1–2 jam/hari) ±6–7 minggu; sangat aktif ±3–4 minggu; Robux berat ±10–14 hari. Percepatan Robux dibatasi ±3–4x lewat harga percepat yang naik per tingkat, stok bibit langka terbatas per isi ulang, dan jeda terobosan minimum mulai tingkat 5.

### Produk Robux
| Titik tunggu | Sekali pakai | Game pass permanen |
|---|---|---|
| Timer tumbuh / tungku / tetas | Selesaikan sekarang; semua slot | Slot tambahan; timer 25% lebih cepat |
| Stok toko | Isi ulang sekarang | Lihat stok berikutnya |
| Reset sarang | Isi ulang untuk seluruh server (nama diumumkan) | Bawa 2 telur |
| Tertangkap penjaga | Jimat pelindung; ramuan lari 10 menit | Lari +20% |
| Fenomena langit | Panggil fenomena pilihan (seluruh server) | — |
| Terobosan | Coba lagi sekarang; jimat anti-gagal | — |
| Qi | 2x Qi 15 menit; paket Spirit Stone | Meditasi otomatis; offline 16 jam |
| Hasil acak | Ramuan hoki 15 menit | Hoki +10% |
| Tampilan | Warna aura, bentuk pedang, gelar | Season pass premium |

Tingkat kultivasi tidak dijual. Peluang hasil acak ditampilkan; produk acak berbayar dimatikan bila `PolicyService` melarang.

### Live-ops
- Tiap 2 minggu: **Secret Realm** — zona sementara berisi 1 penjaga, 5–8 herbal/binatang, 1 mutasi, 1 aura/gelar terbatas; setelah selesai isinya pensiun jadi koleksi.
- Tiap 2–3 bulan: tingkat kultivasi baru.
- Bertahap: tukar-menukar → sekte → turnamen → kesengsaraan langit bersama.

## Alat bantu AI: CCGS vs awesome-gamedev-agent-skills (AGSK)

Dua repo pihak ketiga dibaca (clone ke folder sementara, tidak dijalankan):

| | **CCGS** v1.3.0 (Donchitos) | **AGSK** (gamedev-skills) |
|---|---|---|
| Dukungan Roblox | Tidak ada (Web, Godot, Unity, Unreal) | 8 skill Roblox: `luau`, `datastores`, `networking`, `physics`, `characters`, `ui`, `studio-workflow`, `simulator-economy` |
| Jenis | Kerangka proses: 49 agen, 78 skill, 18 hook, aturan izin | 79 skill pengetahuan + 1 router; tanpa hook dan agen |
| Dampak ke proyek | Besar (mengubah `CLAUDE.md`, izin, aturan tulis) | Kecil (dimuat hanya saat relevan) |
| Lisensi | MIT | Apache-2.0 |

**Keputusan (DISETUJUI dan DIPASANG 2026-11-28, commit lokal `e7208c5`)** — pemasangan: salin 13 folder skill (router, 8 `roblox-*`, `save-systems`, `game-feel`, `game-ui-ux`, `performance-optimization`) ke `.claude/skills/` proyek tanpa folder `agents/`; LICENSE dan NOTICE Apache-2.0 + `README.md` asal-usul disimpan di sana. Skrip Lune dan seluruh teks sudah ditelaah (tanpa jaringan, tanpa tulis berkas, tanpa perintah berisiko atau instruksi menyelundup).
- **Utama: AGSK, hanya subsetnya**: router + 8 skill `roblox-*` (±143 KB) + skill lintas-mesin yang relevan (`save-systems`, `game-feel`, `game-ui-ux`, `performance-optimization`). Alasan: satu-satunya yang punya skill Roblox; alat yang dirujuknya sama dengan yang sudah kita pakai (Rojo 7.7.1, selene 0.32.0, luau-lsp 1.70.1, Lune); skill `roblox-datastores` memuat praktik yang baru kita temukan lewat audit M1.
- **CCGS: tidak dijadikan kerangka utama.** Cabang `chore/install-ccgs` tidak di-merge. Bila nanti butuh dokumen desain formal, ambil sebagian kecil atau pakai skill `game-docs` dari AGSK.
- **Cara pasang AGSK** (pilih saat M2b): plugin `claude plugin install other-engines@awesome-gamedev-agent-skills` + `router`, atau salin hanya folder skill yang dipilih ke `.claude/skills/` proyek. Skrip Lune bawaan skill (mis. `scripts/balance.luau`) **dibaca dulu sebelum dijalankan**.

**Batasan penilaian ini**: baru 3 skill Roblox dibaca penuh (`luau`, `datastores`, `simulator-economy`) plus referensi `studio-mcp`; lima lainnya belum. Klaim evaluasi AGSK (routing 98,7%) ditulis sendiri oleh pengembangnya dan belum diverifikasi; berkas hasil mereka menyatakan Roblox Studio tidak dijalankan. README AGSK memuat iklan sponsor (diklaim tidak memengaruhi router).

**Pemakaian per tahap (setelah terpasang; isi skill diverifikasi saat dipakai)**
| Tahap | Skill yang dibuka |
|---|---|
| M3 kebun/toko | `roblox-simulator-economy` (kurva biaya, pacing, peluang telur/ukuran), `roblox-datastores` |
| M5 sarang/penjaga | `roblox-networking`, `roblox-characters`, `roblox-physics` |
| M7–M8 rutin & Robux | `roblox-datastores`, `roblox-networking`, `save-systems` |
| M9 UI & panel | `roblox-ui`, `game-ui-ux`, `game-feel` |
| Tiap tahap | `roblox-luau` (pola kode), `roblox-studio-workflow` (bukti uji di Studio) |

## Cara membuat aset (semua sendiri)
| Jenis | Cara | Alat |
|---|---|---|
| Kode | Berkas Luau ditulis Claude, disinkronkan ke Studio | Rojo, Rokit, Wally, Luau LSP, StyLua, Selene, Git |
| Peta | Skrip pembangun (Part/Terrain), bisa diulang | Luau |
| Model 3D | Skrip Python di `assets/blender/models/` (studkit, plugin `roblox-skills`), dibangun headless di Blender, keluaran `mesh.json`/FBX | Blender → Studio (EditableMesh dari `mesh.json` atau File > Import 3D) |
| Animasi makhluk | Dengan kode (tween/Motor6D) | Luau |
| Efek | ParticleEmitter, Beam, Trail, Highlight, PointLight, Lighting; dirakit dari tabel data | Roblox Studio |
| Tekstur partikel & ikon | Gambar kecil hitam-putih, diwarnai di engine | Krita |
| UI | Dibangun dengan kode | Luau |
| Suara | Sintetis dan rekaman sendiri | jsfxr, Audacity |

Gaya: low-poly kotak, palet terbatas; efek cahaya yang jadi daya tarik. Avatar pemain memakai avatar Roblox masing-masing.

**Software efek**: (1) Roblox Studio bawaan — wajib dan cukup untuk rilis; (2) Krita, gratis — wajib untuk tekstur partikel; (3) Blender, gratis — mulai M9 untuk cincin, kubah, sayap energi, dan flipbook; (4) EmberGen, berbayar — opsional setelah rilis.

### Daftar aset rilis pertama
- **Dunia**: pulau pemain (1 model ×7), hub, gunung sarang 4 zona, lintasan latihan, alas meditasi, penanda urat roh, gerbang Secret Realm.
- **Bangunan**: kios toko, petak kebun, tungku, altar tetas, altar terobosan, papan misi, alas patung King ×3, dinding Hall of Kings, papan peringkat.
- **Herbal**: 12 jenis (2 per kelangkaan); tumbuh & ukuran pakai skala, mutasi pakai warna + partikel.
- **Binatang roh**: 4 jenis (ayam, serigala, bangau, naga muda); model yang sama untuk induk penjaga (besar) dan peliharaan (kecil).
- **Barang**: telur (1 model), pil (1 model), pedang terbang, jimat, mahkota.
- **Tekstur partikel**: titik lembut, cincin, kelopak, percikan, kilat, kabut, bintang, rune.
- **Suara**: lonceng reset, panen, tetas, naik level, petir terobosan, tertangkap, beli, penobatan.

## Langkah pengerjaan
Tiap tahap berakhir dengan sesuatu yang bisa dimainkan dan satu commit Git. Lokasi proyek: `/Users/eko/project/roblox/auroborn`, repo `git@github.com:lazycoder90/auroborn.git`.

**M0 — Persiapan** ✅ SELESAI
- *Hasil*: Rojo di port 34900 (supaya tidak bentrok dengan proyek lama `MasterStealAnEgg` dan `copyStealAnEgg`); `rokit.toml` berisi Rojo, StyLua, Selene, Lune, luau-lsp. **Wally ditunda**: binary-nya untuk Intel dan butuh Rosetta (`softwareupdate --install-rosetta`); belum ada dependensi. Commit awal sudah di GitHub.
- *Rencana asli*:
- Buat folder proyek baru: `/Users/eko/project/roblox/auroborn` (nama kerja mengikuti nama repo).
- `git init` (cabang `main`), remote `origin` = `git@github.com:lazycoder90/auroborn.git`.
- Rokit + Rojo, Wally, StyLua, Selene (`rokit.toml`); `wally.toml`, `selene.toml`, `stylua.toml`, `.gitignore`, `README.md`.
- Struktur: `default.project.json`, `src/server`, `src/client`, `src/shared`, `assets/blender`, `assets/textures`, `tools/`.
- Skrip uji: server mencetak pesan saat mulai, klien menampilkan nama game dari `shared/Config`.
- `rojo build` untuk memastikan proyek sah; commit awal; **push ke `origin main`**.
- Pemilik: pasang plugin Rojo di Studio lalu sambungkan ke `rojo serve`.
- Selesai jika: `rojo build` berhasil, commit awal ada di GitHub, dan skrip uji jalan di Studio.

**M1 — Data, angka, penyimpanan** ✅ SELESAI (diaudit independen)
- *Hasil*: semua tabel data, `Remotes`, `PlayerData` (kunci sesi, autosave, fallback Studio), uji Lune. Audit menemukan dan memperbaiki: race saat pemain keluar lalu masuk lagi ke server yang sama, penyimpanan saat keluar tanpa retry, sesi bocor bila keluar saat memuat, fallback Studio yang bergantung pada teks error, versi data yang bisa turun, dan ekonomi herbal yang rugi di ukuran Runt.
- *Belum terbukti*: persistensi data nyata. Perlu uji manual di Studio dengan place yang dipublikasikan dan *Enable Studio Access to API Services* aktif (keluar–masuk cepat, `createdAt` tidak boleh berubah).
- *Rencana asli*:
- `shared/Config` (nama game, konstanta) dan `shared/Data/`: `Realms`, `Herbs`, `Beasts`, `Mutations`, `Phenomena`, `Products`.
- Tabel angka: Qi per level (8×10) mengikuti target kecepatan, peluang kelangkaan & ukuran, pengali mutasi, durasi timer, peluang terobosan, harga.
- `server/PlayerData`: profil dengan DataStore, kunci sesi, simpan berkala dan saat keluar.
- `shared/Remotes`: satu pintu RemoteEvent; server selalu memvalidasi.
- Selesai jika: data bertahan setelah keluar-masuk.

**M2 — Kultivasi & aura** (daya tarik utama, paling awal) ✅ KODE SELESAI, tampilan belum diverifikasi
- *Hasil*: `CultivationMath` (murni, teruji), `Cultivation` (Qi, meditasi, terobosan, bonus saksi), `DebugCommands` (`/qi /tier /ready /pill /cooldown /resetme`), `AuraController` (aura tingkat 1–4), `BreakthroughScene`, `CultivationHud`. Efek memakai tekstur partikel bawaan Roblox sebagai pengganti sementara. Pemeriksaan tipe penuh lewat `tools/typecheck.sh`.
- *Bug yang ditemukan sendiri saat menulis*: `BindableEvent` menyalin tabel (sinyal `Loaded` kini hanya mengirim pemain); lampu/attachment aura tidak ikut terhapus saat dibangun ulang; event pertama bisa terkirim sebelum HUD siap (HUD kini meminta snapshot sendiri).
- *Belum terbukti*: semua yang visual (posisi aura di kaki, kecepatan putaran, kegelapan layar saat terobosan) dan sinkronisasi 2 klien.
- *Rencana asli*:
- `server/Cultivation`: Qi, level, terobosan, jeda gagal.
- `client/AuraController`: efek per tingkat dari data, intensitas per level, terlihat pemain lain.
- `client/BreakthroughScene`: adegan terobosan + pengumuman server.
- `server/DebugCommands` (khusus admin): beri Qi, set tingkat — dipakai untuk uji di semua tahap.
- Aura tingkat 1–4.
- Selesai jika: tingkat dinaikkan lewat perintah uji dan auranya berubah di 2 klien.

**M2a — Graphify: pasang lokal dan terapkan ke proyek** ⚠️ DIKERJAKAN SEBAGIAN (2026-11-28)

*Hasil pelaksanaan*
- ✅ Langkah 1–3: cadangan dibuat; **`brew install uv` gagal** (folder Homebrew bukan milik akun, solusinya `sudo chown -R /opt/homebrew`; **tidak dijalankan**, di luar yang disetujui). Diganti dengan jalur setara tanpa hak khusus: venv di `~/.local/share/graphify/venv` + `graphifyy==0.9.122` + symlink `~/.local/bin/graphify`. `graphify install --platform claude` memperbarui skill 0.9.114 → 0.9.122; `~/.claude/CLAUDE.md` dan `settings.json` tidak berubah.
- ✅ Langkah 4–6: graf kode-saja dibangun offline (121 node, 186 edge) dan diuji.
- ❌ **Gerbang Luau gagal**: 23 dari 27 berkas galat sintaks (grammar Lua tidak mengenal `type`, anotasi tipe, `::`, interpolasi, dst.); hanya 19/25 berkas `.luau` (76%) menghasilkan simbol, ±77 dari ±106 fungsi. Simbol penting hilang: `PlayerData.tryLoad/save/replicate`, `Remotes.event`. Hubungan yang ditemukan **benar**, tetapi **tidak lengkap**: `DebugCommands.luau:47` yang memanggil `grantQi` tidak tercatat, sehingga kueri "siapa yang memanggil X" tampak lengkap padahal bolong.
- ⛔ Langkah 7–9 **tidak dikerjakan** sesuai aturan gerbang (tidak ada hook, `CLAUDE.md`, atau commit). Hasil percobaan (`graphify-out/`, `.graphifyrc`, `.graphifyignore`) dihapus; cabang `chore/graphify` dihapus; `main` bersih di `48a9200`.
- **Mengapa `graphify-out/` dihapus**: deskripsi skill `/graphify` mewajibkan kueri graf lebih dulu bila folder itu ada; graf yang bolong akan menyesatkan.
- Keadaan global yang tersisa: CLI `graphify` 0.9.122 (venv + symlink) dan skill global v0.9.122. Pembatalan: hapus `~/.local/share/graphify` dan `~/.local/bin/graphify`.

*Opsi lanjutan (belum diputuskan)*: (a) pakai graphify hanya untuk dokumen/PDF, bukan kode Luau; (b) ratakan sintaks Luau ke Lua sebelum diparse (mis. alat `darklua`, perlu alat baru dan belum terbukti memperbaiki hasil); (c) tunggu dukungan Luau resmi dan ulangi uji; (d) cabut seluruhnya. Rekomendasi: (a) atau (c); jangan mengandalkan graf untuk kode saat ini.

*Rencana asli (untuk catatan)*

*Temuan penyelidikan (hanya baca)*
- Skill `/graphify` **sudah ada** di `~/.claude/skills/graphify` (v0.9.114), tetapi **paket Python-nya belum terpasang** (tidak ada perintah `graphify`). Versi terbaru di PyPI: 0.9.122.
- Syarat: Python **3.11.5–3.14** dan `uv` (atau `pipx`). Mesin ini: Python sistem 3.9.6 (terlalu lama), Homebrew `python3.12` ada, `uv`/`pipx`/`gh` belum ada, `brew` ada.
- Asal paket terverifikasi: PyPI `graphifyy` (dua "y") → repo `Graphify-Labs/graphify`; `pyproject.toml` repo bernama/berversi sama; Apache-2.0; 288 rilis, rilis terakhir hari ini.
- Privasi: kode diproses lokal (tree-sitter), tanpa telemetri. Satu catatan: setiap `query/path/explain` dicatat di `~/.cache/graphify-queries.log` (bisa dimatikan dengan `GRAPHIFY_QUERY_LOG_DISABLE=1`). Dokumen/gambar memakai model sesi untuk ekstraksi semantik, jadi kita pakai **mode kode saja** (`--code-only`, tanpa kunci API, offline). Tawaran layanan berbayar di README (app.graphify.com) diabaikan.
- **Risiko utama**: README tidak menyebut **Luau**; paket hanya membawa `tree-sitter-lua`, dan kode kita memakai sintaks Luau (`export type`, anotasi tipe, `::`, interpolasi string). README sendiri memperingatkan: berkas yang diparse sebagai bahasa yang salah "tampak terisi tetapi simbol aslinya hilang". Maka dukungan Luau **diuji dulu** dan integrasi hanya dilanjutkan bila lolos.

*Langkah (dikerjakan setelah rencana disetujui)*
1. **Cadangan**: salin `~/.claude/skills/graphify/` dan `~/.claude/CLAUDE.md` ke folder sementara, karena `graphify install` bisa memperbaruinya.
2. **Pasang CLI**: `brew install uv` (mengubah sistem: menambah formula Homebrew; alternatif `brew install pipx`), lalu `uv tool install graphifyy --python 3.12`. Periksa `graphify --version` = 0.9.122.
3. **`graphify install`** (global, memperbarui skill ke versi CLI). Laporkan perbedaan isi `~/.claude/skills/graphify` dan `~/.claude/CLAUDE.md` sebelum/sesudah.
4. **Cabang baru `chore/graphify` dari `main`** di `auroborn` (cabang `chore/install-ccgs` tidak disentuh). Buat `.graphifyrc` (`language.luau=lua`), `.graphifyignore` (`assets/`, keluaran build), dan tambahkan `graphify-out/` ke `.gitignore` (graf bisa dibangun ulang kapan saja).
5. **Bangun graf offline**: `GRAPHIFY_BACKEND=none graphify extract . --code-only`.
6. **Uji dukungan Luau (gerbang keputusan)**:
   - semua berkas `.luau` di `src/` dan `tools/test/` terindeks (≈25 berkas);
   - simbol kunci muncul: `Cultivation.grantQi`, `CultivationMath.addQi`, `PlayerData.start`, `Remotes.event`, `Realms.qiForLevel`;
   - hubungan benar dan cocok dengan `grep`: `graphify query "siapa yang memanggil grantQi"`, `graphify path "DebugCommands" "CultivationMath"`;
   - **lolos** bila fungsi dari ≥90% berkas terdeteksi dan jawabannya cocok dengan `grep`.
   - **gagal** (sintaks Luau tidak terparse): coba pemetaan bahasa lain; bila tetap gagal, **laporkan apa adanya dan berhenti di langkah ini** (tidak memasang hook, tidak mengklaim berhasil).
7. **Integrasi Claude Code** (hanya bila lolos): `graphify claude install` mode lunak, **tanpa `--strict`**. Ini menulis bagian di `CLAUDE.md` proyek dan hook `PreToolUse` di `.claude/settings.json` yang mengingatkan memakai graf sebelum Read/Grep (gagal terbuka, batas 2 detik). Git hook otomatis (`graphify hook install`) **tidak** dipasang kecuali diminta.
8. **Alur kerja**: `graphify update .` (inkremental, offline) ditambahkan ke gerbang verifikasi akhir tiap tahap; `graphify query/path/explain` dipakai saat audit dan saat meninjau dampak perubahan sebelum M3.
9. **Commit lokal** di `chore/graphify` (`.graphifyrc`, `.graphifyignore`, `.gitignore`, `CLAUDE.md`, `.claude/settings.json`); `graphify-out/` tidak di-commit; **tidak di-push**.
10. **Pembatalan**: `graphify claude uninstall` atau `graphify uninstall --purge`, lalu hapus cabang.

*Catatan*: hook dan `CLAUDE.md` baru aktif setelah Claude Code di-restart (bisa digabung dengan restart di M2b). Bila cabang CCGS suatu hari di-merge, `CLAUDE.md` dan `.claude/settings.json` akan bentrok dengan hasil graphify; keputusan saat ini: CCGS tidak di-merge, dan bagian berguna dari `CLAUDE.md` buatan saya (aturan Roblox, perintah verifikasi) diambil secukupnya ke cabang graphify saat M2b.
- Selesai jika: `graphify --version` benar, uji Luau lolos dengan angka yang dilaporkan (atau kegagalannya dilaporkan jujur), dan `graphify query` menjawab sesuai `grep`.

**M2b — Penutupan M2 & persiapan M3** 🟡 SEBAGIAN BESAR SELESAI (2026-11-28, diuji lewat MCP Studio di "Place2", Play solo)

*Terbukti di Studio (dengan angka/gambar)*: skrip tersinkron dan versi terbaru; fallback Studio langsung (1 percobaan, lalu data memori); HUD benar (Mortal L1/10, Qi 0/3, Pil 1 → pil awal masuk data asli); perintah debug lewat remote (`/tier`, `/ready`, `/pill`) divalidasi server dan atribut tereplikasi; aura tingkat 2/3/4 terbentuk benar dan **tidak menumpuk** saat berganti (lampu tetap 1); tingkat 4 level 1 = 1 bola/kecerahan 0,52 vs level 10 = 4 bola/1,3; terobosan end-to-end (percobaan kedua ditolak `busy`, karakter beku `WalkSpeed 0`, layar menggelap, adegan **7,0 dtk**, 15 petir × 7 segmen, 1 gelombang kejut, hasil Tingkat 1→2 level 1, kecepatan pulih 16); meditasi (+1,0 Qi ≈ 5,6 dtk sesuai rumus, berhenti otomatis saat bergerak); konsol bersih dari galat kode kita.

*Bug nyata yang ditemukan hanya karena diuji di Studio*: **seluruh tekstur partikel `.dna` gagal dimuat** (`AssetFetchStatus.Failure`; asumsi "tekstur bawaan Roblox" di rencana salah). Yang berlaku `.dds` (`sparkles_main.dds`, `smoke_main.dds`, `fire_main.dds` = Success). Diperbaiki + uji regresi Lune (terbukti bisa gagal lewat mutasi). Selain itu: `LightEmission` tinggi membuat partikel hilang di latar terang; material Neon menggeser warna (RGB 205,100,10 tampil oranye; 235,125,15 tampil emas). Nilai tingkat 2–4 disetel dari tangkapan layar langsung.

*Belum terbukti / butuh pemilik*: (1) ~~**2 pemain**~~ **SUDAH TERBUKTI** (lihat "Uji 2 pemain" di bawah); (2) **persistensi DataStore** (place belum dipublikasikan); (3) `Config.AdminUserIds`; (4) petir/percikan terlihat bagus di mata Anda? (penilaian estetika); (5) lingkungan terang membuat aura kurang dramatis — pertimbangkan suasana senja/malam (Lighting/Atmosphere) di M3; (6) peringatan Studio "Assistant plugin version changed... restart Studio" tidak terkait kode kita.

*Uji 2 pemain (2026-11-28, `StudioTestService:ExecuteMultiplayerTestAsync(2)` lewat MCP, harness skrip server + klien sementara yang memanggil kode produksi `Cultivation.refresh/attemptBreakthrough`; sudah dihapus dan hierarki Edit dicek bersih)*: aura pemain lain terlihat di klien lawan (Player2 T4 L10: 5 bagian rig = 4 bola + jejak, 1 lampu, 2 emitter; Player1 T2 L5: 3 emitter, 1 lampu); adegan terobosan terlihat di **kedua** klien (spanduk "Player2 is breaking through...", kontras 0,2, **15 petir** di tiap klien); setelah terobosan aura dibangun ulang tanpa menumpuk (lampu 1, emitter 3 di kedua klien; hasil server `2/1`); **bonus saksi**: Qi Player1 0 → 3,65 = 5% × biaya level 5 T2 (diharapkan 3,65). Satu sampel kecerahan layar (0,09 vs −0,20) konsisten dengan kilatan petir tetapi tidak dibuktikan terpisah. Tidak diuji: pemain keluar di tengah adegan, 3+ pemain, perangkat mobile.

*Catatan teknis*: plugin Rojo di Studio terputus dari server yang baru (`Rojo-Warn: Disconnected`); skrip `Auras`, `AuraController`, `BreakthroughScene` di Studio sudah **disamakan persis** dengan berkas (diverifikasi checksum), jadi tidak akan bentrok saat Rojo disambungkan lagi. `main` lokal 1 commit di depan `origin/main` (belum di-push).

*Rencana asli langkah ini*:
Pemilik:
1. Restart Claude Code dari folder `auroborn` (sekaligus menyambungkan MCP Studio; `StudioMCP` kini ada). Di Studio, bila perlu aktifkan *Enable Studio as MCP server* (Assistant → Manage MCP Servers).
2. Uji M2 di Studio: Play → `/pill 3`, `/tier 2 5`, `/ready`, tombol **Breakthrough**; lihat aura tiap tingkat (`/tier 2`, `/tier 3`, `/tier 4`, lalu `/tier 4 1` vs `/tier 4 10`); tekan **M** untuk meditasi; 2 pemain lewat Test → Local Server (aura dan adegan terlihat di layar pemain lain). Laporkan yang janggal (posisi, kecepatan, kegelapan); semua angka ada di `src/shared/Data/Auras.luau`.
3. Uji persistensi M1 (place dipublikasikan, akses API Studio aktif).
4. ~~Pasang subset AGSK~~ dan ~~nasib cabang CCGS~~ sudah selesai (CCGS dihapus, `CLAUDE.md` proyek ditambahkan).
5. Isi `Config.AdminUserIds` dengan UserId admin.

Claude (setelah restart): bila MCP Studio tersambung, uji langsung dengan `execute_luau` + `get_console_output`; perbaiki temuan uji M2; jalankan gerbang verifikasi dan agen audit untuk M2; baru mulai M3.
- Selesai jika: M2 terlihat benar di Studio (atau daftar perbaikannya jelas) dan persistensi M1 terbukti.

**M3 — Pulau, kebun, toko** ✅ SELESAI (2026-11-28)
- *Hasil*: `World` (suasana senja, hub, kios, lapak, 8 pulau), `Shop` (stok se-server + batas per pemain, rotasi 5 menit deterministik), `Garden`, `Limiter`, modul murni `ItemKey`, `GardenMath`, `ShopMath`, `GardenActions`, `InventorySanitize`, `SeededRandom`, `NumberFormat`; klien `GardenState`, `PlotVisuals`, `GardenUi`; perintah debug `/stones /seed /grow`; ringkasan desain `docs/design/garden-shop.md`. 319 pemeriksaan Lune (termasuk fuzz 300x120 aksi acak dan simulasi ekonomi); typecheck penuh, lint, dan format bersih.
- *Terbukti di Studio*: dunia dan penugasan pulau; beli/tanam/panen/jual (sukses + puluhan masukan jahat ditolak tanpa mengubah data); pembatas laju (60 permintaan -> 10 dijawab); timer tumbuh nyata; pembukaan petak lewat tingkat; UI toko; bantuan darurat; **2 pemain** (stok bersama turun sama, batas pribadi independen, tanaman pemain lain terlihat tanpa prompt); **rotasi stok sungguhan** (tepat di detik prediksi, identik di kedua klien, hitungan beli reset).
- *Bug yang hanya ketahuan karena diuji*: (1) klien tidak merender petak sama sekali karena jeda tetap 0,5 dtk sebelum memindai (diganti pendaftaran reaktif); (2) jebakan ekonomi Runt (40% pemain miskin terjebak) dan, dari audit, versi yang lebih halus: toko tanpa bibit terjangkau (bantuan kini dinilai terhadap bibit termurah yang tersedia bagi pemain itu); (3) `GardenActions.sell` dengan NaN menjual semuanya (tak terjangkau dari remote, tetapi cacat); (4) uji seed non-linear awalnya kosong (mutasi tidak membuatnya gagal), diperbaiki dan dibuktikan.
- *Audit independen*: 0 kritis; temuan penting/minor diperbaiki (lihat commit); keterbatasan yang dibiarkan dicatat di dokumen desain (jarak dibaca dari klien, batas per server, stok masa depan bisa dihitung).
- *Belum terbukti*: persistensi DataStore, mobile, 3+ pemain, skenario sold-out langsung (hanya via uji murni), dan penilaian visual (dunia sangat gelap, tanaman masih bola pengganti).
- *Rencana asli (untuk catatan)*:
- **Sebelum kode**: tabel ekonomi kebun/toko diperiksa dengan kalkulator pacing (skill `roblox-simulator-economy`, Lune): harga bibit, waktu tumbuh, nilai jual, stok toko, dan laju Qi/jam tingkat 1–3 (1.200–5.000). Ringkasan desain sistem (rumus, kasus tepi) ditulis singkat di `docs/` dan disetujui pemilik.
- Skrip pembangun peta (hub + 7 pulau), pembagian pulau.
- `server/Shop` (stok berganti; pembelian hanya membawa id, server yang mencari harga), `server/Garden` (timer berbasis waktu server, ukuran acak lewat `Sizes.weightedEntries` + `WeightedRandom`, panen, jual). Semua perubahan inventori lewat `PlayerData.get`.
- Logika murni (harga, ukuran, panen) di modul tanpa layanan Roblox + uji Lune.
- Model: petak, kios, 4 herbal pertama.
- Selesai jika: beli → tanam → panen → jual berjalan dan tersimpan; gerbang verifikasi + agen audit lolos.

**M4 — Tungku & pil** ✅ SELESAI (2026-11-28)
- *Hasil*: lihat `docs/design/furnace-pills.md`. Belum terbukti: persistensi DataStore, mobile, 2+ pemain khusus tungku.
- `server/Furnace`; pakai pil → Qi.
- Selesai jika: kebun → pil → level → terobosan bisa dimainkan utuh.

**M5 — Sarang, penjaga, tetas** ✅ SELESAI (2026-11-29; lintasan latihan ditunda)
- *Keputusan pemilik*: tertangkap = telur kembali ke sarang; bawa 1 telur, masuk tas dulu; ayam + serigala. Belum terbukti: 2+ pemain berebut sarang, mobile, DataStore.
- `server/Nest`, `server/Guardian` (patroli, kejar, tangkap), bawa telur, `server/Hatch`, `server/Beast`; lintasan latihan.
- Model: 2 binatang pertama, telur, altar tetas.
- Selesai jika: 2 klien berebut telur dan binatangnya menghasilkan Qi.

**M6 — Fenomena, mutasi, urat roh** ✅ SELESAI (2026-11-29)
- *Hasil*: lihat `docs/design/phenomena-vein.md`. Belum terbukti: 2+ pemain berebut urat, mobile, partikel fenomena (M9).
- `server/Phenomenon`, mutasi herbal, `server/SpiritVein`.
- Selesai jika: fenomena terlihat se-server dan herbal bermutasi bernilai beda.

**M7 — Rutin & pemain baru** ✅ INTI SELESAI (2026-11-29; album dan berkah senior ditunda)
- *Hasil*: lihat `docs/design/routine-newplayer.md`. Belum terbukti: DataStore (`lastSeen` nyata), 2+ pemain, mobile.
- Qi offline, login beruntun, misi harian/mingguan, album koleksi; alur 5 menit pertama, bonus pemula, berkah senior.
- Selesai jika: akun baru mencapai tingkat 2 dalam ±5 menit tanpa penjelasan.

**M8 — Monetisasi** ✅ SELESAI (2026-11-29; hanya simulasi)
- *Hasil*: lihat `docs/design/monetization.md`. Belum terbukti: pembelian Robux sungguhan, `PolicyService` nyata, retry `ProcessReceipt`.
- `server/Monetization`: `ProcessReceipt` aman dari pembelian ganda; semua produk di tabel Robux kecuali season pass; tombol percepat di tiap timer; cek `PolicyService`.
- Selesai jika: semua produk lolos uji beli di Studio.

**M9 — Panel Elder & sisa konten** ✅ SELESAI (2026-11-29; tanpa suara/model Blender)
- *Hasil*: lihat `docs/design/elder-cosmetics-auras.md`.
- Panel admin (dibatasi UserId): panggil fenomena, isi ulang sarang, beri item, kick.
- Aura tingkat 5–8, sisa herbal & binatang, kosmetik aura, suara, UI dirapikan.
- Selesai jika: ke-8 tingkat dan semua aset rilis ada di game.

**M10 — Gelar King bulanan** ✅ SELESAI (2026-11-29)
- *Hasil*: lihat `docs/design/king.md`. Belum terbukti: DataStore/OrderedDataStore nyata, dua server berlomba, 2+ pemain asli.
- `server/KingService`: Qi bulanan ke `OrderedDataStore` (`KingBoard_YYYY_MM`), papan 10 besar, penentuan pemenang, konfirmasi di panel Elder.
- Patung dari avatar pemenang (`Players:CreateHumanoidModelFromUserId`, dibekukan, material emas), aura mahkota, Hall of Kings, upacara.
- Selesai jika: dengan "bulan" dipendekkan jadi 10 menit, pemenang berganti dan patungnya muncul di server baru.

**M11 — Uji & rilis** ✅ bagian kode/alat selesai (2026-11-29); sisanya dikerjakan pemilik (lihat `docs/release-checklist.md`)
- Uji 8 pemain, uji mobile (batas partikel, pengaturan kualitas efek), penyeimbangan angka, ikon & thumbnail, rilis terbatas lalu publik.

**M12 — Live-ops pertama**
- Kerangka `shared/Data/SecretRealms/<nama>.luau` + peta; Secret Realm pertama; season pass pertama (gratis + premium).
- Selesai jika: Secret Realm kedua bisa ditambahkan hanya dengan berkas data dan peta baru.

## Rencana dokumentasi dan tampilan aura (diajukan 2026-11-29, menunggu persetujuan)

**Konteks.** Dokumentasi sekarang: `docs/design/*.md` (12 berkas, bahasa Indonesia, banyak bagian "diperbaiki setelah audit" yang berserakan), `docs/release-checklist.md`, `docs/README.md`, playground lokal `docs/playground/` (HTML, hanya lokal, bukan Artifact). Tidak ada gambar sama sekali, padahal aura adalah daya tarik utama; tidak ada panduan pemain/tester; tidak ada README di akar repo. Keputusan pemilik: aura ditampilkan lewat (1) tangkapan layar asli Studio, (2) pratinjau interaktif di playground, (3) dokumentasi panel UI; plus merapikan dokumen desain, panduan pemain/tester, README akar. Tidak ada perubahan kode game; semua di `docs/`, `tools/` (bangun playground), dan `README.md`. Commit lokal; tidak di-push tanpa perintah.

**A. Tangkapan layar asli (MCP Studio, Play solo)**
- Alur per gambar: `start_stop_play` -> klien `/tier T L` (DebugCommand) -> posisikan karakter di hub terang/dekat patung -> `screen_capture` dengan `camera_position`/`look_at_position` agar karakter memenuhi bingkai -> salin berkas dari `~/.claude/projects/.../tool-results/` ke `docs/images/` -> kecilkan dengan `sips` (JPEG lebar maks 960, ±100-200 KB). Pelabelan `docs/images/aura/tier{T}_L{1|10}.jpg`.
- Daftar: aura tingkat 2-8 pada level 1 dan 10 (tingkat 1 tidak punya aura: satu gambar "napas tipis"), mahkota King (`/kingfake` lalu `/kingperiod`, atau atribut `KingRank=1` lewat klien untuk tampilan), 5 warna aura kosmetik (`/pass`, `/buy CosmeticAura*`, equip di Store) + 2 aura hadiah (frost, ember, moonstone via `/realmtokens`/`/season`), tampilan LOD (full vs lite vs none) bila mudah. ±30 gambar, total <= 6 MB.
- Batas yang dinyatakan di dokumen: gambar = hub malam di Studio, satu pemain, tekstur partikel bawaan Roblox (bukan seni final); 8 pemain tidak ditangkap.

**B. Pratinjau interaktif di playground (`docs/playground/template.html`)**
- Bagian baru "Galeri aura": pilih tingkat 1-8, level 1-10 (geser), warna kosmetik (tint = atribut `AuraTint`), toggle mahkota King, toggle LOD (full/lite). Dirender di `<canvas>` 2D dari `data.json` (`Auras.Tiers`, `Auras.Crown`, `Auras.intensity`, `Auras.orbitCount`): lapisan `emitter` (partikel warna `color`->`color2`, `rate`, `lifetime`, `size`, `offset`), `orbit` (jumlah dari `orbitCount`, radius, kecepatan), `trail`, `statue` (bagian bola/kotak dengan `bob`), `bolt` (garis acak berselang). Siluet karakter sederhana di tengah. Memakai `requestAnimationFrame`, hormati `prefers-reduced-motion` (diam satu bingkai).
- Label jujur: "perkiraan 2D dari data, bukan render Roblox"; di sebelahnya foto asli dari bagian A (galeri gambar tiap tingkat) supaya pembaca membandingkan.
- `tools/export_docs.luau`: tambahkan field yang dibutuhkan bila belum terekspor (Auras sudah ada; periksa `Crown`, `Cosmetics.AuraColors`); `tools/build_playground.sh` tidak berubah. Verifikasi: Chrome headless `--dump-dom` + tangkapan layar halaman (cara yang sudah dipakai).

**C. Dokumentasi panel UI**
- Berkas baru `docs/design/ui-panels.md`: tiap panel (HUD kultivasi, Bag B, Shop, Furnace, Hatchery, Quests Q, Store P termasuk kosmetik/pilih aura+gelar, Ranking L, Realm G, Season H, Elder K, banner/ toast, hint status) dengan tombol/kunci, apa yang ditampilkan, remote yang dipakai, dan tangkapan layar (`docs/images/ui/*.jpg`) dari Studio (panel dibuka lewat `user_keyboard_input` atau tombol). Catat skala UI responsif (`UiScaleMath`, 0,5-1) dan batas ponsel.
- Gambar: ±12 panel pada skala 1 (dan satu pada skala 0,55 untuk bukti layar kecil).

**D. Merapikan dokumen desain**
- Untuk tiap `docs/design/*.md`: satu agen audit dokumen read-only (agen baru, hanya diberi berkas dan kode terkait) memeriksa angka/aturan/status vs kode dan melaporkan daftar koreksi; saya verifikasi tiap temuan lalu terapkan. Struktur seragam per dokumen: Status, Aturan, Kontrak (remote), Terbukti di Studio, Belum terbukti, Perbaikan setelah audit (satu bagian), Keputusan pemilik. Hapus duplikasi dan klaim basi (contoh yang sudah ketahuan: Urat Roh 4x vs 2,5x, offline "belum ada", skor King).
- `docs/README.md`: indeks diperbarui (galeri aura, ui-panels, panduan, glosarium). Glosarium `docs/glossary.md`: Qi, Spirit Stone, tingkat/level, terobosan, Elder, King, Urat Roh, Secret Realm, Realm Token, Season, jatah offline, LOD, dll.

**E. Panduan pemain/tester dan README akar**
- `docs/guide-player-tester.md` (bahasa Indonesia): kontrol (B R E M Q P L G H K), alur 5 menit pertama, cara naik tingkat, sumber Qi, Robux (apa yang dijual/tidak), perintah uji per skenario (tingkat, kebun, telur, offline, King, Realm, Season), checklist uji untuk pemilik (pointer ke `release-checklist.md`).
- `README.md` akar: apa game ini, cara menjalankan (Rokit, `rojo serve` port 34900, Studio plugin), struktur folder, perintah verifikasi, tautan docs; tidak menyalin isi `CLAUDE.md`.

**Berkas utama yang diubah/ditambah:** `docs/design/*.md` (semua), `docs/design/ui-panels.md`, `docs/guide-player-tester.md`, `docs/glossary.md`, `docs/README.md`, `README.md`, `docs/images/**`, `docs/playground/template.html` (+ build), `tools/export_docs.luau` bila perlu.

**Urutan dan commit.** (1) Tangkapan layar aura + panel (Studio), (2) galeri aura playground, (3) ui-panels.md, (4) audit dan rapikan docs/design (agen), (5) panduan + glosarium + README, (6) gerbang (`stylua --check`, `selene`, `typecheck`, tes Lune, `rojo build`, `release_check`) dan satu commit per langkah besar, lokal saja.

**Verifikasi.** Gambar dibuka kembali (Read) untuk memastikan tidak kosong/terpotong; playground dibuka di Chrome headless (tanpa galat skrip, kanvas terisi, tangkapan layar) di lebar desktop dan ponsel; setiap angka di dokumen yang diubah dicocokkan dengan `data.json`/kode; tautan relatif ke gambar diperiksa dengan skrip kecil; gerbang kode tetap lolos (tidak ada perubahan `src/`). Risiko: pengambilan gambar lewat MCP bisa lambat/tidak stabil (kamera, pencahayaan malam); bila aura sulit terlihat, tambah cahaya sementara hanya di sesi uji (tidak disimpan ke repo).

## Yang perlu dikerjakan pemilik
**M2a**: putuskan nasib graphify (opsi a–d di langkah M2a). Opsional: `softwareupdate`-tidak-perlu; bila ingin `uv` lewat Homebrew, perbaiki dulu kepemilikan `/opt/homebrew` sendiri (`sudo chown -R $(whoami) /opt/homebrew`), tidak saya jalankan atas nama Anda.

**M2b**: restart Claude Code dari folder `auroborn`; uji M2 dan persistensi M1 di Studio; putuskan pemasangan subset AGSK; isi `Config.AdminUserIds`. Rinciannya di langkah M2b.

**Nanti**
- Memutuskan nama (sebelum M11; tidak menghambat tahap lain; sementara disimpan di `shared/Config.GameName`).
- Membuat experience di Roblox (Place Settings → Max Players = 8) dan mempublikasikannya.
- Membuat produk & game pass di Creator Dashboard (M8) dan memberi ID-nya ke `Data/Products.luau` (kini semua `robloxId = 0`, nonaktif).
- Membuat model di Blender (skrip studkit), menggambar tekstur di Krita, lalu mengimpor aset ke Studio.
- Opsional: `softwareupdate --install-rosetta` agar Wally bisa dipasang bila nanti butuh paket.

*Sudah beres*: Roblox Studio terpasang dan `StudioMCP` ada di `/Applications/RobloxStudio.app` (server MCP baru tersambung setelah Claude Code di-restart).

## Verifikasi
**Gerbang otomatis (wajib sebelum tahap ditutup)**: `stylua --check src tools` · `selene src` · `./tools/typecheck.sh` (luau-lsp + definisi tipe Roblox) · `lune run tools/test/run.luau` · `rojo build`. (Langkah `graphify update .` **tidak dipakai**: M2a tidak lolos uji Luau.) Lalu **satu agen audit independen** yang hanya diberi lokasi kode dan cakupan pemeriksaan, tanpa kesimpulan saya; temuan diverifikasi sebelum diperbaiki. Catatan jujur: yang visual dan DataStore nyata tidak tercakup gerbang ini dan harus dilihat pemilik (atau MCP Studio).

**Uji manual di Studio**
- Tiap tahap: "Start Server + 2 Players" di Studio; M5 ke atas dengan 8 pemain.
- Data: keluar-masuk berulang, dua server bergantian (kunci sesi), simulasi DataStore gagal.
- Efek: 8 pemain tingkat tertinggi berdekatan tetap lancar di perangkat mobile kelas bawah.
- Keamanan: semua aksi divalidasi di server; uji dengan memanggil remote secara tidak wajar.
- Pembelian: mode uji Studio, termasuk pemain keluar di tengah proses.
- Konten: satu berkas tingkat atau Secret Realm baru muncul tanpa mengubah modul lain.
