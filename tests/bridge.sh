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
game=1 sw=1 calls=$tmp/calls; : > "$calls"
bad() { echo "GAGAL baris $1: owner='$owner' state='$state' hold=$hold gate=$(<"$gate")"; exit 1; }
note() { :; }; guard() { :; }; enabled() { :; }; top() { [ "$game" = 1 ]; }; findGame() { pkg=game; }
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
# Panel loop: two busy intervals in a row, then exactly one signal; switch back on.
: > "$calls"; spinAt=; ticks 200 0; evaluate; ticks 210 300; evaluate; [ ! -s "$calls" ] || bad 19
ticks 220 1250; evaluate; [ ! -s "$calls" ] || bad 20; ticks 230 2200; evaluate
[ "$(wc -l < "$calls")" = 3 ] && [ "$sw" = 1 ] && [ -n "$owner" ] || bad 21
sed -n 2p "$calls" | grep -q 'broadcast --user 0 -a ACTION_BYPASS_CHANGER -p com.transsion.smartpanel' || bad 22
grep -q 'beban 95% satu inti' "$run/panel_fix" || bad 23
ticks 240 2210; evaluate; ticks 250 2220; evaluate; [ "$(wc -l < "$calls")" = 3 ] || bad 24
# Busy for another reason with the switch off: leave the panel alone.
sw=0; ticks 260 3200; evaluate; ticks 270 4200; evaluate; [ "$(wc -l < "$calls")" = 3 ] || bad 25; sw=1
# Never more than five signals while one charger stays connected.
i=0; t=300; c=5000; while [ $i -lt 40 ]; do t=$((t+10)); c=$((c+950)); ticks $t $c; evaluate; i=$((i+1)); done
[ "$(grep -c broadcast "$calls")" = 5 ] || bad 26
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
echo 'Bypass: engage, help from battery, retry, limits, ownership and panel loop OK'
