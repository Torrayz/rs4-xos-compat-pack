#!/usr/bin/env bash
# Overlay logic with fixture sensors. Needs the compiler of hud/build.sh, no root.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d "${TMPDIR:?}/rs4-hud-test.XXXXXXXX")
trap 'rm -rf -- "$tmp"' EXIT
bash hud/build.sh test "$tmp" >/dev/null
mkdir "$tmp/root"
unset LD_PRELOAD LD_LIBRARY_PATH
CLASSPATH="$tmp/hud-test.dex" /system/bin/app_process /system/bin local.rs4.hud.Checks "$tmp/root"
