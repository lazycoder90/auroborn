#!/bin/sh
# Membangun docs/playground/index.html dari template + data permainan (jalankan dari akar proyek).
set -e
lune run tools/export_docs.luau docs/playground/data.json
python3 - <<'PY'
t = open("docs/playground/template.html").read()
d = open("docs/playground/data.json").read().replace("</", "<\\/")
open("docs/playground/index.html", "w").write(t.replace("__DATA__", d))
PY
echo "docs/playground/index.html dibangun"
