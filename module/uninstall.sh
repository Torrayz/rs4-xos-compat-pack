#!/system/bin/sh
# KernelSU runs this early in the start after the pack was removed. Settings
# outlive an update of the ZIP, but not an explicit uninstall.
set=/data/adb/rs4-compat-settings
# Android remembers a few things by itself and can only be asked once it runs.
# A small job waits for that: games back to their full resolution, anything that a
# game which was cut off had switched on, and the app of the widget.
games=
if [ -s "$set/scaled" ]; then
    while read -r pkg; do
        case "$pkg" in ''|*[!a-zA-Z0-9_.]*) continue ;; esac
        # Older versions recorded even failed requests. A package name alone
        # isn't proof that the current setting belongs to us.
        [ -s "$set/scale.$pkg" ] || continue
        read -r mode saved expected < "$set/scale.$pkg" || continue
        case "$mode" in standard|custom|performance|battery) ;; *) continue ;; esac
        case "$saved" in 100|[3-8][05]|90) ;; *) continue ;; esac
        case "$expected" in [6-9]0) ;; *) continue ;; esac
        games="$games $pkg:$mode:$saved:$expected"
    done < "$set/scaled"
fi
data=
[ ! -e "$set/undo.data" ] || data=1
quiet=
[ ! -e "$set/undo.quiet" ] || quiet=1
# Our own note: the folders of apps may still be encrypted this early.
widget=
[ ! -s "$set/widget.sum" ] || widget=1
drivers= rendererLib=
# KernelSU removes the module directory before Android starts. Load the
# functions from the module now; pass user settings as data, never as code.
case "$0" in */*) lib=${0%/*}/lib/renderer.sh ;; *) lib=./lib/renderer.sh ;; esac
if [ -r "$lib" ] && . "$lib"; then
    drivers=$(rd_records "$set")
    [ -z "$drivers" ] || rendererLib=$(cat "$lib")
fi
if [ -n "$games$data$quiet$widget$drivers" ]; then
    setsid /system/bin/sh -c "$rendererLib"'
        export PATH=/system/bin
        tries=0
        until [ "$(getprop sys.boot_completed)" = 1 ]; do
            tries=$((tries+1))
            [ "$tries" -lt 150 ] || exit 0
            sleep 4
        done
        sleep 10
        for row in $1; do
            game=${row%%:*}; row=${row#*:}; mode=${row%%:*}; row=${row#*:}
            saved=${row%:*}; expected=${row##*:}
            case "$(cmd game list-modes "$game" </dev/null)" in *"current mode: custom,"*) ;; *) continue ;; esac
            case "$(cmd game list-configs "$game" </dev/null)" in *"Game Mode:4,Scaling:0.${expected%0},"*) ;; *) continue ;; esac
            if [ "$saved" = 100 ]; then value=disable; else value=0.${saved%0}; fi
            cmd game set --downscale "$value" "$game" </dev/null && cmd game mode "$mode" "$game" </dev/null
        done
        [ -z "$2" ] || cmd netpolicy set restrict-background false </dev/null
        [ -z "$3" ] || [ "$(cmd settings --user 0 get global zen_mode </dev/null)" != 1 ] || cmd notification set_dnd off </dev/null
        [ -z "$4" ] || cmd package uninstall --user 0 local.rs4.widget </dev/null
        [ -z "$5" ] || rd_restore "$5"
    ' sh "$games" "$data" "$quiet" "$widget" "$drivers" </dev/null >/dev/null 2>&1 &
fi
rm -rf /data/adb/rs4-compat-settings /data/adb/rs4-compat-history
rm -f /data/vendor/thermal/rs4_game.conf /data/vendor/thermal/rs4_lite.conf
