#!/system/bin/sh
set -eu
export PATH=/system/bin
case "$0" in */*) cd "${0%/*}" ;; esac
dir=$(pwd -P)
[ ! -e disable ] && [ ! -e remove ] || exit 0
[ "$(getprop ro.product.vendor.device)" = itel-S666LN ] &&
    [ "$(getprop ro.build.version.incremental)" = 000470054 ] || exit 0
# During a live handoff the HAL and voice assets are already mounted.
# On boot each one-shot job runs independently of unlock and game checks.
if [ "${1:-}" != games-only ]; then
    /system/bin/nsenter -t 1 -m -- /system/bin/sh "$dir/activate.sh" connect </dev/null >/dev/null 2>&1 &
    /system/bin/sh "$dir/voice.sh" </dev/null >/dev/null 2>&1 &
    if [ -s /data/adb/rs4-compat-settings/governor ]; then
        /system/bin/sh "$dir/governor.sh" boot </dev/null >/dev/null 2>&1 &
    fi
    /system/bin/sh "$dir/pageowner.sh" boot </dev/null >/dev/null 2>&1 &
    for name in color swap io; do
        [ -s "/data/adb/rs4-compat-settings/$name" ] || continue
        /system/bin/sh "$dir/control.sh" boot </dev/null >/dev/null 2>&1 &
        break
    done
fi
# Only for those who have installed the widget. It waits for the first unlock inside.
if [ -s /data/adb/rs4-compat-settings/widget.sum ]; then
    /system/bin/sh "$dir/widget.sh" run </dev/null >/dev/null 2>&1 &
fi
# Both workers keep their original independent locks and recovery guards.
/system/bin/sh "$dir/bridge.sh" </dev/null >/dev/null 2>&1 &
exec /system/bin/sh "$dir/focus.sh"
