#!/system/bin/sh
set -eu
export PATH=/system/bin
dst=/vendor/odm/etc/asset/audio/gvoice/model
files="c_model.bin dse_model.bin g_model.bin spkEmb.bin"
ctx=u:object_r:vendor_configs_file:s0
moddir=${0%/*}
. "$moddir/journal.sh"

note() {
    echo "XArenaGVoice: $*"
    case "$1" in
        'Failed'*) rs_log E XArenaGVoice "$*" ;;
        *unexpected*|*invalid*|*unavailable*|*retry*) rs_log W XArenaGVoice "$*" ;;
        *) rs_log I XArenaGVoice "$*" ;;
    esac
}

skip() {
    note "Skip: $*"
    exit 0
}

# Android mksh closes extra descriptors on exec. Keep the read-only
# lock on stdin to serialize automatic startup and the manager Action.
exec <"$moddir/apply.sh"
flock -n 0 || skip "another GVoice setup is running"
attempts=60
while [ "$(getprop sys.user.0.ce_available)" != true ] || [ ! -d /sdcard/Android ]; do
    [ ! -e "$moddir/disable" ] && [ ! -e "$moddir/remove" ] || exit 0
    [ "$attempts" -gt 0 ] || skip "storage unavailable; retry with Action after unlocking"
    attempts=$((attempts - 1))
    sleep 3
done

# Do not obscure new files after an OTA, or stack on top of another mount.
[ "$(realpath /odm/etc/asset/audio/gvoice/model)" = "$dst" ] || skip "unexpected model path"
if grep -q " $dst " /proc/self/mountinfo; then
    skip "model directory already mounted"
fi
[ "$(ls -A "$dst" | wc -l)" -eq 4 ] || skip "unexpected model directory contents"
needs_fix=0
for name in $files; do
    file="$dst/$name"
    [ -f "$file" ] && [ ! -L "$file" ] && [ -s "$file" ] || skip "invalid $name"
    case "$(ls -Zd "$file")" in
        "$ctx "*) ;;
        "u:object_r:vendor_file:s0 "*) needs_fix=1 ;;
        *) skip "unexpected SELinux label for $name" ;;
    esac
done
[ "$needs_fix" = 1 ] || skip "stock labels already correct"

# Build the full replacement away from the live directory. No write to vendor.
stage=$(mktemp -d /dev/xarena-gvoice.XXXXXX)
bound=0
verified=0
cleanup() {
    if [ "$verified" = 0 ]; then
        if [ "$bound" = 1 ]; then umount "$dst"; fi
        note "Failed to apply GVoice mount"
    fi
    if grep -q " $stage " /proc/self/mountinfo; then umount "$stage"; fi
    rmdir "$stage"
}
trap cleanup EXIT
# On this kernel early mounts in the 2,000,000,000+ range were visible
# to root while the game still opened the originals. Check an empty
# staging mount first; never publish one of those mounts over the ROM.
attempts=40
while :; do
    [ ! -e "$moddir/disable" ] && [ ! -e "$moddir/remove" ] || exit 1
    mount -t tmpfs -o size=68m,mode=0700,nosuid,nodev,noexec tmpfs "$stage"
    record=$(grep " $stage rw," /proc/self/mountinfo)
    if [ "${record%% *}" -lt 2000000000 ]; then break; fi
    umount "$stage"
    attempts=$((attempts - 1))
    [ "$attempts" -gt 0 ] || { note "Storage still starting; retry with Action"; exit 1; }
    sleep 3
done
for name in $files; do
    cp "$dst/$name" "$stage/$name"
    cmp "$dst/$name" "$stage/$name"
    chmod 0444 "$stage/$name"
    chcon "$ctx" "$stage/$name"
done
chmod 0555 "$stage"
chcon "$ctx" "$stage"
mount -t tmpfs -o remount,ro,nosuid,nodev,noexec tmpfs "$stage"
grep -q " $stage ro," /proc/self/mountinfo
[ ! -e "$moddir/disable" ] && [ ! -e "$moddir/remove" ] || exit 1
if grep -q " $dst " /proc/self/mountinfo; then exit 1; fi
mount -o bind "$stage" "$dst"
bound=1
record=$(grep " $dst ro," /proc/self/mountinfo)
[ "${record%% *}" -lt 2000000000 ]
[ "$(ls -Z "$dst" | grep -c "$ctx")" -eq 4 ]
verified=1
note "Mounted four verified read-only GVoice models after unlock (mount ${record%% *})"
