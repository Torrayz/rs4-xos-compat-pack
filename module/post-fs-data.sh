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
/system/bin/sh "$dir/limit-init.sh"
# Optional, only at boot. A mismatch or a previous failed start leaves the
# original TranUSF file visible. Do not make Android wait for any services.
# KernelSU can run this hook with BusyBox ash: $(<file) silently returns
# nothing there. Read the line from action.sh and keep the journal in mksh.
pref=/data/adb/rs4-compat-settings/mlbb
if [ -s "$pref" ] && IFS= read -r mlbb < "$pref" && [ "$mlbb" = on ]; then
    /system/bin/nsenter -t 1 -m -- /system/bin/sh "$dir/xos-game.sh" boot || /system/bin/sh -c '
        echo skipped > /dev/rs4-mlbb-xos
        . ./journal.sh
        rs_event W Thermal "Pemetaan MLBB tidak terpasang saat boot. Cek kecocokan ROM dan pengaman boot."
    ' || :
fi
