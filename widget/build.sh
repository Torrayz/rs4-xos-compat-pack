#!/usr/bin/env bash
# Rebuild ../module/widget.apk, the app behind the home screen widget:
#   pkg install aapt ecj dx openssl-tool zip bun && bash widget/build.sh
# TOOLS_PREFIX may point at a folder with the bin, lib, share/dex and share/java of
# those packages. "test DIR" also puts the drawing code into DIR for the gallery.
#
# Android only accepts an update that is signed with the same key, so the key is
# made once and kept outside the repository. Another key also works: phones then
# have to remove the old app first, which module/widget.sh does by itself.
set -euo pipefail
cd "$(dirname "$0")"
tools=${TOOLS_PREFIX:-${PREFIX:?Run in Termux}}
keys=${RS4_KEYS:-$HOME/.config/rs4-xos-compat-pack}
work=$(mktemp -d "${TMPDIR:-$PWD}/rs4-widget.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
native() { LD_LIBRARY_PATH="$tools/lib" "$tools/bin/$@"; }
cp "$tools"/share/dex/{ecj,dx}.jar "$work/" && chmod 400 "$work"/*.jar
ecj() { dalvikvm -Xmx256m -cp "$work/ecj.jar" org.eclipse.jdt.internal.compiler.batch.Main -proc:none -1.8 "$@"; }
dex() { dalvikvm -Xmx256m -cp "$work/dx.jar" dx.dx.command.Main --dex --min-sdk-version=26 --output="$@"; }
sdk="$tools/share/java/android.jar"
mkdir "$work"/{gen,stubs,classes,apk}
native aapt package -f -m -J "$work/gen" -S res -M AndroidManifest.xml -I /system/framework/framework-res.apk -F "$work/base.apk"
find stubs -name '*.java' > "$work/stubs.list"
ecj -nowarn -bootclasspath "$sdk" -d "$work/stubs" "@$work/stubs.list"
find src "$work/gen" -name '*.java' > "$work/src.list"
ecj -warn:-all,+unused -bootclasspath "$work/stubs:$sdk" -d "$work/classes" "@$work/src.list"
dex "$work/apk/classes.dex" "$work/classes"
if [ "${1:-}" = test ]; then
    mkdir "$work/test"
    find test -name '*.java' > "$work/test.list"
    ecj -nowarn -bootclasspath "$work/stubs:$sdk" -cp "$work/classes" -d "$work/test" "@$work/test.list"
    dex "$work/test.dex" "$work/classes" "$work/test"
    install -m 0444 "$work/test.dex" "${2:?folder}/widget-test.dex"
    (unset LD_PRELOAD LD_LIBRARY_PATH; CLASSPATH="$2/widget-test.dex" /system/bin/app_process /system/bin local.rs4.widget.JournalChecks)
fi
# One fixed date and order: the same source and key always give the same file.
unzip -q "$work/base.apk" -d "$work/apk"
find "$work/apk" -exec touch -d '2026-12-28 00:00:00' {} +
(cd "$work/apk" && find . -type f ! -name resources.arsc | sed 's|^\./||' | sort | zip -Xq9 "$work/plain.apk" -@ && zip -Xq0 "$work/plain.apk" resources.arsc)
native zipalign -f 4 "$work/plain.apk" "$work/aligned.apk"
if [ ! -s "$keys/widget.key.pem" ]; then
    (umask 077; mkdir -p "$keys"; printf '[req]\ndistinguished_name=dn\n[dn]\n' > "$work/req.cnf"
    native openssl req -x509 -newkey rsa:2048 -nodes -keyout "$keys/widget.key.pem" -out "$keys/widget.cert.pem" -subj '/CN=RS4 XOS Compatibility Pack' -days 10950 -config "$work/req.cnf" 2>/dev/null)
    echo "Kunci baru dibuat di $keys. Simpan cadangannya."
fi
bun ../tools/sign-apk.js "$work/aligned.apk" "$work/widget.apk" "$keys/widget.key.pem" "$keys/widget.cert.pem"
install -m 0644 "$work/widget.apk" ../module/widget.apk
# ../build.sh refuses to pack an app that is older than its source.
find AndroidManifest.xml res src -type f | sort | xargs cat | sha256sum > built.sha256
echo "module/widget.apk: $(stat -c %s ../module/widget.apk) bytes"
