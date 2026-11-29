# Dokumentasi Auroborn

| Apa | Di mana |
|---|---|
| **Playground interaktif** (semua tabel data + kalkulator tingkat, herbal, telur, Qi offline, periode King) | `docs/playground/index.html`, dibangun dengan `./tools/build_playground.sh` dari `src/shared/Data` |
| Aura (galeri tangkapan layar Studio, aturan, LOD, kosmetik) | `docs/design/auras.md` |
| Panel UI (tangkapan layar tiap panel) | `docs/design/ui-panels.md` |
| Ringkasan desain per sistem | `docs/design/*.md`: garden-shop, furnace-pills, nests-eggs, phenomena-vein, routine-newplayer, monetization, elder-cosmetics-auras, king, balance-m11 |
| Daftar tugas rilis (yang butuh place, perangkat, Robux, aset pemilik) | `docs/release-checklist.md` |
| Aturan proyek, perintah verifikasi, kebijakan git | `CLAUDE.md` |
| Rencana milestone M0-M12 dan keputusan pemilik | `~/.claude/plans/pasted-content-id-69ad-berikan-saya-reactive-whisper.md` (di luar repo) |
| Kesiapan rilis terbatas (M13) | `docs/design/m13-release-readiness.md` |
| Alat | `tools/`: `test/run.luau`, `typecheck.sh`, `balance.luau`, `simulate.luau`, `simulate_avg.sh`, `release_check.luau`, `export_docs.luau`, `build_playground.sh` |

Mengubah angka di `src/shared/Data`? Jalankan `./tools/build_playground.sh`, lalu buka `docs/playground/index.html` di browser.
