#!/usr/bin/env bash
# Every test that needs neither root nor the screen. Run it in Termux:
#   pkg install ecj dx bun && bash tests/run.sh
# tests/ui.js reads real answers from this phone, so it asks for root (read only).
# tests/screen.sh, home.sh, webui.sh, newgame.sh, live.sh and start.sh need root and an idle phone: see
# docs/BUILD.md.
set -u
cd "$(dirname "$0")/.."
failed=0
for test in settings games turbo xos bridge cpu boot apps engine tracer card journal smart; do
    /system/bin/sh "tests/$test.sh" | tail -n 1
    [ "${PIPESTATUS[0]}" = 0 ] || { echo "GAGAL: tests/$test.sh"; failed=1; }
done
bash tests/hud.sh || { echo "GAGAL: tests/hud.sh"; failed=1; }
if command -v bun >/dev/null; then
    bun tests/standby.js || { echo "GAGAL: tests/standby.js"; failed=1; }
    bun --prefer-offline tests/ui.js || { echo "GAGAL: tests/ui.js"; failed=1; }
fi
exit "$failed"
