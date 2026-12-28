#!/system/bin/sh
export PATH=/system/bin
run=/dev/rs4-xarena-bypass
pid=$(cat "$run/pid" 2>/dev/null)
if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
    echo "RS4 XArena Bypass: layanan aktif"
    cat "$run/status" 2>/dev/null
else
    echo "RS4 XArena Bypass: layanan tidak aktif"
fi
echo "Mode game: $(cmd settings get global transsion_game_mode)"
echo "Sakelar XArena: $(cmd settings get global game_bypass_charging)"
echo "Status otomatis XOS: $(cmd settings get global os_bypass_status)"
echo "Charger terhubung: $(cat /sys/class/power_supply/charger/online)"
echo "Daya adaptor (W): $(cat /sys/devices/platform/charger/adapter_capacity)"
echo "Permintaan jeda baterai (semua sumber): $(cat /sys/devices/platform/charger/tran_aichg_disable_charger)"
echo "Arus baterai (uA): $(cat /sys/class/power_supply/battery/current_now)"
logcat -d -s RS4XArenaBypass:I | tail -5
