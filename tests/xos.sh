#!/system/bin/sh
# Read-only ROM input. No Binder calls, boot hooks or mounts.
set -eu
[ "$(id -u)" != 0 ] || exit 1
cd "${0%/*}/.."
tmp=$(mktemp -d "${TMPDIR:?}/rs4-xos.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
. ./module/xos-game.sh
ash=$(command -v dash || :)
export PATH=/system/bin

# Exercise the real opt-in gate under an ash-compatible shell as well as
# Android mksh. Use a stand-in for nsenter and a private diagnostic log.
sed -n '/^pref=/,$p' module/post-fs-data.sh | sed \
    -e 's|/data/adb/rs4-compat-settings/mlbb|./mlbb|' \
    -e 's|/system/bin/nsenter -t 1 -m -- ||' \
    -e 's|/dev/rs4-mlbb-xos|./state|' > "$tmp/hook"
sed 's|^rs_dir=.*|rs_dir=.|' module/journal.sh > "$tmp/journal.sh"
printf '%s\n' 'echo "$1" >> calls' 'exit "${fail:-0}"' > "$tmp/xos-game.sh"
for shell in /system/bin/sh $ash; do
    (
        cd "$tmp"
        export dir=$PWD
        rm -f mlbb calls state events
        "$shell" -eu hook
        echo off > mlbb
        "$shell" -eu hook
        [ ! -e calls ]
        echo on > mlbb
        "$shell" -eu hook
        [ "$(cat calls)" = boot ] && [ ! -e state ] || exit 1
        fail=1 "$shell" -eu hook
        [ "$(cat state)" = skipped ]
        grep -q '|W|Thermal|' events
        rm -f mlbb
    )
done

if [ -r "$xg_xml" ]; then
    if xg_matches "$xg_xml" "$xg_routed"; then
        # Already opted in on this boot. Reconstruct the original input in
        # the test directory only, verifying the complete file before use.
        awk 'NR==104 {print "            <package name=\"com.mobile.legends\"/> <!-- Mobile Legends -->\r"}
            !/name="com\.mobile\.legends"/' "$xg_xml" > "$tmp/source"
    else
        cp "$xg_xml" "$tmp/source"
    fi
    xg_xml=$tmp/source xg_pref=$tmp/mlbb
    xg_render > "$tmp/result"
    xg_matches "$tmp/result" "$xg_routed"
    # Every other package, every temperature and each policy must match.
    for f in source result; do grep -vF 'name="com.mobile.legends"' "$tmp/$f" > "$tmp/$f.rest"; done
    cmp "$tmp/source.rest" "$tmp/result.rest"
    awk '
        /<package_list>/ {list=1}
        /<\/package_list>/ {list=0}
        /name="com\.mobile\.legends"/ {
            if (!list || !/enable="true" fps="common"/) exit 1
            if (/game_mode="performance_mode" thermal_scene="scene_game_performance_mode"/) fast++
            if (/game_mode="common" thermal_scene="scene_game"/) other++
        }
        END {if (fast!=1 || other!=1) exit 1}' "$tmp/result"
    getprop() { echo "$complete"; }
    complete=0
    if xg_free; then exit 1; fi
    echo on > "$xg_pref"; xg_free
    complete=1; if xg_free; then exit 1; fi
    complete=0; echo off > "$xg_pref"; if xg_free; then exit 1; fi
    echo on > "$xg_pref"; echo changed >> "$xg_xml"
    if xg_free || xg_render > "$tmp/unsafe" || [ -s "$tmp/unsafe" ]; then exit 1; fi
fi

# A dumped policy table alone proves nothing. Both mappings must be loaded,
# and no earlier direct scene match may shadow the performance selection.
cat > "$tmp/config" <<'CONFIG'
    === Thermal Engine Configuration ===
      Package: PackageItem{name='com.mobile.legends', enable=true, gameMode='performance_mode', thermalScene='scene_game_performance_mode', fps='common'}
      Package: PackageItem{name='com.mobile.legends', enable=true, gameMode='common', thermalScene='scene_game', fps='common'}
        Scene: Scene{sceneName='scene_game', packages=[Package{name='com.other'}]}
      tempLevel=50
      refreshRate=0,
      tempLevel=52
      refreshRate=1,
      tempLevel=56
      refreshRate=1,
        Scene: Scene{sceneName='scene_game_performance_mode', packages=[]}
      tempLevel=54
      refreshRate=1,
    === End of Thermal Engine Configuration ===
CONFIG
[ "$(xg_loaded < "$tmp/config")" = routed ]
[ "$(sed 's/com.other/com.mobile.legends/' "$tmp/config" | xg_loaded)" = unknown ]
[ "$(sed '/PackageItem/d;s/com.other/com.mobile.legends/' "$tmp/config" | xg_loaded)" = stock ]
for change in '$d' 's/54/55/' '/gameMode=.common/d' 's/true/false/'; do
    [ "$(sed "$change" "$tmp/config" | xg_loaded)" = unknown ]
done
echo 'XOS: MLBB routing, unchanged policies, opt-in, boot gate and loaded configuration OK'
