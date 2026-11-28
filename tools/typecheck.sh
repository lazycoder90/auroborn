#!/usr/bin/env bash
# Pemeriksaan tipe Luau penuh terhadap API Roblox (luau-lsp). Jalankan dari akar proyek:
#   ./tools/typecheck.sh
# Berkas definisi tipe Roblox diunduh sekali ke .cache/ (diabaikan git).
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .cache
DEFS=.cache/globalTypes.d.luau
if [ ! -f "$DEFS" ]; then
  curl -sSfL -o "$DEFS" https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/main/scripts/globalTypes.d.luau
fi
rojo sourcemap default.project.json -o .cache/sourcemap.json > /dev/null
OUT=$(luau-lsp analyze --definitions="$DEFS" --sourcemap=.cache/sourcemap.json src 2>&1 | grep -v '^\[' || true)
if [ -n "$OUT" ]; then
  echo "$OUT"
  exit 1
fi
echo "typecheck: bersih"
