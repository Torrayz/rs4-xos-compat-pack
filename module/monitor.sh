#!/system/bin/sh
# One snapshot per request. Only explicit session actions save endpoints in RAM.
export PATH=/system/bin
board_temp() {
    local zone
    for zone in /sys/class/thermal/thermal_zone*; do
        if [ "$(<"$zone/type")" = ap_ntc ]; then echo "Papan: $(<"$zone/temp")"; return; fi
    done
}
if [ "$1" = usage ]; then
    # This is deliberately separate from the fast monitor. Only return the
    # aggregate fields; never send package histories to the WebView.
    dumpsys -t 5 batterystats --charged </dev/null | awk '
        function duration(s) {
            sub(/^[^:]*: */, "", s)
            sub(/ *[0-9]+ms.*/, "", s)
            sub(/ *\(.*/, "", s)
            gsub(/m /, " menit ", s); sub(/m$/, " menit", s)
            gsub(/h /, " jam ", s); sub(/h$/, " jam", s)
            gsub(/d /, " hari ", s); sub(/s$/, " detik", s)
            return s == "" ? "< 1 detik" : s
        }
        /^  Start clock time:/ {start=$4; sub(/-[0-9][0-9]$/, "", start)}
        /^  Time on battery:/ {on=duration($0)}
        /^  Screen on:/ {screen=duration($0)}
        /^  Time on battery screen off:/ {off=duration($0)}
        /^  Battery time remaining:/ {left=duration($0)}
        /Amount discharged while screen on:/ {onpct=$NF}
        /Amount discharged while screen off:/ {offpct=$NF}
        END {
            if (!on || !screen) {print "Statistik Android belum tersedia."; exit 1}
            if (start) print "Sejak " substr(start,9,2) "/" substr(start,6,2) " • " substr(start,12,2) ":" substr(start,15,2) "\n"
            print "Pemakaian: " on
            print "Layar menyala: " screen
            if (off) print "Layar mati: " off
            if (onpct != "" && offpct != "") {
                print "\nBaterai terpakai"
                print "Layar menyala: " onpct "%"
                print "Layar mati: " offpct "%"
            }
            if (left) print "\nEstimasi sisa: " left
        }'
    exit $?
fi
if [ "$1" = gaming ]; then
    heat=open
    if [ -s /data/adb/rs4-compat-settings/thermal ]; then read -r heat < /data/adb/rs4-compat-settings/thermal; fi
    echo "Panas: $heat"
    echo "Suhu: $(</sys/class/power_supply/battery/temp)"
    board_temp
    # last_mode describes the recorded session, not the panel selection now.
    # Read both settings only on request, never on the live monitor stream.
    if [ -s /dev/rs4-ml-focus/game ]; then session=1
    else session=$(cmd settings --user 0 get global transsion_game_mode </dev/null 2>/dev/null) || session=; fi
    case "$session" in
        0)
            echo "Sesi aktif: 0"
            case "$(cmd settings --user 0 get secure transsion_game_function_mode </dev/null 2>/dev/null)" in
                0) echo "Pilihan XArena: Hemat Daya" ;;
                1) echo "Pilihan XArena: Seimbang" ;;
                2|3) echo "Pilihan XArena: Performa" ;;
            esac ;;
        1) echo "Sesi aktif: 1" ;;
        *) echo "Sesi aktif: ?" ;;
    esac
    mlbb=off route=none
    if [ -s /data/adb/rs4-compat-settings/mlbb ] && [ "$(</data/adb/rs4-compat-settings/mlbb)" = on ]; then mlbb=on; fi
    if [ -s /dev/rs4-mlbb-xos ]; then read -r route < /dev/rs4-mlbb-xos; fi
    echo "XOS MLBB: $mlbb"
    echo "Peta MLBB: $route"
    clean=on
    if [ -s /data/adb/rs4-compat-settings/clean ]; then read -r clean < /data/adb/rs4-compat-settings/clean; fi
    echo "Bersih: $clean"
    auto=on
    if [ -s /data/adb/rs4-compat-settings/auto ]; then read -r auto < /data/adb/rs4-compat-settings/auto; fi
    echo "Otomatis: $auto"
    voice=fast
    if [ -s /data/adb/rs4-compat-settings/voice ]; then read -r voice < /data/adb/rs4-compat-settings/voice; fi
    echo "Suara: $voice"
    if [ -s /dev/rs4-ml-focus/last_mode ]; then echo "Mode: $(</dev/rs4-ml-focus/last_mode)"; fi
    if [ -s /dev/rs4-ml-focus/last_cpu ]; then
        echo "Transisi: $(</dev/rs4-ml-focus/last_cpu)"
    fi
    if [ -s /dev/rs4-ml-focus/last_session ]; then
        echo "Game: $(</dev/rs4-ml-focus/last_session)"
    fi
    if [ -s /dev/rs4-ml-focus/last_clean ]; then
        echo "Latar: $(</dev/rs4-ml-focus/last_clean)"
    fi
    echo "Termal: $(</data/vendor/thermal/.current_tp)"
    if [ -s /dev/rs4-xarena-bypass/last_release ]; then echo "Bypass lepas: $(</dev/rs4-xarena-bypass/last_release)"; fi
    if [ -s /dev/rs4-xarena-bypass/panel_fix ]; then echo "Panel: $(</dev/rs4-xarena-bypass/panel_fix)"; fi
    if [ -s /dev/rs4-xarena-bypass/rest ]; then echo "Pemeliharaan: $(</dev/rs4-xarena-bypass/rest)"; fi
    if [ -s /dev/rs4-xarena-bypass/heal ]; then echo "Pemulihan: $(</dev/rs4-xarena-bypass/heal)"; fi
    if [ -s /dev/rs4-xarena-bypass/charge_recover ]; then echo "Pemulihan cas: $(</dev/rs4-xarena-bypass/charge_recover)"; fi
    # Gaming and Doctor share this one-shot read. Keep comparisons on the
    # same side of a renderer change without sampling anything during play.
    for file in /data/adb/rs4-compat-settings/renderer.*.pref; do
        [ -s "$file" ] && read -r old driver since < "$file" || continue
        case "$since" in ''|*[!0-9]*) continue ;; esac
        file=${file%.pref}
        echo "Renderer sejak: ${file##*/renderer.} $since"
    done
    set --
    for file in /data/adb/rs4-compat-history/[0-9]*; do
        case "$file" in *[!0-9]) continue ;; esac
        [ ! -s "$file" ] || set -- "$@" "$file"
    done
    [ "$#" = 0 ] || cat "$@"
    exit 0
fi
root=/sys/devices/system/cpu/cpufreq
if [ "$1" = profile ]; then
    pref=/data/adb/rs4-compat-settings/governor
    daily=kernel
    if [ -s "$pref" ]; then read -r daily < "$pref"; fi
    echo "Harian: $daily"
    for cluster in 0 6; do
        base=$root/policy$cluster
        echo "Pilihan$cluster: $(<"$base/scaling_available_governors")"
        echo "CPU$cluster: $(<"$base/scaling_governor")"
    done
    /system/bin/sh "${0%/*}/pageowner.sh" status
    /system/bin/sh "${0%/*}/bootimage.sh" status
    exec /system/bin/sh "${0%/*}/appcode.sh" status
fi
# The apps that used the CPU most during two seconds, as "uid package share".
# Share is in percent of one core. From the per-app counters of the kernel.
if [ "$1" = busy ]; then
    old=/dev/rs4-busy.$$
    trap 'rm -f "$old"' EXIT
    use() { awk '$1=="usage_usec" {n=split(FILENAME, a, "uid_"); split(a[n], b, "/"); print b[1], $2}' /sys/fs/cgroup/*/uid_*/cpu.stat 2>/dev/null; }
    use > "$old" || exit 1
    sleep 2
    use | awk -v old="$old" -v list=/data/system/packages.list '
        BEGIN {
            while ((getline line < old)>0) {split(line, f, " "); was[f[1]]=f[2]}
            while ((getline line < list)>0) {split(line, f, " "); if (!(f[2] in name)) name[f[2]]=f[1]}
        }
        # Below 10000: services of Android itself, many of them sharing one uid.
        ($1 in was) && $2>was[$1] {
            who=$1<10000 ? "android" : name[$1]
            if (who!="") {sum[who]+=($2-was[$1])/20000; id[who]=$1}
        }
        END {for (who in sum) if (sum[who]>=0.5) printf "%d %s %.1f\n", id[who], who, sum[who]}' | sort -k3,3 -rn | head -n 7 | while read -r uid name share; do
        # Only what the user installed can be stopped from here.
        case "$uid:$(cmd package path --user 0 "$name" </dev/null 2>/dev/null)" in
            1????:package:/data/app/*) echo "Sibuk: $name $share 1" ;;
            *) echo "Sibuk: $name $share 0" ;;
        esac
    done
    exit 0
fi
case "$1" in live|monitor|session-start|session-stop) ;; *) exit 2 ;; esac

# /proc/uptime includes suspend and ignores wall-clock changes. /dev is reset
# on the same boot boundary. A session needs no timer, log or worker.
bat=/sys/class/power_supply/battery
read -r elapsed rest < /proc/uptime
seconds=${elapsed%%.*}
level=$(<"$bat/capacity")
temp=$(<"$bat/temp")
file=/dev/rs4-battery-session
session=
if [ -s "$file" ]; then read -r session < "$file"; fi
if [ "$1" != monitor ] && [ "$1" != live ]; then
    umask 077
    if [[ $seconds != +([0-9]) || $level != +([0-9]) || ${temp#-} != +([0-9]) ]] ||
        [ "$level" -gt 100 ]; then
        echo "Data baterai belum tersedia. Coba lagi."
        exit 1
    fi
    action=$1
    set -f
    set -- $session
    now="$seconds $level $temp"
    if [ "$action" = session-start ]; then
        if [ "$#" != 3 ]; then session=$now; fi
    elif [ "$#" = 3 ]; then
        session="$session $now"
    else
        echo "Tidak ada sesi berjalan. Segarkan Monitor."
        exit 1
    fi
    if ! printf '%s\n' "$session" > "$file.$$" || ! mv -f "$file.$$" "$file"; then
        rm -f "$file.$$"
        echo "Sesi tidak tersimpan. Coba lagi."
        exit 1
    fi
fi
echo "Detik: $seconds"
echo "Persen: $level"
echo "Suhu: $temp"
if [ -n "$session" ]; then echo "Sesi: $session"; fi
for cluster in 0 6; do
    base=$root/policy$cluster
    read -r governor < "$base/scaling_governor" &&
        read -r current < "$base/scaling_cur_freq" &&
        read -r ceiling < "$base/scaling_max_freq" &&
        echo "CPU$cluster: $governor $current $ceiling"
done
while read -r name amount unit; do
    case "$name" in
        MemTotal:|MemAvailable:|SwapTotal:|SwapFree:) echo "$name $amount" ;;
    esac
    [ "$name" != SwapFree: ] || break
done < /proc/meminfo
# Raw counters, first the whole CPU and then each core. The page works out the
# load between two readings.
while read -r name rest; do
    case "$name" in cpu*) echo "$name $rest" ;; *) break ;; esac
done < /proc/stat

# The GED nodes report GPU clock in kHz and busy time in percent.
ged=/sys/kernel/ged/hal
read -r index freq rest < "$ged/current_freqency" && echo "GPU: $freq"
read -r busy rest < "$ged/gpu_utilization" && echo "GED: $busy"
zone=/sys/class/thermal/thermal_zone0
if [ "$(<"$zone/type")" = soc_max ]; then echo "SoC: $(<"$zone/temp")"; fi
online=$(</sys/class/power_supply/charger/online)
echo "Online: $online"
echo "Jeda: $(</sys/devices/platform/charger/tran_aichg_disable_charger)"
echo "Arus: $(<"$bat/current_now")"
echo "Tegangan: $(<"$bat/voltage_now")"
board_temp
[ "$1" != live ] || exit 0
if [ "$online" = 1 ]; then
    chg=/sys/devices/platform/charger
    case "$(<"$chg/chgspeed_ctl")" in
        [0-9]:1) echo "Mode cas: Hiper" ;;
        [0-9]:2) echo "Mode cas: Pintar" ;;
        [0-9]:3) echo "Mode cas: Suhu Rendah" ;;
    esac
    echo "VBUS: $(<"$chg/ADC_Charger_Voltage")"
    echo "Termal cas: $(<"$chg/Thermal_throttle")"
fi
echo "FPSGO: $(</sys/kernel/fpsgo/common/fpsgo_enable)"
read -r stored packed rest < /sys/block/zram0/mm_stat && echo "ZRAM: $stored $packed"
df -k /data | { read -r rest; read -r name total used rest; echo "Simpan: $total $used"; }
# Uptime counts sleep, the monotonic clock does not: the difference is sleep.
echo "Bangun: $elapsed $(grep -m1 '^now at ' /proc/timer_list)"
cmd display get-active-mode 0 </dev/null | while read -r row; do
    case "$row" in *'Refresh Rate: '*) echo "Layar: ${row##*Refresh Rate: }" ;; esac
done
