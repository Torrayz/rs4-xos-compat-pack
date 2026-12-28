#!/system/bin/sh
# XOS caches both UI properties on first use. The selected mode
# (persist.sys.mutilelvel.charge) belongs to the user.
set -eu
export PATH=/system/bin
cd "${0%/*}"
key=ro.tr_battery.multi_level_charge_count.support
wire=ro.tr_charging.animation_wire_power
resetprop=/data/adb/ksu/bin/resetprop
node=/sys/devices/platform/charger/chgspeed_ctl
[ ! -e disable ] && [ ! -e remove ] || exit 1
[ "$(getprop ro.product.vendor.device)" = itel-S666LN ]
[ "$(getprop ro.vendor.mutilevel_charge.support)" = 1 ]
[ "$(getprop ro.tran_multi_level_charge_count)" = 0 ]
case "$(getprop "$key" missing)" in missing|3) ;; *) exit 1 ;; esac
[ "$(getprop ro.tr_charging.animation.support)" = 1 ]
[ "$(getprop ro.os.charging_animation_wire_power)" = 45 ]
case "$(getprop "$wire")" in 90|45) ;; *) exit 1 ;; esac
[ "$(getprop -Z "$wire")" = u:object_r:default_prop:s0 ]
[ "$(getprop -Z "$key")" = u:object_r:default_prop:s0 ]
[ "$(od -An -tx1 /proc/device-tree/pe5/project_power | tr -d '[:space:]')" = 0000002d ]
[ "$(ls -Zd "$node")" = "u:object_r:sysfs_chgspeed_ctl_file:s0 $node" ]
[ -x "$resetprop" ]
sha256sum -c ui.sha256 || exit 1
case "$1" in
    check) exit 0 ;;
    enable)
        [ ! -e disable ] && [ ! -e remove ] || exit 1
        # SystemUI skips handleMultiLevelCharge below this threshold.
        # The port's 90 W value belongs to the donor device.
        if [ "$(getprop "$wire")" = 90 ]; then
            "$resetprop" -n "$wire" 45
        fi
        [ "$(getprop "$wire")" = 45 ]
        if [ "$(getprop "$key" missing)" = missing ]; then
            "$resetprop" -n "$key" 3
        fi
        [ "$(getprop "$key")" = 3 ]
        ;;
    *) exit 1 ;;
esac
