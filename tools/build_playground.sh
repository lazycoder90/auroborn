#!/bin/sh
# Membangun docs/playground/index.html dari template + data permainan (jalankan dari akar proyek).
set -e
lune run tools/export_docs.luau docs/playground/data.json
python3 - <<'PY'
t = open("docs/playground/template.html").read()
d = open("docs/playground/data.json").read().replace("</", "<\\/")
open("docs/playground/index.html", "w").write(t.replace("__DATA__", d))
# Peta: hanya bagian Map (data peta tampak atas, dihitung WorldMath di tools/map_export.luau).
import json
m = json.dumps(json.loads(d.replace("<\\/", "</"))["Map"], separators=(",", ":")).replace("</", "<\\/")
t = open("docs/playground/map-template.html").read()
open("docs/playground/map.html", "w").write(t.replace("__DATA__", m))
PY
echo "docs/playground/index.html dan map.html dibangun"
