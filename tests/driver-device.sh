#!/usr/bin/env bash
# Optional on the target RS4. No installation, display or Settings writes.
set -euo pipefail
[[ $(id -u) != 0 && $(getprop ro.build.version.incremental) == 000470054 ]] || exit 1
cd "$(dirname "$0")/renderer"
umask 077
out=$(mktemp -d "${TMPDIR:?}/rs4-driver-check.XXXXXXXX")
trap 'rm -rf -- "$out"' EXIT
dalvikvm -Xmx160m -cp "$PREFIX/share/dex/ecj.jar" org.eclipse.jdt.internal.compiler.batch.Main -proc:none -1.8 -nowarn \
    -bootclasspath "$PREFIX/share/java/android.jar" -d "$out/classes" DriverCheck.java
dalvikvm -Xmx160m -cp "$PREFIX/share/dex/dx.jar" dx.dx.command.Main --dex --min-sdk-version=26 --output="$out/probe.dex" "$out/classes"
chmod 400 "$out/probe.dex"
for mode in native angle default; do
    CLASSPATH="$out/probe.dex" timeout 8 /system/bin/app_process /system/bin local.rs4.driverprobe.DriverCheck "$mode"
done
