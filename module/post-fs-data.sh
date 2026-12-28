#!/system/bin/sh
set -eu
export PATH=/system/bin
case "$0" in */*) cd "${0%/*}" ;; esac
dir=$(pwd -P)
[ ! -e disable ] && [ ! -e remove ] || exit 0
# Before anything else: two failed starts in a row switch the pack off.
/system/bin/sh "$dir/bootguard.sh" early || exit 0
if [ "$(getprop ro.product.vendor.device)" != itel-S666LN ] ||
    [ "$(getprop ro.build.version.incremental)" != 000470054 ]; then
    # Another ROM. initrc/rs4-boot.rc has only postponed this service, so let it
    # start as usual, and leave everything else alone.
    /data/adb/ksud resetprop -n rs4.trancharge.label 1 || :
    exit 0
fi
# The existing NFC sepolicy.rule is applied by KSU. Register the charger
# service label before the framework reads the limit flag, without waiting
# for Binder or starting any game workers here.
/system/bin/nsenter -t 1 -m -- /system/bin/sh "$dir/activate.sh" prepare
/system/bin/cmp -s "$dir/contexts" /proc/1/root/product/etc/selinux/product_service_contexts || exit 0
# initrc/rs4-boot.rc starts the HAL once this is set. setprop would block here.
/data/adb/ksud resetprop -n rs4.trancharge.label 1 || :
exec /system/bin/sh "$dir/limit-init.sh"
