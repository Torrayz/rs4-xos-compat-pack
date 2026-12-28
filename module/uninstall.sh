#!/system/bin/sh
# KernelSU runs this early in the start after the pack was removed. Settings
# outlive an update of the ZIP, but not an explicit uninstall.
set=/data/adb/rs4-compat-settings
# Android remembers a few things by itself and can only be asked once it runs.
# A small job waits for that: games back to their full resolution, anything that a
# game which was cut off had switched on, and the app of the widget.
games=
if [ -s "$set/scaled" ]; then games=$(tr '\n' ' ' < "$set/scaled"); fi
data=
[ ! -e "$set/undo.data" ] || data=1
quiet=
[ ! -e "$set/undo.quiet" ] || quiet=1
# Our own note: the folders of apps may still be encrypted this early.
widget=
[ ! -s "$set/widget.sum" ] || widget=1
if [ -n "$games$data$quiet$widget" ]; then
    setsid /system/bin/sh -c '
        export PATH=/system/bin
        tries=0
        until [ "$(getprop sys.boot_completed)" = 1 ]; do
            tries=$((tries+1))
            [ "$tries" -lt 150 ] || exit 0
            sleep 4
        done
        sleep 10
        for game in $1; do cmd game reset "$game" </dev/null; done
        [ -z "$2" ] || cmd netpolicy set restrict-background false </dev/null
        [ -z "$3" ] || [ "$(cmd settings --user 0 get global zen_mode </dev/null)" != 1 ] || cmd notification set_dnd off </dev/null
        [ -z "$4" ] || cmd package uninstall --user 0 local.rs4.widget </dev/null
    ' sh "$games" "$data" "$quiet" "$widget" </dev/null >/dev/null 2>&1 &
fi
rm -rf /data/adb/rs4-compat-settings /data/adb/rs4-compat-history
rm -f /data/vendor/thermal/rs4_game.conf /data/vendor/thermal/rs4_lite.conf
