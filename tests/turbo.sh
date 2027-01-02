#!/system/bin/sh
# Run unprivileged in Termux. The thermal client, sensors and nodes are fixtures.
set -eu
[ "$(id -u)" != 0 ] || exit 1
cd "${0%/*}/.."
tmp=$(mktemp -d "${TMPDIR:?}/rs4-turbo.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
dir=$PWD/module
. ./module/turbo.sh
mkdir -p "$tmp/run" "$tmp/k" "$tmp/power/battery" "$tmp/power/charger"
tb_power=$tmp/power; echo 60 > "$tb_power/battery/capacity"; echo -500000 > "$tb_power/battery/current_now"; echo 0 > "$tb_power/charger/online"
tb_gate=$tmp/gate; echo 0 > "$tb_gate"
tb_mlbb=$tmp/mlbb
# These two live in play.sh and ask Android and the network.
fixed=100; game_scale() { scale=$fixed; gameMode=custom; }; net_now() { net=wifi; }
tb_run=$tmp/run tb_dir=$tmp tb_client=$tmp/client tb_lat=$tmp/latency tb_pref=$tmp/pref
tb_bat=$tmp/batt tb_board=$tmp/board tb_kernel=$tmp/k tb_frames=$tmp/fps tb_gpu=$tmp/gpu tb_hist=$tmp/hist tb_vm=$tmp/vm tb_groups=$tmp/groups tb_bg=$tmp/bg tb_clean=$tmp/clean tb_mem=$tmp/mem tb_voice=$tmp/voice
# The audio server: one value, answered in the hex-dump layout of "service call".
echo 1,1,4,0 > "$tmp/af"; : > "$tmp/afset"
vc_call() {
    case "$1" in
        19) [ ! -e "$tmp/afdead" ] || return 1
            v=$(<"$tmp/af")
            printf "Result: Parcel(\t\n0x00000000: 00000000 00000007 002c0031 002c0031 '........%s.%s.%s.%s.'\n0x00000010: 002c0034 00000030                   '%s.%s.%s...        ')\n" "${v:0:1}" "${v:1:1}" "${v:2:1}" "${v:3:1}" "${v:4:1}" "${v:5:1}" "${v:6:1}" ;;
        18) echo "$2" >> "$tmp/afset"; echo "${2#TranGVoiceMode=}" > "$tmp/af" ;;
    esac
}
echo 'MemAvailable: 2048000 kB' > "$tb_mem"; : > "$tmp/am"
cmd() { echo "$*" >> "$tmp/am"; echo 'MemAvailable: 2560000 kB' > "$tb_mem"; }
tb_proc=$tmp/proc
app() { mkdir -p "$tb_proc/$1"; echo "$2" > "$tb_proc/$1/oom_score_adj"; printf '%s\0' "$3" > "$tb_proc/$1/cmdline"; }
ps() { printf 'PID UID\n11 10001\n12 10002\n13 10002\n14 10207\n15 10311\n16 1000\n17 10207\n18 10003\n99 10004\n'; }
app 11 935 com.idle.app; app 12 905 com.mixed; app 13 200 com.mixed:service; app 14 905 com.termux
app 15 905 com.unused.app; app 16 905 com.system; app 17 0 bun; app 18 905 'com.bad;reboot'
printf '#!/system/bin/sh\n[ ! -e %s/deaf ] || exit 0\necho "$2" >> %s/calls\nprintf %%s "$2" > %s/.current_tp\n' "$tmp" "$tmp" "$tmp" > "$tb_client"
chmod 0700 "$tb_client"
: > "$tb_lat"; : > "$tmp/calls"
echo 0 > "$tmp/k/is_cpu_limit"; echo 0 > "$tmp/k/is_gpu_limit"
printf 'tid bufID name currentFPS targetFPS\n77 0x1 Thread-9 100 120 0\n' > "$tb_frames"
rs_log() { :; }; rs_event() { echo "$*" >> "$tmp/issues"; }
mkdir "$tmp/gpu"; echo '50 0 50' > "$tmp/gpu/gpu_utilization"; echo '9 700000' > "$tmp/gpu/current_freqency"
echo 37 > "$tmp/gpu/custom_boost_gpu_freq"; echo 38 > "$tmp/gpu/total_gpu_freq_level_count"
floor() { [ "$(<"$tmp/gpu/custom_boost_gpu_freq")" = "$1" ] || { echo "Floor $2: $(<"$tmp/gpu/custom_boost_gpu_freq")"; exit 1; }; }
dumpsys() { echo "$*" >> "$tmp/sf"; case "$*" in *thermal*) ;; *-dump*) cat "$tmp/stats" ;; esac; }
printf '%s\n' 'layerName = StatusBar' 'totalFrames = 9999' 'present2present histogram is as below:' '8ms=9999' 'layerName = SurfaceView[com.mobile.legends/x]' 'totalFrames = 1000' 'present2present histogram is as below:' '0ms=0 8ms=970 16ms=22 25ms=5 50ms=2 150ms=1' 'present2presentDelta histogram is as below:' '0ms=1' > "$tmp/stats"; : > "$tmp/sf"
echo 10 > "$tb_vm"; echo 0-3 > "$tb_bg"; game=80
pidof() { echo 70; }
load() { echo "cpu $1 0 0 $2 0 0 0 0 0" > "$tb_proc/stat"; echo "$3 0" > "$tb_proc/uptime"; mkdir -p "$tb_proc/70"; echo "70 (a b) S 1 1 0 0 0 0 0 0 0 0 $4 0 0 0" > "$tb_proc/70/stat"; }
healthy=1
protections_active() { [ "$healthy" = 1 ]; }
cpu_state=idle current_render=77 title=com.mobile.legends label=Performa active=80
foreground() { [ "$1" = 80 ]; }
cpu_update() { :; }
xos_limit() { echo 0; }
temps() { echo "$1" > "$tb_board"; echo "$2" > "$tb_bat"; }
vendor() { printf %s "$1" > "$tmp/.current_tp"; }
is() { [ "$(<"$tmp/.current_tp")" = "$1" ] || { echo "Line $2: expected $1, got $(<"$tmp/.current_tp")"; exit 1; }; }
clean() { [ ! -e "$tb_run/thermal" ] || { echo "Journal left: $(<"$tb_run/thermal")"; exit 1; }; }
calls() { wc -l < "$tmp/calls"; }

temps 42000 390
tb_ready=1
load 0 0 1 0
# MLBB: powerhal has already chosen its own game profile.
vendor thermal_policy_08.conf; turbo_begin
# A missing device or a denied request only disables the wake hint for this game.
(
    tb_lat=$tmp/no-device
    latency_set 150; latency_set 350
    [ -z "$tb_us" ] && [ ! -e "$tb_lat" ] && [ "$(grep -c '^W ' "$tmp/issues")" = 1 ] && ! grep -q '^S ' "$tmp/issues" || exit 1
    tb_lat=$tmp/latency; turbo_begin; latency_set 1050
    [ "$tb_us" = 1050 ] && [ "$(cat "$tb_lat")" = 0x0000041a ] || exit 1
    latency_release; latency_set 1050
    [ "$(grep -c '^S Sentuhan .*1050' "$tmp/issues")" = 1 ] || exit 1
    printf() { return 1; }
    latency_set 350; latency_set 150
    [ -z "$tb_us" ] && [ "$(grep -c '^W ' "$tmp/issues")" = 2 ] && [ ! -e /proc/self/fd/4 ] || exit 1
    [ "$(grep -c '^S ' "$tmp/issues")" = 1 ] || exit 1
)
turbo_update relaxed 350; is rs4_game.conf 1
[ "$(tail -n 1 "$tb_lat")" = 0x0000015e ] || exit 1
n=$(calls); turbo_update relaxed 350; turbo_update relaxed 350; [ "$(calls)" = "$n" ] || exit 1
turbo_update relaxed 150; [ "$(tail -n 1 "$tb_lat")" = 0x00000096 ] || exit 1
# Resume makes powerhal apply its profile again.
vendor thermal_policy_08.conf; turbo_update relaxed 350; is rs4_game.conf 2
# Performance is not held back at the hottest board and battery seen in play.
heat() { temps "$1" "$2"; turbo_update "$3" 150; is "$4" "$5"; }
heat 54000 450 relaxed rs4_game.conf 3; heat 57900 479 relaxed rs4_game.conf 4
# Emergency steps with hysteresis: lite first, vendor limits only above that.
heat 58000 400 relaxed rs4_lite.conf 5; heat 54100 400 relaxed rs4_lite.conf 6; heat 53900 400 relaxed rs4_game.conf 7
heat 50000 480 relaxed rs4_lite.conf 8; heat 50000 460 relaxed rs4_lite.conf 9; heat 50000 459 relaxed rs4_game.conf 10
heat 61000 400 relaxed thermal_policy_08.conf 11; heat 58100 400 relaxed thermal_policy_08.conf 12; heat 57900 400 relaxed rs4_lite.conf 13
heat 50000 500 relaxed thermal_policy_08.conf 14; heat 50000 479 relaxed rs4_lite.conf 15; heat 50000 400 relaxed rs4_game.conf 16
# Balanced starts from the lite profile and steps back earlier.
heat 50000 400 lite rs4_lite.conf 17; heat 54900 459 lite rs4_lite.conf 18; heat 55000 400 lite thermal_policy_08.conf 19
heat 51500 400 lite thermal_policy_08.conf 20; heat 50900 400 lite rs4_lite.conf 21; heat 50000 400 relaxed rs4_game.conf 22
# Missing and invalid sensors are never treated as cold.
temps '' 400; turbo_update relaxed 350; is thermal_policy_08.conf 23
temps -274000 400; turbo_update relaxed 350; is thermal_policy_08.conf 24
temps 42000 390; turbo_update relaxed 350; is rs4_game.conf 25
# Mode change in game returns to the game's own profile, leaving to default.
turbo_stop stay; is thermal_policy_08.conf 11; clean; [ -z "$tb_us" ] || exit 1
turbo_update relaxed 350; is rs4_game.conf 12
turbo_stop; is thermal.conf 13; clean
# powerhal reset first on exit: nothing further to do.
turbo_begin; turbo_update relaxed 350; vendor thermal.conf; n=$(calls); turbo_stop
is thermal.conf 14; clean; [ "$(calls)" = "$n" ] || exit 1
# Balanced, for a game without a vendor entry.
turbo_begin; turbo_update lite 1050; is rs4_lite.conf 15; vendor thermal_policy_08.conf; turbo_update lite 1050; is rs4_lite.conf 15b; turbo_stop; is thermal.conf 16; clean
# User opt-out.
echo stock > "$tb_pref"; turbo_begin; turbo_update relaxed 350; is thermal.conf 17; clean
echo open > "$tb_pref"; tb_health=0; turbo_update relaxed 350; is rs4_game.conf 18
# A new guard process has only the journal.
( . ./module/turbo.sh; tb_run=$tmp/run tb_dir=$tmp tb_client=$tmp/client; thermal_restore )
is thermal.conf 19; clean
# A crash without a journal must not adopt our profile as the original.
st_name=; vendor rs4_game.conf; turbo_begin; turbo_update relaxed 350; turbo_stop stay; is thermal.conf 20; clean
vendor rs4_lite.conf; st_name=; turbo_begin; turbo_update lite 1050; turbo_stop stay; is thermal.conf 20b; clean
# Protection unavailable.
turbo_begin; turbo_update relaxed 350; healthy=0; tb_health=0; turbo_update relaxed 350
is thermal.conf 21; clean; [ -z "$tb_us" ] || exit 1; turbo_update relaxed 350; is thermal.conf 22; healthy=1
# An unknown profile, or a persistent competitor, wins.
vendor other.conf; turbo_begin; turbo_update relaxed 350; is other.conf 23; clean; turbo_stop; is other.conf 24
vendor thermal.conf; turbo_begin; turbo_update relaxed 350; vendor other.conf; turbo_update relaxed 350
is other.conf 25; clean
vendor thermal.conf; turbo_begin; i=0; n=$(calls)
while [ $i -lt 25 ]; do turbo_update relaxed 350; vendor thermal_policy_02.conf; i=$((i+1)); done
turbo_update relaxed 350; is thermal_policy_02.conf 26; clean; turbo_stop
[ "$(calls)" = $((n+2)) ] || { echo 'Fighting PowerHAL'; exit 1; }
# thermal_core stops answering, first on entry and then on exit.
vendor thermal.conf; turbo_begin; : > "$tmp/deaf"; turbo_update relaxed 350; is thermal.conf 27; clean
rm "$tmp/deaf"; turbo_begin; turbo_update relaxed 350; is rs4_game.conf 28
: > "$tmp/deaf"; turbo_stop || :; [ -s "$tb_run/thermal" ] || exit 1
rm "$tmp/deaf"; thermal_restore; is thermal.conf 29; clean
# No support file match: thermal stays untouched, latency still works.
tb_ready=0; turbo_begin; turbo_update relaxed 350; is thermal.conf 30; clean; turbo_stop
# Summary: only sessions of at least 60 samples replace the previous one.
tb_ready=1; turbo_begin; turbo_update relaxed 350; session_pause; [ ! -e "$tb_run/last_session" ] || exit 1
st_name=; turbo_begin; echo 1 > "$tmp/k/is_cpu_limit"; temps 49300 421; i=0
while [ $i -lt 60 ]; do turbo_update relaxed 350; st_next=0; i=$((i+1)); done
turbo_stop; st_from=$((st_from-61)); session_pause; cat "$tb_run/last_session"
grep -q 'FPS rata-rata 100, target rata-rata 120 • turun 100%.*papan maks. 49 °C • baterai maks. 42 °C • batas kernel 60/60 • XOS 0/60' "$tb_run/last_session"
# The long session cleaned exactly once, later sessions wait for the cooldown.
[ "$(sort "$tmp/am" | tr '\n' ' ')" = 'activity kill --user 0 com.idle.app activity kill --user 0 com.unused.app ' ] || { cat "$tmp/am"; exit 1; }
[ "$(<"$tb_run/last_clean")" = 'com.mobile.legends • 2 aplikasi • RAM tersedia 2000 → 2500 MB' ] || exit 1
ticks() { st_name=; turbo_begin; i=0; while [ $i -lt 15 ]; do turbo_update relaxed 350; i=$((i+1)); done; turbo_stop; }
ticks; [ "$(wc -l < "$tmp/am")" = 2 ] || exit 1
[ "$(idle_apps | sort | tr '\n' ' ')" = 'com.idle.app com.unused.app ' ] || { idle_apps; exit 1; }
rm -r "$tb_proc/17"; [ "$(idle_apps | sort | tr '\n' ' ')" = 'com.idle.app com.termux com.unused.app ' ] || { idle_apps; exit 1; }
echo off > "$tb_clean"; cl_next=0; ticks; [ "$(wc -l < "$tmp/am")" = 2 ] || exit 1
echo on > "$tb_clean"; ticks; [ "$(wc -l < "$tmp/am")" = 5 ] || exit 1
# A short break continues the same summary; a long one or another game does not.
st_name=; turbo_begin; i=0; while [ $i -lt 60 ]; do turbo_update relaxed 150; i=$((i+1)); done
st_from=$((SECONDS-300)); turbo_stop; session_pause; grep -q '• 5 mnt •' "$tb_run/last_session"
turbo_begin; [ "$st_ticks" = 60 ] || exit 1; turbo_update relaxed 150
st_from=$((SECONDS-240)); turbo_stop; session_pause; grep -q '• 9 mnt •' "$tb_run/last_session"
(
    echo 'absent angle 1798895001' > "$tmp/renderer.$title.pref"
    turbo_begin; [ "$st_ticks" = 0 ] || exit 1
    turbo_update relaxed 150; turbo_stop; session_pause
    turbo_begin; [ "$st_ticks" = 1 ] || exit 1
    echo 'absent native 1798895041' > "$tmp/renderer.$title.pref"
    turbo_begin; [ "$st_ticks" = 0 ] || exit 1
    rm "$tmp/renderer.$title.pref"
)
st_paused=$((SECONDS-181)); turbo_begin; [ "$st_ticks" = 0 ] && [ "$cl_step" = wait ] || exit 1
session_pause; title=other; turbo_begin; [ "$st_ticks" = 0 ] || exit 1; turbo_stop
# So does another resolution: the game was started again, and is measured anew.
i=0; while [ $i -lt 60 ]; do turbo_update relaxed 150; i=$((i+1)); done; session_pause; turbo_begin; [ "$st_ticks" = 60 ] || exit 1; session_pause; fixed=80; turbo_begin; [ "$st_ticks" = 0 ] && [ "$st_scale" = 80 ] || exit 1; turbo_stop; fixed=100
# Causes, in order of priority, then the saved history.
frames() { printf 'tid bufID name currentFPS targetFPS\n77 0x1 Thread-9 %s 120 0\n' "$1" > "$tb_frames"; }
one() { st_next=0; turbo_update relaxed 150; }
echo 0 > "$tmp/k/is_cpu_limit"; temps 42000 390; st_name=; title=com.mobile.legends; load 0 0 100 0; frames 120; turbo_begin; one
[ "$st_low" = 0 ] || exit 1
frames 90; load 10 90 105 10; one; [ "$w_other" = 1 ] || { echo "other $w_other"; exit 1; }
load 100 100 110 20; one; [ "$c_load" = 90 ] && [ "$w_cpu" = 1 ] || { echo "cpu $c_load"; exit 1; }
load 190 110 115 520; one; [ "$p_load" = 100 ] && [ "$w_panel" = 1 ] || { echo "panel $p_load"; exit 1; }
echo '97 0 3' > "$tmp/gpu/gpu_utilization"; echo '0 1003000' > "$tmp/gpu/current_freqency"; load 280 120 120 1020; one; [ "$w_gpu" = 1 ] || exit 1
echo 1 > "$tmp/k/is_gpu_limit"; one; [ "$w_heat" = 1 ] || exit 1; echo 0 > "$tmp/k/is_gpu_limit"
frames 120; one; [ "$st_low" = 5 ] && [ "$st_count" = 7 ] || exit 1
rm -rf "$tb_hist"; frames_start; st_from=$((SECONDS-60)); frames_read; st_id=100; st_ticks=60; st_from=$((SECONDS-125)); turbo_stop; session_pause
[ "$(sed -n 1p "$tb_hist/100")" = 'M|100|com.mobile.legends|Performa|2|98|120|71|42|39|1|1|1|1|1|63|6|70|42|1003|0' ] || { cat "$tb_hist/100"; exit 1; }
[ "$(sed -n 2p "$tb_hist/100")" = 'P|120,120,42 90,90,42 90,90,42 90,90,42 90,90,42 90,90,42 120,120,42' ] || { cat "$tb_hist/100"; exit 1; }
grep -q '^H|[0-9]*|[0-9]*|[0-9]*-[0-9]*:3 [0-9]*-[0-9]*:3$' "$tb_hist/100" || { cat "$tb_hist/100"; exit 1; }
grep -q '^G|1|7|7|5|98|0|0$' "$tb_hist/100" || { cat "$tb_hist/100"; exit 1; }
# The conditions of the session: resolution, network, battery, drain, choices, ping.
[ "$(grep '^D|' "$tb_hist/100")" = 'D|100|wifi|60|60|0|500|open|on|0|0|0|custom' ] || { cat "$tb_hist/100"; exit 1; }
fixed=80; st_name=; turbo_begin; echo 40 > "$tb_power/battery/capacity"; echo -900000 > "$tb_power/battery/current_now"; one; echo 1 > "$tb_power/charger/online"; echo -90000 > "$tb_power/battery/current_now"; one; echo 0 > "$tb_power/charger/online"; echo 300000 > "$tb_power/battery/current_now"; one; echo -700000 > "$tb_power/battery/current_now"; one
echo '35 95 210' > "$tb_run/ping"; echo stock > "$tb_pref"; [ "$(session_facts)" = 'D|80|wifi|60|40|25|800|stock|on|35|95|210|custom' ] || { session_facts; exit 1; }
# Data sessions add the physical SIM slot only when the helper knows it.
(
    st_route=ccmni1; route_sample() { :; }; internet_path() { echo sim2; }
    [ "$(session_facts)" = 'D|80|data|60|40|25|800|stock|on|35|95|210|custom|2' ] || { session_facts; exit 1; }
    session_controls balanced auto; session_controls performance quick
    session_facts full | grep -q '^V|1|1|quick|unknown|sim2|4|1|2|' || exit 1
    internet_path() { echo wifi; }
    [ "$(session_facts)" = 'D|80|wifi|60|40|25|800|stock|on|35|95|210|custom' ] || exit 1
    internet_path() { return 1; }
    [ "$(session_facts)" = 'D|80|none|60|40|25|800|stock|on|35|95|210|custom' ] || exit 1
) || exit 1
echo open > "$tb_pref"; rm "$tb_run/ping"; turbo_stop; fixed=100; st_id=100
printf '%s\n' '@30-60 8ms=3500 50ms=2 300ms=1' '@60-90 8ms=3600' '@90-121 8ms=3500 49ms=9' '@121-150 8ms=3000 1000ms=1' > "$tb_run/frames"
[ "$(frames_spans)" = 'H|30|150|30-60:3 121-150:1' ] || { frames_spans; exit 1; }
frames_spans full | grep -q '^F|1|120|13613|2|13$' || { frames_spans full; exit 1; }
printf '%s\n' '@30-60 8ms=3000' '@60-90' '@90-120 8ms=3000' > "$tb_run/frames"
echo '@120-150 8ms=0 50ms=0' >> "$tb_run/frames"
frames_spans full | grep -q '^F|1|60|6000|0|0$' || exit 1
echo '@110-140 8ms=3000' >> "$tb_run/frames"
if frames_spans full | grep -q '^F|'; then exit 1; fi
for extra in '@60-60 8ms=2000' '@60-90 8ms=abc'; do
    printf '%s\n' '@30-60 8ms=3000' "$extra" > "$tb_run/frames"
    if frames_spans full | grep -q '^F|'; then exit 1; fi
done
echo '@30-60 8ms=3600' > "$tb_run/frames"; [ "$(frames_spans)" = 'H|30|60|' ] || exit 1; : > "$tb_run/frames"; [ -z "$(frames_spans)" ] || exit 1
# Continuing rewrites the same file; long sessions stay small; thirty are kept.
i=0; while [ $i -lt 700 ]; do echo "$i 118 120 45 40 50 40 1 -"; i=$((i+1)); done > "$tb_run/trace"; history_save
[ "$(ls -d "$tb_hist"/[0-9]* | wc -l)" = 1 ] && [ "$(sed -n 2p "$tb_hist/100" | wc -w)" -le 60 ] || exit 1
i=101; while [ $i -le 131 ]; do st_id=$i; history_save; i=$((i+1)); done
[ "$(ls -d "$tb_hist"/[0-9]* | wc -l)" = 30 ] && [ ! -e "$tb_hist/101" ] && [ -s "$tb_hist/131" ] && [ "$(ls "$tb_hist/log" | wc -l)" = 5 ] || { ls "$tb_hist"; exit 1; }
# Memory reserve: raised in game, back to the old value, never above others.
vmis() { [ "$(<"$tb_vm")" = "$1" ] || { echo "vm $2: $(<"$tb_vm")"; exit 1; }; }
st_name=; vendor thermal.conf; turbo_begin; vmis 10 1; one; vmis 200 2; turbo_stop; vmis 10 3; [ ! -e "$tb_run/vm" ] || exit 1
one; echo 10 > "$tb_vm"; one; vmis 200 4; memory_reserve off; vmis 10 5; one; echo 150 > "$tb_vm"; memory_reserve off; vmis 150 6
echo 200 > "$tb_vm"; one; [ ! -e "$tb_run/vm" ] || exit 1; turbo_stop; vmis 200 7; echo 10 > "$tb_vm"
echo 33 > "$tb_run/vm"; echo 200 > "$tb_vm"; ( memory_reserve off ); vmis 33 8; echo 10 > "$tb_vm"
# Background cores: two in Performance only, the old range afterwards.
bg() { [ "$(<"$tb_bg")" = "$1" ] || { echo "bg $2: $(<"$tb_bg")"; exit 1; }; }
st_name=; turbo_begin; one; bg 0-1 1; turbo_update lite 1050; bg 0-3 2; one; bg 0-1 3; turbo_stop; bg 0-3 4; [ ! -e "$tb_run/bg" ] || exit 1
one; echo 0-7 > "$tb_bg"; background_cores off; bg 0-7 5; echo 0 > "$tb_bg"; one; bg 0 6; turbo_stop; bg 0 7
echo 0-1 > "$tb_bg"; echo junk > "$tb_run/bg"; ( background_cores off ); bg 0-3 8
# Context: differences with totals far beyond 32 bits, then the likely reason.
kern() { mkdir -p "$tb_proc/pressure" "$tb_proc/80" "$tb_groups/uid_10301" "$tb_groups/uid_10500"
    echo "some avg10=0 total=$1" > "$tb_proc/pressure/memory"; echo "some avg10=0 total=$2" > "$tb_proc/pressure/io"
    printf 'allocstall_normal %s\nallocstall_movable 0\npswpin 5\n' "$3" > "$tb_proc/vmstat"; echo "80 (a) b) S 1 1 0 0 0 0 0 0 $4 0" > "$tb_proc/80/stat"
    echo 'usage_usec 90000000000' > "$tb_groups/uid_10301/cpu.stat"; echo "usage_usec $5" > "$tb_groups/uid_10500/cpu.stat"; }
echo '10301 com.mobile.legends 80 x' > "$tb_run/game"; : > "$tb_run/ctx"; rm -f "$tb_run/ctx.state"
kern 60000000000 5000000000 100 7 40000000000; context_read 0 1 ''; [ ! -s "$tb_run/ctx" ] || exit 1
kern 60000900000 5000300000 140 9 40003000000; context_read 30 60 '8ms=9 50ms=3 90ms=2'
[ "$(<"$tb_run/ctx")" = '30-60 5 3.0 1.0 40 0 2 10500 10' ] || { cat "$tb_run/ctx"; exit 1; }
kern 60000900000 5003300000 140 9 40003000000; context_read 60 90 '8ms=9 50ms=4'; kern 60000900000 5003300000 140 9 40018000000; context_read 90 120 '50ms=6'
kern 60000900000 5003300000 140 9 40018000000; context_read 120 150 '50ms=1'; context_read 150 180 '8ms=9'
[ "$(context_sum)" = 'S|5|4|6|1|' ] || { cat "$tb_run/ctx"; context_sum; exit 1; }
(
    printf '%s\n' '0-30 29 0 0 0 0 0 10001 30' '30-60 1 0 0 0 0 0 10002 30' > "$tb_run/ctx"
    printf '%s\n' '5 119 120' '15 94 120' '20 90 120' '41 110 120' > "$tb_run/trace"
    cmd() { echo 'package:org.example.app uid:10001'; }
    [ "$(context_sum full)" = "$(printf 'S|0|0|30|0|org.example.app\nA|1|29|1')" ] || { context_sum full; exit 1; }
    echo '33 92 120' > "$tb_run/trace"
    context_sum full | grep -q '^A|1|29|0$' || exit 1
    cmd() { printf 'package:org.example.one\npackage:org.example.two\n'; }
    [ "$(context_sum full)" = 'S|0|0|30|0|' ] || exit 1
) || exit 1
# GPU floor: only when frames are late and the GPU is full at a low clock;
# dropped after 30 s on target, when hot, on stock limits or when gone.
gpu() { echo "$1 0 0" > "$tmp/gpu/gpu_utilization"; echo "9 $2" > "$tmp/gpu/current_freqency"; }
temps 42000 390; echo open > "$tb_pref"; st_name=; vendor thermal.conf; frames 90; turbo_begin; gpu 99 1003000; one; one; floor 37 1
# The case seen in play: full at 390 MHz, but on target. Leave it alone.
frames 118; gpu 100 390000; one; one; one; floor 37 2
frames 90; gpu 60 390000; one; one; floor 37 3
gpu 99 600000; one; floor 11 4; [ -e "$tb_run/gpu" ] || exit 1
healthy=0; tb_health=0; one; floor 37 protection; vmis 10 protection; bg 0-3 protection
[ -z "$tb_us" ] && [ "$tb_state" = external ] || exit 1
temps 62000 505; one; floor 37 hot; vmis 10 hot; bg 0-3 hot
healthy=1; temps 42000 390; turbo_begin; one; floor 11 resumed
vendor other.conf; turbo_update relaxed 350; floor 37 external; vmis 10 external; bg 0-3 external
[ -z "$tb_us" ] || exit 1
vendor thermal.conf; turbo_begin; one; floor 11 resumed2
frames 119; gpu 95 857000; one; one; one; one; one; floor 11 5; one; floor 37 6; [ ! -e "$tb_run/gpu" ] || exit 1
frames 90; gpu 99 600000; one; floor 11 7; frames 119; one; one; one; frames 100; one; frames 119; one; one; one; one; one; floor 11 8; one; floor 37 9
frames 90; one; floor 11 10; temps 58000 390; one; floor 37 11; temps 42000 390; one; floor 11 12
turbo_stop; floor 37 13; turbo_begin; one; floor 11 14; echo stock > "$tb_pref"; tb_health=0; one; floor 37 15; echo open > "$tb_pref"; tb_health=0
one; floor 11 16; echo 37 > "$tmp/gpu/custom_boost_gpu_freq"; gpu 99 1003000; one; [ "$gf_state" = off ] || exit 1
echo 20 > "$tmp/gpu/custom_boost_gpu_freq"; gpu 99 600000; one; one; floor 20 17; turbo_stop; floor 20 18
echo 11 > "$tmp/gpu/custom_boost_gpu_freq"; : > "$tb_run/gpu"; gf_state=off; ( gpu_floor off ); floor 37 19; [ ! -e "$tb_run/gpu" ] || exit 1
# Frame times: advance the fixture clock, not the deadline. Two ticks in
# the same real second have zero span and must not produce a histogram.
: > "$tmp/sf"; st_name=; turbo_begin; one
[ ! -s "$tmp/sf" ] || exit 1
SECONDS=$fr_next; one
grep -q -- '-clear -enable' "$tmp/sf" || exit 1
SECONDS=$fr_next; one
[ "$(wc -l < "$tb_run/frames")" = 1 ] && [ "$(frames_sum)" = '63 3' ] ||
    { echo "Histogram SurfaceFlinger: harus 63 3, terbaca $(frames_sum)"; exit 1; }
session_pause; tail -n 1 "$tmp/sf" | grep -q -- '-disable -clear' && [ ! -e "$tb_run/frametime" ] || exit 1; turbo_stop
# Voice changer: only the exact XOS value is replaced, and only our own undone.
af() { [ "$(<"$tmp/af")" = "$1" ] || { echo "voice $2: $(<"$tmp/af")"; exit 1; }; }
sets() { [ "$(wc -l < "$tmp/afset")" = "$1" ] || { echo "voice writes $2"; cat "$tmp/afset"; exit 1; }; }
: > "$tmp/afset"; echo 1,1,4,0 > "$tmp/af"; rm -f "$tb_run/voice"; turbo_begin
vc_until=0; voice_sync performance; af 1,1,4,0 1; vc_until=$((SECONDS+60))
voice_sync eco; af 1,1,4,0 2; voice_sync off; af 1,1,4,0 3; sets 0 4
voice_sync performance; af 0,1,4,0 5; voice_sync performance; sets 1 6
echo 1,1,4,0 > "$tmp/af"; voice_sync balanced; af 0,1,4,0 7
turbo_stop stay; af 0,1,4,0 8; turbo_stop; af 1,1,4,0 9; [ ! -e "$tb_run/voice" ] || exit 1; sets 3 10; turbo_stop; sets 3 11
for v in 1,1,4,1 2,1,4,0 1,0,4,0 0,1,4,0 9999999; do echo "$v" > "$tmp/af"; voice_sync performance; af "$v" "$v"; turbo_stop; af "$v" "$v"; done; sets 3 12
echo 1,1,4,0 > "$tmp/af"; voice_sync performance; voice_sync eco; af 1,1,4,0 13; voice_sync performance; echo stock > "$tb_voice"; voice_sync performance; af 1,1,4,0 14
voice_sync performance; af 1,1,4,0 15; echo fast > "$tb_voice"; voice_sync performance; echo 1,1,4,1 > "$tmp/af"; turbo_stop; af 1,1,4,1 16
echo 1,1,4,0 > "$tmp/af"; : > "$tmp/afdead"; voice_sync performance; rm "$tmp/afdead"; af 1,1,4,0 17; [ ! -e "$tb_run/voice" ] || exit 1
voice_sync performance; af 0,1,4,0 18; ( voice_restore ); af 1,1,4,0 19; ld_panel=; voice_sync performance; af 0,1,4,0 20; turbo_stop; af 1,1,4,0 21
# XArena panel: out of the two-core group while playing, back only if unused.
mkdir -p "$tmp/sets/foreground" "$tmp/sets/background"; tb_sets=$tmp/sets; F=$tb_sets/foreground/cgroup.procs B=$tb_sets/background/cgroup.procs
reset() { rm -f "$F" "$B" "$tb_run/panel"; }; pan() { echo "$1" > "$tb_proc/70/cpuset"; echo "$2" > "$tb_proc/70/oom_score_adj"; }
no() { [ ! -e "$1" ] || { echo "panel $2"; exit 1; }; }; yes() { [ "$(<"$1")" = 70 ] || { echo "panel $2"; exit 1; }; }
printf 'com.transsion.smartpanel\0' > "$tb_proc/70/cmdline"; reset; ld_panel=; ld_up=9; pan /background 500
panel_cores off; no "$B" 1; panel_cores on; yes "$F" 2; [ "$ld_panel$ld_up" = 700 ] || exit 1; pan /foreground 500; panel_cores off; yes "$B" 3; no "$tb_run/panel" 4
reset; pan /foreground 200; panel_cores on; no "$F" 5; no "$tb_run/panel" 6; pan /background 900; panel_cores on; pan /foreground 200; panel_cores off; no "$B" 7
reset; pan /background 900; panel_cores on; pan /background 900; panel_cores off; no "$B" 8
reset; panel_cores on; pan /foreground 900; printf 'com.other\0' > "$tb_proc/70/cmdline"; turbo_stop; no "$B" 9; no "$tb_run/panel" 10
# Exercise the real governor handoff, GPU floor, FPSGO and profile client
# together. Only the nodes, time, Binder commands and foreground are fixtures.
. ./module/cpu.sh
cpu_root=$tmp/cpu cpu_run=$tb_run guard=$$
for policy in policy0 policy6; do
    base=$cpu_root/$policy
    mkdir -p "$base/schedutil"
    echo mtk-cpufreq-hw > "$base/scaling_driver"
    echo 'performance schedutil' > "$base/scaling_available_governors"
    echo schedutil > "$base/scaling_governor"
    echo 1000 > "$base/schedutil/rate_limit_us"
done
enabled() { :; }
protections_active() { :; }
governor() {
    [ "$(<"$cpu_root/policy0/scaling_governor")" = "$1" ] && [ "$(<"$cpu_root/policy6/scaling_governor")" = "$1" ] ||
        { echo "Governor $2: $cpu_state, $tb_boost"; exit 1; }
}
flag=0
xos_limit() { echo "$flag" >> "$tmp/checks"; [ "$flag" != fail ] && echo "$flag"; }
timeout() { [ "$*" = '1 cmd display get-active-mode 0' ] && echo 'Mode ID: 1, Resolution: 720x1612, Refresh Rate: 60,00 Hz'; }
dumpsys() {
    case "$*" in
        *thermal_engine*)
            echo hit >> "$tmp/dumps"
            printf '%s\n' 'Foreground package: com.private.example' 'Current Scene: scene_video_call' 'Last refresh rate: 1' 'Last CPU level: 17' ;;
    esac
}
sample() {
    SECONDS=$1
    printf '77 0x1 Thread-9 %s %s 0\n88 0x2 Other 21 30 0\ndfps_ceiling:%s\n' "$2" "$3" "$4" > "$tb_frames"
    one
}
st_name=; SECONDS=1000; temps 47000 390; vendor thermal_policy_08.conf
echo 37 > "$tb_gpu/custom_boost_gpu_freq"; gpu 99 600000
turbo_begin; fr_next=5000; sample 1000 91 120 120; governor performance first; floor 11 first
n=$(calls); flag=1; sample 1005 59 60 60
governor schedutil cap; floor 37 cap; is rs4_game.conf cap
[ "$st_xos:$st_limited:$st_drops:$s_ceiling" = 1:0:1:60 ] && [ "$tb_us" = 150 ] || exit 1
grep -q 'Layar 60,00 Hz .*scene_video_call · depan=lain .*refreshRate=1' "$tmp/issues"
[ "$st_scene" = mixed ] || exit 1
if grep -q 'com.private.example' "$tmp/issues"; then exit 1; fi
sample 1010 60 60 60
[ "$(wc -l < "$tmp/dumps")" = 1 ] && [ "$(calls)" = "$n" ] || exit 1
# The flag flickers, and then a read fails. Neither is a confirmed release.
tb_xos_due=0; flag=0; sample 1011 85 120 120; governor schedutil clearing
tb_xos_due=0; flag=1; sample 1014 57 60 60; governor schedutil relimit
tb_xos_due=0; flag=0; sample 1016 110 120 120
flag=fail; sample 1021 90 120 120; governor schedutil missing; floor 37 missing
[ "$st_unknown" = 1 ] && [ "$(calls)" = "$n" ] || exit 1
vendor thermal_policy_08.conf; flag=0; sample 1026 90 120 120; is thermal_policy_08.conf takeover
sample 1031 119 120 120; governor schedutil steady; is rs4_game.conf recovered
sample 1036 90 120 120; governor performance demand; floor 11 demand
# Kernel limits take effect even before the next five-second frame sample.
echo 1 > "$tb_kernel/is_gpu_limit"; turbo_update relaxed 150
governor schedutil kernel; floor 37 kernel
echo 0 > "$tb_kernel/is_gpu_limit"; sample 1040 110 120 120; sample 1045 90 120 120
governor performance cool; floor 11 cool
temps 58000 420; turbo_update relaxed 150; governor schedutil hot; floor 37 hot
temps 46000 390; sample 1050 90 120 120; governor performance normal
cpu_restore; turbo_stop; st_ticks=60; session_pause
grep -q '^T|60|1|3|1|2|120$' "$tb_hist/$st_id"
(
    st_name=; turbo_begin; fr_next=5000
    echo '?' > "$tb_kernel/is_cpu_limit"
    sample 1060 90 120 120; governor schedutil unreadable; floor 37 unreadable
    [ "$st_limited:$st_kernel_unknown:$tb_boost" = 0:1:hold ] || exit 1
    echo 0 > "$tb_kernel/is_cpu_limit"
    sample 1065 90 120 120; governor schedutil checking
    sample 1070 90 120 120; governor performance recovered
    cpu_restore; turbo_stop
)
# Opening at 60 is not heat. Only a simultaneous ceiling and target
# reduction prompts coasting; a low target alone must not suppress help.
st_name=; turbo_begin; fr_next=5000; sample 1100 60 60 60; governor performance lobby
sample 1105 118 120 120; sample 1110 59 60 120; governor performance low
sample 1115 120 120 120; sample 1120 60 60 60; governor schedutil ceiling
[ "$st_xos:$st_limited:$st_drops" = 0:0:2 ] || exit 1
sample 1125 80 120 120; governor performance climb
# During actual charging, back off when comfortably on target, but
# do not churn governors on a brief miss. XOS charge pauses are exempt.
echo 1 > "$tb_power/charger/online"; echo 2600000 > "$tb_power/battery/current_now"; echo 1 > "$tb_gate"
for t in 1160 1165 1170; do sample "$t" 119 120 120; done
governor performance paused
echo 0 > "$tb_gate"
sample 1175 119 120 120; sample 1180 120 120 120; governor performance early
sample 1185 119 120 120; governor schedutil charging; floor 37 charging
sample 1190 90 120 120; governor performance deficit; floor 11 deficit
for t in 1195 1200 1205; do sample "$t" 120 120 120; done
governor performance cooldown
cpu_restore; turbo_stop; clean; governor schedutil exit; floor 37 exit
# A game resumed under a pre-existing XOS cap never pulses maximum.
flag=1; st_name=; n=$(calls); turbo_begin; sample 1210 40 60 60
governor schedutil resumed; floor 37 resumed; [ "$(calls)" = "$n" ] || exit 1
shots=$(wc -l < "$tmp/dumps"); sample 1225 58 60 60; sample 1240 60 60 60
[ "$(wc -l < "$tmp/dumps")" = $((shots+1)) ] || exit 1
turbo_stop
# A boot mapping is not a match-time observation. Confirm the selected
# scene once after entering MLBB, without logging other foreground names.
flag=0; st_name=; echo mounted > "$tb_mlbb"; SECONDS=1300
shots=$(wc -l < "$tmp/dumps"); turbo_begin; sample 1300 119 120 120; sample 1304 118 120 120
[ "$(wc -l < "$tmp/dumps")" = "$shots" ] || exit 1
sample 1305 120 120 120; sample 1330 119 120 120
[ "$(wc -l < "$tmp/dumps")" = $((shots+1)) ] || exit 1
cpu_restore; turbo_stop
title=com.other.game; turbo_begin; sample 1350 119 120 120
[ "$(wc -l < "$tmp/dumps")" = $((shots+1)) ] || exit 1
cpu_restore; turbo_stop

# First login after boot: XArena says Performance but TranUSF was never
# notified. Simulate the observer (the test never calls Android's settings).
title=com.mobile.legends listed=1 panel=performance rs_dir=$tmp/opt rs_app=$tmp/apk
mkdir "$rs_dir" "$rs_app"; echo on > "$rs_dir/mlbb"; echo installed > "$rs_dir/widget.sum"
secure=2 global=1 fail=0 notices=0 visible=1
mlbb_notify() { notices=$((notices+1)); mlbb_send "$1"; }
echo '10001 com.mobile.legends 80 com.mobile.legends:UnityKillsMe' > "$tb_run/game"
echo '3100000.12 55.49' > "$tb_proc/uptime"
reply='result=1, data="RS4:sent"'
timeout() {
    case "$*" in
        '1 cmd display get-active-mode 0') echo 'Refresh Rate: 120,00 Hz' ;;
        '1 cmd settings --user 0 get global transsion_game_mode') echo "$global" ;;
        '1 cmd settings --user 0 get secure transsion_game_function_mode') echo "$secure"; return "$fail" ;;
        "4 cmd activity broadcast --user 0 -f 0x10000020 -n local.rs4.widget/.GameModeSync -a local.rs4.widget.SYNC_MLBB --ei mode $secure --el sent 3100000120")
            echo broadcast >> "$tmp/sent"
            echo "Broadcast completed: $reply"
            [ "$reply" != timeout ] ;;
        *) echo "$*" >> "$tmp/unexpected"; return 1 ;;
    esac
}
foreground() { [ "$visible" = 1 ]; }
dumpsys() {
    case "$*" in
        *thermal_engine\ state) echo hit >> "$tmp/dumps"; cat "$tmp/usf" ;;
    esac
}
cat > "$tmp/stale" <<'STATE'
    === Thermal Engine State ===
    Foreground package: com.mobile.legends
    Last temperature level: 44
    Current game mode: 1
    Current game function mode: 0
    Last CPU level: 0
    Last refresh rate: 0
    Is multi-window: false
    Current Scene: scene_game
    === End of Thermal Engine State ===
STATE
cp "$tmp/stale" "$tmp/usf"
SECONDS=1500; st_name=; turbo_begin; fr_next=5000; shots=$(wc -l < "$tmp/dumps")
sample 1505 118 120 120
[ "$notices:$tb_verify" = 1:2 ] && ! grep -q '^S Thermal MLBB:' "$tmp/issues" || exit 1
grep -q '^I Thermal MLBB: APK RS4 mengirim' "$tmp/issues"
sed 's/function mode: 0/function mode: 2/;s/scene_game$/scene_game_performance_mode/' "$tmp/stale" > "$tmp/usf"
sample 1519 120 120 120
[ "$(wc -l < "$tmp/dumps")" = $((shots+1)) ] || exit 1
sample 1520 120 120 120; sample 1530 120 120 120
grep -q '^S Thermal MLBB: mode 2 ' "$tmp/issues"
[ "$notices:$tb_probe" = 1:0 ] && [ "$(wc -l < "$tmp/dumps")" = $((shots+2)) ] || exit 1
cpu_restore; turbo_stop

# Quick re-entry, followed by ordinary new sessions. No repeat notification
# on a stale reply or a thermal edge, and no false success for a stale scene.
cp "$tmp/stale" "$tmp/usf"
turbo_begin; sample 1540 120 120 120; [ "$notices:$tb_verify" = 1: ] || exit 1
SECONDS=1800; turbo_begin; sample 1805 120 120 120
sed 's/function mode: 0/function mode: 2/' "$tmp/stale" > "$tmp/usf"
sample 1820 120 120 120
grep -q '^W Thermal MLBB: profil belum terkonfirmasi' "$tmp/issues"
[ "$notices:$tb_probe" = 2:0 ] && [ "$(grep -c '^S Thermal MLBB:' "$tmp/issues")" = 1 ] || exit 1
cp "$tmp/stale" "$tmp/usf"; SECONDS=2100; usf_snapshot
[ "$notices" = 2 ] || exit 1
skip() {
    tb_probe=$SECONDS tb_verify= tb_sync_after=0
    usf_snapshot
    [ "$notices:$tb_verify" = 2: ] || { echo "Unexpected notify: $1"; exit 1; }
}
for change in '$d' '/Thermal Engine State/d' '/function mode/d' 's/function mode: 0/function mode: 2/' \
    's/legends/legends:secondary/' 's/legends/other/' 's/game mode: 1/game mode: 0/' \
    's/false/true/' 's/refresh rate: 0/refresh rate: 1/' 's/scene_game/defaultScene/'; do
    sed "$change" "$tmp/stale" > "$tmp/usf"; skip "$change"
done
cp "$tmp/stale" "$tmp/usf"
for secure in 0 1 3 null '' '2 x'; do skip "secure=$secure"; done
secure=2; fail=1; skip timeout; fail=0; global=0; skip inactive; global=1
listed=0; skip unlisted; listed=1; visible=0; skip left; visible=1
panel=eco; skip eco; panel=performance; title=com.other.game; skip other; title=com.mobile.legends
echo off > "$rs_dir/mlbb"; skip disabled; echo on > "$rs_dir/mlbb"
echo skipped > "$tb_mlbb"; skip unmounted; echo mounted > "$tb_mlbb"
rmdir "$rs_app"; skip absent; mkdir "$rs_app"
rm "$rs_dir/widget.sum"; skip unmanaged; echo installed > "$rs_dir/widget.sum"
tb_xos=1; skip xos; tb_xos=0; tb_limited=1; skip kernel; tb_limited=0; tb_hot=1; skip hot; tb_hot=0
panel=balanced secure=1 tb_probe=$SECONDS
usf_snapshot
[ "$notices:$tb_verify" = 3:1 ] || exit 1
sed 's/function mode: 0/function mode: 1/' "$tmp/stale" > "$tmp/usf"
SECONDS=$tb_usf_due; usf_snapshot
grep -q '^S Thermal MLBB: mode 1 ' "$tmp/issues"
# The game may move to the background or be replaced while the child starts.
visible=0; mlbb_send 1; visible=1
echo '10001 com.mobile.legends 81 com.mobile.legends' > "$tb_run/game"; mlbb_send 1
echo '10001 com.other 80 com.other' > "$tb_run/game"; mlbb_send 1
[ "$(wc -l < "$tmp/sent")" = 3 ] || exit 1
echo '10001 com.mobile.legends 80 com.mobile.legends' > "$tb_run/game"
reply='result=0, data="RS4:skip"'; mlbb_send 1
grep -q '^I Thermal MLBB: sesi atau mode berubah' "$tmp/issues"
reply='result=0, data="RS4:error"'; mlbb_send 1
grep -q '^W Thermal MLBB: permintaan baca ulang gagal' "$tmp/issues"
for reply in 'result=1' 'result=0' timeout; do mlbb_send 1; done
[ "$(grep -c '^W Thermal MLBB: belum ada konfirmasi' "$tmp/issues")" = 3 ] || exit 1
[ "$(grep -c '^S Thermal MLBB:' "$tmp/issues")" = 2 ] || exit 1
[ ! -e "$tmp/unexpected" ] || exit 1
cpu_restore; turbo_stop
echo 'Turbo: governor, GPU, XOS limits, cooldown, charging, history, guard and recovery OK'
