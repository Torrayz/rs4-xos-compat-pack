#!/system/bin/sh
# Use TranUSF's own game-mode selector. Only the route for MLBB changes;
# all temperature levels and scene policies come from this build of XOS.
xg_xml=/tr_product/etc/vconfig/thermal/tran_thermal.xml
xg_apk=/system_ext/priv-app/Usf/Usf.apk
xg_pref=/data/adb/rs4-compat-settings/mlbb
xg_state=/dev/rs4-mlbb-xos
xg_stock=f70a51019eb9e29d168ab57e57548b2ed8dfcc182293c995e895e094ed49b678
xg_routed=103ab703824f669c75c8bf1658b358dc8b6f44f7db36fa78c01f805f30003f83
xg_context=u:object_r:system_file:s0

xg_matches() {
    local digest
    digest=$(sha256sum "$1") || return 1
    [ "${digest%% *}" = "$2" ]
}
xg_compatible() {
    [ "$(getprop ro.product.vendor.device)" = itel-S666LN ] &&
        [ "$(getprop ro.board.platform)" = mt6789 ] &&
        [ "$(getprop ro.build.version.incremental)" = 000470054 ] &&
        [ "$(getenforce)" = Enforcing ] &&
        [ "$(getprop ro.tr_thermal.gamemode.function performance_mode)" = performance_mode ] &&
        [ "$(realpath "$xg_xml")" = "$xg_xml" ] &&
        [ "$(ls -Zd "$xg_xml")" = "$xg_context $xg_xml" ] &&
        xg_matches "$xg_apk" 165daf6f7dac0a5f4dc5a52edf715854ac188ece2cc9daefdbde1bc10ceccd01
}

# An unconditional scene_list match wins *before* getGameModeTempConfig().
# Move just this package to package_list, with an explicit generic fallback.
# fps="common" matches all rates without enabling USF's FPS polling.
xg_render() {
    xg_matches "$xg_xml" "$xg_stock" || return 1
    awk '
        /<package name="com\.mobile\.legends"\/>/ {next}
        {print}
        /<package_list>/ {
            print "        <package name=\"com.mobile.legends\" enable=\"true\" fps=\"common\" game_mode=\"performance_mode\" thermal_scene=\"scene_game_performance_mode\"/>\r"
            print "        <package name=\"com.mobile.legends\" enable=\"true\" fps=\"common\" game_mode=\"common\" thermal_scene=\"scene_game\"/>\r"
        }' "$xg_xml"
}

# A mounted file doesn't prove that USF read it. Only run this diagnostic
# when opening the worker report. Discard everything except the two routes
# and the first refresh-rate request in each of the two existing policies.
xg_loaded() {
    awk '
        /=== Thermal Engine Configuration ===/ {started=1}
        /Scene Packages:|Scene: Scene\{/ && /Package\{name=\047com\.mobile\.legends\047/ {direct=1}
        /Package: PackageItem\{name=\047com\.mobile\.legends\047/ {
            count++
            if (/enable=true/ && /fps=\047common\047/) {
                if (/gameMode=\047performance_mode\047, thermalScene=\047scene_game_performance_mode\047/) fast++
                if (/gameMode=\047common\047, thermalScene=\047scene_game\047/) fallback++
            }
        }
        /Scene: Scene\{/ {
            game=($0~/sceneName=\047scene_game\047/)
            perf=($0~/sceneName=\047scene_game_performance_mode\047/)
            if (game && /Package\{name=\047com\.mobile\.legends\047/) listed=1
            level=0
        }
        $1~/^tempLevel=[0-9]+$/ {split($1,a,"="); level=a[2]}
        $1=="refreshRate=1," {
            if (game && !normal) normal=level
            if (perf && !boost) boost=level
        }
        /=== End of Thermal Engine Configuration ===/ {complete=1}
        END {
            if (started && complete && normal==52 && boost==54) {
                if (listed && !count) {print "stock"; exit}
                if (!direct && count==2 && fast==1 && fallback==1) {print "routed"; exit}
            }
            print "unknown"
        }'
}
xg_report() {
    local result
    result=$(dumpsys -t 2 activity service com.transsion.usf/.UsfMainService -thermal thermal_engine config </dev/null 2>/dev/null | xg_loaded)
    case "$result" in
        routed) echo "Aturan MLBB dimuat XOS: Performa 54 °C, lainnya 52 °C" ;;
        stock) echo "Aturan MLBB dimuat XOS: Game umum 52 °C" ;;
        *) echo "Aturan MLBB di XOS: Belum terverifikasi" ;;
    esac
}

# One file in a read-only tmpfs, in init's namespace before the service
# starts. No change to the product partition, no runtime reload or restart.
xg_free() {
    [ ! -e disable ] && [ ! -e remove ] &&
        [ -s "$xg_pref" ] && [ "$(<"$xg_pref")" = on ] &&
        [ "$(getprop sys.boot_completed)" != 1 ] &&
        [ -r /proc/self/mountinfo ] && ! grep -q " $xg_xml " /proc/self/mountinfo &&
        xg_matches "$xg_xml" "$xg_stock"
}
xg_cleanup() {
    if [ "$bound" = 1 ] && [ "$verified" = 0 ] && [ "$stage/tran_thermal.xml" -ef "$xg_xml" ]; then
        umount "$xg_xml" || :
    fi
    if grep -q " $stage " /proc/self/mountinfo; then umount "$stage" || :; fi
    rmdir "$stage" || :
}
xg_boot() {
    xg_free || return 1
    xg_compatible || return 1
    stage=$(mktemp -d /dev/rs4-mlbb.XXXXXXXX) || return 1
    bound=0 verified=0
    trap xg_cleanup EXIT
    mount -t tmpfs -o size=128k,mode=0700,nosuid,nodev,noexec tmpfs "$stage" || return 1
    xg_render > "$stage/tran_thermal.xml" || return 1
    xg_matches "$stage/tran_thermal.xml" "$xg_routed" || return 1
    chmod 0444 "$stage/tran_thermal.xml" || return 1
    chcon "$xg_context" "$stage/tran_thermal.xml" || return 1
    mount -t tmpfs -o remount,ro,nosuid,nodev,noexec tmpfs "$stage" || return 1
    grep -q " $stage ro," /proc/self/mountinfo || return 1
    xg_free || return 1
    mount -o bind "$stage/tran_thermal.xml" "$xg_xml" || return 1
    bound=1
    [ "$stage/tran_thermal.xml" -ef "$xg_xml" ] || return 1
    grep -q " $xg_xml ro," /proc/self/mountinfo || return 1
    [ "$(ls -Zd "$xg_xml")" = "$xg_context $xg_xml" ] || return 1
    xg_matches "$xg_xml" "$xg_routed" || return 1
    echo mounted > "$xg_state" || return 1
    verified=1
    rs_event I Thermal "Pemetaan MLBB disiapkan saat boot. Cek aturan yang dimuat XOS di Mesin gaming."
}

[ "${0##*/}" = xos-game.sh ] || return 0
set -eu
export PATH=/system/bin
umask 077
case "$0" in */*) cd "${0%/*}" ;; esac
case "${1:-}" in
    check)
        xg_compatible
        xg_matches "$xg_xml" "$xg_stock" || { [ -s "$xg_state" ] && [ "$(<"$xg_state")" = mounted ] && xg_matches "$xg_xml" "$xg_routed"; } ;;
    report) xg_report ;;
    boot)
        . ./journal.sh
        [ "$(readlink /proc/self/ns/mnt)" = "$(readlink /proc/1/ns/mnt)" ]
        [ -s "$rs_dir/boot.try" ] && [ "$(<"$rs_dir/boot.try")" = 1 ] || exit 1
        xg_boot ;;
    *) exit 2 ;;
esac
