#!/usr/bin/env bash
# Rebuild ../module/hud.dex from src/. Needs the Termux packages ecj and dx, or
# TOOLS_PREFIX pointing at a folder with their share/dex and share/java.
# stubs/ describes hidden framework classes and never ends up in the result.
set -euo pipefail
cd "$(dirname "$0")"
tools=${TOOLS_PREFIX:-${PREFIX:?Run in Termux}}
work=$(mktemp -d "${TMPDIR:-$PWD}/rs4-hud.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
# Android refuses to load a dex file that is still writable.
cp "$tools"/share/dex/{ecj,dx}.jar "$work/" && chmod 400 "$work"/*.jar
ecj() { dalvikvm -Xmx256m -cp "$work/ecj.jar" org.eclipse.jdt.internal.compiler.batch.Main -proc:none -1.8 "$@"; }
dex() { dalvikvm -Xmx256m -cp "$work/dx.jar" dx.dx.command.Main --dex --min-sdk-version=26 --output="$@"; }
sdk="$tools/share/java/android.jar"
mkdir "$work/stubs" "$work/classes"
find stubs -name '*.java' > "$work/stubs.list"
ecj -nowarn -bootclasspath "$sdk" -d "$work/stubs" "@$work/stubs.list"
find src -name '*.java' > "$work/src.list"
ecj -warn:-all,+unused -bootclasspath "$work/stubs:$sdk" -d "$work/classes" "@$work/src.list"
dex "$work/hud.dex" "$work/classes"
if [ "${1:-}" = test ]; then
    # Extra classes for tests/hud.sh, in a folder of the caller's choice.
    mkdir "$work/test"
    find test -name '*.java' > "$work/test.list"
    ecj -nowarn -bootclasspath "$work/stubs:$sdk" -cp "$work/classes" -d "$work/test" "@$work/test.list"
    dex "$work/test.dex" "$work/classes" "$work/test"
    install -m 0444 "$work/test.dex" "${2:?folder}/hud-test.dex"
fi
install -m 0644 "$work/hud.dex" ../module/hud.dex
# ../build.sh refuses to pack an overlay that is older than its source.
find src -name '*.java' | sort | xargs cat | sha256sum > built.sha256
echo "module/hud.dex: $(stat -c %s ../module/hud.dex) bytes"
