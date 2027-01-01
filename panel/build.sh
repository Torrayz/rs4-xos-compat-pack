#!/usr/bin/env bash
# Build the optional Vector add-on in Termux. No root or downloads.
set -euo pipefail
cd "$(dirname "$0")"
export LC_ALL=C TZ=UTC
tools=${TOOLS_PREFIX:-${PREFIX:?Run in Termux}}
keys=${RS4_KEYS:-$HOME/.config/rs4-xos-compat-pack}
work=$(mktemp -d "${TMPDIR:?}/rs4-panel.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
native() { LD_LIBRARY_PATH="$tools/lib" "$tools/bin/$@"; }
cp "$tools"/share/dex/{ecj,dx}.jar "$work/"
chmod 400 "$work"/*.jar
sdk=$tools/share/java/android.jar
mkdir "$work"/{classes,apk}
inputs=(src stubs)
if [[ ${1:-} == test ]]; then inputs+=(test); fi
find "${inputs[@]}" -name '*.java' > "$work/sources"
dalvikvm -Xmx128m -cp "$work/ecj.jar" org.eclipse.jdt.internal.compiler.batch.Main \
    -proc:none -1.8 -bootclasspath "$sdk" -d "$work/classes" "@$work/sources"
dex() { dalvikvm -Xmx128m -cp "$work/dx.jar" dx.dx.command.Main --dex --min-sdk-version=26 --output="$@"; }
if [[ ${1:-} == test ]]; then
    dex "$work/test.dex" "$work/classes"
    chmod 400 "$work/test.dex"
    (unset LD_PRELOAD LD_LIBRARY_PATH; CLASSPATH="$work/test.dex" /system/bin/app_process /system/bin local.rs4.panel.PanelChecks)
fi
# Explicit allowlist: neither Vector stubs nor tests belong in the APK.
(cd "$work/classes" && dex "$work/classes.dex" local/rs4/panel/{PanelGuard.class,PanelLite*.class})
native aapt package -f -M AndroidManifest.xml -S res -A assets -I /system/framework/framework-res.apk -F "$work/base.apk"
unzip -q "$work/base.apk" -d "$work/apk"
mv "$work/classes.dex" "$work/apk/"
find "$work/apk" -exec touch -d '2026-12-28 00:00:00' {} +
(cd "$work/apk" && find . -type f | sort | zip -Xq0 "$work/plain.apk" -@)
native zipalign -f 4 "$work/plain.apk" "$work/aligned.apk"
if [[ ! -e "$keys/panel.key.pem" && ! -e "$keys/panel.cert.pem" ]]; then
    (umask 077; mkdir -p "$keys"; printf '[req]\ndistinguished_name=dn\n[dn]\n' > "$work/req.cnf"
     native openssl req -x509 -newkey rsa:2048 -nodes -days 10950 -subj '/CN=RS4 SmartPanel' \
         -config "$work/req.cnf" -keyout "$keys/panel.key.pem" -out "$keys/panel.cert.pem" 2>/dev/null)
fi
bun ../tools/sign-apk.js "$work/aligned.apk" "$work/panel.apk" "$keys/panel.key.pem" "$keys/panel.cert.pem"
native zipalign -c 4 "$work/panel.apk"
install -Dm644 "$work/panel.apk" ../out/RS4-SmartPanel.apk
sha256sum ../out/RS4-SmartPanel.apk
