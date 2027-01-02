#!/system/bin/sh
# Manual RS4 integration test, root. Installs only a test-only, activity-free
# receiver, and exercises actual per-package Android choices for that receiver.
#   bash tests/app.sh renderer DIR
#   su -M -c 'sh tests/driver-game.sh DIR'
set -eu
export PATH=/system/bin
umask 077
apk=${1:?folder}/renderer.apk src=${2:-${0%/*}/../module}
app=local.rs4.driverprobe
[ "$(id -u)" = 0 ] && [ -s "$apk" ] && [ "$(getprop ro.build.version.incremental)" = 000470054 ] || exit 1
pl_run=/dev/rs4-ml-focus
. "$src/lib/renderer.sh"
idle() {
    [ ! -s "$pl_run/game" ] && [ ! -s "$pl_run/hud" ] && [ "$(rd_get transsion_game_mode)" = 0 ] &&
        [ "$(rd_get game_bypass_charging)" = 0 ] && [ "$(getprop persist.sys.shelby.bypass_charging)" = 0 ] &&
        [ "$(</sys/devices/platform/charger/Thermal_throttle)" = 0 ] &&
        [ "$(</sys/class/power_supply/battery/temp)" -lt 440 ] &&
        [ "$(</sys/class/thermal/thermal_zone14/temp)" -lt 52000 ]
}
absent() {
    local packages
    packages=$(cmd package list packages -u "$app" </dev/null) && [ -z "$packages" ]
}
empty() {
    [ "$(rd_get "$rd_pkey")" = null ] && [ "$(rd_get "$rd_vkey")" = null ]
}
rd_policy
idle && absent && empty && [ "$rd_state" = ok ] && [ "$(rd_get game_space_$app)" = null ] ||
    { echo 'Perlu HP siaga tanpa bypass, driver tanpa override dan paket uji belum terpasang.'; exit 1; }
tmp=$(mktemp -d /dev/rs4-driver.XXXXXXXX)
installed=0
finish() {
    local status=$?
    trap - EXIT INT TERM HUP
    set +e
    if [ "$installed" = 1 ]; then
        am force-stop --user 0 "$app" </dev/null
        rd_restore "$(rd_records "$tmp/set")" || status=1
        pm uninstall "$app" </dev/null || status=1
    fi
    if absent && empty && [ "$(rd_get game_space_$app)" = null ]; then
        rm -rf "$tmp"
        echo "Paket uji dan entri renderer bersih."
    else
        echo "Periksa pemulihan: $tmp"; status=1
    fi
    exit "$status"
}
trap finish EXIT
trap 'exit 1' INT TERM HUP
mkdir "$tmp/lib" "$tmp/set"
cp "$src"/{action,control,journal,play}.sh "$tmp/"
cp "$src/lib/renderer.sh" "$tmp/lib/"
sed -i "s|^pl_set=.*|pl_set=$tmp/set|" "$tmp/play.sh"
sed -i "s|^rs_dir=.*|rs_dir=$tmp/set|" "$tmp/journal.sh"
cat "$apk" | pm install --user 0 -t -S "$(stat -c %s "$apk")"
installed=1
cmd game list-modes "$app" </dev/null
previous=
draw() {
    local result pid
    idle || { echo 'Uji GPU terhenti: periksa sesi, bypass dan suhu.'; exit 1; }
    # A new process must receive the selection from ActivityManager.
    am force-stop --user 0 "$app" </dev/null
    result=$(am broadcast --user 0 --include-stopped-packages -n "$app/.DriverCheck" </dev/null)
    echo "$result"
    case "$result" in *"result=1, data=\"$1 pid="*'pixel=ff00ffff error=0'*) ;; *) exit 1 ;; esac
    pid=${result#*pid=} pid=${pid%% *}
    [ "$pid" != "$previous" ] || exit 1
    previous=$pid
}
change() {
    idle || { echo 'Uji driver terhenti: periksa sesi, bypass dan suhu.'; exit 1; }
    /system/bin/sh "$tmp/action.sh" renderer "$app" "$1" "$2"
    if [ "$1" = default ]; then empty || exit 1
    else [ "$(rd_get "$rd_pkey")" = "$app" ] && [ "$(rd_get "$rd_vkey")" = "$1" ] || exit 1; fi
    /system/bin/sh "$tmp/action.sh" games | grep -F "Renderer: $app $1 "
}
draw native
change angle default
draw angle
change native angle
draw native
change default native
draw native
echo 'Android: Bawaan → ANGLE → GLES Mali → Bawaan OK'
