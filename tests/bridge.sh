#!/system/bin/sh
# Run unprivileged in Termux. Charger, panel and settings are fixtures.
set -u
[ "$(id -u)" != 0 ] || exit 1
cd "${0%/*}/.."
tmp=$(mktemp -d "${TMPDIR:?}/rs4-bridge.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
code=$(sed '/^enabled || exit 0$/,$d' module/bridge.sh)
eval "$code"
mkdir -p "$tmp/run" "$tmp/bat" "$tmp/chg" "$tmp/proc/50"
run=$tmp/run bat=$tmp/bat chg=$tmp/chg gate=$tmp/gate online=$tmp/online light=$tmp/light proc=$tmp/proc
dvchg=$tmp/divider
mkdir "$dvchg"; echo 3 > "$dvchg/current_now"
echo P5 > "$chg/Charging_mode"; echo 2:1 > "$chg/chgspeed_ctl"; echo 0 > "$chg/Thermal_throttle"
game=1 sw=1 calls=$tmp/calls; : > "$calls"
bad() { echo "GAGAL baris $1: owner='$owner' state='$state' hold=$hold gate=$(<"$gate")"; exit 1; }
eval "test_$(typeset -f guard)"
eval "test_$(typeset -f top)"
eval "test_$(typeset -f findGame)"
reservePref=$tmp/reserve
groups=$tmp/groups
timeout() { shift; "$@"; }
events=$tmp/events
rs_log() { echo "$1|$3" >> "$events"; }
rs_event() { echo "$*" >> "$tmp/trace"; }
guard() { :; }; enabled() { :; }; top() { [ "$game" = 1 ]; }; findGame() { pkg=game; }
heartbeat() { :; }; gameFile=$tmp/game; pidof() { echo 50; }; getprop() { echo 0; }
# The real driver answers a request of 110 with 1.
stamp() { [ "$(<"$gate")" != 110 ] || echo 1 > "$gate"; echo fixed; }
global() { case "$1" in transsion_game_mode) echo "$game" ;; *) echo "$sw" ;; esac; }
cmd() { echo "$*" >> "$calls"; case "$*" in *'game_bypass_charging 0') sw=0 ;; *'game_bypass_charging 1') sw=1 ;; esac; }
ticks() { echo "$1 0" > "$proc/uptime"; echo "50 (x y) S 1 1 0 0 0 0 0 0 0 0 $2 0 0 0" > "$proc/50/stat"; }
good() { echo 1 > "$online"; echo 500 > "$light"; echo Good > "$bat/health"; echo 60 > "$bat/capacity"; echo 380 > "$bat/temp"
    echo 9000 > "$chg/ADC_Charger_Voltage"; echo 45 > "$chg/adapter_capacity"; echo Charging > "$bat/status"; echo 2500000 > "$bat/current_now"; }
printf "com.transsion.smartpanel\0" > "$proc/50/cmdline"
eval "real_$(typeset -f evaluate)"; evaluate() { settingsAfter=0; real_evaluate; }
good; echo 0 > "$gate"; ticks 100 0
(
    # Gate accepted, but the current hasn't settled yet. No premature success,
    # no repeated warning while it stays high, then one verified result.
    SECONDS=1000
    evaluate
    grep -q '^I|.*gate=1' "$events" && ! grep -q '^S|' "$events" || bad current1
    SECONDS=1007; evaluate; evaluate
    [ "$(grep -c '^W|.*2500 mA' "$events")" = 1 ] || bad current2
    echo -4000 > "$bat/current_now"; evaluate; evaluate
    [ "$(grep -c '^S|.*-4 mA' "$events")" = 1 ] || bad current3
    : > "$bat/current_now"; evaluate; evaluate
    [ "$(grep -c '^E|.*arus baterai' "$events")" = 1 ] || bad current4
    good
    # A normal OFF, an already released gate, an unplug, and a failed read.
    : > "$events"; sw=0; evaluate; evaluate
    grep -q '^S|.*XArena OFF.*gate=0' "$events" && [ "$(wc -l < "$events")" = 1 ] || bad switch1
    sw=1; evaluate; echo 0 > "$gate"; sw=0; evaluate
    grep -q '^I|.*XArena OFF.*gate=0' "$events" || bad switch2
    sw=1; evaluate; echo 0 > "$gate"; echo 0 > "$online"; evaluate
    grep -q '^I|.*charger tidak terhubung.*gate=0' "$events" && ! grep -q '^[WE]|' "$events" || bad cable
    (
        # Switch has changed, but the worker has not seen the file event yet.
        good; evaluate; : > "$events"; echo 0 > "$gate"
        global() { echo 0; }
        real_evaluate
        grep -q '^I|.*XArena OFF.*gate=0' "$events" && [ "$hold" = 0 ] || bad switchRace
    ) || exit 1
    good; evaluate; sw=null; evaluate; evaluate
    [ "$(grep -c '^E|.*XArena tidak terbaca' "$events")" = 1 ] && [ "$(<"$gate")" = 0 ] || bad switch3
    sw=1; evaluate; chmod 400 "$gate"; sw=0; evaluate 2>/dev/null
    [ -n "$owner" ] && grep -q '^E|.*melepas bypass' "$events" || bad refused
    chmod 600 "$gate"; evaluate; [ "$(<"$gate")" = 0 ] || bad recover
    # An empty heartbeat only during a write is re-read. A persistent gap,
    # a real timeout and a dead worker are distinct, with one warning each.
    sleep() {
        if [ "$1" = 0.02 ]; then [ "$fault" != gap ] || echo 100 > "$run/heartbeat"; return 0; fi
        [ "$step" = 0 ] || exit 0
        step=1
    }
    for fault in gap healthy empty stale corrupt dead disabled; do
        sw=1; hold=0; evaluate; : > "$events"; step=0; echo 89 > "$run/heartbeat"
        case "$fault" in
            gap|empty) : > "$run/heartbeat"; expected='kosong' ;;
            stale) echo 88 > "$run/heartbeat"; expected='12 detik lalu' ;;
            corrupt) echo 'rusak' > "$run/heartbeat"; expected=rusak ;;
            dead) expected='tidak ditemukan' ;;
            disabled) expected=dinonaktifkan ;;
        esac
        (
            if [ "$fault" = dead ]; then kill() { return 1; }; fi
            if [ "$fault" = disabled ]; then enabled() { return 1; }; fi
            test_guard "$$"
        )
        evaluate
        case "$fault" in
            gap|healthy) [ -n "$owner" ] && [ ! -s "$events" ] && [ "$(<"$gate")" = 1 ] || bad "$fault"; sw=0; evaluate ;;
            *)
                [ -z "$owner" ] && [ "$(<"$gate")" = 0 ] && [ "$hold" -gt "$SECONDS" ] || bad "$fault"
                [ "$(wc -l < "$events")" = 1 ] && grep -q "^W|Pengaman RS4: .*$expected.*gate=0" "$events" &&
                    grep -q "$expected" "$run/last_release" || bad "log $fault"
                sw=0; evaluate; SECONDS=$((SECONDS+65)); evaluate; [ "$(<"$gate")" = 0 ] || bad offAfterGuard ;;
        esac
    done
    # A newer request belongs to its author, even if it also says 1.
    sw=1; evaluate; stamp() { echo changed; }; evaluate
    grep -q '^W|.*waktu tulis driver berubah' "$events" && [ "$(<"$gate")" = 1 ] && [ -z "$owner" ] || bad takeover
) || exit 1
good; echo 0 > "$gate"; : > "$events"
evaluate; [ -n "$owner" ] && [ "$(<"$gate")" = 1 ] || bad 1
# Heavy scenes: the battery helps, the bypass stays.
echo -800000 > "$bat/current_now"; evaluate; [ "$drain" = 0 ] && [ -n "$owner" ] || bad 2
echo -1500000 > "$bat/current_now"; evaluate; [ -n "$owner" ] && [ "$drain" -ge 0 ] || bad 3
drain=$((SECONDS-29)); [ "$drain" -gt 0 ] || { SECONDS=1000; drain=971; }; evaluate; [ -n "$owner" ] || bad 4
drain=$((SECONDS-30)); evaluate; [ -z "$owner" ] && [ "$(<"$gate")" = 0 ] || bad 5
grep -q 'daya adaptor tidak cukup' "$run/last_release" || bad 6
# It comes back by itself, only after the pause.
good; evaluate; [ -z "$owner" ] || bad 7
hold=$SECONDS; evaluate; [ -n "$owner" ] || bad 8
# A short dip of the adapter: release, wait 30 s, engage again.
echo 5 > "$chg/adapter_capacity"; evaluate; [ -z "$owner" ] && [ "$(<"$gate")" = 0 ] || bad 9
grep -q 'adaptor di bawah 18 W' "$run/last_release" && [ $((hold-SECONDS)) -ge 29 ] || bad 10
good; evaluate; [ -z "$owner" ] || bad 11; hold=0; evaluate; [ -n "$owner" ] || bad 12
# Hot or low battery always releases. The switch, cable and exit clear the wait.
echo 450 > "$bat/temp"; evaluate; [ -z "$owner" ] || bad 13; good; hold=0; evaluate
echo 19 > "$bat/capacity"; evaluate; [ -z "$owner" ] || bad 14; good; sw=0; evaluate; [ "$hold" = 0 ] || bad 15
sw=1; evaluate; [ -n "$owner" ] || bad 16; game=0; evaluate; [ -z "$owner" ] && [ "$(<"$gate")" = 0 ] || bad 17; game=1
# Someone else's pause (the XOS limit) is never taken over.
echo 1 > "$gate"; evaluate; [ -z "$owner" ] && [ "$(<"$gate")" = 1 ] || bad 18; echo 0 > "$gate"
# Panel loop: warn while ON, only relay an actual OFF. Never toggle a setting.
: > "$calls"; spinAt=; ticks 200 0; evaluate; ticks 210 300; evaluate; [ ! -s "$calls" ] || bad 19
ticks 220 1250; evaluate; [ ! -s "$calls" ] || bad 20; ticks 230 2200; evaluate
[ ! -s "$calls" ] && [ "$sw" = 1 ] && [ -n "$owner" ] || bad 21
sw=0; ticks 240 3150; evaluate
[ "$sw" = 0 ] && [ -z "$owner" ] && [ "$(wc -l < "$calls")" = 1 ] && grep -q 'broadcast --user 0 -a ACTION_BYPASS_CHANGER -p com.transsion.smartpanel' "$calls" || bad 22
grep -q 'beban 95% satu inti' "$run/panel_fix" || bad 23
grep -q 'Menunggu hasil' "$run/panel_fix" || bad panel1
ticks 250 3160; evaluate; [ "$(wc -l < "$calls")" = 1 ] || bad 24
grep -q '^S|SmartPanel: .*95% → 1%' "$events" || bad panel2
(
    cmd() { case "$*" in *'activity broadcast '*) return 6 ;; *) bad unexpected ;; esac; }
    : > "$events"; spinHigh=1; spinWarn=1; sw=0
    ticks 260 4160; panelCheck
    grep -q '^E|SmartPanel: .*kode 6' "$events" && [ "$sw" = 0 ] || bad signal
) || exit 1
# Busy for another reason with the switch off: leave the panel alone.
sw=0; ticks 260 4160; evaluate; ticks 270 5160; evaluate; [ "$(wc -l < "$calls")" = 1 ] || bad 25; sw=1
# Never repeat while the switch stays on.
i=0; t=300; c=5000; while [ $i -lt 40 ]; do t=$((t+10)); c=$((c+950)); ticks $t $c; evaluate; i=$((i+1)); done
[ "$(grep -c broadcast "$calls")" = 1 ] && ! grep -q 'settings .*put' "$calls" || bad 26
(
    # The focus worker stalls. A stale marker alone cannot start or retain a pause.
    top() { test_top; }; findGame() { test_findGame; }
    topSlow() { [ "$fg" = 1 ]; }
    good; owner=; echo 0 > "$gate"; game=0; sw=1; fg=0
    mkdir -p "$proc/9" "$groups/uid_10301/pid_9"
    echo '10301 com.game 9 com.game:render' > "$gameFile"
    printf 'com.game:render\0' > "$proc/9/cmdline"; echo /top-app > "$proc/9/cpuset"
    echo "9 10" > "$tmp/pulse"; evaluate; [ -z "$owner" ] || bad stale
    echo "9 $t" > "$tmp/pulse"; evaluate; [ -n "$owner" ] || bad fresh
    echo /foreground > "$proc/9/cpuset"; fg=1; evaluate; [ -n "$owner" ] || bad peek
    fg=0; evaluate; [ -z "$owner" ] && [ "$(<"$gate")" = 0 ] || bad gone
    echo /top-app > "$proc/9/cpuset"; evaluate; [ -n "$owner" ] || bad back
    printf 'com.other\0' > "$proc/9/cmdline"; evaluate; [ -z "$owner" ] || bad reused
    rm "$gameFile" "$tmp/pulse"
) || exit 1
(
    good; : > "$events"; sw=0; game=0; owner=; echo 0 > "$gate"
    # Fixed-clock fixture: drop any charging state left by earlier wall-clock steps.
    chargeWarn=0 chargeLevel= chargeNext=0 chargeCount=0 chargeAt=0; rm -f "$run/charge_warn"
    echo -450000 > "$bat/current_now"; SECONDS=2000; evaluate
    echo 59 > "$bat/capacity"; SECONDS=2030; evaluate; [ ! -s "$run/charge_warn" ] || bad dip
    SECONDS=2060; evaluate; SECONDS=2090; evaluate
    [ "$(grep -c '60% → 59%' "$events")" = 1 ] && [ -s "$run/charge_warn" ] || bad discharge
    [ "$(grep -c 'Baterai turun .*VBUS 9000 mV .*mode=P5 .*speed=2:1 .*thermal=0 .*dvchg(raw)=3' "$tmp/trace")" = 1 ] || bad snapshot
    good; SECONDS=2120; evaluate; [ ! -e "$run/charge_warn" ] && grep -q '^S|.*arus kembali masuk' "$events" || bad charging
    [ "$(grep -c 'Arus kembali masuk .*2500 mA' "$tmp/trace")" = 1 ] || bad recovery
    echo 1 > "$gate"; echo -450000 > "$bat/current_now"; SECONDS=2150; evaluate
    echo 58 > "$bat/capacity"; SECONDS=2250; evaluate; [ ! -e "$run/charge_warn" ] || bad otherPause
    (
        cmd() { case "$*" in *protection_level) echo 90 ;; *protection) echo 1 ;; *) return 1 ;; esac; }
        chargeWarn=0 chargeLevel= chargeNext=0 chargeCount=0 chargeAt=0; rm -f "$run/charge_warn"
        echo 0 > "$gate"; echo 90 > "$bat/capacity"; SECONDS=2300; chargeSample
        SECONDS=2330; chargeSample; echo 89 > "$bat/capacity"; SECONDS=2360; chargeSample
        [ ! -e "$run/charge_warn" ] || bad atLimit
        SECONDS=2390; chargeSample; SECONDS=2420; chargeSample
        echo 88 > "$bat/capacity"; SECONDS=2450; chargeSample
        [ -s "$run/charge_warn" ] || bad belowLimit
        chargeReset test
    ) || exit 1
    echo 0 > "$gate"; echo 15 > "$bat/capacity"; : > "$calls"
    echo on > "$reservePref"; echo 0 > "$tmp/saver"
    cmd() { echo "$*" >> "$calls"; echo 1 > "$tmp/saver"; }
    global() { case "$1" in low_power) cat "$tmp/saver" ;; transsion_game_mode) echo "$game" ;; *) echo 0 ;; esac; }
    evaluate; echo 0 > "$online"; game=1; SECONDS=2300; evaluate; [ ! -s "$calls" ] || bad playing
    game=0; evaluate; echo 0 > "$tmp/saver"; SECONDS=2350; evaluate
    [ "$(cat "$calls")" = 'power set-mode 1' ] || bad repeated
    echo 25 > "$bat/capacity"; SECONDS=2400; evaluate; [ ! -e "$run/reserve" ] || bad cycle
    rm "$reservePref"
) || exit 1
# Between settings events no Android command runs, and a recognised game is
# enough without XArena's own game mode.
good; sw=1; game=0; evaluate; game=1; evaluate; [ -n "$owner" ] || bad 27
asked=$tmp/asked; : > "$asked"; global() { echo x >> "$asked"; echo 1; }; topSlow() { echo x >> "$asked"; }; pidof() { echo x >> "$asked"; echo 50; }
echo '10301 game 9' > "$gameFile"; uid=10301; top() { local id rest; read -r id rest < "$gameFile"; [ "$id" = "$uid" ]; }
: > "$asked"; i=0; while [ $i -lt 5 ]; do real_evaluate; i=$((i+1)); done; [ -n "$owner" ] && [ ! -s "$asked" ] || bad 28
echo '10999 other 9' > "$gameFile"; real_evaluate; [ -z "$owner" ] || bad 29
rm "$gameFile"; gm=0; settingsAfter=$((SECONDS+30)); real_evaluate; case "$state" in *'menunggu game'*) ;; *) bad 30 ;; esac
# Preparing apps: asked only while charging with the screen off and no game,
# at most every 30 minutes, and never in place of the charging logic.
dir=$tmp; echo 'echo "$1" >> "'"$tmp"'/rest"' > "$tmp/appcode.sh"; : > "$tmp/rest"
rested() { wait; [ "$(wc -l < "$tmp/rest")" = "$1" ] || bad "$2"; }
pidof() { return 1; }; good; restAfter=0; real_evaluate; rested 0 31
echo 0 > "$light"; echo 0 > "$online"; real_evaluate; rested 0 32
echo 1 > "$online"; restAfter=$((SECONDS+5)); real_evaluate; rested 0 33
restAfter=0; real_evaluate; rested 1 34; real_evaluate; rested 1 35; [ $((restAfter-SECONDS)) -ge 1799 ] || bad 36
restAfter=0; echo '10301 game 9' > "$gameFile"; real_evaluate; rested 1 37; rm "$gameFile"
[ "$(<"$tmp/rest")" = auto ] && [ "$(<"$gate")" = 0 ] && [ -z "$owner" ] || bad 38
# Maintenance waits for a cool battery as well as the charging/idle checks.
: > "$tmp/rest"; echo 450 > "$bat/temp"; restAfter=0; real_evaluate; rested 0 39
echo 380 > "$bat/temp"; restAfter=0; real_evaluate; rested 1 40
grep -q 'baterai 38,0 °C, dicas, layar mati' "$run/rest" || bad 40
# Self-heal restarts dead workers only while idle, spaced and capped per boot.
mkdir -p "$tmp/wk" "$tmp/focusRun" "$tmp/widgetRun" "$proc/60" "$proc/61" "$tmp/empty"
printf '#!/system/bin/sh\necho focus >> "%s/healed"\n' "$tmp" > "$tmp/wk/focus.sh"
printf '#!/system/bin/sh\necho widget >> "%s/healed"\n' "$tmp" > "$tmp/wk/widget.sh"
echo sum > "$tmp/widget.sum"
dir=$tmp/wk; focusRun=$tmp/focusRun; widgetRun=$tmp/widgetRun; widgetPref=$tmp/widget.sum
: > "$tmp/healed"; good; echo 0 > "$light"; echo 0 > "$gate"; echo 0 > "$online"
gm=0; owner=; rm -f "$gameFile"; game=0
healNext=0; healFocus=0; healWidget=0
echo 500 > "$light"; real_evaluate; wait; [ ! -s "$tmp/healed" ] || bad 41
echo 0 > "$light"; real_evaluate; wait
[ "$(cat "$tmp/healed")" = focus ] && grep -q 'Mesin gaming dimulai ulang (percobaan 1/3)' "$run/heal" &&
    [ "$healFocus" = 1 ] && [ $((healNext-SECONDS)) -ge 590 ] || bad 42
printf '%s\0' "$dir/focus.sh" > "$proc/60/cmdline"; echo 60 > "$focusRun/pid"
healNext=0; : > "$tmp/healed"; real_evaluate; wait
[ "$(cat "$tmp/healed")" = widget ] && grep -q 'Widget dimulai ulang (percobaan 1/3)' "$run/heal" &&
    [ "$healWidget" = 1 ] || bad 43
printf '%s\0' "$dir/widget.sh" > "$proc/61/cmdline"; echo 61 > "$widgetRun/pid"
healNext=0; : > "$tmp/healed"; real_evaluate; wait; [ ! -s "$tmp/healed" ] || bad 44
rm -f "$focusRun/pid"; healFocus=0; healNext=0; : > "$tmp/healed"; i=0
while [ $i -lt 4 ]; do healNext=0; real_evaluate; wait; i=$((i+1)); done
[ "$(wc -l < "$tmp/healed")" = 3 ] && [ "$healFocus" = 3 ] &&
    grep -q 'percobaan 3/3' "$run/heal" || bad 45
# Exhausted focus attempts do not block a dead widget from one try.
rm -f "$widgetRun/pid"; healNext=0; healWidget=0; : > "$tmp/healed"; real_evaluate; wait
[ "$(cat "$tmp/healed")" = widget ] && [ "$healWidget" = 1 ] && [ "$healFocus" = 3 ] || bad "self-heal widget after focus cap"
printf '%s\0' "$dir/widget.sh" > "$proc/61/cmdline"; echo 61 > "$widgetRun/pid"
printf '%s\0' "$dir/focus.sh" > "$proc/60/cmdline"; echo 60 > "$focusRun/pid"
echo 1 > "$gate"; healFocus=0; healNext=0; : > "$tmp/healed"; real_evaluate; wait
[ ! -s "$tmp/healed" ] || bad 46
# A dead widget is not restarted when no widget is installed.
printf '%s\0' "$dir/focus.sh" > "$proc/60/cmdline"; echo 60 > "$focusRun/pid"
rm -f "$widgetRun/pid" "$widgetPref"; healWidget=0; healNext=0; : > "$tmp/healed"
real_evaluate; wait; [ ! -s "$tmp/healed" ] && [ "$healWidget" = 0 ] || bad "self-heal widget absent"
echo 0 > "$gate"
# Weekly health check piggybacks on bridge while charging, cool and idle.
mkdir -p "$tmp/hl" "$tmp/health"
printf '#!/system/bin/sh\necho "$2" >> "%s/health_calls"\n' "$tmp" > "$tmp/hl/smart.sh"
dir=$tmp/hl; healthDir=$tmp/health; : > "$tmp/health_calls"
hgood() { good; echo 0 > "$light"; echo 0 > "$gate"; echo 1 > "$online"; echo 380 > "$bat/temp"
    gm=0; owner=; rm -f "$gameFile"; }
hcount() { wc -l < "$tmp/health_calls"; }
hgood; healthAfter=0; healthAuto; wait
[ "$(cat "$tmp/health_calls")" = auto ] && [ $((healthAfter-SECONDS)) -ge 1790 ] || bad 47
healthAuto; wait; [ "$(hcount)" = 1 ] || bad 48
hgood; echo 500 > "$light"; healthAfter=0; healthAuto; wait; [ "$(hcount)" = 1 ] || bad 49
hgood; echo 0 > "$online"; healthAfter=0; healthAuto; wait; [ "$(hcount)" = 1 ] || bad 50
hgood; echo 1 > "$gate"; healthAfter=0; healthAuto; wait; [ "$(hcount)" = 1 ] || bad 51
hgood; echo 450 > "$bat/temp"; healthAfter=0; healthAuto; wait; [ "$(hcount)" = 1 ] || bad 52
hgood; owner=abc; healthAfter=0; healthAuto; wait; [ "$(hcount)" = 1 ] || bad 53
hgood; echo '10301 game 9' > "$gameFile"; gm=1; healthAfter=0; healthAuto; wait; [ "$(hcount)" = 1 ] || bad 54
hgood; healthAfter=0; healthAuto; wait; [ "$(hcount)" = 2 ] || bad 55
# A fresh stored summary avoids starting smart.sh again.
now=$(date +%s); echo 'ringkasan' > "$healthDir/$now.txt"
hgood; healthAfter=0; healthAuto; wait; [ "$(hcount)" = 2 ] || bad "health fresh summary"
# Charging recovery compares the settled pre-unplug sample with reconnect.
dir=$tmp/empty; good; echo 4000000 > "$bat/voltage_now"; echo 2000 > "$chg/ADC_Charging_Current"
echo 0 > "$gate"; owner=; gm=0; game=0; rm -f "$gameFile" "$run/charge_before" "$run/charge_recover"
crOnline= crPrev= crBefore= crSample=0 crCheck=0; : > "$calls"
SECONDS=3000; real_evaluate
[ -n "$crPrev" ] && [ "$crSample" = 3030 ] && [ "$crOnline" = 1 ] || bad 56
echo 2600000 > "$bat/current_now"; SECONDS=3020; real_evaluate
[ "${crPrev%%\|*}" = 2500000 ] || bad 57
echo 0 > "$online"; real_evaluate
[ -s "$run/charge_before" ] && [ "$(<"$run/charge_before")" = "$crPrev" ] || bad 58
echo 1 > "$online"; echo 1200000 > "$bat/current_now"; echo 390 > "$bat/temp"
echo 1000 > "$chg/ADC_Charging_Current"; echo Hiper > "$chg/Charging_mode"; echo 1:1 > "$chg/chgspeed_ctl"
SECONDS=3060; real_evaluate
[ "$crCheck" = 3090 ] && [ ! -e "$run/charge_recover" ] || bad 59
SECONDS=3089; real_evaluate; [ ! -e "$run/charge_recover" ] || bad 60
echo 1 > "$gate"; SECONDS=3090; chargeRecovery
grep -q '^[0-9][0-9]/[0-9][0-9] [0-9][0-9]:[0-9][0-9] · Sambung ulang: baterai 2500 mA→1200 mA (-1300 mA)' "$run/charge_recover" &&
    grep -q 'arus baterai lebih rendah' "$run/charge_recover" &&
    grep -q 'arus adaptor lebih rendah' "$run/charge_recover" &&
    grep -q 'jeda 0→1' "$run/charge_recover" &&
    grep -q 'jeda pengisian aktif' "$run/charge_recover" &&
    grep -q 'mode P5→Hiper' "$run/charge_recover" &&
    grep -q 'speed 2:1→1:1' "$run/charge_recover" || bad 61
echo 0 > "$gate"
[ ! -e "$run/charge_before" ] && [ "$crCheck" = 0 ] && [ "$(<"$chg/Charging_mode")" = Hiper ] &&
    [ "$(<"$chg/chgspeed_ctl")" = 1:1 ] && [ "$(<"$online")" = 1 ] && [ ! -s "$calls" ] || bad 62
echo 'Bypass: engage, help from battery, retry, limits, ownership and panel loop OK'
