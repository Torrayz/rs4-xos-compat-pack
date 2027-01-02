#!/system/bin/sh
# The game worker. It notices any game that comes to the front, follows XArena's
# mode while the game draws, and puts everything back when it leaves. No game is
# special here: a game installed tomorrow is treated like the ones known today.
export PATH=/system/bin
umask 077
dir=${0%/*}
run=/dev/rs4-ml-focus
. "$dir/gaming/engine.sh" || exit 1

# Separate open file description: the guard can only enter after the main
# process and its in-flight priority/governor commands have released the lock.
if [ "$1" = --guard ]; then
    flock 0 || exit 1
    cpu_restore
    thermal_restore
    gpu_floor off
    frames_stop
    memory_reserve off
    background_cores off
    panel_cores off
    voice_restore
    play_end
    # The journal belongs to the game named here.
    if [ -s "$run/owned" ]; then
        if [ -s "$run/game" ]; then read -r uid app game want < "$run/game"; apps=$groups/uid_$uid; fi
        release_threads
    fi
    [ ! -s "$run/game" ] || rs_event W Gaming "Pekerja terhenti saat main. Pengaman menjalankan pemulihan."
    rm -f "$run/game" "$run/pulse"
    shade_lock off
    exit 0
fi
enabled && [ "$(getprop ro.product.vendor.device)" = itel-S666LN ] &&
    [ "$(getprop ro.board.platform)" = mt6789 ] && [ -r "$fpsgo" ] &&
    [ -r "$light" ] || exit 0
mkdir -p "$run" || exit 1
: >> "$run/lock" || exit 1
# Android mksh sets close-on-exec on descriptors >=3. Pass stdin to flock.
exec <"$run/lock"
flock -n 0 || exit 0
exec 2>/dev/null
while [ "$(getprop sys.boot_completed)" != 1 ]; do
    enabled || exit 0
    sleep 5
done
turbo_init
# Housekeeping stays off the two big cores that the game needs. Children,
# such as every Android command below, inherit both settings.
taskset -p 0f "$$" >/dev/null 2>&1
# toybox renice adds to the current value, which differs per launcher.
set -- $(<"/proc/$$/stat")
renice -n $((5-(${19}))) -p "$$" >/dev/null 2>&1
trap finish EXIT
trap 'exit 0' INT HUP TERM
echo "$$" > "$run/pid"
restore
/system/bin/sh "$dir/focus.sh" --guard <"$run/lock" >/dev/null &
guard=$!
# XArena writes global on game transitions and secure on mode changes. Watch names
# only; the timeout covers missed events. Use a separate fd because mksh
# drops its coprocess handle on a timed-out read.
pipe=$run/events
rm -f "$pipe"
mkfifo "$pipe" || exit 1
inotifyd - /data/system/users/0:wm "$dir:ndm" </dev/null >"$pipe" &
listener=$!
exec 3<"$pipe"
rm -f "$pipe"
while enabled; do
    check
    untilTime=$((SECONDS+delay))
    while [ "$SECONDS" -lt "$untilTime" ]; do
        left=$((untilTime-SECONDS))
        [ "$left" -gt 0 ] && read -u3 -r -t "$left" event folder file || break
        case "$file" in
            settings_global.xml) read_after=0; tb_xos_due=0; not_games=; break ;;
            settings_secure.xml) read_after=0; break ;;
            disable|remove) break ;;
        esac
    done
    kill -0 "$listener" 2>/dev/null || { rs_event E Gaming "Pemantau mode berhenti"; exit 1; }
done
