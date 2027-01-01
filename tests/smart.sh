#!/system/bin/sh
# Only fixtures. Never read phone identifiers or need root.
set -eu
[ "$(id -u)" != 0 ] || exit 1
cd "${0%/*}/.."
tmp=$(mktemp -d "${TMPDIR:?}/rs4-smart.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
bad() { echo "Asisten gagal: $1"; exit 1; }
cmd() { return 1; }
getprop() { echo LOADED,LOADED; }
dumpsys() {
    case "$*" in
        *isub*) printf '%s\n' '  Logical SIM slot 0: subId=42' '  Logical SIM slot 1: subId=55' 'defaultDataSubId=55' ;;
        *connectivity*) printf '%s\n' 'Active default network: 126' \
            'NetworkAgentInfo network{125} Transports: CELLULAR Capabilities: IMS&NOT_METERED&MMTEL SubscriptionIds: {42}' \
            'NetworkAgentInfo network{126} Transports: CELLULAR Capabilities: SUPL&INTERNET&TRUSTED SubscriptionIds: {55}' ;;
        *batterystats*) echo '  Time on battery screen off: 1d 1h 2m 3s 100ms (45.1%) realtime, 2h 3s 100ms (4.0%) uptime'
            echo '  Screen off discharge: 259 mAh'; echo '    Amount discharged while screen off: 6' ;;
    esac
    echo 'private identifier'
}
( . ./module/smart.sh signal ) > "$tmp/net"
grep -qx 'Internet: sim2' "$tmp/net" && grep -qx 'Jalur IMS1: 1' "$tmp/net" || bad network
( . ./module/smart.sh rest ) > "$tmp/rest"
grep -qx 'Layar mati: 90123' "$tmp/rest" && grep -qx 'Tidur: 82920' "$tmp/rest" || bad sleep
grep -Eq 'private|subId|SubscriptionIds' "$tmp/net" "$tmp/rest" && bad data
# A child of gaming and a separate process must cost exactly the same.
for id in 20 21 22 23 24; do
    mkdir "$tmp/$id"
    echo 'Pss: 1024 kB' > "$tmp/$id/smaps_rollup"
done
ps() { printf '20 1\n21 20\n22 1\n23 %s\n24 23\n25 22\n' "$parent"; }
worker_pid() {
    case "$2" in focus.sh) found=20 ;; bridge.sh) found=22 ;; widget.sh) [ "$widget" = 1 ] || return 1; found=23 ;; esac
}
measure=$(sed -n '/^if \[ "\$1" = memory \]; then$/,/^fi$/p' module/action.sh | sed "s@/proc/@$tmp/@g")
set -- memory
widget=1
for parent in 20 1; do
    (eval "$measure") > "$tmp/pss"
    grep -q 'Total RAM (PSS): 5,00' "$tmp/pss" && grep -q 'Pekerja widget: 2,00' "$tmp/pss" &&
        grep -q 'Mesin gaming: 2,00' "$tmp/pss" || bad pss
done
widget=0
(eval "$measure") > "$tmp/pss"
grep -q 'Total RAM (PSS): 3,00' "$tmp/pss" && grep -q 'Pekerja widget: Tidak aktif' "$tmp/pss" || bad absent
# The optional SIM slot helper maps a subscription only inside awk, never prints it.
eval "$(sed -n '/^data_slot() {/,/^}/p' module/play.sh)"
[ "$(data_slot)" = 2 ] || bad "slot $(data_slot)"
( dumpsys() { printf '%s\n' '  Logical SIM slot 0: subId=42' '  Logical SIM slot 1: subId=55' 'defaultDataSubId=99'; }
  [ -z "$(data_slot)" ] ) || bad unknownslot
( dumpsys() { printf '%s\n' '  Logical SIM slot 0: subId=42' '  Logical SIM slot 1: subId=55' '  defaultDataSubId=42'; }
  [ "$(data_slot)" = 1 ] ) || bad spacedslot

# ---- Smart Health Check with a fixture filesystem, no root and no real data.
hr=$tmp/health-root
mkdir -p "$hr/sys/class/power_supply/battery" "$hr/sys/class/power_supply/charger" \
    "$hr/sys/devices/platform/charger" "$hr/sys/class/leds/lcd-backlight" \
    "$hr/dev/rs4-ml-focus" "$hr/dev/rs4-xarena-bypass" \
    "$hr/sys/class/thermal/thermal_zone0" "$hr/sys/class/thermal/thermal_zone1" \
    "$hr/sys/class/thermal/thermal_zone2" \
    "$hr/sys/devices/platform/soc/11270000.ufshci/health_descriptor" \
    "$hr/sys/devices/platform/soc/11270000.ufshci/attributes" \
    "$hr/sys/block/zram0" "$hr/proc/pressure" "$hr/data/adb/rs4-compat-settings"
hb=$hr/sys/class/power_supply/battery
hc=$hr/sys/devices/platform/charger
echo 4900000 > "$hb/charge_full"; echo 490000 > "$hb/charge_full_design"
echo 1 > "$hb/cycle_count"; echo 400 > "$hb/temp"; echo 27 > "$hb/capacity"
echo Good > "$hb/health"; echo 3732000 > "$hb/voltage_now"
echo Discharging > "$hb/status"; echo -567600 > "$hb/current_now"
echo 1 > "$hr/sys/class/power_supply/charger/online"
echo 0 > "$hc/tran_aichg_disable_charger"; echo 8307 > "$hc/ADC_Charger_Voltage"
echo 3318 > "$hc/ADC_Charging_Current"; echo normal > "$hc/Charging_mode"
echo 1:2 > "$hc/chgspeed_ctl"; echo 0 > "$hc/Thermal_throttle"; echo 45 > "$hc/adapter_capacity"
echo 0 > "$hr/sys/class/leds/lcd-backlight/brightness"
printf 'some avg10=0.00 avg60=0.02 avg300=0.01 total=35785459\nfull avg10=0.00 avg60=0.00 avg300=0.00 total=20008269\n' > "$hr/proc/pressure/memory"
printf 'MemTotal:        7877584 kB\nMemFree:          123456 kB\nMemAvailable:    3164864 kB\n' > "$hr/proc/meminfo"
printf 'oom_kill 0\ncompact_fail 122\n' > "$hr/proc/vmstat"
printf '1099972608 342882401 357216256 0 635211776 31638 178331 21304\n' > "$hr/sys/block/zram0/mm_stat"
printf '123456.78 0\n' > "$hr/proc/uptime"
printf 'cpu 1\nbtime 1700000000\n' > "$hr/proc/stat"
echo soc_max > "$hr/sys/class/thermal/thermal_zone0/type"; echo 46387 > "$hr/sys/class/thermal/thermal_zone0/temp"
echo ap_ntc > "$hr/sys/class/thermal/thermal_zone1/type"; echo 41235 > "$hr/sys/class/thermal/thermal_zone1/temp"
echo camera_main > "$hr/sys/class/thermal/thermal_zone2/type"; echo -274000 > "$hr/sys/class/thermal/thermal_zone2/temp"
echo 0x02 > "$hr/sys/devices/platform/soc/11270000.ufshci/health_descriptor/life_time_estimation_a"
echo 0x00000005 > "$hr/sys/devices/platform/soc/11270000.ufshci/attributes/wb_life_time_est"
hdir=$hr/data/adb/rs4-compat-settings/health
houts() { ( rs4_root=$hr rs4_now=$1; . ./module/smart.sh health "$2" ); }
[ -z "$(houts 1700000000 report)" ] || bad "health empty report"
houts 1700000000 manual > "$tmp/h1" || bad "health manual rc"
[ -s "$hdir/manual.txt" ] && grep -q '^Laporan: 0$' "$tmp/h1" || bad "health save"
[ "$(stat -c %a "$hdir/manual.txt")" = 600 ] || bad "health permissions"
grep -q '^Sumber: Manual$' "$tmp/h1" && grep -q '^Status: data terbatas$' "$tmp/h1" &&
    grep -q '^Terakhir: ' "$tmp/h1" || bad "health header"
grep -q 'belum terverifikasi (beda sekitar 10×, kemungkinan satuan)' "$tmp/h1" &&
    grep -q 'pelaporan kesehatan "Good" (bukan sisa kapasitas)' "$tmp/h1" || bad "health battery"
grep -q '^Pengisian: .*arus baterai -567 mA' "$tmp/h1" || bad "health signed current"
grep -q '^RAM: RAM tersedia 3,0 GiB dari 7,5 GiB (40%)' "$tmp/h1" &&
    grep -q 'tekanan memori (PSI) avg60 0,02% / avg300 0,01%' "$tmp/h1" &&
    grep -q 'OOM sejak boot 0×' "$tmp/h1" && grep -q 'compaction gagal 122×' "$tmp/h1" &&
    grep -q 'ZRAM 1049 MiB → 326 MiB terkompresi' "$tmp/h1" || bad "health ram"
grep -q '^Tren: Ringkasan pertama' "$tmp/h1" &&
    grep -q '^Sensor: .*2 valid · 1 nilai tidak valid.*SoC 46,4 °C · papan 41,2 °C' "$tmp/h1" &&
    grep -q '^Penyimpanan: UFS life_time_a 0x02 · write booster 0x00000005' "$tmp/h1" || bad "health sensors"
grep -Eq 'private|subId|SubscriptionIds' "$tmp/h1" "$hdir/manual.txt" && bad "health leak"
echo 380 > "$hb/temp"; houts 1700000000 auto > "$tmp/first"
grep -q 'Sumber: Otomatis' "$tmp/first" && grep -q 'Ringkasan pertama' "$tmp/first" || bad "first weekly"
cp "$hdir/1700000000.txt" "$tmp/saved"
# Auto check: only idle, cool, charging, screen off, no bypass/game, once per 7 days.
hcount() { ls "$hdir"/[0-9]*.txt 2>/dev/null | wc -l | tr -d ' '; }
echo '10301 game 9' > "$hr/dev/rs4-ml-focus/game"
houts 1700000100 auto > "$tmp/hauto" || bad "health auto game rc"
[ "$(hcount)" = 1 ] && [ ! -s "$tmp/hauto" ] || bad "health auto game"
rm -f "$hr/dev/rs4-ml-focus/game"
echo 1 > "$hr/sys/class/leds/lcd-backlight/brightness"
houts 1700000200 auto >/dev/null; [ "$(hcount)" = 1 ] || bad "health auto screen"
echo 0 > "$hr/sys/class/leds/lcd-backlight/brightness"
echo 0 > "$hr/sys/class/power_supply/charger/online"
houts 1700000300 auto >/dev/null; [ "$(hcount)" = 1 ] || bad "health auto offline"
echo 1 > "$hr/sys/class/power_supply/charger/online"
echo 1 > "$hc/tran_aichg_disable_charger"
houts 1700000400 auto >/dev/null; [ "$(hcount)" = 1 ] || bad "health auto gate"
echo 0 > "$hc/tran_aichg_disable_charger"
echo 450 > "$hb/temp"
houts 1700000500 auto >/dev/null; [ "$(hcount)" = 1 ] || bad "health auto hot"
echo 380 > "$hb/temp"
houts 1700000600 auto >/dev/null; [ "$(hcount)" = 1 ] || bad "health auto early"
echo '728256.78 0' > "$hr/proc/uptime"
houts 1700604790 manual >/dev/null
houts 1700604800 auto > "$tmp/hauto2" || bad "health auto interval rc"
[ "$(hcount)" = 2 ] && grep -q '^Sumber: Otomatis$' "$tmp/hauto2" &&
    grep -q '^Tren: Sejak ringkasan sebelumnya .*boot sama.*OOM +0, compaction gagal +0' "$tmp/hauto2" &&
    grep -q 'RAM tersedia +0 MiB' "$tmp/hauto2" &&
    grep -q 'status sebelumnya data terbatas' "$tmp/hauto2" || bad "health auto trend"
# Two automatic summaries on the same boot compare RAM, PSI and ZRAM too.
printf 'MemTotal:        7877584 kB\nMemFree:          123456 kB\nMemAvailable:    3364864 kB\n' > "$hr/proc/meminfo"
printf 'some avg10=0.00 avg60=0.03 avg300=0.01 total=35785459\nfull avg10=0.00 avg60=0.00 avg300=0.00 total=20008269\n' > "$hr/proc/pressure/memory"
printf '1099972608 342882401 462073856 0 635211776 31638 178331 21304\n' > "$hr/sys/block/zram0/mm_stat"
houts 1701209600 auto > "$tmp/clock"; [ ! -s "$tmp/clock" ] || bad "forward clock jump"
echo '1333056.78 0' > "$hr/proc/uptime"
houts 1701209600 auto > "$tmp/hauto2b" || bad "health auto compare rc"
[ "$(hcount)" = 3 ] &&
    grep -q '^Tren: Sejak ringkasan sebelumnya .*boot sama.*OOM +0, compaction gagal +0; RAM tersedia +195 MiB; PSI avg60 0,02%→0,03%; ZRAM terpakai +100 MiB' "$tmp/hauto2b" || bad "health auto compare"
# Reboot markers separate the counter comparison.
printf 'cpu 1\nbtime 1800000000\n' > "$hr/proc/stat"
rm "$hr/dev/rs4-xarena-bypass/weekly.up"
echo '240.34 0' > "$hr/proc/uptime"
printf 'oom_kill 2\ncompact_fail 130\n' > "$hr/proc/vmstat"
houts 1701814400 auto > "$tmp/hauto3" || bad "health reboot rc"
grep -q 'OOM sejak boot 2×' "$tmp/hauto3" &&
    grep -q '^Tren: Sesi reboot baru atau penanda boot berbeda' "$tmp/hauto3" || bad "health reboot trend"
# Manual check refuses while a game is active or bypass is latched.
echo '10301 game 9' > "$hr/dev/rs4-ml-focus/game"
if houts 1701900000 manual > "$tmp/hman" 2>&1; then bad "health manual game rc"; fi
grep -q 'ditunda: game masih aktif' "$tmp/hman" || bad "health manual game"
rm -f "$hr/dev/rs4-ml-focus/game"
echo 1 > "$hc/tran_aichg_disable_charger"
if houts 1701900100 manual > "$tmp/hman" 2>&1; then bad "health manual gate rc"; fi
grep -q 'ditunda: bypass' "$tmp/hman" || bad "health manual gate"
rm "$hc/tran_aichg_disable_charger"
if houts 1701900110 manual >/dev/null; then bad "missing gate"; fi
echo 0 > "$hc/tran_aichg_disable_charger"
# Missing files are reported as limited, not as normal.
printf 'oom_kill 0\ncompact_fail 122\n' > "$hr/proc/vmstat"
mv "$hr/proc/pressure/memory" "$hr/proc/pressure/memory.off"
mv "$hb/temp" "$hb/temp.off"
houts 1701900200 manual > "$tmp/hmissing" || bad "health missing rc"
grep -q 'tekanan memori (PSI) tidak tersedia' "$tmp/hmissing" &&
    grep -q 'suhu baterai tidak tersedia' "$tmp/hmissing" &&
    grep -q '^Status: data terbatas$' "$tmp/hmissing" || bad "health missing"
# A cycle counter that resets is marked unverified instead of normal.
mv "$hr/proc/pressure/memory.off" "$hr/proc/pressure/memory"
mv "$hb/temp.off" "$hb/temp"
echo 0 > "$hb/cycle_count"
houts 1701900300 manual > "$tmp/hcycle" || bad "health cycle rc"
grep -q '0 siklus (penghitung kembali ke nol dari 1, belum terverifikasi)' "$tmp/hcycle" &&
    grep -q '^Status: data terbatas$' "$tmp/hcycle" || bad "health cycle reset"
# Bad/future files cannot replace a manual answer. Large byte counters must
# stay positive. One negative current sample is not a charging failure.
echo broken > "$hdir/1999999999.txt"
echo '3221225472 1073741824 1200000000' > "$hr/sys/block/zram0/mm_stat"
echo Charging > "$hb/status"
houts 1702000000 manual > "$tmp/big"
houts 1702000001 report > "$tmp/view"
cmp "$tmp/big" "$tmp/view" && grep -q 'ZRAM 3072 MiB' "$tmp/view" &&
    ! grep -q 'baterai turun saat status mengisi' "$tmp/view" || bad "large zram"
rm "$hdir/1999999999.txt"
(exec < "$hdir/.lock"; flock -n 0 && ! houts 1702000002 manual >/dev/null) || bad "concurrent check"
rm -rf "$hdir"; mkdir -p "$hdir"; i=0
while [ $i -lt 12 ]; do
    n="16000000$(printf '%02d' "$i")"
    sed "s/1700000000/$n/g" "$tmp/saved" > "$hdir/$n.txt" || bad fixture
    i=$((i+1))
done
houts 1702000000 manual > "$tmp/hkeep"
[ "$(hcount)" = 12 ] && [ -e "$hdir/1600000000.txt" ] && grep -q '^Laporan: 12$' "$tmp/hkeep" || bad "manual eviction"
rm "$hr/dev/rs4-xarena-bypass/weekly.up"
houts 1702000001 auto > "$tmp/hkeep" || bad "health prune rc"
[ "$(hcount)" = 12 ] && [ ! -e "$hdir/1600000000.txt" ] && [ -s "$hdir/1702000001.txt" ] &&
    grep -q '^Laporan: 12$' "$tmp/hkeep" || bad "health prune"
mv "$hdir/manual.txt" "$tmp/before"; mkdir "$hdir/manual.txt"
if houts 1702000002 manual >/dev/null; then bad "unwritable destination"; fi
[ -s "$hdir/1702000001.txt" ] || bad "weekly after failed write"
echo "Asisten: jaringan, tidur, RAM dan kesehatan OK"
