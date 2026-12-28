#!/system/bin/sh
# /product has an unused service label file on this specific port.
# Do not replace nonempty files, existing overlays or upstream mappings.
set -eu
export PATH=/system/bin
cd "${0%/*}"
dst=/product/etc/selinux/product_service_contexts
ctx=u:object_r:service_contexts_file:s0
[ -f "$dst" ] && [ ! -s "$dst" ] && [ ! -L "$dst" ] || exit 1
[ "$(realpath "$dst")" = "$dst" ]
[ "$(ls -Zd "$dst")" = "$ctx $dst" ]
if grep -q " $dst " /proc/self/mountinfo; then exit 1; fi
for file in /{system,system_ext,vendor,odm}/etc/selinux/*_service_contexts; do
    [ -f "$file" ] || continue
    if grep -qE '^[[:space:]]*vendor\.hardware\.trancharge\.ITranCharge/default[[:space:]]|:rs4_trancharge_hal_service:' "$file"; then
        exit 1
    fi
done

stage=$(mktemp -d /dev/rs4-trancharge.XXXXXX)
bound=0
ok=0
cleanup() {
    if [ "$bound" = 1 ] && [ "$ok" = 0 ]; then umount "$dst"; fi
    if grep -q " $stage " /proc/self/mountinfo; then umount "$stage"; fi
    rmdir "$stage"
}
trap cleanup EXIT
mount -t tmpfs -o size=64k,mode=0700,nosuid,nodev,noexec tmpfs "$stage"
cp contexts "$stage/contexts"
chmod 0444 "$stage/contexts"
chcon "$ctx" "$stage/contexts"
mount -t tmpfs -o remount,ro,nosuid,nodev,noexec tmpfs "$stage"
grep -q " $stage ro," /proc/self/mountinfo
mount -o bind "$stage/contexts" "$dst"
bound=1
grep -q " $dst ro," /proc/self/mountinfo
[ "$(ls -Zd "$dst")" = "$ctx $dst" ]
cmp contexts "$dst"
ok=1
