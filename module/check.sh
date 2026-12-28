#!/system/bin/sh
# Read-only, including when checking a ZIP staged outside the active modules.
set -eu
export PATH=/system/bin
case "$0" in */*) cd "${0%/*}" ;; esac
[ "$(getprop ro.product.vendor.device)" = itel-S666LN ]
[ "$(getprop ro.board.platform)" = mt6789 ]
[ "$(getprop ro.build.version.incremental)" = 000470054 ]
[ "$(getenforce)" = Enforcing ]
[ -x /data/adb/ksu/bin/resetprop ]
[ -x /data/adb/ksud ]
[ "$(sha256sum /system_ext/framework/tr_services.jar | cut -d ' ' -f1)" = 27321c86e329793a1fccea33a684ca345994e8ffc26974e4e32b893c4abe9abc ]
[ -e /sys/devices/platform/charger/tran_aichg_disable_charger ]
[ ! -e /sys/devices/platform/charger/bypass_charger ]
for file in files.sha256 build.sha256 ui.sha256; do
    sha256sum -c "$file" >/dev/null
done
/system/bin/sh ./limit-init.sh check
echo "RS4: versi ROM, driver, aplikasi dan isi paket cocok."
