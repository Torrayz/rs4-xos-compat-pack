#!/usr/bin/env bash
# Builds the throwaway test game for tests/newgame.sh into a folder of your choice:
#   pkg install aapt ecj dx openssl-tool zip bun && bash tests/game/build.sh DIR
# It is signed with a key made on the spot. TOOLS_PREFIX may point at a folder
# with the bin, lib, share/dex and share/java of those packages.
set -euo pipefail
out=$(cd "${1:?folder}" && pwd)
cd "$(dirname "$0")"
tools=${TOOLS_PREFIX:-${PREFIX:?Run in Termux}}
work=$(mktemp -d "${TMPDIR:-$PWD}/rs4-game.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
native() { LD_LIBRARY_PATH="$tools/lib" "$tools/bin/$@"; }
cp "$tools"/share/dex/{ecj,dx}.jar "$work/" && chmod 400 "$work"/*.jar
dalvikvm -Xmx256m -cp "$work/ecj.jar" org.eclipse.jdt.internal.compiler.batch.Main -proc:none -1.8 -nowarn \
    -bootclasspath "$tools/share/java/android.jar" -d "$work/classes" Main.java
dalvikvm -Xmx256m -cp "$work/dx.jar" dx.dx.command.Main --dex --min-sdk-version=26 --output="$work/classes.dex" "$work/classes"
native aapt package -f -M AndroidManifest.xml -I /system/framework/framework-res.apk -F "$work/base.apk"
(cd "$work" && zip -Xq0 base.apk classes.dex)
native zipalign -f 4 "$work/base.apk" "$work/aligned.apk"
printf '[req]\ndistinguished_name=dn\n[dn]\n' > "$work/req.cnf"
native openssl req -x509 -newkey rsa:2048 -nodes -keyout "$work/key.pem" -out "$work/cert.pem" -subj /CN=uji -days 30 -config "$work/req.cnf" 2>/dev/null
bun sign.js "$work/aligned.apk" "$out/game.apk" "$work/key.pem" "$work/cert.pem"
echo "game.apk: $(stat -c %s "$out/game.apk") bytes"
