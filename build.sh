#!/usr/bin/env bash
# Packs module/ into out/, checked and reproducible. No root, no network.
# Needs bash, zip and unzip, and Android's own sh for the syntax check.
set -euo pipefail
cd "$(dirname "$0")"
export LC_ALL=C TZ=UTC
mkdir -p out
work=$(mktemp -d "$PWD/out/build.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
# The overlay and the widget are compiled separately, because that needs a Java compiler.
(cd hud && find src -name '*.java' | sort | xargs cat | sha256sum | cmp -s - built.sha256) ||
    { echo "hud/src berubah. Jalankan 'bash hud/build.sh' dulu."; exit 1; }
(cd widget && find AndroidManifest.xml res src -type f | sort | xargs cat | sha256sum | cmp -s - built.sha256) ||
    { echo "widget/ berubah. Jalankan 'bash widget/build.sh' dulu."; exit 1; }
version=$(sed -n 's/^version=//p' module/module.prop)
# Managers read main/update.json directly. Keep it on a downloadable release.
metadata=update.json
if [ -f update.next.json ]; then metadata=update.next.json; fi
grep -q "\"version\": \"$version\"" "$metadata" && grep -q "\"versionCode\": $(sed -n 's/^versionCode=//p' module/module.prop)," "$metadata" ||
    { echo "$metadata tidak sama dengan module.prop."; exit 1; }
name=RS4-XOS-Compatibility-Pack-$version.zip
cp -R module "$work/pack"
cp LICENSE "$work/pack/"
(
    cd "$work/pack"
    grep -qx 'live=/data/adb/modules/rs4_compat_pack' bridge.sh
    # index.html is the single source of load order. Fold only the consecutive
    # ui/ scripts after app.js into that file, keeping WebView requests flat.
    (
        cd webroot
        part='^[[:space:]]*<script src="(ui/[a-z0-9-]+[.]js)" defer></script>$'
        extend=0
        while IFS= read -r line || [[ -n $line ]]; do
            if [[ $line =~ $part ]]; then
                file=${BASH_REMATCH[1]}
                [[ $extend == 1 && -f $file && $(head -n 1 "$file") == "'use strict';" ]] ||
                    { echo "Urutan atau isi skrip WebUI tidak sesuai: $file" >&2; exit 1; }
                tail -n +2 "$file" >> app.js
                rm "$file"
            else
                extend=0
                if [[ $line == *'<script src="app.js" defer></script>' ]]; then extend=1; fi
                printf '%s\n' "$line"
            fi
        done < index.html > index.packed
        rmdir ui  # fail on any unlisted source
        mv index.packed index.html
    )
    find . -type d -exec chmod 755 {} +
    find . -type f -exec chmod 644 {} +
    chmod 755 *.sh
    # A syntactically valid script can still point at a helper left out of
    # the ZIP. Check literal dot imports before writing the manifest.
    shopt -s globstar
    scripts=(**/*.sh)
    awk '
        FNR == 1 { present[FILENAME] = 1 }
        $1 == "." {
            path = $2
            if (sub(/^("\$dir|[.])\//, "", path)) {
                sub(/"$/, "", path)
                used[path] = FILENAME
            }
        }
        END {
            for (path in used) if (!(path in present)) {
                print used[path] ": pustaka tidak ditemukan: " path
                failed = 1
            }
            exit failed
        }
    ' "${scripts[@]}"
    if [ -x /system/bin/sh ]; then
        for script in "${scripts[@]}"; do /system/bin/sh -n "$script"; done
    fi
    # customize.sh may be deleted by the installer after extraction.
    find . -type f ! -name customize.sh | sort | xargs sha256sum > ../files.sha256
    mv ../files.sha256 .
    sha256sum -c --quiet files.sha256
    # One fixed date and order: the same sources always give the same ZIP.
    find . -exec touch -d '2026-12-28 00:00:00' {} +
    find . -type f | sort | zip -Xq "$work/$name" -@
    unzip -tq "$work/$name"
)
mv "$work/$name" out/
(cd out && sha256sum "$name" | tee SHA256SUMS)
