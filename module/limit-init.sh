#!/system/bin/sh
# TranBatteryChargingProtection -> TranCharge HAL -> cust_dischg.
# An XOS notification alone does not establish that the HAL can write.
set -eu
export PATH=/system/bin
case "$0" in */*) cd "${0%/*}" ;; esac
key=ro.tr_battery.health.support
node=/sys/devices/platform/charger/tran_aichg_disable_charger
rp=/data/adb/ksu/bin/resetprop
sel=/sys/fs/selinux
rule='allow hal_allocator_default sysfs_aichg_file file { open write }'

# The kernel returns an allowed mask in hex. On this build file is class
# 6; write is bit 2 and open is bit 18. No read of AI charging logs needed.
can_write() {
    result=$( (printf 'u:r:hal_allocator_default:s0 u:object_r:sysfs_aichg_file:s0 6 40004' >&4
        cat <&4) 4<>"$sel/access" ) || return 1
    mask=${result%% *}
    case "$mask" in ''|*[!0-9a-fA-F]*) return 1 ;; esac
    [ "$((0x$mask & 0x40004))" -eq "$((0x40004))" ]
}

[ ! -e disable ] && [ ! -e remove ] || exit 1
[ "$(getprop ro.product.vendor.device)" = itel-S666LN ]
[ "$(getprop ro.board.platform)" = mt6789 ]
[ "$(getprop ro.build.version.incremental)" = 000470054 ]
[ "$(getprop ro.tr_battery.trancharge.feature.support)" = 1 ]
[ "$(getenforce)" = Enforcing ]
[ "$(cat "$sel/class/file/index")" = 6 ]
[ "$(cat "$sel/class/file/perms/write")" = 3 ]
[ "$(cat "$sel/class/file/perms/open")" = 19 ]
[ -f "$node" ] && [ ! -L "$node" ] || exit 1
[ "$(ls -Zd "$node")" = "u:object_r:sysfs_aichg_file:s0 $node" ]
if [ "${1:-boot}" = status ]; then
    can_write || exit 1
    exit 0
fi
[ -f activate.sh ] && [ -f contexts ] && [ -x "$rp" ] || exit 1
[ "$(getprop -Z "$key")" = u:object_r:default_prop:s0 ]
value=$(getprop "$key" missing)
case "$value" in missing|1) ;; *) exit 1 ;; esac
sha256sum -c limit.sha256 >/dev/null
case "${1:-boot}" in
    check) exec /data/adb/ksud sepolicy check "$rule" ;;
    boot) [ "$(getprop sys.boot_completed)" != 1 ] || exit 1 ;;
    *) exit 1 ;;
esac
. ./journal.sh
if ! can_write; then
    /data/adb/ksud sepolicy patch "$rule"
    can_write || { rs_log E RS4TranCharge "Izin menulis untuk HAL tidak tersedia"; exit 1; }
fi
# Only advertise the feature after the driver permission has been checked.
# XOS owns the user's level, pausing and resumption. Do not write the node.
if [ "$value" = missing ]; then "$rp" -n "$key" 1; fi
[ "$(getprop "$key")" = 1 ]
rs_log I RS4TranCharge "Perlindungan pengisian: akses HAL siap"
