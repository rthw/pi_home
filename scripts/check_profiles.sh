#!/usr/bin/env bash
# Проверка профилей: pi в чистом HOME ставит пакет профиля, стартует и показывает свои тулы и навыки.
#   scripts/check_profiles.sh [профиль…]     (по умолчанию все: oleg dima igor roman)
# Ожидаемый состав — в таблице ниже; расхождение — код 1. Сети и ключа не нужно: pi стартует без модели (rpc).
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROFILES=("$@"); [ ${#PROFILES[@]} -gt 0 ] || PROFILES=(oleg dima igor roman)

# профиль -> «тулы, которые обязаны быть | навыки, которые обязаны быть | тулы, которых быть не должно»
expect() {
	case "$1" in
		oleg)  echo "web_search web_fetch file_list file_move file_show file_trash questionnaire|memory review toolmaking elektro|project_list model_inspect inspect_model" ;;
		dima)  echo "web_search web_fetch file_list file_trash questionnaire|memory review toolmaking tables|project_list inspect_model" ;;
		igor)  echo "web_search web_fetch inspect_model|| file_trash questionnaire project_list" ;;
		roman) echo "web_search web_fetch questionnaire project_list project_summary live_ping ear_next mentor_update|mentor|file_trash inspect_model" ;;
		*) return 1 ;;
	esac
}

fail=0
for p in "${PROFILES[@]}"; do
	H="$(mktemp -d "${TMPDIR:-/tmp}/pi_profile_$p.XXXXXX")"
	out="$H/probe.json"
	export HOME="$H" PI_SKIP_VERSION_CHECK=1 PROBE_OUT="$out"
	pi install "$ROOT/profiles/$p" >/dev/null 2>&1 || { echo "✗ $p: pi install не получился"; fail=1; continue; }
	(cd "$H" && sleep 5 | timeout 60 pi --mode rpc -e "$ROOT/scripts/probe_tools.ts" >"$H/rpc.log" 2>&1) || true
	[ -s "$out" ] || { echo "✗ $p: pi не стартовал (см. $H/rpc.log)"; fail=1; continue; }
	IFS='|' read -r need_tools need_skills deny_tools <<<"$(expect "$p")"
	res="$(python3 - "$out" "$need_tools" "$need_skills" "$deny_tools" <<'PY'
import json, sys
d = json.load(open(sys.argv[1]))
need_t, need_s, deny = (a.split() for a in sys.argv[2:5])
miss = [t for t in need_t if t not in d["tools"]] + ["skill:" + s for s in need_s if s not in d["skills"]]
bad = [t for t in deny if t in d["tools"]]
builtin = {"bash", "edit", "read", "write", "find", "grep", "ls", "codemode", "powershell", "tool_search"}
own = [t for t in d["tools"] if t not in builtin]
print(("OK" if not miss and not bad else "FAIL") + " | свои тулы: " + " ".join(own) + " | навыки: " + " ".join(d["skills"]) + (" | нет: " + " ".join(miss) if miss else "") + (" | лишние: " + " ".join(bad) if bad else ""))
PY
)"
	case "$res" in OK*) echo "✓ $p: ${res#OK | }" ;; *) echo "✗ $p: ${res#FAIL | }"; fail=1 ;; esac
	rm -rf "$H"
done
exit $fail
