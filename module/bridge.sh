#!/system/bin/sh
set -u
umask 077
export PATH=/system/bin
dir=${0%/*}
live=/data/adb/modules/rs4_compat_pack
run=/dev/rs4-xarena-bypass
. "$dir/journal.sh" || exit 1
. "$dir/charging/bypass.sh" || exit 1

enabled || exit 0
mkdir -p "$run" || exit 1
: >> "$run/lock" || exit 1
exec <"$run/lock" 2>/dev/null
flock -n 0 || exit 0
while [ "$(getprop sys.boot_completed)" != 1 ] || [ "$(getprop sys.user.0.ce_available)" != true ]; do
    enabled || exit 0
    sleep 4
done
compatible || { note "Perangkat, ROM, driver atau SmartPanel tidak dikenali" W; exit 0; }
# Housekeeping stays off the two big cores that the game needs.
taskset -p 0f "$$" >/dev/null 2>&1
# toybox renice adds to the current value, which differs per launcher.
set -- $(<"/proc/$$/stat")
renice -n $((5-(${19}))) -p "$$" >/dev/null 2>&1
trap finish EXIT
trap 'exit 0' HUP INT TERM
rm -f "$run/charge_warn" "$run/charge_recover"
printf '%s\n' "$$" > "$run/pid"
# Android writes settings atomically. Watch file names only and ask the
# settings service for the relevant keys. A timeout covers missed events.
# mksh drops a coprocess pipe after a timed-out read; keep a separate fd.
pipe=$run/events
rm -f "$pipe"
mkfifo "$pipe" || exit 1
inotifyd - "$settingsDir:wm" "$dir:nmd" </dev/null >"$pipe" &
listener=$!
exec 3<"$pipe"
rm -f "$pipe"
note "Siaga: sakelar bypass XArena"
while enabled; do
    evaluate
    untilTime=$((SECONDS+poll))
    while [ "$SECONDS" -lt "$untilTime" ]; do
        waitTime=$((untilTime-SECONDS))
        [ "$waitTime" -gt 0 ] || break
        read -u3 -r -t "$waitTime" events directory file || break
        case "$file" in settings_global.xml) settingsAfter=0; break ;; disable|remove) break ;; esac
    done
    kill -0 "$listener" 2>/dev/null || { note "Pemantau bypass berhenti" E; exit 1; }
done
