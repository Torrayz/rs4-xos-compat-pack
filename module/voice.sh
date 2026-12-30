#!/system/bin/sh
# Early mounts on this ROM were visible to root but not to a game's microphone.
set -eu
case "$0" in
    */*) cd "${0%/*}" ;;
esac
moddir=$(pwd -P)
[ ! -e "$moddir/disable" ] && [ ! -e "$moddir/remove" ] || exit 0
tries=90
while [ "$(/system/bin/getprop sys.boot_completed)" != 1 ]; do
    [ ! -e "$moddir/disable" ] && [ ! -e "$moddir/remove" ] || exit 0
    if [ "$tries" -eq 0 ]; then
        export PATH=/system/bin
        . ./journal.sh
        rs_log W XArenaGVoice "Dilewati: boot belum selesai dalam 180 detik"
        exit 0
    fi
    tries=$((tries - 1))
    sleep 2
done
# Boot completion can precede first unlock. Use KernelSU's read-only
# property wait so a locked phone does not need a long polling loop.
prop=sys.user.0.ce_available
waiter=/data/adb/ksu/bin/resetprop
if [ -x "$waiter" ]; then
    case "$(/system/bin/getprop "$prop")" in
        true) ;;
        false) "$waiter" -w --timeout 86400 "$prop" false || : ;;
        *) "$waiter" -w --timeout 86400 "$prop" || : ;;
    esac
fi
[ ! -e "$moddir/disable" ] && [ ! -e "$moddir/remove" ] || exit 0
if [ "$(readlink /proc/self/ns/mnt)" != "$(readlink /proc/1/ns/mnt)" ]; then
    exec /system/bin/nsenter -t 1 -m -- /system/bin/sh "$moddir/apply.sh"
fi
exec /system/bin/sh "$moddir/apply.sh"
