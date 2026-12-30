#!/system/bin/sh
set -eu
export PATH=/system/bin
cd "${0%/*}"
. ./journal.sh
dst=/product/etc/selinux/product_service_contexts
svc=vendor.hardware.trancharge-service
hal=vendor.hardware.trancharge.ITranCharge/default
type=rs4_trancharge_hal_service
ksud=/data/adb/ksud

note() {
    echo "RS4TranCharge: $*"
    case "$1" in
        Skip:*|*skipped*) rs_log W RS4TranCharge "$*" ;;
        'Rolled back'*) rs_log E RS4TranCharge "$*" ;;
        *) rs_log I RS4TranCharge "$*" ;;
    esac
}

# Require the two binaries and SELinux class layout actually tested.
# A new ROM build may have its own mappings or a different HAL.
compatible() {
    [ ! -e disable ] && [ ! -e remove ] &&
    [ "$(getenforce)" = Enforcing ] &&
    [ "$(getprop ro.product.vendor.device)" = itel-S666LN ] &&
    [ "$(getprop ro.board.platform)" = mt6789 ] &&
    [ "$(getprop ro.tr_battery.trancharge.feature.support)" = 1 ] &&
    [ "$(cat /sys/fs/selinux/class/service_manager/index)" = 101 ] &&
    [ "$(cat /sys/fs/selinux/class/service_manager/perms/add)" = 1 ] &&
    [ "$(cat /sys/fs/selinux/class/service_manager/perms/find)" = 2 ] &&
    [ "$(sha256sum /vendor/bin/hw/$svc | cut -d ' ' -f1)" = f46d4c35e47998883cc8c1098a6ecd08378fc6a53e3d059152b8ccef2c03923b ] &&
    [ "$(sha256sum /system_ext/framework/tr_services.jar | cut -d ' ' -f1)" = 27321c86e329793a1fccea33a684ca345994e8ffc26974e4e32b893c4abe9abc ]
}

# Query decisions only. service_manager add=1, find=2.
check_access() {
    result=$( (printf "u:r:%s:s0 u:object_r:%s:s0 101 3" "$1" "$2" >&4; cat <&4) 4<>/sys/fs/selinux/access ) || return 1
    [ "${result%% *}" = "$3" ]
}

check_mapping() {
    sm=$(pidof servicemanager) || return 1
    grep -q " $dst ro," "/proc/$sm/mountinfo" && cmp contexts "/proc/$sm/root$dst"
}

hal_ready() {
    # The V1 AIDL getInterfaceVersion call is read-only. Check a live
    # response before enabling lookup: the XOS boot path waits for callbacks.
    [ "$(getprop init.svc.$svc)" = running ] &&
    service check "$hal" | grep -q ': found$' &&
    timeout 2 service call "$hal" 16777215 | grep -q '00000000 00000001 '
}

compatible || { note "Skip: disabled or incompatible device/ROM"; exit 0; }
case "$1" in
    prepare)
        # The HAL can retry while this hook is still running. Set up add
        # before exposing the new label, so the first lookup can succeed.
        [ -f "$dst" ] && [ ! -s "$dst" ] || { note "Skip: mapping file already in use"; exit 0; }
        "$ksud" sepolicy patch "type $type service_manager_type"
        check_access hal_allocator_default "$type" 0
        check_access system_server "$type" 0
        "$ksud" sepolicy apply "$PWD/hal.policy"
        check_access hal_allocator_default "$type" 1
        /system/bin/sh "$PWD/map.sh"
        trap 'umount "$dst"; note "Rolled back incomplete mapping"' EXIT
        check_mapping
        # Re-apply the same rule to notify servicemanager after the mount.
        # The "trancharge" framework binder lives inside tran_service_manager.
        "$ksud" sepolicy apply "$PWD/hal.policy"
        check_access hal_allocator_default "$type" 1
        trap - EXIT
        note "HAL registration and label ready"
        ;;
    connect)
        # Never let framework boot depend on a missing HAL. This hook runs
        # asynchronously and finishes once the stock service has registered.
        check_mapping || exit 0
        check_access hal_allocator_default "$type" 1
        tries=60
        until hal_ready; do
            [ ! -e disable ] && [ ! -e remove ] || exit 0
            [ "$tries" -gt 0 ] || { note "HAL unavailable; skipped framework connection"; exit 0; }
            tries=$((tries - 1))
            sleep 1
        done
        [ ! -e disable ] && [ ! -e remove ] || exit 0
        "$ksud" sepolicy apply "$PWD/framework.policy"
        check_access system_server "$type" 2
        note "HAL v1 replied after $((60 - tries)) retries; XOS lookup enabled"
        if /system/bin/sh "$PWD/tabs.sh" enable; then
            note "XOS charge tab count: 3; wired animation profile: 45 W"
        else
            note "Charge tabs skipped: check UI build, vendor support and property"
        fi
        ;;
    *) exit 1 ;;
esac
