#!/system/bin/sh
# What the game worker is doing right now, for the WebUI.
export PATH=/system/bin
run=/dev/rs4-ml-focus
if [ ! -r "$run/pid" ] || ! kill -0 "$(cat "$run/pid")" 2>/dev/null; then
    echo "Mesin gaming tidak berjalan."
    exit 1
fi
cat "$run/status"
game=
if [ -s "$run/game" ]; then
    read -r uid app game rest < "$run/game"
    echo "Game: $app"
fi
if [ -s "$run/last_mode" ]; then echo "Mode XArena terakhir: $(cat "$run/last_mode")"; fi
while read -r pid tid born before after; do
    [ -r "/proc/$pid/task/$tid/stat" ] || continue
    row=$(cat "/proc/$pid/task/$tid/stat")
    set -- ${row##*\) }
    [ "${20}" = "$born" ] || continue
    if [ "$pid" = "$tid" ]; then
        role="Layar dan sentuhan game"
    else
        role=$(cat "/proc/$pid/task/$tid/comm")
    fi
    echo "$role ($tid): nice $before -> ${17}"
done < "$run/owned"
for policy in policy6 policy0; do
    base=/sys/devices/system/cpu/cpufreq/$policy
    echo "CPU $(cat "$base/affected_cpus"): $(cat "$base/scaling_governor"), $(($(cat "$base/scaling_cur_freq") / 1000)) MHz (maks. sistem $(($(cat "$base/scaling_max_freq") / 1000)) MHz)"
done
dumpsys -t 1 thermalservice | awk '/^Thermal Status:/ {print "Status termal Android: " $3 " (3 = berat)"}'
echo "FPSGO: $(cat /sys/kernel/fpsgo/common/fpsgo_enable) (1 = aktif)"
if [ -n "$game" ]; then
    # "tid buffer name current target": only surfaces of this game.
    while read -r tid buffer name now goal rest; do
        [ -d "/proc/$game/task/$tid" ] && [ "${now:-0}" -gt 0 ] && echo "FPS saat ini / target: $now/$goal"
    done < /sys/kernel/fpsgo/fstb/fpsgo_status 2>/dev/null
fi
cmd display get-active-mode 0
