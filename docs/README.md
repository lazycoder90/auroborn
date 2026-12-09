# Dokumentasi Auroborn

| Apa | Di mana |
|---|---|
| **Mulai di sini**: apa game ini, cara menjalankan, perintah verifikasi | `../README.md` |
| **Playground interaktif** (data semua sistem, kalkulator, galeri aura 2D + foto asli) | `docs/playground/index.html` (lokal), dibangun dengan `./tools/build_playground.sh` dari `src/shared/Data` |
| **Playground Peta** (tampak atas Lembah Sekte: klik item = nama, nama instance Workspace, deskripsi, sumber data; seret/ubah angka lalu "Salin perubahan" untuk ditempel ke Claude) | `docs/playground/map.html` (lokal), dibangun oleh `./tools/build_playground.sh` dari `WorldMath` asli lewat `tools/map_export.luau` |
| Cara bermain dan menguji (kontrol, perintah uji, skenario) | `docs/guide-player-tester.md` |
| Glosarium istilah | `docs/glossary.md` |
| Daftar tugas rilis (yang butuh place, perangkat, Robux, aset Anda) | `docs/release-checklist.md` |
| Aturan proyek, perintah verifikasi, kebijakan git | `CLAUDE.md` |
| Game prompt (12 bagian, tag mine/confirmed/proposal; sumber kebenaran desain, disetujui 2026-12-03) | `docs/game-prompt.md` |
| Gaya visual dan palet model stud (dibaca studkit), peta sendi binatang | `docs/art/style.md` |
| Budget segitiga/part/stud per kelas aset | `docs/budgets.md` |
| Skrip model Blender (sumber kebenaran model; keluaran di `assets/blender/out/`, tidak di-commit) | `assets/blender/models/*.py` |
| Rencana M15 (peta + gameplay) dan M16 (tindak lanjut tinjauan) yang disetujui | `~/.claude/plans/matangkan-untuk-perancangan-game-atomic-rivest.md` (di luar repo, lokal) |
| **Rencana induk** (milestone, keputusan pemilik, target pacing, produk Robux, aset) | `docs/plan/rencana-induk.md` |
| **Ide asli** (ringkasan konsep dan kriteria) | `docs/plan/ide-asli.md` |

## Dokumen desain (`docs/design/`)
Struktur seragam: Status, Aturan, Kontrak (remote), Terbukti di Studio, Belum terbukti, Perbaikan setelah audit, Keputusan pemilik, Knob.
| Berkas | Isi |
|---|---|
| `auras.md` | aura per tingkat, galeri tangkapan layar Studio, kosmetik, LOD |
| `ui-panels.md` | tiap panel UI dengan tangkapan layar |
| `garden-shop.md` | kebun dan toko bibit (M3) |
| `furnace-pills.md` | tungku, Pil Qi, Pil Terobosan (M4) |
| `nests-eggs.md` | sarang, penjaga, telur, tetas, binatang (M5, 4 binatang) |
| `phenomena-vein.md` | fenomena langit, mutasi, Urat Roh (M6) |
| `routine-newplayer.md` | Qi offline, login, misi, tutorial, bonus pemula (M7) |
| `training-track.md` | lintasan latihan lari, peringkat Agility (M15) |
| `album.md` | album koleksi 3 halaman dan tonggak (M15) |
| `senior-blessing.md` | berkah senior, Merit, bonus Qi pemula (M15) |
| `monetization.md` | produk Robux, game pass, kebijakan acak-berbayar (M8) |
| `elder-cosmetics-auras.md` | panel Elder dan kosmetik (M9) |
| `king.md` | Cultivation King bulanan (M10) |
| `balance-m11.md` | penyeimbangan angka, simulasi, keputusan pacing (M11-M13) |
| `secret-realm.md` | Secret Realm dan Realm Token (M12) |
| `season-pass.md` | Season Pass (M12) |
| `m13-release-readiness.md` | UI responsif, petunjuk status, simulasi misi 20 seed (M13) |
| `m14-resilience.md` | uji 2 pemain, audit anti-eksploit lintas sistem, perbaikan (M14) |
| `m15-world-gameplay.md` | peta Lembah Sekte (Terrain, sungai, hutan liar, gunung, lubang Realm), siklus penjaga, resonansi, Puncak, terbang pedang, pendamping, visual tanaman, juice/suara/penanda tutorial (M15; belum dibuktikan di Studio) |
| `m16-review-followup.md` | tindak lanjut tinjauan pemilik: sisa waktu petak, lantai polos, hotbar 1-0, terobosan lewat pil + melayang, UI modern (UiKit.Theme), rig binatang bersendi, properti primitif (M16) |

Mengubah angka di `src/shared/Data`? Jalankan `./tools/build_playground.sh`, lalu buka `docs/playground/index.html` di browser.

Menata ulang peta: buka `docs/playground/map.html`, seret item bertanda "bisa diseret" (hutan sarang bebas x/z + awal Jejak Binatang, gunung, lubang Realm, gerbang Realm, titik Urat Roh, lintasan latihan) atau ubah angka di panel kanan, tekan "Salin perubahan", tempel ke Claude. Claude menerapkan ke `WorldLayout.luau` (dan berkas data terkait), menjalankan gerbang proyek + tes Lune (tes yang memutuskan layak atau tidak), lalu membangun ulang playground. Item yang posisinya masih di-hardcode di server (kios, lapak, isi pulau, plaza King, hub) tampil terkunci dengan sumbernya; memindahkannya ke data adalah keputusan desain terpisah. Halaman tidak memeriksa aturan peta dan tampilan geser hanya pratinjau: bentuk turunan (jalur, bukit, dekor) ditandai usang sampai dibangun ulang.
