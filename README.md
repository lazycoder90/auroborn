# Auroborn (nama kerja)

Game kultivasi Roblox untuk server 8 pemain (7 pemain + 1 admin "Elder"). Pemain naik **8 tingkat x 10 level** lewat dua sumber Qi, kebun herbal dan telur binatang roh yang dicuri dari penjaga sarang, dan memamerkan **aura** yang berubah tiap tingkat. Tiap bulan satu pemain dinobatkan **Cultivation King**. Robux membeli waktu dan gaya, tidak pernah tingkat. Semua kode Luau (`--!strict`), disinkronkan ke Studio lewat Rojo; semua tampilan dibuat dengan kode dan data.

Status: M0-M14 selesai sebagai kode dan alat; M15 (peta "Lembah Sekte" dengan Terrain, siklus penjaga, resonansi, Paviliun Puncak, terbang pedang, pendamping, visual tanaman, juice/suara/penanda tutorial) selesai sebagai kode dan ditinjau pemilik di Studio; M16 (tindak lanjut tinjauan: sisa waktu petak, lantai polos, hotbar 1-9,0, terobosan lewat Pil Terobosan dengan adegan melayang, UI modern `UiKit.Theme`, rig binatang bersendi + animasi, properti primitif) selesai sebagai kode dan diuji satu pemain di Studio lewat MCP (M16.7: tiga cacat diperbaiki; 2+ pemain, sentuh, dan ponsel belum) ([`docs/design/m15-world-gameplay.md`](docs/design/m15-world-gameplay.md), [`docs/design/m16-review-followup.md`](docs/design/m16-review-followup.md)); yang menunggu Anda (place yang dipublikasikan, produk Robux, perangkat nyata, aset buatan sendiri) ada di [`docs/release-checklist.md`](docs/release-checklist.md).

## Lihat dulu
- **Playground interaktif** (data semua sistem, kalkulator, galeri aura): buka `docs/playground/index.html` di browser (lokal; memuat font dan diagram dari CDN bila ada internet).
- Galeri aura dan panel UI dengan tangkapan layar Studio: [`docs/design/auras.md`](docs/design/auras.md), [`docs/design/ui-panels.md`](docs/design/ui-panels.md).
- Cara bermain dan menguji: [`docs/guide-player-tester.md`](docs/guide-player-tester.md); istilah: [`docs/glossary.md`](docs/glossary.md); indeks dokumen: [`docs/README.md`](docs/README.md).

## Menjalankan
```sh
rokit install              # Rojo 7.7.1, StyLua, Selene, Lune, luau-lsp (rokit.toml)
rojo serve                 # port 34900; sambungkan lewat plugin Rojo di Studio ke Baseplate KOSONG
```
Lalu Play di Studio. Di Studio semua pemain dianggap admin dan perintah uji chat (`/tier`, `/qi`, ...) aktif; data hanya di memori (DataStore butuh place yang dipublikasikan).
Jangan sambungkan ke place milik proyek lain.

## Struktur
- `src/shared` -> `ReplicatedStorage.Shared`: data (`Data/*.luau`), logika murni (`*Math.luau`, `*Actions.luau`), `Remotes.luau`. Dapat dibaca klien: tanpa rahasia.
- `src/server` -> `ServerScriptService.Server`: penangan remote tipis, `PlayerData`, `ServerConfig.luau` (daftar admin dan nilai uji; server saja).
- `src/client` -> `StarterPlayerScripts.Client`: UI, aura, adegan.
- `tools/`: uji (`test/run.luau`), pemeriksaan tipe, simulasi pacing, ekspor dokumen; `docs/`: dokumentasi; `assets/`: sumber aset (belum terisi).

## Perintah verifikasi
```sh
stylua --check src tools        # format
selene src                      # lint (baca seluruh keluaran: jumlah error ada di baris pertama)
./tools/typecheck.sh            # tipe Luau penuh terhadap API Roblox
lune run tools/test/run.luau    # logika murni: pacing, data, ekonomi, King, Realm, Season
rojo build -o /tmp/x.rbxl       # proyek terbangun
lune run tools/release_check.luau   # pemeriksaan sebelum rilis (id produk, nilai uji, rahasia)
./tools/simulate_avg.sh 2.5 250     # simulasi pacing pemain teladan (SEEDS=20 untuk galat baku kecil)
./tools/build_playground.sh         # bangun ulang playground dari data
```
Aturan kerja proyek (server berwenang, validasi remote, kebijakan git) ada di [`CLAUDE.md`](CLAUDE.md).
