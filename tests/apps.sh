#!/system/bin/sh
# Run unprivileged in Termux. Android's compiler, sensors and profiles are fixtures.
set -eu
[ "$(id -u)" != 0 ] || exit 1
cd "${0%/*}/.."
tmp=$(mktemp -d "${TMPDIR:?}/rs4-apps.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
. ./module/appcode.sh
ac_set=$tmp/set ac_bat=$tmp/bat ac_online=$tmp/online ac_light=$tmp/light ac_game=$tmp/game ac_prof=$tmp/prof ac_run=$tmp/run
ac_zones=$tmp/zones ac_gate=$tmp/gate
mkdir -p "$ac_zones/thermal_zone6"
echo ap_ntc > "$ac_zones/thermal_zone6/type"
mkdir -p "$ac_set" "$ac_bat" "$ac_run" "$ac_prof/cur/0" "$ac_prof/ref"
echo Good > "$ac_bat/health"; echo 0 > "$ac_gate"
sleep() { :; }; log() { :; }; answer=Success; made=speed-profile; : > "$tmp/calls"; after=
rs_log() { echo "$*"; }
cmd() {
    case "$*" in
        'settings --user 0 get global transsion_game_mode') echo "${gm-0}" ;;
        'package art dump') cat "$tmp/dump" ;;
        'package art dump '*) echo "    arm64: [status=$made] [reason=cmdline] [primary-abi]" ;;
        'package compile '*) echo "${8:-?}" >> "$tmp/calls"; echo "$answer"; [ -z "$after" ] || echo 500 > "$ac_light" ;;
    esac
}
is() { [ "$1" = "$2" ] || { echo "Baris $3: '$1', harusnya '$2'"; exit 1; }; }
has() { case "$1" in *"$2"*) ;; *) echo "Baris $3: '$1' tanpa '$2'"; exit 1 ;; esac; }
prof() { mkdir -p "$ac_prof/$1/$2"; head -c "$3" /dev/zero > "$ac_prof/$1/$2/primary.prof"; }
rest() { echo 1 > "$ac_online"; echo 0 > "$ac_light"; echo 60 > "$ac_bat/capacity"; echo 350 > "$ac_bat/temp"; echo 500000 > "$ac_bat/current_now"; echo 37000 > "$ac_zones/thermal_zone6/temp"; rm -f "$ac_game"; : > "$tmp/calls"; }
dump() { printf '[com.big]\n  path: /data/app/~~A==/com.big-%s==/base.apk\n    arm64: [status=verify] [reason=vdex-dm] [primary-abi]\n      [location is x]\n  path: /data/app/~~A==/com.big-%s==/split.apk\n    arm64: [status=verify] [reason=vdex] [primary-abi]\n[com.small]\n  path: /system/app/Small/Small.apk\n    arm64: [status=verify] [reason=vdex] [primary-abi]\n[com.ready]\n  path: /data/app/~~R==/com.ready==/base.apk\n    arm64: [status=speed-profile] [reason=app_start] [primary-abi]\n  path: /data/app/~~R==/com.ready==/split.apk\n    arm64: [status=verify] [reason=vdex] [primary-abi]\n[com.unused]\n  path: /system/app/U/U.apk\n    arm64: [status=verify] [reason=vdex] [primary-abi]\n[com.odd;name]\n  path: /x\n    arm64: [status=verify] [reason=vdex] [primary-abi]\n' "$1" "$1" > "$tmp/dump"; }
dump 1; prof cur/0 com.big 9000; prof ref com.small 2000; prof cur/0 com.small 900; prof cur/0 com.ready 9000; prof cur/0 com.unused 300; rest

# Only used apps whose main file lacks code, most used first.
is "$(ac_pending | tr '\n' '|')" '9000 com.big /data/app/~~A==/com.big-1==/base.apk|2900 com.small /system/app/Small/Small.apk|' 1
ac_work auto; is "$ready$finished" 21 2; is "$(tr '\n' ' ' < "$tmp/calls")" 'com.big com.small ' 3
has "$(ac_result auto)" 'S RS4AppCode' verified
# The same versions are never tried twice, a new version is.
rest; ac_work auto; is "$ready$finished" 01 4; is "$(wc -l < "$tmp/calls")" 0 5
is "$(ac_result auto)" '' idle; has "$(ac_result now)" 'I RS4AppCode' manual
( cmd() { return 1; }; if ac_work now; then exit 1; fi ) || exit 1
dump 2; rest; ac_work auto; is "$(tr '\n' ' ' < "$tmp/calls")" 'com.big ' 6
# A failure is remembered as well.
rm -f "$ac_set/appcode.done"; answer=Failure; rest; ac_work auto; is "$ready$finished" 01 7; is "$(wc -l < "$ac_set/appcode.done")" 2 8; answer=Success
# "Success" without any code, as for a debuggable app, is not counted.
rm -f "$ac_set/appcode.done"; made=verify; rest; ac_work auto; is "$ready$finished" 01 16; is "$(wc -l < "$tmp/calls")" 2 17; made=speed-profile
has "$(ac_result now)" 'W RS4AppCode Penyiapan: 0 dari 2' unverified
# Picked up, unplugged, playing, low or warm: stop before the next app.
again() { rm -f "$ac_set/appcode.done"; rest; }
again; after=1; ac_work auto; is "$ready$finished" 10 9; after=
for how in 'echo 0 > "$ac_online"' 'echo 300 > "$ac_light"' 'echo x > "$ac_game"' 'echo 19 > "$ac_bat/capacity"' 'echo 420 > "$ac_bat/temp"'; do again; eval "$how"; ac_work auto; is "$ready$finished$(wc -l < "$tmp/calls")" 000 10; done
for how in 'echo 1000000 > "$ac_bat/current_now"' 'echo -450000 > "$ac_bat/current_now"' ': > "$ac_bat/current_now"' 'echo 40000 > "$ac_board"' ': > "$ac_bat/temp"'; do
    again; eval "$how"; ac_work auto; is "$ready$finished$(wc -l < "$tmp/calls")" 000 charging
done
for gate in 1 ''; do
    again; echo "$gate" > "$ac_gate"; ac_work auto; is "$tried" 0 bypass
done
echo 0 > "$ac_gate"; again; echo 400 > "$ac_bat/temp"; ac_work auto; is "$tried" 0 warm
for gm in 1 ''; do again; ac_work auto; is "$tried" 0 game; done
gm=0
# By hand: the screen may be on, the list limits what is touched.
again; echo 500 > "$ac_light"; ac_work now 'com.small com.none'; is "$(tr '\n' ' ' < "$tmp/calls")" 'com.small ' 11
again; ac_most=1; ac_work auto; is "$ready$finished" 10 12; ac_most=15
# Preference and status.
ac_wanted; has "$(ac_status)" 'Menunggu' 13; ac_save appcode.last '26/12 20:10 • 2 aplikasi disiapkan'; has "$(ac_status)" 'Terakhir 26/12' 14
ac_save appcode off; if ac_wanted; then exit 1; fi; has "$(ac_status)" 'Aplikasi: off' 15
echo "Apps OK"
