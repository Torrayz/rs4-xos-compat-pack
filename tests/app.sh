#!/usr/bin/env bash
# Builds one of the throwaway test apps into a folder of your choice, "game" for
# tests/newgame.sh and live.sh, "host" for tests/home.sh, "renderer" for tests/driver-game.sh:
#   pkg install aapt ecj dx openssl-tool zip bun && bash tests/app.sh game DIR
# It is signed with a key made on the spot. TOOLS_PREFIX may point at a folder
# with the bin, lib, share/dex and share/java of those packages.
set -euo pipefail
name=${1:?game, host or renderer}
out=$(cd "${2:?folder}" && pwd)
cd "$(dirname "$0")/$name"
tools=${TOOLS_PREFIX:-${PREFIX:?Run in Termux}}
work=$(mktemp -d "${TMPDIR:-$PWD}/rs4-app.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
native() { LD_LIBRARY_PATH="$tools/lib" "$tools/bin/$@"; }
cp "$tools"/share/dex/{ecj,dx}.jar "$work/" && chmod 400 "$work"/*.jar
dalvikvm -Xmx256m -cp "$work/ecj.jar" org.eclipse.jdt.internal.compiler.batch.Main -proc:none -1.8 -nowarn \
    -bootclasspath "$tools/share/java/android.jar" -d "$work/classes" ./*.java
dalvikvm -Xmx256m -cp "$work/dx.jar" dx.dx.command.Main --dex --min-sdk-version=26 --output="$work/classes.dex" "$work/classes"
native aapt package -f -M AndroidManifest.xml -I /system/framework/framework-res.apk -F "$work/base.apk"
(cd "$work" && zip -Xq0 base.apk classes.dex)
native zipalign -f 4 "$work/base.apk" "$work/aligned.apk"
printf '[req]\ndistinguished_name=dn\n[dn]\n' > "$work/req.cnf"
native openssl req -x509 -newkey rsa:2048 -nodes -keyout "$work/key.pem" -out "$work/cert.pem" -subj /CN=uji -days 30 -config "$work/req.cnf" 2>/dev/null
bun ../../tools/sign-apk.js "$work/aligned.apk" "$out/$name.apk" "$work/key.pem" "$work/cert.pem"
echo "$name.apk: $(stat -c %s "$out/$name.apk") bytes"
