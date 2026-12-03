#!/usr/bin/env bash
# Собирает pi-igor-windows.zip в прежней плоской раскладке (extensions/, tools3d/, install.ps1, package.json),
# как раньше раздавала ветка igor-3d: web.ts берётся из core, ветки на человека больше нет (T2008).
#   scripts/build_igor_zip.sh [выходной.zip]
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="$(realpath -m "${1:-$ROOT/pi-igor-windows.zip}")"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
P="$ROOT/profiles/igor"
mkdir -p "$tmp/extensions" "$tmp/tools3d"
cp "$ROOT/core/extensions/web.ts" "$P/extensions/model.ts" "$tmp/extensions/"
cp "$P/tools3d/"* "$tmp/tools3d/"
mkdir -p "$tmp/template" && cp "$P/template/AGENTS.md" "$tmp/template/"
cp "$P/install.ps1" "$tmp/"
# package.json в zip — плоский: пути внутри agent-kit
python3 - "$P/package.json" "$tmp/package.json" <<'PY'
import json, sys
d = json.load(open(sys.argv[1]))
d["pi"]["extensions"] = ["./extensions/web.ts", "./extensions/model.ts"]
json.dump(d, open(sys.argv[2], "w"), ensure_ascii=False, indent=2)
PY
rm -f "$OUT"; (cd "$tmp" && zip -qr "$OUT" .)
echo "$OUT"
