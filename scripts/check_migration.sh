#!/usr/bin/env bash
# Проверка переезда старых установок на pi_home (T2008), без сети и без чужих машин — всё в временном HOME и локальных репо.
#   scripts/check_migration.sh
# Нужны рядом клоны старых репозиториев с уже закоммиченным переходным кодом:
#   PI_DIMA_DIR (по умолчанию ../pi_dima)         — расширение migrate_to_pi_home.ts
#   MUSIC_MENTOR_DIR (по умолчанию ../music_mentor) — переходный тег v0.1.6 (update перепривязывает origin)
# 1) dima: settings с пакетом rthw/pi_dima -> migrate() -> пакет = profiles/dima из клона pi_home, повтор — no-op.
# 2) roman: клон music_mentor на v0.1.5 -> старый update (fetch тегов, checkout v0.1.6) -> новый update:
#    origin становится pi_home, checkout roman-v0.2.0, пакет — profiles/roman; повтор — «уже последняя версия».
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIMA="$(realpath "${PI_DIMA_DIR:-$ROOT/../pi_dima}")"
MENTOR="$(realpath "${MUSIC_MENTOR_DIR:-$ROOT/../music_mentor}")"
T="$(mktemp -d "${TMPDIR:-/tmp}/ph_migr.XXXXXX")"; trap 'rm -rf "$T"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
fail=0; ok() { echo "✓ $*"; }; bad() { echo "✗ $*"; fail=1; }

# «сервер» pi_home: текущий HEAD репозитория как main + тег roman-v0.2.0
git clone -q --bare "$ROOT/.git" "$T/pi_home.git"
git --git-dir="$T/pi_home.git" branch -f main "$(git -C "$ROOT" rev-parse HEAD)"
git --git-dir="$T/pi_home.git" tag -f roman-v0.2.0 main >/dev/null

# --- dima ---
H="$T/dima_home"; mkdir -p "$H/.pi/agent"
printf '{"packages":["git:github.com/rthw/pi_dima","../../agent_home/tools"],"defaultProvider":"deepseek"}' > "$H/.pi/agent/settings.json"
run_migrate() { HOME="$H" PI_HOME_URL="file://$T/pi_home.git" node --experimental-strip-types --no-warnings -e '
const m = await import(process.argv[1]); console.log(String(await m.migrate()));' "$DIMA/extensions/migrate_to_pi_home.ts"; }
out="$(run_migrate)"
pk="$(python3 -c 'import json,sys; print(json.dumps(json.load(open(sys.argv[1]))["packages"]))' "$H/.pi/agent/settings.json")"
if echo "$out" | grep -q "переехал" && echo "$pk" | grep -q 'pi_home/repo/profiles/dima' && ! echo "$pk" | grep -q 'pi_dima' && echo "$pk" | grep -q 'agent_home/tools'; then ok "dima: пакет pi_dima заменён на profiles/dima, чужие записи целы"; else bad "dima: $out / $pk"; fi
[ "$(run_migrate)" = "undefined" ] && ok "dima: повторный запуск ничего не меняет" || bad "dima: повтор"
out="$(cd "$H" && HOME="$H" pi install "$H/.local/share/pi_home/repo/profiles/dima" 2>&1 | tail -1)"; echo "$out" | grep -q Installed && ok "dima: pi ставит профиль из клона" || bad "dima: pi install: $out"

# --- roman ---
git clone -q "$MENTOR" "$T/app" && git -C "$T/app" checkout -q -f v0.1.5 2>/dev/null || { git -C "$MENTOR" tag | grep -q '^v0.1.5$' || bad "roman: нет тега v0.1.5"; }
git -C "$T/app" remote set-url origin "https://github.com/rthw/music_mentor.git"
cur="$(git -C "$T/app" describe --tags --exact-match HEAD)"
# «старый» update: тянет теги старого origin (здесь — локальный music_mentor с v0.1.6) и берёт последний vX.Y.Z
git -C "$T/app" fetch -q --tags --force "$MENTOR"
git -C "$T/app" -c advice.detachedHead=false checkout -q --force v0.1.6
# новый update из v0.1.6: перепривязка origin и обновление до roman-vX.Y.Z
res="$(MM_REPO="$T/pi_home.git" pwsh -NoProfile -Command '
$ErrorActionPreference="Stop"; . (Join-Path $env:APP "lib/win/common.ps1")
$r = Update-MentorApp -AppDir $env:APP; "{0}|{1}|{2}" -f $r.Changed,$r.From,$r.To' 2>&1 | tail -1)" 
export APP="$T/app"
res="$(MM_REPO="$T/pi_home.git" pwsh -NoProfile -Command '
$ErrorActionPreference="Stop"; . (Join-Path $env:APP "lib/win/common.ps1")
$r = Update-MentorApp -AppDir $env:APP; "{0}|{1}|{2}" -f $r.Changed,$r.From,$r.To' 2>&1 | tail -1)"
origin="$(git -C "$T/app" remote get-url origin)"
if [ "$cur" = v0.1.5 ] && [ "$res" = "True|v0.1.6|roman-v0.2.0" ] && [ "$origin" = "$T/pi_home.git" ] && [ -f "$T/app/profiles/roman/package.json" ]; then ok "roman: v0.1.5 → v0.1.6 → roman-v0.2.0, origin перепривязан, profiles/roman на месте"; else bad "roman: from=$cur res=$res origin=$origin"; fi
res="$(MM_REPO="$T/pi_home.git" pwsh -NoProfile -Command '. (Join-Path $env:APP "lib/win/common.ps1"); $p = Get-MmPaths; $r = Update-MentorApp -AppDir $env:APP; "{0}|{1}" -f $r.Changed,$r.Note' 2>&1 | tail -1)"
[ "$res" = "False|уже последняя версия" ] && ok "roman: повторное обновление — «уже последняя версия»" || bad "roman: повтор: $res"
H2="$T/roman_home"; mkdir -p "$H2"
out="$(cd "$H2" && HOME="$H2" PI_SKIP_VERSION_CHECK=1 pi install "$T/app/profiles/roman" 2>&1 | tail -1)"; echo "$out" | grep -q Installed && ok "roman: pi ставит profiles/roman из обновлённого app" || bad "roman: pi install: $out"
exit $fail
