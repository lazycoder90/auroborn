# Auroborn (nama kerja)

Game kultivasi Roblox untuk 8 pemain per server. Semua kode ditulis dengan Luau dan disinkronkan ke Roblox Studio lewat Rojo.

## Persiapan
```sh
rokit install          # pasang Rojo, StyLua, Selene, Wally sesuai rokit.toml
rojo serve             # lalu sambungkan lewat plugin Rojo di Studio
```

## Struktur
- `src/server` → ServerScriptService.Server
- `src/client` → StarterPlayerScripts.Client
- `src/shared` → ReplicatedStorage.Shared (termasuk `Config.luau`, tempat nama game)
- `assets/blockbench` — sumber model `.bbmodel`
- `assets/textures` — tekstur partikel dan ikon
- `tools/` — skrip pembangkit model

## Perintah
```sh
rojo build -o build.rbxl   # bangun place file
stylua src                 # format
selene src                 # lint
lune run tools/test/run.luau   # uji logika (angka tingkat, data, util) tanpa Studio
./tools/typecheck.sh           # pemeriksaan tipe Luau penuh (luau-lsp)
```
