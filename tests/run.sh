#!/usr/bin/env bash
# Tests that do not need the screen. Run in Termux:
#   pkg install ecj dx bun && bash tests/run.sh
# tests/ui.js reads real answers from this phone, so it asks for root (read only).
# tests/screen.sh, home.sh, webui.sh, newgame.sh, live.sh and start.sh need root and an idle phone: see
# docs/BUILD.md.
set -u
cd "$(dirname "$0")/.."
failed=0
for test in settings renderer games turbo xos bridge cpu boot apps engine tracer card journal smart; do
    if output=$(/system/bin/sh "tests/$test.sh"); then
        printf '%s\n' "${output##*$'\n'}"
    else
        printf 'GAGAL: tests/%s.sh\n%s\n' "$test" "$output" >&2
        failed=1
    fi
done
bash tests/hud.sh || { echo "GAGAL: tests/hud.sh"; failed=1; }
if command -v bun >/dev/null; then
    bun --prefer-offline tests/ui.js || { echo "GAGAL: tests/ui.js"; failed=1; }
else
    echo "DILEWATI: tests/ui.js (Bun tidak tersedia)"
fi
exit "$failed"
