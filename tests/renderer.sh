#!/system/bin/sh
# No Android writes. The two driver settings and a competing editor are files.
set -u
[ "$(id -u)" != 0 ] || exit 1
cd "${0%/*}/.."
tmp=$(mktemp -d "${TMPDIR:?}/rs4-driver.XXXXXXXX") || exit 1
trap 'rm -rf "$tmp"' EXIT
. ./module/journal.sh
. ./module/play.sh
. ./module/control.sh
. ./module/lib/renderer.sh
pl_set=$tmp/set pl_run=$tmp/run
mkdir "$pl_set" "$pl_run"
rs_event() { echo "$*" >> "$tmp/log"; }
bad() { echo "GAGAL: $*" >&2; exit 1; }
is() { [ "$1" = "$2" ] || bad "$3: '$1' != '$2'"; }
put() { echo "$2" > "$tmp/$1"; }
get() { if [ -f "$tmp/$1" ]; then cat "$tmp/$1"; else echo null; fi; }
pair() { echo "$(get "$rd_pkey")/$(get "$rd_vkey")"; }
initial() { put "$rd_pkey" "$1"; put "$rd_vkey" "$2"; }
block= available=1 playing=0
rd_angle() { [ "$available" = 1 ]; }
getprop() { [ "$1" = ro.hardware.egl ] && echo meow; }
dumpsys() {
    echo "$*" >> "$tmp/gpu"
    printf '%s\n' 'appPackageName = com.game.one' 'angleInUse = 0' 'createdGlesContext = 1' \
        'createdVulkanDevice = 1' 'createdVulkanSwapchain = 0' 'appPackageName = com.game.two' \
        'angleInUse = 1' 'createdVulkanSwapchain = 1' 'appPackageName = com.user.app' 'createdVulkanSwapchain = 1'
}
cmd() {
    case "$*" in
        'package path --user 0 com.game.gone') return 1 ;;
        'package path --user 0 '*) echo package:/data/app/test/base.apk ;;
        'package list packages --user 0') printf '%s\n' package:com.game.one package:com.game.two ;;
        'window size') echo 'Physical size: 720x1612' ;;
        'game list-modes com.game.'*) echo "$3 current mode: standard, available game modes: [standard,custom]" ;;
        'game list-configs '*) echo "$3 interventions: " ;;
        'settings --user 0 list global')
            local f
            echo game_space_com.game.one=1; echo game_space_com.game.two=1
            echo "transsion_game_mode=$playing"
            for f in "$tmp"/angle_*; do [ ! -f "$f" ] || echo "${f##*/}=$(cat "$f")"; done
            [ "$block" != unreadable ] ;;
        'settings --user 0 get global '*)
            if [ "$block:$6" = late:angle_egl_features ]; then echo custom; else get "$6"; fi ;;
        'settings --user 0 put global '*|'settings --user 0 delete global '*)
            case "$6" in "$rd_pkey"|"$rd_vkey") ;; *) bad "unexpected key $6" ;; esac
            echo "$*" >> "$tmp/writes"
            case "$block:$6" in
                "first:$rd_pkey") return 1 ;;
                "second:$rd_vkey") return 1 ;;
                "ignored:$rd_vkey") return 0 ;;
                "started:$rd_pkey") echo active > "$pl_run/game" ;;
                "foreign:$rd_vkey") initial 'com.user.app' 'native'; return 1 ;;
            esac
            if [ "$4" = delete ]; then rm -f "$tmp/$6"; else put "$6" "$7"; fi ;;
        *) return 1 ;;
    esac
}
save() { out=$( (ct_renderer "$@") 2>&1 ) || bad "$*: $out"; }
reject() { out=$( (ct_renderer "$@") 2>&1 ) && bad "accepted: $*"; return 0; }

page=$(ct_games)
case "$page" in *'Driver RS4: ok'*'Renderer: com.game.one default gles'*'Renderer: com.game.two default angle'*) ;; *) bad "$page" ;; esac
case "$page" in *com.user.app*) bad 'unrelated app' ;; esac
is "$(<"$tmp/gpu")" '-t 2 gpu --gpustats' 'one read for both games'
reject com.user.app angle default
reject com.game.gone native default
reject 'com.game.one;id' native default
reject com.game.one vulkan default
reject com.game.one native
reject com.game.one angle native
(ct_play renderer angle) >/dev/null 2>&1 && bad 'renderer available via HUD'
block=unreadable; reject com.game.one angle default; block=
block=late; reject com.game.one native default; block=
put angle_gl_driver_all_angle 1; reject com.game.one native default; rm "$tmp/angle_gl_driver_all_angle"
put angle_egl_features 'featureA:featureB'; reject com.game.one angle default; rm "$tmp/angle_egl_features"
put angle_debug_package org.other.driver; reject com.game.one angle default; rm "$tmp/angle_debug_package"
available=0; reject com.game.one angle default; available=1
playing=1; reject com.game.one angle default
case "$(ct_games)" in *'Driver RS4: busy'*) ;; *) bad 'session via XArena' ;; esac
playing=unknown; reject com.game.one angle default; playing=0
is "$(<"$tmp/gpu")" '-t 2 gpu --gpustats' 'no GPU query in play'
echo active > "$pl_run/game"; reject com.game.one angle default; rm "$pl_run/game"
{
    flock -n 7 || bad lock
    reject com.game.one angle default
} 7<>"$pl_set/renderer-lock"
initial com.demo.one,com.demo.two native; reject com.game.one native default
initial com.demo.one,com.demo.one angle,default; reject com.game.one native default
case "$(ct_games)" in *'Renderer: '*) bad 'partial preferences exposed' ;; esac
initial com.demo.one, angle,; reject com.game.one native default
initial com.demo.one,,com.demo.two angle,native,default; reject com.game.one native default
initial com.demo.one unsupported; reject com.game.one native default
[ ! -e "$tmp/writes" ] || bad "unexpected write"
rm "$tmp/$rd_pkey" "$tmp/$rd_vkey"

save com.game.one angle default
save com.game.two native default
is "$(pair)" "com.game.one,com.game.two/angle,native" two
save com.game.one native angle
save com.game.one default native
is "$(pair)" "com.game.two/native" reset
save com.game.two default native
is "$(pair)" null/null empty
is "$(rd_records "$pl_set")" '' ownership

# Preserve names, positions, explicit defaults and the very first preference.
initial com.game.onetwo,com.game.one,com.demo.app native,angle,default
save com.game.one native angle
save com.game.one default native
save com.game.two angle default
is "$(pair)" 'com.game.onetwo,com.game.one,com.demo.app,com.game.two/native,default,default,angle' neighbors
records=$(rd_records "$pl_set")
rd_restore "$records" || bad uninstall
is "$(pair)" 'com.game.onetwo,com.game.one,com.demo.app/native,angle,default' uninstall

# Exercise the real hand-off: Android starts after the module directory and
# settings have vanished. Capture setsid's script and arguments in a sandbox.
export sandbox=$tmp/uninstall
mkdir -p "$sandbox/mod/lib" "$sandbox/rs4-compat-settings"
cp module/lib/renderer.sh "$sandbox/mod/lib/"
cp "$pl_set"/renderer.*.pref "$sandbox/rs4-compat-settings/"
echo 'angle native invalid' > "$sandbox/rs4-compat-settings/renderer.other.app.pref"
{
    cat <<'SH'
setsid() {
    [ "$1" = /system/bin/sh ] && [ "$2" = -c ] && [ "$4" = sh ] && [ -z "$5$6$7$8" ] || return 1
    print -r -- "$3" > "$sandbox/worker"
    print -r -- "$9" > "$sandbox/records"
}
SH
    sed "s|/data/adb/|$sandbox/|g; s|/data/vendor/thermal/|$sandbox/|g" module/uninstall.sh
    echo 'wait'
} > "$sandbox/mod/uninstall.sh"
/system/bin/sh "$sandbox/mod/uninstall.sh" || bad 'uninstall launcher'
[ ! -e "$sandbox/rs4-compat-settings" ] && [ -s "$sandbox/worker" ] || bad 'uninstall hand-off'
is "$(<"$sandbox/records")" "$records" 'owned rows only'
rm -r "$sandbox/mod"
initial com.game.two,com.game.one,other.app angle,default,native
(
    unset -f rd_restore
    getprop() { echo 1; }
    sleep() { :; }
    set -- '' '' '' '' "$(<"$sandbox/records")"
    . "$sandbox/worker"
) || bad 'post-boot restore'
is "$(pair)" 'com.game.one,other.app/angle,native' 'restore after module removal'
initial com.game.two,com.game.one,other.app native,native,angle
rd_restore "$records" || bad 'external edit'
is "$(pair)" 'com.game.two,com.game.one,other.app/native,native,angle' 'external edit'

# Failure after half a write, lost readback, or lack of storage for ownership.
initial some.app angle
for block in first second ignored started; do
    reject com.game.one angle default
    is "$(pair)" some.app/angle "$block"
done
rm "$pl_run/game" || bad 'session during write'
block=
mkdir "$pl_set/renderer.com.game.one.pref.new"
reject com.game.one native default
is "$(pair)" some.app/angle 'record failure'
rmdir "$pl_set/renderer.com.game.one.pref.new"
block=foreign
reject com.game.one angle default
is "$(pair)" com.user.app/native 'do not roll back a third-party edit'
echo 'Renderer: per-game settings, readback, conflicts, rollback and uninstall OK'
