#!/system/bin/sh
export PATH=/system/bin
if [ "$(getprop ro.tr_battery.health.support)" != 1 ]; then
    echo "Menu belum aktif. Perlu reboot dengan RS4 XOS Compatibility Pack aktif."
    exit 1
fi
if ! service check vendor.hardware.trancharge.ITranCharge/default | grep -q ': found$' ||
   ! dumpsys -t 5 content | grep -F 'settings/system/tran_settings_custom_charging_protection:' >/dev/null; then
    echo "Layanan proteksi pengisian XOS belum terdeteksi. Batas belum terverifikasi."
    exit 1
fi
echo "Layanan XOS terdeteksi."
echo "Batas aktif (1=ya): $(cmd settings --user 0 get system tran_settings_custom_charging_protection)"
level=$(cmd settings --user 0 get system tran_settings_custom_charging_protection_level)
[ "$level" != null ] || level=80
echo "Pilihan batas: $level%"
am start --user 0 -p com.transsion.batterylab -a com.transsion.batterylab.AI_CHARGING
