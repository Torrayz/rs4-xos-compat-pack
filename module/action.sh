#!/system/bin/sh
export PATH=/system/bin
case "$0" in */*) cd -P "${0%/*}" || exit 1 ;; esac
dir=$PWD
if [ -e disable ] || [ -e remove ]; then echo "Paket dinonaktifkan"; exit 1; fi
# Several answers through one root shell, each as soon as it is ready. An answer is a
# single line "@@name code text" with its own lines joined by 037.
live=/dev/rs4-live
section() {
    local text code
    text=$(/system/bin/sh "$dir/action.sh" "$1")
    code=$?
    printf '@@%s %s %s\n' "$1" "$code" "$(printf %s "$text" | tr '\n' '\037')"
}
# The manager hands every line, and the end of every command, to the page that asked.
# Is that page closed by then, the manager crashes. So readings do not go through it:
# "serve" only starts a reader in the background and is over within a moment. What it
# finds goes into a file next to the page, and the page fetches that by itself. A
# reader that is no longer wanted ends at once instead of noticing it seconds later.
# $1: how often to look, in steps of 20 ms, until it is gone.
hush() {
    local job= step=0 part= words=
    { read -r job < "$live"; } 2>/dev/null
    case "$job" in ''|*[!0-9]*|0|1|$$) return 0 ;; esac
    # Not with tr: Android's own never returns when the process ends while it reads,
    # and the manager stands still until this command is done.
    { while IFS= read -r -d '' part; do words="$words$part "; done < "/proc/$job/cmdline"; } 2>/dev/null
    case "$words" in
        *"/action.sh page "*|*"/action.sh stream "*) kill -TERM "$job" 2>/dev/null ;;
        *) return 0 ;;
    esac
    while [ "$step" -lt "${1:-0}" ] && [ -d "/proc/$job" ]; do sleep 0.02; step=$((step+1)); done
}
# A command may only just have been started when its page is closed. It has no place in
# "live" yet, so the page also leaves its name and how often it had asked by then.
# $1: name of the page, $2: the number of this question.
gone() {
    local who= upto=
    { read -r who upto < "$live.gone"; } 2>/dev/null
    [ -n "$1" ] && [ "$who" = "$1" ] && [ "${upto:-0}" -ge "${2:-0}" ]
} 2>/dev/null
case "${1:-status}" in
    serve)
        # $2: name of the page, $3: the number of this question, then page or stream.
        case "${2:-}:${3:-}" in *[!0-9a-z:]*|:*|*:|*:*[!0-9]*) exit 2 ;; esac
        visit=$2 turn=$3
        shift 3
        case "${1:-}" in page) set -- page "${2:-}" ;; stream) set -- stream "${2:-}" "${3:-}" ;; *) exit 2 ;; esac
        umask 077
        mkdir -p webroot/live && rm -f webroot/live/* || exit 1
        # Nothing of it may hold on to the shell of the manager, or that would wait.
        { /system/bin/sh "$dir/action.sh" "$@" "$visit" "$turn"; echo "@@end $? "; } </dev/null > "webroot/live/$visit.$turn" 2>/dev/null &
        exit 0 ;;
    quiet)
        [ -z "${2:-}" ] || echo "$2 ${3:-0}" > "$live.gone"
        hush 15
        rm -f webroot/live/*
        exit 0 ;;
    page)
        visit=${3:-} turn=${4:-0}
        case "${2:-}" in
            home) set -- live control status then live 0 ;;
            gaming) set -- gaming hud control games ;;
            control) set -- control profile ;;
            monitor) set -- monitor then monitor 0.8 ;;
            look) set -- widget ;;
            logs) set -- logs ;;
            doctor) set -- status monitor ;;
            signal|rest|coach|health) set -- "$2" ;;
            *) exit 2 ;;
        esac
        hush
        # First the note, then the look: one of the two always notices the other.
        echo "$$" > "$live"
        gone "$visit" "$turn" && exit 3
        # Opened by a finger on the widget: which page, and when that was.
        if [ -s "$live.go" ]; then
            read -r where when < "$live.go"
            rm -f "$live.go"
            read -r up rest < /proc/uptime
            [ $((${up%.*}-when)) -gt 10 ] || echo "@@go 0 $where"
        fi
        # All parts at the same time, then their answers in this order. What comes
        # after "then" is a second reading: it only means something after the first.
        umask 077
        # jobs -p is not ordered by launch time in mksh. Waiting for a later,
        # faster reader could otherwise emit an empty file for an earlier one.
        number=0 readers=
        while [ "$#" -gt 0 ] && [ "$1" != then ]; do
            number=$((number+1))
            section "$1" > "$live.$$.$number" &
            readers="$readers $!"
            shift
        done
        trap 'rm -f "$live.$$".*' EXIT
        trap 'kill $(jobs -p) 2>/dev/null; exit 3' TERM
        part=0
        for job in $readers; do
            part=$((part+1))
            wait "$job"
            [ -s "$live.$$.$part" ] && printf '%s\n' "$(<"$live.$$.$part")" || exit 1
        done
        [ "$#" -lt 2 ] || { sleep "$3" & wait "$!"; section "$2"; }
        exit 0 ;;
    stream)
        # Fresh readings for the page that is open. Never more than one, and it
        # ends by itself within a minute or two if nobody listens any more.
        case "${2:-}:${3:-}" in home:3) part=live ;; monitor:2|monitor:5|monitor:15) part=monitor ;; *) exit 2 ;; esac
        hush
        echo "$$" > "$live"
        gone "${4:-}" "${5:-0}" && exit 3
        trap 'kill $(jobs -p) 2>/dev/null; exit 3' TERM
        count=0
        while [ "$count" -lt 20 ]; do
            sleep "$3" & wait "$!"
            [ "$(<"$live")" = "$$" ] || exit 3
            section "$part" || exit 1
            count=$((count+1))
        done
        exit 0 ;;
    signal|rest|coach|health) exec nice -n 15 taskset 03 /system/bin/sh "$dir/smart.sh" "$@" ;;
    battery) exec /system/bin/sh "$dir/limit-action.sh" ;;
    logs)
        umask 077
        . ./journal.sh || exit 1
        rs_journal "${2:-read}"
        exit $? ;;
    voice) exec /system/bin/sh "$dir/voice-action.sh" ;;
    worker)
        if [ -s /dev/rs4-mlbb-xos ] || [ -s /data/adb/rs4-compat-settings/mlbb ]; then
            /system/bin/sh "$dir/xos-game.sh" report
        fi
        if [ -s /dev/rs4-ml-focus/last_cpu ]; then
            echo "Transisi CPU terakhir: $(cat /dev/rs4-ml-focus/last_cpu)"
        fi
        if [ -s /dev/rs4-ml-focus/last_session ]; then
            echo "Sesi terakhir: $(cat /dev/rs4-ml-focus/last_session)"
        fi
        echo "Profil panas aktif: $(cat /data/vendor/thermal/.current_tp)"
        exec /system/bin/sh "$dir/game-action.sh" ;;
    bypass) exec /system/bin/sh "$dir/bypass-action.sh" ;;
    live|monitor|busy|profile|usage|session-start|session-stop) exec /system/bin/sh "$dir/monitor.sh" "$1" ;;
    # control.sh checks every name and value against its own lists.
    control) exec /system/bin/sh "$dir/control.sh" status ;;
    set|hud|do|stop|power|games|scale) exec /system/bin/sh "$dir/control.sh" "$@" ;;
    widget) exec /system/bin/sh "$dir/widget.sh" "${2:-status}" "${3:-}" ;;
    governor) exec /system/bin/sh "$dir/governor.sh" set "${2:-}" ;;
    kernel)
        case "${2:-}" in on|off) ;; *) echo "Pilihan tidak dikenal."; exit 1 ;; esac
        exec /system/bin/sh "$dir/pageowner.sh" "$2" ;;
    engine)
        case "${2:-}" in on|off) ;; *) echo "Pilihan tidak dikenal."; exit 1 ;; esac
        exec /system/bin/sh "$dir/bootimage.sh" "$2" ;;
    apps)
        case "${2:-}" in on|off) ;; *) echo "Pilihan tidak dikenal."; exit 1 ;; esac
        exec /system/bin/sh "$dir/appcode.sh" "$2" ;;
    thermal|clean|auto|delay|mlbb)
        case "$1:${2:-}" in thermal:open|thermal:stock|clean:on|clean:off|auto:on|auto:off|delay:fast|delay:stock|mlbb:on|mlbb:off) ;; *) echo "Pilihan tidak dikenal."; exit 1 ;; esac
        set=/data/adb/rs4-compat-settings
        name=$1
        [ "$name" != delay ] || name=voice
        umask 077
        . ./journal.sh || exit 1
        if [ "$name:$2" = mlbb:on ] && ! /system/bin/sh "$dir/xos-game.sh" check; then
            rs_event W Thermal "Profil MLBB tidak disimpan. Versi XOS atau konfigurasi berbeda."
            echo "Profil tidak cocok dengan versi XOS ini."
            exit 1
        fi
        if ! mkdir -p "$set" || ! echo "$2" > "$set/$name.new" || ! mv -f "$set/$name.new" "$set/$name"; then
            rm -f "$set/$name.new"
            rs_event E Kontrol "Pilihan $name: $2 tidak tersimpan"
            echo "Pilihan tidak tersimpan."
            exit 1
        fi
        rs_event S Kontrol "Pilihan $name: $2 tersimpan"
        case "$1:$2" in
            mlbb:*) echo "Pilihan MLBB tersimpan. Restart HP untuk menerapkan perubahan." ;;
            delay:*) echo "Tutup lalu buka lagi gamenya" ;;
            auto:on) echo "Semua game dikenali otomatis" ;;
            auto:off) echo "Hanya game yang aktif di XArena" ;;
            *:open) echo "Profil Performa dan Lite tersedia. Batas XOS tetap berlaku." ;;
            *:stock) echo "Memakai batas bawaan game" ;;
            *:on) echo "Berlaku mulai sesi main berikutnya" ;;
            *:off) echo "Aplikasi latar tidak ditutup oleh modul" ;;
        esac
        exit 0 ;;
    status|memory|gaming) ;;
    *) exit 2 ;;
esac
# From here on: as few other programs as possible. Each one costs up to 20 ms on
# this phone, and the first page asks for a lot of small things.
nl='
'
seen=/dev/rs4-ml-focus/seen
# The process that runs this script of ours, in $found.
worker_pid() {
    local part
    found=
    [ -r "$1/pid" ] && read -r found < "$1/pid" || return 1
    case "$found" in ''|*[!0-9]*|0|1) return 1 ;; esac
    [ -r "/proc/$found/cmdline" ] || return 1
    while IFS= read -r -d '' part; do
        [ "$part" != "$dir/$2" ] || return 0
    done < "/proc/$found/cmdline"
    return 1
}
if [ "$1" = memory ]; then
    # Only on request: charge each shared page proportionally, and only
    # inspect memory for the three verified worker trees, not all processes.
    ml= bp= wg=
    if worker_pid /dev/rs4-ml-focus focus.sh; then ml=$found; fi
    if worker_pid /dev/rs4-xarena-bypass bridge.sh; then bp=$found; fi
    if worker_pid /dev/rs4-widget widget.sh; then wg=$found; fi
    ps -A -o PID,PPID | awk -v ml="$ml" -v bp="$bp" -v wg="$wg" '
        function size(kb, s) {
            s=sprintf("%.2f MiB", kb / 1024)
            sub(/\./, ",", s)
            return s
        }
        $1 ~ /^[0-9]+$/ {parent[$1]=$2}
        END {
            for (id in parent) {
                p=id
                while (p>1 && p!=ml && p!=bp && p!=wg && p in parent) p=parent[p]
                if (p<=1 || (p!=ml && p!=bp && p!=wg)) continue
                file="/proc/" id "/smaps_rollup"
                while ((getline line < file)>0) {
                    if (line !~ /^Pss:/) continue
                    split(line, fields)
                    total[p]+=fields[2]
                    count++
                    break
                }
                close(file)
            }
            if (!count) {print "Proses modul belum terdeteksi. Coba lagi."; exit 1}
            print "Total RAM (PSS): " size(total[ml]+total[bp]+total[wg])
            print "Mesin gaming: " (ml ? size(total[ml]) : "Tidak aktif")
            print "Bypass XArena: " (bp ? size(total[bp]) : "Tidak aktif")
            print "Pekerja widget: " (wg ? size(total[wg]) : "Tidak aktif")
            print "Proses terukur: " count
            print "PSS membagi RAM bersama secara proporsional. Angka ini hanya mencakup proses latar modul dan dapat berubah saat bermain."
        }'
    exit $?
fi
# $1: what to call it, $2: its folder, $3: its script.
worker() {
    if worker_pid "$2" "$3"; then echo "$1: $(<"$2/status")"; else echo "$1: Belum berjalan"; fi
}
# Mounted once per boot, so a good answer stays true until the next one.
voice_state() {
    local voice=/vendor/odm/etc/asset/audio/gvoice/model
    if [ -e "$seen.voice" ] || { grep -q " $voice ro," /proc/1/mountinfo &&
        [ "$(ls -Z "/proc/1/root$voice" | grep -c 'u:object_r:vendor_configs_file:s0')" = 4 ] && : > "$seen.voice"; }; then
        echo "GVoice: 4 model terpasang"
    else
        echo "GVoice: belum terpasang"
    fi
}
if [ "$1" = gaming ]; then
    voice_state
    worker "Mesin gaming" /dev/rs4-ml-focus focus.sh
    worker "Bypass" /dev/rs4-xarena-bypass bridge.sh
    exec /system/bin/sh "$dir/monitor.sh" gaming
fi
# One decimal, from a value in thousandths or tenths. The answer is in $out.
decimal() { out=$(($1/$2)).$((($1%$2)*10/$2)); }
# May the charge HAL use the driver? The kernel's own answer, as in limit-init.sh.
limit_ready() {
    local mask= rest
    {
        printf 'u:r:hal_allocator_default:s0 u:object_r:sysfs_aichg_file:s0 6 40004' >&4 || return 1
        read -u4 -r mask rest
    } 4<>/sys/fs/selinux/access
    case "$mask" in ''|*[!0-9a-fA-F]*) return 1 ;; esac
    [ $((0x$mask & 0x40004)) -eq $((0x40004)) ]
}
limit_state() {
    local name value on= level=80 key=tran_settings_custom_charging_protection
    if [ ! -e "$seen.limit" ]; then
        [ "$(getprop ro.tr_battery.health.support)" = 1 ] &&
            dumpsys -t 4 content | grep -F "settings/system/$key:" >/dev/null && : > "$seen.limit" ||
            { echo "Batas pengisian: layanan belum terdeteksi"; return; }
    fi
    # Line by line: cutting a long text apart is slow in this shell.
    cmd settings --user 0 list system </dev/null | {
        while IFS='=' read -r name value; do
            case "$name" in "$key") on=$value ;; "${key}_level") level=$value ;; esac
        done
        if [ "$on" != 1 ]; then echo "Batas pengisian: tersedia, belum aktif"
        elif limit_ready; then echo "Batas pengisian: $level%"
        else echo "Batas pengisian: $level% • izin kontrol belum siap"; fi
    }
}
while IFS='=' read -r key value; do
    [ "$key" != version ] || echo "RS4 XOS Compatibility Pack • $value"
done < module.prop
case "$(service check nfc)" in *': found') echo "NFC: layanan tersedia" ;; *) echo "NFC: layanan belum terdeteksi" ;; esac
case "$(service check vendor.hardware.trancharge.ITranCharge/default)" in
    *': found')
        modes=$(getprop ro.tr_battery.multi_level_charge_count.support)
        echo "TranCharge: terhubung${modes:+ • $modes mode}" ;;
    *) echo "TranCharge: belum terdeteksi" ;;
esac
limit_state
voice_state
# These only define their functions here, see the end of each.
. ./pageowner.sh
text=$(po_status)
echo "Ringankan kernel: ${text#*Kernel ket: }"
. ./bootimage.sh
# Which boot image the zygote runs on is settled for this boot.
if [ ! -s "$seen.boot" ]; then bi_source > "$seen.boot"; fi
bi_source() { echo "$(<"$seen.boot")"; }
text=$(bi_status)
echo "Kode Android: ${text#*Mesin ket: }"
. ./bootguard.sh
bg_status
worker "Mesin gaming" /dev/rs4-ml-focus focus.sh
worker "Bypass" /dev/rs4-xarena-bypass bridge.sh
if [ -s /dev/rs4-xarena-bypass/charge_warn ]; then echo "Daya turun: $(</dev/rs4-xarena-bypass/charge_warn)"; fi
if [ -s /dev/rs4-xarena-bypass/charge_recover ]; then echo "Pemulihan cas: $(</dev/rs4-xarena-bypass/charge_recover)"; fi
if [ -s /dev/rs4-ml-focus/last_mode ]; then echo "Mode: $(</dev/rs4-ml-focus/last_mode)"; fi
if [ -s /dev/rs4-ml-focus/last_session ]; then echo "Game: $(</dev/rs4-ml-focus/last_session)"; fi
# The newest match with its graph. Names are epoch seconds: the last one wins.
last=
for file in /data/adb/rs4-compat-history/[0-9]*; do
    case "$file" in *[!0-9]) ;; *) last=$file ;; esac
done
[ ! -s "$last" ] || printf '%s\n' "$(<"$last")"
power=/sys/class/power_supply
if [ "$(<$power/charger/online)" = 1 ]; then echo "Charger: Terhubung"; else echo "Charger: Tidak terhubung"; fi
for zone in /sys/class/thermal/thermal_zone*; do
    [ "$(<"$zone/type")" = ap_ntc ] || continue
    decimal "$(<"$zone/temp")" 1000
    echo "Suhu papan: $out °C"
    break
done
decimal "$(<$power/battery/temp)" 10
echo "Suhu baterai: $out °C"
while read -r key value rest; do
    if [ "$key" = MemAvailable: ]; then echo "RAM tersedia: $((value/1024)) MB"; break; fi
done < /proc/meminfo
case "$(cmd settings --user 0 get global game_bypass_charging </dev/null)" in
    1) echo "Sakelar bypass: Nyala" ;;
    *) echo "Sakelar bypass: Mati" ;;
esac
current=$(<$power/battery/current_now)
case "$(</sys/devices/platform/charger/tran_aichg_disable_charger)" in
    1) if [ "$current" -gt 100000 ]; then
           echo "Jeda pengisian: Diminta, arus masih masuk"
       else
           echo "Jeda pengisian: Aktif"
       fi ;;
    0) echo "Jeda pengisian: Tidak aktif" ;;
    *) echo "Jeda pengisian: Tidak diketahui" ;;
esac
# What the battery holds when full, in mAh. The page works out the time left.
echo "Kapasitas: $(($(<$power/battery/charge_full)/1000))"
current=$((current/1000))
[ "$current" -lt 0 ] || current=+$current
echo "Baterai: $(<$power/battery/capacity)% • $current mA"
